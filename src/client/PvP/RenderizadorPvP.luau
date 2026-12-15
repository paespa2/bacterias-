--[[
	RenderizadorPvP.luau
	Motor visual del cliente para bacterias, proyectiles, cámara Spring y efectos:
	- Predicción local + reconciliación (PrediccionLocal) y buffer remoto sincronizado
	  con `Workspace:GetServerTimeNow()` (InterpoladorRemoto).
	- Precarga real de los 20 assets publicados (`ContentProvider:PreloadAsync`).
	- Reproductor de spritesheets `PlayerIdle` (6 FPS) y `PlayerMove` (12 FPS) de 4 cuadros
	  sin duplicar anatomía ni crear objetos por cuadro, con tinte cromático por jugador.
	- Máquina de 10 estados visuales: Idle, Moving, Turning, Damaged, Toxic, Biofilm,
	  Protected, ATPBoost, Dying y Respawning.
	- Proyectiles modernos con núcleo luminoso, halo, Trail y estallido de impacto.
]]

local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local Assets = require(carpetaShared:WaitForChild("Assets"))
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local Sonido = require(carpetaShared:WaitForChild("Sonido"))

local modulos = script.Parent.Parent:WaitForChild("Modulos")
local OcultarAvatares = require(modulos:WaitForChild("OcultarAvatares"))

local PrediccionLocal = require(script.Parent:WaitForChild("PrediccionLocal"))
local InterpoladorRemoto = require(script.Parent:WaitForChild("InterpoladorRemoto"))
local CamaraPvP = require(script.Parent:WaitForChild("CamaraPvP"))
local EfectosVisualesPvP = require(script.Parent:WaitForChild("EfectosVisualesPvP"))

local RenderizadorPvP = {}

local Y_BACTERIA = 1.75
local Y_PROYECTIL = 1.95
local TAM_CUADRO = Assets.PvP.Animacion.TamanoCuadro or 256
local NUM_CUADROS = Assets.PvP.Animacion.Cuadros or 4
local FPS_IDLE = Assets.PvP.Animacion.FPSIdle or 6
local FPS_MOVE = Assets.PvP.Animacion.FPSMove or 12
local ROTACION_BASE_SPRITE = 90

local COLOR_ESCUDO = Color3.fromRGB(120, 232, 255)
local COLOR_BUFF_ATP = Color3.fromRGB(255, 220, 85)
local COLOR_BIO_LENTO = Color3.fromRGB(58, 215, 195)
local COLOR_TOXINA = Color3.fromRGB(235, 65, 130)
local COLOR_GOLPE = Color3.fromRGB(255, 245, 245)

type InfoPreload = {
	listo: boolean,
	cargados: number,
	fallidos: number,
	total: number,
	ms: number,
}

type VisualBacteria = {
	userId: number,
	nombre: string,
	colorBase: Color3,
	portador: Part,
	anatomiaGui: SurfaceGui,
	spriteImg: ImageLabel,
	respaldoCuerpo: Frame,
	danoImg: ImageLabel,
	escudoFrame: Frame,
	auraEstadoFrame: Frame,
	atpOrbits: { Frame },
	bioFilamentos: { Frame },
	estela: Trail,
	etiqueta: BillboardGui,
	lblNombre: TextLabel,
	barraRelleno: Frame,
	visX: number,
	visZ: number,
	vx: number,
	vz: number,
	headingX: number,
	headingZ: number,
	velGiroSuave: number,
	animAcum: number,
	cuadroActual: number,
	enMoveSheet: boolean,
	estadoVisual: string,
	escalaSpawn: number,
	muerteHasta: number,
	vida: number,
	vidaMax: number,
	vivo: boolean,
	protegido: boolean,
	buffAtaque: boolean,
	enBiopelicula: boolean,
	enToxina: boolean,
	danoToxico: boolean,
	flashHasta: number,
	proximoPulsoToxico: number,
}

type VisualProyectil = {
	parte: Part,
	estela: Trail,
	emisor: ParticleEmitter,
	haloImg: ImageLabel,
	nucleoImg: ImageLabel,
}

local estadoPreloadGlobal: InfoPreload = {
	listo = false,
	cargados = 0,
	fallidos = 0,
	total = 0,
	ms = 0,
}

local preloadIniciado = false
local texIdleCache = Assets.resolver(Assets.PvP.Bacteria.PlayerIdle)
local texMoveCache = Assets.resolver(Assets.PvP.Bacteria.PlayerMove)
local texMembranaRespaldo = Assets.resolver(Assets.PvP.Bacteria.Membrane)

local function asegurarPrecargaAssets()
	if preloadIniciado then
		return
	end
	preloadIniciado = true

	task.spawn(function()
		local t0 = os.clock()
		local instancias = {}
		local mapaIds: { [string]: boolean } = {}
		for cat, tbl in pairs(Assets.PvP) do
			if type(tbl) == "table" and cat ~= "Animacion" then
				for _, id in pairs(tbl) do
					if type(id) == "string" and id ~= "" and not mapaIds[id] then
						mapaIds[id] = true
						local img = Instance.new("ImageLabel")
						img.Image = id
						table.insert(instancias, img)
					end
				end
			end
		end

		estadoPreloadGlobal.total = #instancias
		local cargados = 0
		local fallidos = 0
		pcall(function()
			ContentProvider:PreloadAsync(instancias, function(_, status)
				if status == Enum.AssetFetchStatus.Success then
					cargados += 1
				else
					fallidos += 1
				end
			end)
		end)

		for _, inst in ipairs(instancias) do
			inst:Destroy()
		end

		estadoPreloadGlobal.cargados = cargados
		estadoPreloadGlobal.fallidos = fallidos
		estadoPreloadGlobal.ms = (os.clock() - t0) * 1000
		estadoPreloadGlobal.listo = (fallidos == 0 and cargados > 0)
	end)
