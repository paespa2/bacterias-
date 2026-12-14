--[[
	Servidor.server.luau
	Colonia: Mutación. El servidor solo construye la placa de Petri, guarda el ADN
	permanente y valida el resultado de cada partida. La simulación corre en el cliente.
]]

local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("Config"))

-- ============================================================================
-- Remotos
-- ============================================================================
local carpetaRemotos = Instance.new("Folder")
carpetaRemotos.Name = "BacteriasRemotos"

local runIniciada = Instance.new("RemoteEvent")
runIniciada.Name = "RunIniciada"
runIniciada.Parent = carpetaRemotos

local runTerminada = Instance.new("RemoteEvent")
runTerminada.Name = "RunTerminada"
runTerminada.Parent = carpetaRemotos

local comprarMejora = Instance.new("RemoteEvent")
comprarMejora.Name = "ComprarMejora"
comprarMejora.Parent = carpetaRemotos

local comprarCepa = Instance.new("RemoteEvent")
comprarCepa.Name = "ComprarCepa"
comprarCepa.Parent = carpetaRemotos

local elegirCepa = Instance.new("RemoteEvent")
elegirCepa.Name = "ElegirCepa"
elegirCepa.Parent = carpetaRemotos

carpetaRemotos.Parent = ReplicatedStorage

-- ============================================================================
-- Mundo: placa de Petri
-- ============================================================================
Lighting.ClockTime = 14
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(170, 190, 185)
Lighting.OutdoorAmbient = Color3.fromRGB(170, 190, 185)
Lighting.GlobalShadows = false

local function crearDisco(
	nombre: string,
	diametro: number,
	grosor: number,
	y: number,
	color: Color3
)
	local p = Instance.new("Part")
	p.Name = nombre
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(grosor, diametro, diametro)
	p.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = Workspace
	return p
end

local fondo = Instance.new("Part")
fondo.Name = "FondoOscuro"
fondo.Size = Vector3.new(3000, 1, 3000)
fondo.Position = Vector3.new(0, -8, 0)
fondo.Anchored = true
fondo.Color = Color3.fromRGB(10, 14, 20)
fondo.Material = Enum.Material.SmoothPlastic
fondo.Parent = Workspace

local radio = Config.RadioArena
crearDisco("BordePlaca", radio * 2 + 30, 3, -1.8, Color3.fromRGB(95, 170, 150))
crearDisco("Placa", radio * 2 + 8, 2, -1, Color3.fromRGB(205, 235, 215))

local spawn = Instance.new("SpawnLocation")
spawn.Name = "Aparicion"
spawn.Size = Vector3.new(6, 1, 6)
spawn.Position = Vector3.new(0, 0.5, 0)
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = 0
spawn.Transparency = 1
spawn.CanCollide = true
spawn.Parent = Workspace

-- El personaje real solo sirve de ancla: la bacteria se maneja en el cliente.
local function prepararPersonaje(personaje: Model)
	local humanoid = personaje:WaitForChild("Humanoid") :: Humanoid
	humanoid.WalkSpeed = 0
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0
end

-- ============================================================================
-- Datos permanentes (ADN y mejor tiempo)
-- ============================================================================
local okAlmacen, almacen = pcall(function()
	return DataStoreService:GetDataStore("Bacterias_v1")
end)

type Datos = {
	ADN: number,
	Mejor: number,
	Mejoras: { [string]: number },
	Cepas: { [string]: boolean },
	Activa: string,
}
local datosJugador: { [Player]: Datos } = {}
local cargado: { [Player]: boolean } = {}
local inicioRun: { [Player]: number } = {}
local ultimaCompra: { [Player]: number } = {}
local strikes: { [Player]: number } = {} -- resultados de partida sospechosos por sesión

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
	if okAlmacen then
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
	if not (d and okAlmacen and cargado[player]) then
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

Players.PlayerAdded:Connect(function(player: Player)
	player.CharacterAdded:Connect(prepararPersonaje)
	if player.Character then
		task.spawn(prepararPersonaje, player.Character)
	end
	cargar(player)
end)

