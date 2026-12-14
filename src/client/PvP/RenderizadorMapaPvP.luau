--[[
	RenderizadorMapaPvP.luau
	Anima los elementos dinámicos de Workspace.ColoniaArena según los snapshots del servidor:
	- NucleoATP central (pulsación, estado, barra de progreso y enfriamiento).
	- 4 Reservorios de nutrientes (pulsación disponible, ocultación al consumirse y efecto pop).
	- Zonas tóxicas (intensificación visual cuando hay daño ambiental activo).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))
local PoolPiezas = require(script.Parent.Parent:WaitForChild("Modulos"):WaitForChild("PoolPiezas"))

local RenderizadorMapaPvP = {}

local ROT_PLANO = CFrame.Angles(0, 0, math.rad(90))
local COLOR_NUCLEO_DISP = Color3.fromRGB(115, 255, 220)
local COLOR_NUCLEO_CAP = Color3.fromRGB(255, 220, 85)
local COLOR_NUCLEO_DISP_BORDE = Color3.fromRGB(70, 235, 225)
local COLOR_NUCLEO_DISPUTA = Color3.fromRGB(255, 115, 65)
local COLOR_NUCLEO_CD = Color3.fromRGB(70, 95, 110)

type PopMapa = {
	parte: Part,
	x: number,
	z: number,
	inicio: number,
	duracion: number,
}