end

local function crearMarcoCircular(
	padre: Instance,
	nombre: string,
	escala: number,
	color: Color3,
	transp: number,
	zIndex: number
): Frame
	local f = Instance.new("Frame")
	f.Name = nombre
	f.Size = UDim2.fromScale(escala, escala)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transp
	f.BorderSizePixel = 0
	f.ZIndex = zIndex
	f.Parent = padre

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = f
	return f
end

local function crearOrganismoVisual(
	carpeta: Folder,
	uid: number,
	nombre: string,
	colorBase: Color3
): VisualBacteria
	local texDano = Assets.resolver(Assets.PvP.Bacteria.Damage)
	local texRing = Assets.resolver(Assets.PvP.Efectos.MembraneShield)
		or Assets.resolver(Assets.PvP.Efectos.EnergyRing)
	local texGlow = Assets.resolver(Assets.PvP.Efectos.ProjectileGlow)

	-- El lienzo 512x512 incluye los 3 flagelos detrás de la célula; x5.8 ajusta el cuerpo celular al radio real
	local diamBase = PvPConfig.RadioBacteria * 5.8
	local portador = Instance.new("Part")
	portador.Name = "Bacteria_" .. tostring(uid)
	portador.Shape = Enum.PartType.Block
	portador.Size = Vector3.new(diamBase, 0.35, diamBase)
	portador.Anchored = true
	portador.CanCollide = false
	portador.CanTouch = false
	portador.CanQuery = false
	portador.CastShadow = false
	portador.Transparency = 1
	portador.Parent = carpeta

	local gui = Instance.new("SurfaceGui")
	gui.Name = "AnatomiaGui"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(320, 320)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.LightInfluence = 0
	gui.Parent = portador

	-- Aura de estado (ATP dorado / Biopelícula turquesa / Toxina magenta) centrada sobre la célula
	local auraEstadoFrame = crearMarcoCircular(gui, "AuraEstado", 0.78, COLOR_BUFF_ATP, 1, 1)
	local auraStroke = Instance.new("UIStroke")
	auraStroke.Thickness = 5
	auraStroke.Color = COLOR_BUFF_ATP
	auraStroke.Transparency = 1
	auraStroke.Parent = auraEstadoFrame

	-- Escudo de protección post-reaparición
	local escudoFrame = crearMarcoCircular(gui, "Escudo", 0.72, COLOR_ESCUDO, 1, 2)
	local escStroke = Instance.new("UIStroke")
	escStroke.Thickness = 4
	escStroke.Color = COLOR_ESCUDO
	escStroke.Transparency = 1
	escStroke.Parent = escudoFrame

	if texRing then
		local escImg = Instance.new("ImageLabel")
		escImg.Name = "Img"
		escImg.Size = UDim2.fromScale(1, 1)
		escImg.BackgroundTransparency = 1
		escImg.Image = texRing
		escImg.ImageColor3 = COLOR_ESCUDO
		escImg.ImageTransparency = 1
		escImg.Parent = escudoFrame
	end

	-- Spritesheet animado principal (Idle / Move, 4 cuadros 512x512 sin anatomía duplicada)
	local tieneSheets = (texIdleCache ~= nil and texMoveCache ~= nil)
	local spriteImg = Instance.new("ImageLabel")
	spriteImg.Name = "SpriteBacteria"
	spriteImg.Size = UDim2.fromScale(1.0, 1.0)
	spriteImg.Position = UDim2.fromScale(0.5, 0.5)
	spriteImg.AnchorPoint = Vector2.new(0.5, 0.5)
	spriteImg.Rotation = ROTACION_BASE_SPRITE
	spriteImg.BackgroundTransparency = 1
	spriteImg.ScaleType = Enum.ScaleType.Stretch
	spriteImg.Image = texIdleCache or texMembranaRespaldo or ""
	spriteImg.ImageRectSize = if tieneSheets
		then Vector2.new(TAM_CUADRO, TAM_CUADRO)
		else Vector2.zero
	spriteImg.ImageRectOffset = Vector2.zero
	spriteImg.ImageColor3 = colorBase:Lerp(Color3.new(1, 1, 1), 0.14)
	spriteImg.ImageTransparency = if tieneSheets or texMembranaRespaldo then 0.02 else 1
	spriteImg.ZIndex = 3
	spriteImg.Parent = gui

	-- Respaldo vectorial minimalista (solo visible si el asset no cargó)
	local respaldoCuerpo = crearMarcoCircular(
		gui,
		"RespaldoVectorial",
		0.58,
		colorBase:Lerp(Color3.fromRGB(14, 24, 34), 0.35),
		if tieneSheets then 1 else 0.1,
		3
	)
	local resStroke = Instance.new("UIStroke")
	resStroke.Thickness = 4
	resStroke.Color = colorBase
	resStroke.Transparency = if tieneSheets then 1 else 0
	resStroke.Parent = respaldoCuerpo

	-- Filamentos viscosos externos cuando está en biopelícula
	local bioFilamentos: { Frame } = {}
	for i = 1, 5 do
		local f = Instance.new("Frame")
		f.Name = "BioHilo_" .. tostring(i)
		f.Size = UDim2.fromScale(0.20, 0.036)
		local ang = (i / 5) * math.pi * 2
		f.Position = UDim2.fromScale(0.5 + math.cos(ang) * 0.28, 0.5 + math.sin(ang) * 0.28)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Rotation = math.deg(ang)
		f.BackgroundColor3 = COLOR_BIO_LENTO
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.ZIndex = 5
		f.Parent = gui
		local uc = Instance.new("UICorner")
		uc.CornerRadius = UDim.new(1, 0)
		uc.Parent = f
		table.insert(bioFilamentos, f)
	end

	-- Overlay de daño
	local danoImg = Instance.new("ImageLabel")
	danoImg.Name = "DanoFlash"
	danoImg.Size = UDim2.fromScale(0.72, 0.72)
	danoImg.Position = UDim2.fromScale(0.5, 0.5)
	danoImg.AnchorPoint = Vector2.new(0.5, 0.5)
	danoImg.BackgroundTransparency = 1
	danoImg.Image = texDano or ""
	danoImg.ImageColor3 = Color3.fromRGB(255, 110, 140)
	danoImg.ImageTransparency = 1
	danoImg.ZIndex = 7
	danoImg.Parent = gui

	-- 3 partículas de ATP orbitando durante el buff
	local atpOrbits: { Frame } = {}
	for i = 1, 3 do
		local orb = crearMarcoCircular(gui, "OrbATP_" .. tostring(i), 0.08, COLOR_BUFF_ATP, 1, 8)
		if texGlow then
			local gImg = Instance.new("ImageLabel")
			gImg.Size = UDim2.fromScale(1.8, 1.8)
			gImg.Position = UDim2.fromScale(0.5, 0.5)
			gImg.AnchorPoint = Vector2.new(0.5, 0.5)
			gImg.BackgroundTransparency = 1
			gImg.Image = texGlow
			gImg.ImageColor3 = COLOR_BUFF_ATP
			gImg.Parent = orb
		end
		table.insert(atpOrbits, orb)
	end

	-- Estela orgánica de desplazamiento (Trail)
	local tA0 = Instance.new("Attachment")
	tA0.Name = "EstelaA0"
	tA0.Position = Vector3.new(-0.55, -0.05, 0.45)
	tA0.Parent = portador

	local tA1 = Instance.new("Attachment")
	tA1.Name = "EstelaA1"
	tA1.Position = Vector3.new(0.55, -0.05, 0.45)
	tA1.Parent = portador

	local estela = Instance.new("Trail")
	estela.Name = "EstelaMovimiento"
	estela.Attachment0 = tA0
	estela.Attachment1 = tA1
	estela.Lifetime = 0.28
	estela.MinLength = 0.2
	estela.FaceCamera = true
	estela.LightEmission = 0.48
	estela.Color = ColorSequence.new(colorBase)
	estela.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	estela.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	estela.Enabled = false
	estela.Parent = portador

	-- Etiqueta de jugador + barra de vida
	local bb = Instance.new("BillboardGui")
	bb.Name = "EtiquetaPvP"
	bb.Size = UDim2.fromOffset(118, 30)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 0.8, -5.2)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 185
	bb.Adornee = portador
	bb.Parent = portador

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 0.58)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(240, 250, 250)
	lbl.TextStrokeTransparency = 0.28
	lbl.Text = nombre
	lbl.Parent = bb

	local fondoBarra = Instance.new("Frame")
	fondoBarra.Size = UDim2.new(0.82, 0, 0, 5)
	fondoBarra.Position = UDim2.fromScale(0.09, 0.68)
	fondoBarra.BackgroundColor3 = Color3.fromRGB(14, 22, 30)
	fondoBarra.BorderSizePixel = 0
	fondoBarra.Parent = bb
	local ucB = Instance.new("UICorner")
	ucB.CornerRadius = UDim.new(1, 0)
	ucB.Parent = fondoBarra

	local relleno = Instance.new("Frame")
	relleno.Size = UDim2.fromScale(1, 1)
	relleno.BackgroundColor3 = Color3.fromRGB(80, 235, 160)
	relleno.BorderSizePixel = 0
	relleno.Parent = fondoBarra
	local ucR = Instance.new("UICorner")
	ucR.CornerRadius = UDim.new(1, 0)
	ucR.Parent = relleno

	return {
		userId = uid,
		nombre = nombre,
		colorBase = colorBase,
		portador = portador,
		anatomiaGui = gui,
		spriteImg = spriteImg,
		respaldoCuerpo = respaldoCuerpo,
		danoImg = danoImg,
		escudoFrame = escudoFrame,
		auraEstadoFrame = auraEstadoFrame,
		atpOrbits = atpOrbits,
		bioFilamentos = bioFilamentos,
		estela = estela,
		etiqueta = bb,
		lblNombre = lbl,
		barraRelleno = relleno,
		visX = 0,
		visZ = 0,
		vx = 0,
		vz = 0,
		headingX = 0,
		headingZ = -1,
		velGiroSuave = 0,
		animAcum = 0,
		cuadroActual = 1,
		enMoveSheet = false,
		estadoVisual = "Idle",
		escalaSpawn = 1,
		muerteHasta = 0,
		vida = PvPConfig.VidaInicial,
		vidaMax = PvPConfig.VidaInicial,
		vivo = true,
		protegido = false,
		buffAtaque = false,
		enBiopelicula = false,
		enToxina = false,
		danoToxico = false,
		flashHasta = 0,
		proximoPulsoToxico = 0,
	}