for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		p.CharacterAdded:Connect(prepararPersonaje)
		if p.Character then
			prepararPersonaje(p.Character)
		end
		cargar(p)
	end)
end

Players.PlayerRemoving:Connect(function(player: Player)
	guardar(player)
	datosJugador[player] = nil
	cargado[player] = nil
	inicioRun[player] = nil
	ultimaCompra[player] = nil
	strikes[player] = nil
end)

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		guardar(p)
	end
end)

-- ============================================================================
-- Partidas
-- ============================================================================
local MAX_STRIKES = 3

-- NaN e infinito pasan `type(x) == "number"` y envenenarían el ADN guardado.
local function esNumeroValido(x: any): boolean
	return type(x) == "number" and x == x and math.abs(x) < 1e9
end

local function sospecha(player: Player, motivo: string)
	strikes[player] = (strikes[player] or 0) + 1
	warn(
		string.format(
			"[Bacterias] Resultado sospechoso de %s (%d/%d): %s",
			player.Name,
			strikes[player],
			MAX_STRIKES,
			motivo
		)
	)
end

runIniciada.OnServerEvent:Connect(function(player: Player)
	inicioRun[player] = os.clock()
end)

runTerminada.OnServerEvent:Connect(
	function(player: Player, segundos: any, kills: any, nivel: any, gano: any)
		local inicio = inicioRun[player]
		inicioRun[player] = nil
		local d = datosJugador[player]
		if not inicio or not d then
			return
		end
		if
			not esNumeroValido(segundos)
			or not esNumeroValido(kills)
			or not esNumeroValido(nivel)
		then
			sospecha(player, "valores no numéricos")
			return
		end
		if (strikes[player] or 0) >= MAX_STRIKES then
			return -- sesión marcada: ya no gana ADN
		end

		-- El tiempo reportado no puede superar el tiempo real transcurrido.
		local transcurrido = os.clock() - inicio
		local t = math.clamp(segundos, 0, math.min(Config.Duracion, transcurrido + 2))

		-- Las eliminaciones y el nivel tienen un techo físico dado por el ritmo de
		-- aparición y la XP disponible. Un jugador honrado nunca lo roza; pasarse de
		-- largo (25% de margen) es trampa o un bug: la partida no da nada.
		local techoKills = Config.MaxKills(t)
		local k = math.floor(math.max(kills, 0))
		if k > techoKills * 1.25 then
			sospecha(player, string.format("kills %d > techo %d", k, techoKills))
			return
		end
		k = math.min(k, techoKills)

		local techoNivel = Config.MaxNivel(k, d.Mejoras.Aprendizaje or 0)
		local n = math.floor(math.max(nivel, 1))
		if n > techoNivel * 1.25 + 1 then
			sospecha(player, string.format("nivel %d > techo %d", n, techoNivel))
			return
		end
		n = math.min(n, techoNivel)

		local victoria = gano == true and t >= Config.Duracion - 2

		d.ADN += Config.CalcularAdn(t, k, n, victoria)
		if t > d.Mejor then
			d.Mejor = math.floor(t)
		end
		publicar(player)
		guardar(player)
	end
)

-- ============================================================================
-- Mejoras permanentes
-- ============================================================================
comprarMejora.OnServerEvent:Connect(function(player: Player, id: any)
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

-- ============================================================================
-- Cepas iniciales
-- ============================================================================
comprarCepa.OnServerEvent:Connect(function(player: Player, id: any)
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
	d.Activa = id -- al comprarla se equipa
	publicar(player)
	guardar(player)
end)

elegirCepa.OnServerEvent:Connect(function(player: Player, id: any)
	local d = datosJugador[player]
	if not d or type(id) ~= "string" or not d.Cepas[id] or d.Activa == id then
		return
	end
	d.Activa = id
	publicar(player)
	guardar(player)
end)

print("[Colonia: Mutación] Servidor listo.")