function RenderizadorMapaPvP.crear()
	local carpetaEfectos = Workspace:FindFirstChild("BacteriasMapaFx")
	if carpetaEfectos then
		carpetaEfectos:Destroy()
	end
	local fxFolder = Instance.new("Folder")
	fxFolder.Name = "BacteriasMapaFx"
	fxFolder.Parent = Workspace

	local pool = PoolPiezas.crear(fxFolder)
	local pops: { PopMapa } = {}

	local mapaEstado: any = nil
	local estadoReservorioAnterior: { [number]: boolean } = {}
	local nucleoRefs: {
		centro: Part?,
		anillos: { Part },
		texto: TextLabel?,
		barraFondo: Frame?,
		barraRelleno: Frame?,
	}? =
		nil
	local reservorioRefs: { [number]: {
		anillo: Part?,
		aura: Part?,
		centro: Part?,
		chispas: { Part },
	} } =
		{}
	local bordesToxicos: { Part } = {}
	local enlazado = false
	local danoToxicoGlobal = false

	local function intentarEnlazar()
		if enlazado then
			return true
		end
		local arena = Workspace:FindFirstChild("ColoniaArena")
		if not arena then
			return false
		end
		local objetivos = arena:FindFirstChild("Objetivos")
		if not objetivos then
			return false
		end

		local nucleo = objetivos:FindFirstChild("NucleoATP")
		if nucleo then
			local anillos = {}
			for _, hijo in ipairs(nucleo:GetChildren()) do
				if hijo:IsA("Part") and string.sub(hijo.Name, 1, 14) == "AnilloCaptura_" then
					table.insert(anillos, hijo)
				end
			end
			local centro = nucleo:FindFirstChild("Centro") :: Part?
			local bb = if centro then centro:FindFirstChild("EtiquetaNucleo") else nil
			local texto = if bb then bb:FindFirstChild("Texto") :: TextLabel? else nil
			local barraFondo = if bb then bb:FindFirstChild("BarraFondo") :: Frame? else nil
			local barraRelleno = if barraFondo
				then barraFondo:FindFirstChild("Relleno") :: Frame?
				else nil

			nucleoRefs = {
				centro = centro,
				anillos = anillos,
				texto = texto,
				barraFondo = barraFondo,
				barraRelleno = barraRelleno,
			}
		end

		local resGrupo = objetivos:FindFirstChild("Reservorios")
		if resGrupo then
			for _, nodo in ipairs(PvPConfig.Mapa.Reservorios.Nodos) do
				local mod = resGrupo:FindFirstChild("Reservorio_" .. tostring(nodo.id))
				if mod then
					local chispas = {}
					for _, h in ipairs(mod:GetChildren()) do
						if h:IsA("Part") and string.sub(h.Name, 1, 7) == "Chispa_" then
							table.insert(chispas, h)
						end
					end
					reservorioRefs[nodo.id] = {
						anillo = mod:FindFirstChild("AnilloExterior") :: Part?,
						aura = mod:FindFirstChild("Aura") :: Part?,
						centro = mod:FindFirstChild("Centro") :: Part?,
						chispas = chispas,
					}
					estadoReservorioAnterior[nodo.id] = true
				end
			end
		end

		local toxGrupo = objetivos:FindFirstChild("ZonasToxicas")
		if toxGrupo then
			for _, dep in ipairs(toxGrupo:GetChildren()) do
				for _, h in ipairs(dep:GetChildren()) do
					if h:IsA("Part") and string.sub(h.Name, 1, 17) == "BordeAdvertencia_" then
						table.insert(bordesToxicos, h)
					end
				end
			end
		end

		enlazado = true
		return true
	end

	local function lanzarPopRecoleccion(x: number, z: number)
		local p = pool.obtener(6, Color3.fromRGB(155, 255, 110), 0.15, nil)
		table.insert(pops, {
			parte = p,
			x = x,
			z = z,
			inicio = os.clock(),
			duracion = 0.35,
		})
	end

	local api = {}

	function api.aplicarSnapshot(snapshot: any)
		mapaEstado = snapshot.m
		danoToxicoGlobal = false
		for _, j in ipairs(snapshot.j or {}) do
			if j.ta then
				danoToxicoGlobal = true
				break
			end
		end

		if not intentarEnlazar() or not mapaEstado then
			return
		end

		local nodosCfg = PvPConfig.Mapa.Reservorios.Nodos
		for _, rState in ipairs(mapaEstado.r or {}) do
			local antes = estadoReservorioAnterior[rState.id]
			if antes == true and rState.d == false then
				for _, cfg in ipairs(nodosCfg) do
					if cfg.id == rState.id then
						lanzarPopRecoleccion(cfg.x, cfg.z)
						break
					end
				end
			end
			estadoReservorioAnterior[rState.id] = rState.d
		end
	end

	function api.actualizar(ahora: number)
		if not intentarEnlazar() then
			return
		end

		-- Animación del NucleoATP central
		if nucleoRefs and nucleoRefs.centro then
			local nuc = if mapaEstado then mapaEstado.n else nil
			local est = if nuc then nuc.e else "Disponible"
			local prog = if nuc then (nuc.p or 0) else 0
			local cd = if nuc then (nuc.cd or 0) else 0

			local pulso = 1 + 0.08 * math.sin(ahora * 4.5)
			local colorCentro = COLOR_NUCLEO_DISP
			local colorAnillo = COLOR_NUCLEO_DISP_BORDE
			local transpAnillo = 0.25

			if est == "Capturando" then
				pulso = 1 + 0.14 * math.sin(ahora * 10)
				colorCentro = COLOR_NUCLEO_CAP
				colorAnillo = COLOR_NUCLEO_CAP
				transpAnillo = 0.1
			elseif est == "Disputado" then
				pulso = 1 + 0.1 * math.sin(ahora * 14)
				colorCentro = COLOR_NUCLEO_DISPUTA
				colorAnillo = COLOR_NUCLEO_DISPUTA
				transpAnillo = 0.12
			elseif est == "Enfriamiento" then
				pulso = 0.85
				colorCentro = COLOR_NUCLEO_CD
				colorAnillo = COLOR_NUCLEO_CD
				transpAnillo = 0.7
			end

			local diamCentro = 6.6 * pulso
			nucleoRefs.centro.Size = Vector3.new(0.38, diamCentro, diamCentro)
			nucleoRefs.centro.Color = colorCentro
			nucleoRefs.centro.Transparency = if est == "Enfriamiento" then 0.55 else 0.05

			for _, an in ipairs(nucleoRefs.anillos) do
				an.Color = colorAnillo
				an.Transparency = transpAnillo
			end

			if nucleoRefs.texto then
				if est == "Capturando" then
					nucleoRefs.texto.Text =
						string.format("⚡ CAPTURANDO %d%%", math.floor(prog * 100))
					nucleoRefs.texto.TextColor3 = COLOR_NUCLEO_CAP
				elseif est == "Disputado" then
					nucleoRefs.texto.Text = "⚔️ EN DISPUTA"
					nucleoRefs.texto.TextColor3 = COLOR_NUCLEO_DISPUTA
				elseif est == "Enfriamiento" then
					nucleoRefs.texto.Text = string.format("⏳ RECARGA %ds", cd)
					nucleoRefs.texto.TextColor3 = Color3.fromRGB(165, 190, 205)
				else
					nucleoRefs.texto.Text = "⚡ NÚCLEO ATP"
					nucleoRefs.texto.TextColor3 = COLOR_NUCLEO_DISP
				end
			end

			if nucleoRefs.barraFondo and nucleoRefs.barraRelleno then
				local verBarra = (est == "Capturando" or est == "Disputado") and prog > 0
				nucleoRefs.barraFondo.Visible = verBarra
				nucleoRefs.barraRelleno.Size = UDim2.fromScale(math.clamp(prog, 0, 1), 1)
				nucleoRefs.barraRelleno.BackgroundColor3 = if est == "Disputado"
					then COLOR_NUCLEO_DISPUTA
					else COLOR_NUCLEO_CAP
			end
		end

		-- Animación de los 4 reservorios de nutrientes
		local listaRes = if mapaEstado then (mapaEstado.r or {}) else {}
		for _, rState in ipairs(listaRes) do
			local refs = reservorioRefs[rState.id]
			if refs then
				if rState.d then
					local p = 1 + 0.1 * math.sin(ahora * 5 + rState.id * 1.4)
					if refs.centro then
						refs.centro.Size = Vector3.new(0.3, 4.6 * p, 4.6 * p)
						refs.centro.Transparency = 0.05
					end
					if refs.aura then
						refs.aura.Transparency = 0.42
					end
					if refs.anillo then
						refs.anillo.Transparency = 0.35
					end
					for _, ch in ipairs(refs.chispas) do
						ch.Transparency = 0.15
					end
				else
					if refs.centro then
						refs.centro.Size = Vector3.new(0.2, 2.4, 2.4)
						refs.centro.Transparency = 0.85
					end
					if refs.aura then
						refs.aura.Transparency = 0.88
					end
					if refs.anillo then
						refs.anillo.Transparency = 0.72
					end
					for _, ch in ipairs(refs.chispas) do
						ch.Transparency = 1
					end
				end
			end
		end

		-- Pulso de advertencia en bordes tóxicos
		local transpTox = if danoToxicoGlobal
			then 0.12 + 0.12 * math.sin(ahora * 14)
			else 0.3 + 0.08 * math.sin(ahora * 3.5)
		for _, borde in ipairs(bordesToxicos) do
			borde.Transparency = transpTox
		end

		-- Efectos pop de recolección
		for i = #pops, 1, -1 do
			local pop = pops[i]
			local prog = (ahora - pop.inicio) / pop.duracion
			if prog >= 1 then
				pool.soltar(pop.parte)
				table.remove(pops, i)
			else
				local d = 5 + prog * 10
				pop.parte.Size = Vector3.new(0.22, d, d)
				pop.parte.Transparency = 0.15 + 0.85 * prog
				pop.parte.CFrame = CFrame.new(pop.x, 0.85, pop.z) * ROT_PLANO
			end
		end
	end

	function api.destruir()
		for i = #pops, 1, -1 do
			pool.soltar(pops[i].parte)
			pops[i] = nil
		end
		pool.destruir()
		fxFolder:Destroy()
	end

	return api
end

return RenderizadorMapaPvP