end

local function crearProyectilVisual(): VisualProyectil
	local texGlow = Assets.resolver(Assets.PvP.Efectos.ProjectileGlow)

	local p = Instance.new("Part")
	p.Name = "ProyectilFx"
	p.Shape = Enum.PartType.Block
	p.Size = Vector3.new(2.3, 0.28, 3.0)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Transparency = 1

	local gui = Instance.new("SurfaceGui")
	gui.Name = "ProjGui"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(96, 96)
	gui.LightInfluence = 0
	gui.Parent = p

	local halo = Instance.new("ImageLabel")
	halo.Name = "Halo"
	halo.Size = UDim2.fromScale(1, 1)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.BackgroundTransparency = 1
	halo.Image = texGlow or ""
	halo.ImageColor3 = Color3.fromRGB(255, 215, 95)
	halo.ImageTransparency = if texGlow then 0.08 else 1
	halo.Parent = gui

	local nucleo = Instance.new("ImageLabel")
	nucleo.Name = "Nucleo"
	nucleo.Size = UDim2.fromScale(0.42, 0.64)
	nucleo.Position = UDim2.fromScale(0.5, 0.5)
	nucleo.AnchorPoint = Vector2.new(0.5, 0.5)
	nucleo.BackgroundColor3 = Color3.fromRGB(255, 250, 210)
	nucleo.BackgroundTransparency = if texGlow then 1 else 0
	nucleo.BorderSizePixel = 0
	nucleo.Image = texGlow or ""
	nucleo.ImageColor3 = Color3.fromRGB(255, 255, 238)
	nucleo.ZIndex = 2
	nucleo.Parent = gui

	if not texGlow then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = nucleo
	end

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-0.32, 0, 0.42)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0.32, 0, 0.42)
	a1.Parent = p

	local estela = Instance.new("Trail")
	estela.Attachment0 = a0
	estela.Attachment1 = a1
	estela.Lifetime = 0.16
	estela.MinLength = 0.1
	estela.FaceCamera = true
	estela.LightEmission = 0.85
	estela.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120))
	estela.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})
	estela.Parent = p

	local emisor = Instance.new("ParticleEmitter")
	emisor.Texture = texGlow or "rbxasset://textures/particles/sparkles_main.dds"
	emisor.Rate = 18
	emisor.Speed = NumberRange.new(1, 3)
	emisor.Lifetime = NumberRange.new(0.14, 0.24)
	emisor.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	emisor.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emisor.LightEmission = 0.85
	emisor.Parent = p

	return {
		parte = p,
		estela = estela,
		emisor = emisor,
		haloImg = halo,
		nucleoImg = nucleo,
	}
