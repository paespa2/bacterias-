--[[
	DatosJugador.luau
	Gestiona la persistencia en DataStore ("Bacterias_v1"), las compras permanentes
	de mejoras/cepas y el bloqueo de recompensas PvE reportadas por el cliente.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("Config"))
local RemotosPvP = require(script.Parent:WaitForChild("RemotosPvP"))

local DatosJugador = {}

type Datos = {
	ADN: number,
	Mejor: number,
	Mejoras: { [string]: number },
	Cepas: { [string]: boolean },
	Activa: string,
}

local iniciado = false
local okAlmacen = false
local almacen: any = nil
local datosJugador: { [Player]: Datos } = {}
local cargado: { [Player]: boolean } = {}
local ultimaCompra: { [Player]: number } = {}
local ultimoAvisoRemoto: { [Player]: number } = {}

local function publicar(player: Player)
	local d = datosJugador[player]
	if d then
		player:SetAttribute("ADN", d.ADN)
		player:SetAttribute("MejorTiempo", d.Mejor)
		for _, def in ipairs(Config.Mejoras) do
			player:SetAttribute("Mej_" .. def.Id, d.Mejoras[def.Id] or 0)
		end
		for _, c in ipairs(Config.Cepas) do
			player:SetAttribute("Cepa_" .. c.Id, d.Cepas[c.Id] == true)
		end
		player:SetAttribute("CepaActiva", d.Activa)
	end
end

local function cargar(player: Player)
	local datos: Datos = {
		ADN = 0,
		Mejor = 0,
		Mejoras = {},
		Cepas = { [Config.CepaInicial] = true },
		Activa = Config.CepaInicial,
	}
	cargado[player] = false
	if okAlmacen and almacen then
		local ok, res = pcall(function()
			return almacen:GetAsync(tostring(player.UserId))
		end)
		if ok then
			cargado[player] = true
			if type(res) == "table" then
				datos.ADN = tonumber(res.ADN) or 0
				datos.Mejor = tonumber(res.Mejor) or 0
				if type(res.Mejoras) == "table" then
					for _, def in ipairs(Config.Mejoras) do
						local nivel = tonumber(res.Mejoras[def.Id]) or 0
						datos.Mejoras[def.Id] = math.clamp(math.floor(nivel), 0, def.Max)
					end
				end
				if type(res.Cepas) == "table" then
					for _, c in ipairs(Config.Cepas) do
						if res.Cepas[c.Id] == true then
							datos.Cepas[c.Id] = true
						end
					end
				end
				if type(res.Activa) == "string" and datos.Cepas[res.Activa] then
					datos.Activa = res.Activa
				end
			end
		else
			warn("[Bacterias] No se pudo cargar datos de " .. player.Name .. ": " .. tostring(res))
		end
	end
	datosJugador[player] = datos
	publicar(player)
end

local function guardar(player: Player)
	local d = datosJugador[player]
	-- Si la carga falló no se guarda, para no pisar el progreso real con ceros.
	if not (d and okAlmacen and almacen and cargado[player]) then
		return
	end
	local ok, err = pcall(function()
		almacen:SetAsync(tostring(player.UserId), {
			ADN = d.ADN,
			Mejor = d.Mejor,
			Mejoras = d.Mejoras,
			Cepas = d.Cepas,
			Activa = d.Activa,
		})
	end)
	if not ok then
		warn("[Bacterias] No se pudo guardar datos de " .. player.Name .. ": " .. tostring(err))
	end
end

local function registrarIntentoLegado(player: Player, evento: string)
	local ahora = os.clock()
	if ahora - (ultimoAvisoRemoto[player] or 0) >= 5 then
		ultimoAvisoRemoto[player] = ahora
		warn(
			string.format(
				"[Colonia: Mutación] %s invocó el remoto legado %s (deshabilitado; no otorga ADN).",
				player.Name,
				evento
			)
		)
	end
end

function DatosJugador.iniciar(remotos: RemotosPvP.Remotos)
	if iniciado then
		return
	end
	iniciado = true

	if game.GameId ~= 0 then
		okAlmacen, almacen = pcall(function()
			return DataStoreService:GetDataStore("Bacterias_v1")
		end)
	end

	Players.PlayerAdded:Connect(cargar)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(cargar, player)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		guardar(player)
		datosJugador[player] = nil
		cargado[player] = nil
		ultimaCompra[player] = nil
		ultimoAvisoRemoto[player] = nil
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			guardar(player)
		end
	end)

	-- Bloqueo de recompensas reportadas por el cliente (PvE legado deshabilitado)
	remotos.RunIniciada.OnServerEvent:Connect(function(player: Player)
		registrarIntentoLegado(player, "RunIniciada")
	end)

	remotos.RunTerminada.OnServerEvent:Connect(function(player: Player)
		registrarIntentoLegado(player, "RunTerminada")
	end)

	-- Compras permanentes de mejoras
	remotos.ComprarMejora.OnServerEvent:Connect(function(player: Player, id: any)
		local d = datosJugador[player]
		if not d or type(id) ~= "string" then
			return
		end
		local ahora = os.clock()
		if ahora - (ultimaCompra[player] or 0) < 0.25 then
			return
		end
		ultimaCompra[player] = ahora

		local nivel = d.Mejoras[id] or 0
		local costo = Config.CostoMejora(id, nivel)
		if not costo or d.ADN < costo then
			return
		end
		d.ADN -= costo
		d.Mejoras[id] = nivel + 1
		publicar(player)
		guardar(player)
	end)

	-- Compras y selección de cepas
	remotos.ComprarCepa.OnServerEvent:Connect(function(player: Player, id: any)
		local d = datosJugador[player]
		if not d or type(id) ~= "string" then
			return
		end
		local def = Config.CepaPorId[id]
		if not def or d.Cepas[id] or d.ADN < def.Costo then
			return
		end
		local ahora = os.clock()
		if ahora - (ultimaCompra[player] or 0) < 0.25 then
			return
		end
		ultimaCompra[player] = ahora

		d.ADN -= def.Costo
		d.Cepas[id] = true
		d.Activa = id
		publicar(player)
		guardar(player)
	end)

	remotos.ElegirCepa.OnServerEvent:Connect(function(player: Player, id: any)
		local d = datosJugador[player]
		if not d or type(id) ~= "string" or not d.Cepas[id] or d.Activa == id then
			return
		end
		d.Activa = id
		publicar(player)
		guardar(player)
	end)
end

return DatosJugador