end

function RenderizadorPvP.crear(localUserId: number, vfxCompartido: any?)
	asegurarPrecargaAssets()

	local existente = Workspace:FindFirstChild("BacteriasPvPLocal")
	if existente then
		existente:Destroy()
	end
	local carpeta = Instance.new("Folder")
	carpeta.Name = "BacteriasPvPLocal"
	carpeta.Parent = Workspace

	local vfx = vfxCompartido or EfectosVisualesPvP.crear()
	local esVfxPropio = (vfxCompartido == nil)
	local ocultador = OcultarAvatares.iniciar()
	local prediccion = PrediccionLocal.crear()
	local interpolador = InterpoladorRemoto.crear()
	local camara = CamaraPvP.crear()

	local bacterias: { [number]: VisualBacteria } = {}
	local proyectilesActivos: { VisualProyectil } = {}
	local poolProyectiles: { VisualProyectil } = {}
	local ultimoSnapshot: any = nil
	local ultimoSnapshotTs = 0
	local idsProyectilesVistos: { [number]: boolean } = {}
	local proyectilesPrevios: { [number]: { x: number, z: number, ownerId: number } } = {}

	-- Métricas de red y rendimiento para diagnóstico F3
	local snapshotsRecibidos = 0
	local ventanaSnapInicio = os.clock()
	local frecuenciaSnapshotsHz = 0
	local calidadActual = "Alto"
	local ultimoPingMs = 0
	local bytesSnapPromedio = 0
	local muestraBytesCada = 0

	local function obtenerColorOwner(ownerId: number): Color3
		local b = bacterias[ownerId]
		return if b then b.colorBase else Color3.fromRGB(255, 225, 110)
	end

	local function soltarProyectil(vp: VisualProyectil)
		vp.estela.Enabled = false
		vp.emisor.Enabled = false
		vp.parte.Parent = nil
		table.insert(poolProyectiles, vp)
	end

	local function eliminarVisualBacteria(uid: number)
		local b = bacterias[uid]
		if not b then
			return
		end
		b.portador:Destroy()
		bacterias[uid] = nil
		interpolador.eliminar(uid)
	end

	local function limpiarTodo()
		for uid in pairs(bacterias) do
			eliminarVisualBacteria(uid)
		end
		for i = #proyectilesActivos, 1, -1 do
			soltarProyectil(proyectilesActivos[i])
			proyectilesActivos[i] = nil
		end
		table.clear(idsProyectilesVistos)
		table.clear(proyectilesPrevios)
		interpolador.limpiar()
		prediccion.reiniciar(nil, nil)
		vfx.limpiar()
		ultimoSnapshot = nil
		ultimoSnapshotTs = 0
	end

	local function actualizarEstadoVisual(
		b: VisualBacteria,
		ahora: number,
		factorVel: number
	): string
		if not b.vivo then
			return "Dying"
		elseif b.escalaSpawn < 0.96 then
			return "Respawning"
		elseif ahora < b.flashHasta then
			return "Damaged"
		elseif b.danoToxico or b.enToxina then
			return "Toxic"
		elseif b.enBiopelicula then
			return "Biofilm"
		elseif b.protegido then
			return "Protected"
		elseif b.buffAtaque then
			return "ATPBoost"
		elseif math.abs(b.velGiroSuave) > 2.2 and factorVel > 0.25 then
			return "Turning"
		elseif factorVel > 0.12 then
			return "Moving"
		end
		return "Idle"
	end

	local api = {}

	function api.establecerCalidad(nombre: string)
		local perfil = PvPConfig.Calidad.Perfiles[nombre]
		if not perfil then
			return
		end
		calidadActual = nombre
		vfx.establecerCalidad(nombre)
		for _, b in pairs(bacterias) do
			b.estela.Enabled = perfil.estelas and b.vivo
		end
	end

	function api.aplicarSnapshot(snapshot: any)
		local ahora = os.clock()
		ultimoSnapshot = snapshot
		local tsSrv = snapshot.ts or Workspace:GetServerTimeNow()
		ultimoSnapshotTs = tsSrv

		snapshotsRecibidos += 1
		if ahora - ventanaSnapInicio >= 1 then
			frecuenciaSnapshotsHz = snapshotsRecibidos / (ahora - ventanaSnapInicio)
			snapshotsRecibidos = 0
			ventanaSnapInicio = ahora
		end

		muestraBytesCada += 1
		if muestraBytesCada >= 10 then
			muestraBytesCada = 0
			local okJson, encoded = pcall(function()
				return HttpService:JSONEncode(snapshot)
			end)
			if okJson and type(encoded) == "string" then
				bytesSnapPromedio = if bytesSnapPromedio > 0
					then bytesSnapPromedio * 0.7 + #encoded * 0.3
					else #encoded
			end
		end

		interpolador.registrarTiempoServidor(tsSrv)

		local presentes: { [number]: boolean } = {}
		local nuevosIdsProyectil: { [number]: boolean } = {}
		local mapaActualProj: { [number]: { x: number, z: number, ownerId: number } } = {}

		for _, s in ipairs(snapshot.j or {}) do
			presentes[s.id] = true
			local colorBase = PvPConfig.ColoresJugadores[s.c] or PvPConfig.ColoresJugadores[1]
			local b = bacterias[s.id]
			local recienCreada = false
			if not b then
				b = crearOrganismoVisual(carpeta, s.id, s.n, colorBase)
				b.visX = s.x
				b.visZ = s.z
				bacterias[s.id] = b
				recienCreada = true
			end

			local estabaVivo = b.vivo
			local vidaAnterior = b.vida
			local teniaBuff = b.buffAtaque
			local teniaToxina = b.enToxina
			local acabaDeReaparecer = (not estabaVivo and s.a == true) or recienCreada

			b.vida = s.v
			b.vidaMax = s.vm
			b.vivo = s.a
			b.protegido = s.p
			b.buffAtaque = s.ba == true
			b.enBiopelicula = s.bp == true
			b.enToxina = s.tx == true
			b.danoToxico = s.ta == true
			b.nombre = s.n
			b.lblNombre.Text = s.n

			if s.id == localUserId then
				prediccion.reconciliarSnapshot(s, acabaDeReaparecer)
			else
				interpolador.agregarMuestra(s.id, tsSrv, snapshot.st or tsSrv, s, acabaDeReaparecer)
			end

			if s.cur then
				vfx.emitirCuracion(b.visX, b.visZ)
				if s.id == localUserId then
					Sonido.reproducir("Curacion")
				end
			end

			if not teniaBuff and b.buffAtaque then
				vfx.emitirActivacionBuff(b.visX, b.visZ)
				if s.id == localUserId then
					Sonido.reproducir("ActivacionBuff")
				end
			end

			if not teniaToxina and b.enToxina and s.id == localUserId then
				Sonido.reproducir("EntradaToxica")
			end

			if s.v < vidaAnterior and s.a and not s.ta then
				b.flashHasta = ahora + 0.16
				vfx.emitirDanoBacteria(b.visX, b.visZ, b.colorBase)
				if s.id == localUserId then
					Sonido.reproducir("DanoJugador")
				else
					Sonido.reproducir("Impacto")
				end
			end

			if estabaVivo and not s.a then
				b.muerteHasta = ahora + 0.32
				vfx.emitirMuerteCelular(b.visX, b.visZ, b.colorBase)
				b.estela.Enabled = false
				Sonido.reproducir("Muerte")
			elseif not estabaVivo and s.a then
				b.visX = s.x
				b.visZ = s.z
				b.escalaSpawn = 0.20
				vfx.emitirReaparicion(s.x, s.z, b.colorBase)
				if s.id == localUserId then
					Sonido.reproducir("Reaparicion")
				end
			end

			local frac = math.clamp(s.v / math.max(1, s.vm), 0, 1)
			b.barraRelleno.Size = UDim2.fromScale(frac, 1)
			b.barraRelleno.BackgroundColor3 = if frac > 0.5
				then Color3.fromRGB(80, 235, 160)
				elseif frac > 0.25 then Color3.fromRGB(255, 200, 70)
				else Color3.fromRGB(255, 90, 110)
		end

		for uid in pairs(bacterias) do
			if not presentes[uid] then
				eliminarVisualBacteria(uid)
			end
		end

		for _, p in ipairs(snapshot.p or {}) do
			nuevosIdsProyectil[p.id] = true
			mapaActualProj[p.id] = { x = p.x, z = p.z, ownerId = p.o }
			if not idsProyectilesVistos[p.id] and p.o == localUserId then
				Sonido.reproducir("Disparo")
			end
		end

		local rImpactoSq = (PvPConfig.RadioBacteria + PvPConfig.Combate.RadioProyectil + 4.5) ^ 2
		for oldId, oldP in pairs(proyectilesPrevios) do
			if not nuevosIdsProyectil[oldId] then
				for uid, b in pairs(bacterias) do
					if uid ~= oldP.ownerId and b.vivo then
						local dx = b.visX - oldP.x
						local dz = b.visZ - oldP.z
						if dx * dx + dz * dz <= rImpactoSq then
							vfx.emitirImpactoProyectil(
								b.visX,
								b.visZ,
								obtenerColorOwner(oldP.ownerId)
							)
							break
						end
					end
				end
			end
		end

		idsProyectilesVistos = nuevosIdsProyectil
		proyectilesPrevios = mapaActualProj
	end

	function api.limpiar()
		limpiarTodo()
	end

	function api.dibujar(
		dt: number,
		localDirX: number,
		localDirZ: number,
		enCombate: boolean,
		estadoPartida: string?,
		emitirPasoFn: ((number, number, boolean) -> (number?, number?, number?))?
	)
		local ahora = os.clock()
		local perfil = PvPConfig.Calidad.Perfiles[calidadActual] or PvPConfig.Calidad.Perfiles.Alto
		local listaPartes: { Part } = {}
		local listaCFs: { CFrame } = {}
		local n = 0

		local function ponerCF(parte: Part, cf: CFrame)
			n += 1
			listaPartes[n] = parte
			listaCFs[n] = cf
		end

		local objetivoCamX, objetivoCamZ = 0, 0
		local camVelX, camVelZ = 0, 0
		local camFijada = false
		local localMuerteReciente = false

		for uid, b in pairs(bacterias) do
			if b.vivo then
				if uid == localUserId then
					if emitirPasoFn then
						b.visX, b.visZ, b.vx, b.vz = prediccion.avanzarFrame(
							dt,
							localDirX,
							localDirZ,
							enCombate,
							emitirPasoFn
						)
					end
				else
					local rx, rz, rvx, rvz = interpolador.muestrear(uid, dt)
					b.visX = rx
					b.visZ = rz
					b.vx = rvx
					b.vz = rvz
				end

				-- Reconstrucción progresiva tras respawn (Respawning -> Normal)
				if b.escalaSpawn < 1 then
					b.escalaSpawn = math.min(1, b.escalaSpawn + dt * 3.8)
				end

				local rapidez = math.sqrt(b.vx * b.vx + b.vz * b.vz)
				local factorVel = math.clamp(rapidez / PvPConfig.VelocidadBase, 0, 1.15)
				if uid == localUserId and factorVel > 0.55 then
					Sonido.reproducir("Propulsion")
				end

				-- Rotación progresiva acotada (evita giros bruscos de 90° en 1 frame)
				local angPrev = math.atan2(b.headingZ, b.headingX)
				if rapidez > 0.6 then
					local hx = b.vx / rapidez
					local hz = b.vz / rapidez
					local angObj = math.atan2(hz, hx)
					local deltaAng =
						math.atan2(math.sin(angObj - angPrev), math.cos(angObj - angPrev))
					local maxPasoGiro = math.min(math.abs(deltaAng), 12 * dt)
					local pasoAng = math.sign(deltaAng) * maxPasoGiro
					local nuevoAng = angPrev + pasoAng
					b.headingX = math.cos(nuevoAng)
					b.headingZ = math.sin(nuevoAng)
					b.velGiroSuave += (deltaAng / math.max(1e-3, dt) - b.velGiroSuave) * math.min(
						1,
						dt * 10
					)
				else
					b.velGiroSuave *= math.exp(-10 * dt)
				end

				-- Selector de spritesheet Idle (6 FPS) / Move (12 FPS) por acumulador local
				local usarMove = factorVel > 0.14
				local texObjetivo = if usarMove then texMoveCache else texIdleCache
				local tieneSheets = (texObjetivo ~= nil)
				if tieneSheets and texObjetivo then
					if b.enMoveSheet ~= usarMove then
						b.enMoveSheet = usarMove
						b.spriteImg.Image = texObjetivo
					end
					local fpsAnim = if usarMove
						then FPS_MOVE * math.clamp(0.6 + factorVel * 0.52, 0.6, 1.25)
						else FPS_IDLE
					b.animAcum += dt * fpsAnim
					if b.animAcum >= 1 then
						local pasosCuadro = math.floor(b.animAcum)
						b.animAcum -= pasosCuadro
						b.cuadroActual = ((b.cuadroActual - 1 + pasosCuadro) % NUM_CUADROS) + 1
						b.spriteImg.ImageRectOffset =
							Vector2.new((b.cuadroActual - 1) * TAM_CUADRO, 0)
					end
					b.spriteImg.ImageRectSize = Vector2.new(TAM_CUADRO, TAM_CUADRO)
					b.respaldoCuerpo.BackgroundTransparency = 1
				else
					b.spriteImg.ImageRectSize = Vector2.zero
					b.respaldoCuerpo.BackgroundTransparency = 0.08
				end

				b.estadoVisual = actualizarEstadoVisual(b, ahora, factorVel)

				-- Deformación hidrodinámica + inclinación al girar + latido orgánico
				local golpe = ahora < b.flashHasta
				local latido = 1 + (0.022 + 0.015 * factorVel) * math.sin(ahora * 5.2 + uid)
				local contraccion = if golpe then 0.87 else 1.0
				local giroSquash = math.min(0.08, math.abs(b.velGiroSuave) * 0.012)
				local escTotal = b.escalaSpawn * latido * contraccion
				local baseDiam = PvPConfig.RadioBacteria * 5.8 * escTotal
				local ancho = baseDiam * (1 - 0.05 * factorVel + giroSquash)
				local largo = baseDiam * (1 + 0.10 * factorVel - giroSquash * 0.5)
				b.portador.Size = Vector3.new(ancho, 0.35, largo)

				local colorVisual = if golpe
					then COLOR_GOLPE
					elseif b.danoToxico then b.colorBase:Lerp(COLOR_TOXINA, 0.42)
					else b.colorBase
				b.spriteImg.ImageColor3 = colorVisual:Lerp(Color3.new(1, 1, 1), 0.14)
				b.spriteImg.ImageTransparency = if tieneSheets then 0.02 else 1
				b.spriteImg.Rotation = ROTACION_BASE_SPRITE
					+ math.clamp(b.velGiroSuave * 1.8, -8, 8)
				b.danoImg.ImageTransparency = if golpe then 0.14 else 1

				-- Escudo energético de protección
				local escStroke = b.escudoFrame:FindFirstChildOfClass("UIStroke")
				local escImg = b.escudoFrame:FindFirstChild("Img") :: ImageLabel?
				if b.protegido then
					local pulsoEsc = 0.25 + 0.25 * math.sin(ahora * 12)
					if escStroke then
						escStroke.Transparency = pulsoEsc
					end
					if escImg then
						escImg.ImageTransparency = pulsoEsc
						escImg.Rotation = (ahora * 45) % 360
					end
				else
					if escStroke then
						escStroke.Transparency = 1
					end
					if escImg then
						escImg.ImageTransparency = 1
					end
				end

				-- Aura de estado + partículas orbitales ATP + filamentos de biopelícula
				local auraStroke = b.auraEstadoFrame:FindFirstChildOfClass("UIStroke")
				if b.buffAtaque then
					b.auraEstadoFrame.BackgroundColor3 = COLOR_BUFF_ATP
					b.auraEstadoFrame.BackgroundTransparency = 0.85
					if auraStroke then
						auraStroke.Color = COLOR_BUFF_ATP
						auraStroke.Transparency = 0.20 + 0.15 * math.sin(ahora * 10)
					end
					for idx, orb in ipairs(b.atpOrbits) do
						local ang = ahora * 3.8 + (idx / 3) * math.pi * 2
						orb.Position =
							UDim2.fromScale(0.5 + math.cos(ang) * 0.34, 0.5 + math.sin(ang) * 0.34)
						orb.BackgroundTransparency = 0.08
					end
				else
					for _, orb in ipairs(b.atpOrbits) do
						orb.BackgroundTransparency = 1
					end
					if b.enToxina then
						b.auraEstadoFrame.BackgroundColor3 = COLOR_TOXINA
						b.auraEstadoFrame.BackgroundTransparency = 0.82
						if auraStroke then
							auraStroke.Color = COLOR_TOXINA
							auraStroke.Transparency = if b.danoToxico
								then 0.12 + 0.22 * math.sin(ahora * 16)
								else 0.45
						end
						if ahora >= b.proximoPulsoToxico then
							b.proximoPulsoToxico = ahora + (if b.danoToxico then 0.24 else 0.55)
							vfx.emitirPulsoToxico(b.visX, b.visZ, b.danoToxico)
						end
					elseif b.enBiopelicula then
						b.auraEstadoFrame.BackgroundColor3 = COLOR_BIO_LENTO
						b.auraEstadoFrame.BackgroundTransparency = 0.86
						if auraStroke then
							auraStroke.Color = COLOR_BIO_LENTO
							auraStroke.Transparency = 0.34
						end
					else
						b.auraEstadoFrame.BackgroundTransparency = 1
						if auraStroke then
							auraStroke.Transparency = 1
						end
					end
				end

				for idx, hilo in ipairs(b.bioFilamentos) do
					if b.enBiopelicula then
						local wob = 0.03 * math.sin(ahora * 4 + idx)
						hilo.BackgroundTransparency = 0.28
						hilo.Size = UDim2.fromScale(0.20 + wob, 0.036)
					else
						hilo.BackgroundTransparency = 1
					end
				end

				b.estela.Enabled = perfil.estelas and factorVel > 0.22 and b.escalaSpawn > 0.7
				b.anatomiaGui.Enabled = true
				b.etiqueta.Enabled = true
				local pos = Vector3.new(b.visX, Y_BACTERIA, b.visZ)
				local mira = Vector3.new(b.visX + b.headingX, Y_BACTERIA, b.visZ + b.headingZ)
				ponerCF(b.portador, CFrame.lookAt(pos, mira))

				if uid == localUserId then
					objetivoCamX = b.visX
					objetivoCamZ = b.visZ
					camVelX = b.vx
					camVelZ = b.vz
					camFijada = true
				elseif not camFijada then
					objetivoCamX = b.visX
					objetivoCamZ = b.visZ
					camVelX = b.vx
					camVelZ = b.vz
				end
			elseif ahora < b.muerteHasta then
				-- Animación visual de lisis celular tras morir (0.32 s)
				b.estadoVisual = "Dying"
				local rem = math.clamp((b.muerteHasta - ahora) / 0.32, 0, 1)
				local diam = PvPConfig.RadioBacteria * 5.8 * (0.45 + 0.55 * rem)
				b.portador.Size = Vector3.new(diam, 0.35, diam)
				b.spriteImg.ImageTransparency = 1 - rem * 0.85
				b.danoImg.ImageTransparency = 1 - rem * 0.7
				b.anatomiaGui.Enabled = true
				b.etiqueta.Enabled = false
				b.estela.Enabled = false
				ponerCF(b.portador, CFrame.new(b.visX, Y_BACTERIA, b.visZ))
				if uid == localUserId then
					objetivoCamX = b.visX
					objetivoCamZ = b.visZ
					localMuerteReciente = true
				end
			else
				b.estadoVisual = "Dying"
				b.anatomiaGui.Enabled = false
				b.etiqueta.Enabled = false
				b.estela.Enabled = false
				ponerCF(b.portador, CFrame.new(b.visX, -40, b.visZ))
			end
		end

		-- Proyectiles modernos interpolados por tiempo de servidor sincronizado
		local projLista = if ultimoSnapshot then (ultimoSnapshot.p or {}) else {}
		local dtExtrap = if ultimoSnapshotTs > 0
			then math.clamp(Workspace:GetServerTimeNow() - ultimoSnapshotTs, 0, 0.10)
			else 0
		local totalProj = #projLista

		for i = 1, totalProj do
			local p = projLista[i]
			local vp = proyectilesActivos[i]
			if not vp then
				vp = table.remove(poolProyectiles) or crearProyectilVisual()
				vp.parte.Parent = carpeta
				proyectilesActivos[i] = vp
			end
			local colOwner = obtenerColorOwner(p.o)
			vp.haloImg.ImageColor3 = colOwner
			vp.estela.Color = ColorSequence.new(colOwner)
			vp.estela.Enabled = perfil.estelas
			vp.emisor.Color = ColorSequence.new(colOwner)
			vp.emisor.Rate = math.floor(18 * perfil.multParticulas)
			vp.emisor.Enabled = perfil.multParticulas > 0.3

			local px = p.x + p.vx * dtExtrap
			local pz = p.z + p.vz * dtExtrap
			local vm = math.sqrt(p.vx * p.vx + p.vz * p.vz)
			local dx = if vm > 1e-3 then p.vx / vm else 1
			local dz = if vm > 1e-3 then p.vz / vm else 0
			local pulsoProj = 1 + 0.10 * math.sin(ahora * 22 + p.id)
			vp.parte.Size = Vector3.new(2.3 * pulsoProj, 0.28, 3.0 * pulsoProj)
			local pVec = Vector3.new(px, Y_PROYECTIL, pz)
			ponerCF(vp.parte, CFrame.lookAt(pVec, Vector3.new(px + dx, Y_PROYECTIL, pz + dz)))
		end

		for i = #proyectilesActivos, totalProj + 1, -1 do
			soltarProyectil(proyectilesActivos[i])
			proyectilesActivos[i] = nil
		end

		if n > 0 then
			Workspace:BulkMoveTo(listaPartes, listaCFs, Enum.BulkMoveMode.FireCFrameChanged)
		end

		vfx.actualizar(ahora)

		-- Cámara Spring
		local estado = estadoPartida
			or (if enCombate then PvPConfig.Estados.Running else PvPConfig.Estados.Waiting)
		local hayBacteriaLocal = (bacterias[localUserId] ~= nil)
		local localViva = hayBacteriaLocal and bacterias[localUserId].vivo
		local esVistaCombate = (
			estado == PvPConfig.Estados.Running and (localViva or localMuerteReciente)
		) or (estado == PvPConfig.Estados.Waiting and hayBacteriaLocal)

		camara.actualizar(dt, objetivoCamX, objetivoCamZ, camVelX, camVelZ, esVistaCombate)
	end

	function api.obtenerTelemetria(): { [string]: any }
		local telPred = prediccion.obtenerTelemetria()
		local telRem = interpolador.obtenerTelemetriaRemota()
		local localPlr = Players.LocalPlayer
		if localPlr then
			local ok, pVal = pcall(function()
				return localPlr:GetNetworkPing()
			end)
			if ok and type(pVal) == "number" then
				ultimoPingMs = pVal * 1000
			end
		end

		local localVisual = bacterias[localUserId]
		return {
			seqLocal = telPred.seqLocal,
			seqConfirmada = telPred.seqConfirmada,
			pendientes = telPred.pendientes,
			errorUltimo = telPred.errorUltimo,
			errorP95 = telPred.errorP95,
			errorPico = telPred.errorPico,
			stallsAcumulador = telPred.stallsAcumulador,
			visX = telPred.visX,
			visZ = telPred.visZ,
			authX = telPred.authX,
			authZ = telPred.authZ,
			vx = telPred.vx,
			vz = telPred.vz,
			estadoVisual = if localVisual then localVisual.estadoVisual else "-",
			cuadroAnim = if localVisual then localVisual.cuadroActual else 0,
			snapshotHz = frecuenciaSnapshotsHz,
			edadSnapMs = telRem.edadSnapMs,
			intervaloSnapMs = telRem.intervaloMs,
			jitterSnapMs = telRem.jitterMs,
			bytesSnapProm = bytesSnapPromedio,
			pingMs = ultimoPingMs,
			modoInterp = telRem.modo,
			remoto = telRem,
			vfxActivos = vfx.obtenerConteoActivos(),
			calidad = calidadActual,
			assetsListos = estadoPreloadGlobal.listo,
			assetsCargados = estadoPreloadGlobal.cargados,
			assetsTotal = estadoPreloadGlobal.total,
			assetsFallidos = estadoPreloadGlobal.fallidos,
		}
	end

	function api.destruir()
		ocultador.destruir()
		limpiarTodo()
		for _, vp in ipairs(poolProyectiles) do
			vp.parte:Destroy()
		end
		table.clear(poolProyectiles)
		if esVfxPropio then
			vfx.destruir()
		end
		carpeta:Destroy()
	end

	return api
end

return RenderizadorPvP
