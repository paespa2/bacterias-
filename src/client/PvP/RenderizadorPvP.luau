--[[
	RenderizadorPvP.luau
	Motor visual del cliente para bacterias, proyectiles, cámara Spring y efectos:
	- Predicción local + reconciliación exacta para la bacteria propia (PrediccionLocal).
	- Buffer temporal con spline cúbico de Hermite para rivales remotos (InterpoladorRemoto).
	- Anatomía orgánica multicapa (doble membrana, citoplasma, nucleoide con inercia,
	  ribosomas, 3 flagelos Beam dinámicos, estela Trail y deformación hidrodinámica).
	- Estados visuales especiales: daño, protección, buff ATP, biopelícula, toxina, muerte y respawn.
	- Proyectiles modernos con núcleo luminoso, halo, Trail e impacto con partículas.
]]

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
local COLOR_ESCUDO = Color3.fromRGB(120, 232, 255)
local COLOR_BUFF_ATP = Color3.fromRGB(255, 220, 85)
local COLOR_BIO_LENTO = Color3.fromRGB(58, 215, 195)
local COLOR_TOXINA = Color3.fromRGB(235, 65, 130)
local COLOR_GOLPE = Color3.fromRGB(255, 245, 245)

type InfoRibosoma = {
	frame: Frame,
	angBase: number,
	radio: number,
	vel: number,
}

type InfoFlagelo = {
	beam: Beam,
	a0: Attachment,
	a1: Attachment,
	largo: number,
	desfase: number,
	baseX: number,
}

type VisualBacteria = {
	userId: number,
	nombre: string,
	colorBase: Color3,
	portador: Part,
	anatomiaGui: SurfaceGui,
	membranaImg: ImageLabel,
	citoplasmaFrame: Frame,
	nucleoideWrap: Frame,
	danoImg: ImageLabel,
	escudoFrame: Frame,
	auraEstadoFrame: Frame,
	atpOrbits: { Frame },
	bioFilamentos: { Frame },
	ribosomas: { InfoRibosoma },
	flagelos: { InfoFlagelo },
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
	nucOffX: number,
	nucOffZ: number,
	ultVx: number,
	ultVz: number,
	escalaSpawn: number,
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
	local texMembrana = Assets.resolver(Assets.PvP.Bacteria.Membrane)
	local texNucleoide = Assets.resolver(Assets.PvP.Bacteria.Nucleoid)
	local texDano = Assets.resolver(Assets.PvP.Bacteria.Damage)
	local texRing = Assets.resolver(Assets.PvP.Efectos.EnergyRing)
	local texGlow = Assets.resolver(Assets.PvP.Efectos.ProjectileGlow)

	local diamBase = PvPConfig.RadioBacteria * 3.1 -- incluye margen visual de cilios y halo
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

	-- Superficie orgánica de alta resolución
	local gui = Instance.new("SurfaceGui")
	gui.Name = "AnatomiaGui"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(320, 320)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.LightInfluence = 0
	gui.Parent = portador

	-- Aura de estado (ATP dorado / Biopelícula turquesa / Toxina magenta)
	local auraEstadoFrame = crearMarcoCircular(gui, "AuraEstado", 0.96, COLOR_BUFF_ATP, 1, 1)
	local auraStroke = Instance.new("UIStroke")
	auraStroke.Thickness = 5
	auraStroke.Color = COLOR_BUFF_ATP
	auraStroke.Transparency = 1
	auraStroke.Parent = auraEstadoFrame

	-- Escudo de protección post-reaparición
	local escudoFrame = crearMarcoCircular(gui, "Escudo", 0.90, COLOR_ESCUDO, 1, 2)
	local escStroke = Instance.new("UIStroke")
	escStroke.Thickness = 4.5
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

	-- Membrana exterior + cilios (sprite tintable o respaldo doble-pared)
	local membranaImg = Instance.new("ImageLabel")
	membranaImg.Name = "Membrana"
	membranaImg.Size = UDim2.fromScale(0.86, 0.86)
	membranaImg.Position = UDim2.fromScale(0.5, 0.5)
	membranaImg.AnchorPoint = Vector2.new(0.5, 0.5)
	membranaImg.BackgroundTransparency = 1
	membranaImg.ZIndex = 3
	membranaImg.Parent = gui

	local citoplasmaFrame = crearMarcoCircular(
		gui,
		"Citoplasma",
		0.66,
		colorBase:Lerp(Color3.fromRGB(10, 22, 34), 0.58),
		0.32,
		4
	)
	local citoGrad = Instance.new("UIGradient")
	citoGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(165, 200, 215)),
	})
	citoGrad.Rotation = 135
	citoGrad.Parent = citoplasmaFrame

	local memStroke = Instance.new("UIStroke")
	memStroke.Thickness = if texMembrana then 2 else 5
	memStroke.Color = Color3.fromRGB(225, 255, 248)
	memStroke.Transparency = if texMembrana then 0.55 else 0.1
	memStroke.Parent = citoplasmaFrame

	if texMembrana then
		membranaImg.Image = texMembrana
		membranaImg.ImageColor3 = colorBase
		membranaImg.ImageTransparency = 0.04
	else
		membranaImg.ImageTransparency = 1
	end

	-- Filamentos viscosos cuando está en biopelícula
	local bioFilamentos: { Frame } = {}
	for i = 1, 5 do
		local f = Instance.new("Frame")
		f.Name = "BioHilo_" .. tostring(i)
		f.Size = UDim2.fromScale(0.24, 0.045)
		local ang = (i / 5) * math.pi * 2
		f.Position = UDim2.fromScale(0.5 + math.cos(ang) * 0.33, 0.5 + math.sin(ang) * 0.33)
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

	-- Ribosomas y gránulos celulares internos
	local ribosomas: { InfoRibosoma } = {}
	for i = 1, 7 do
		local tam = if i % 2 == 0 then 0.065 else 0.045
		local rf = crearMarcoCircular(
			citoplasmaFrame,
			"Ribosoma_" .. tostring(i),
			tam,
			if i % 3 == 0 then Color3.fromRGB(240, 255, 250) else Color3.fromRGB(160, 245, 235),
			0.25,
			5
		)
		table.insert(ribosomas, {
			frame = rf,
			angBase = (i / 7) * math.pi * 2,
			radio = 0.22 + (i % 3) * 0.08,
			vel = (if i % 2 == 0 then 1 else -1) * (0.7 + i * 0.14),
		})
	end

	-- Nucleoide interior (cromatina enrollada que reacciona con ligera inercia)
	local nucleoideWrap =
		crearMarcoCircular(citoplasmaFrame, "Nucleoide", 0.64, Color3.new(1, 1, 1), 1, 6)
	if texNucleoide then
		local nImg = Instance.new("ImageLabel")
		nImg.Name = "Img"
		nImg.Size = UDim2.fromScale(1, 1)
		nImg.BackgroundTransparency = 1
		nImg.Image = texNucleoide
		nImg.ImageColor3 = Color3.fromRGB(175, 115, 255)
		nImg.Parent = nucleoideWrap
	else
		local nCore =
			crearMarcoCircular(nucleoideWrap, "Core", 0.72, Color3.fromRGB(220, 200, 255), 0.15, 6)
		nCore.Parent = nucleoideWrap
	end

	-- Overlay de daño
	local danoImg = Instance.new("ImageLabel")
	danoImg.Name = "DanoFlash"
	danoImg.Size = UDim2.fromScale(0.88, 0.88)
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
		local orb = crearMarcoCircular(gui, "OrbATP_" .. tostring(i), 0.095, COLOR_BUFF_ATP, 1, 8)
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

	-- 3 Flagelos orgánicos dinámicos (Beam en parte posterior +Z del portador)
	local flagelos: { InfoFlagelo } = {}
	local configsFlagelo = {
		{ baseX = 0, largo = 3.9, ancho0 = 0.42, desfase = 0 },
		{ baseX = -0.68, largo = 2.65, ancho0 = 0.24, desfase = 2.0 },
		{ baseX = 0.68, largo = 2.65, ancho0 = 0.24, desfase = -2.0 },
	}
	for i, cfgF in ipairs(configsFlagelo) do
		local a0 = Instance.new("Attachment")
		a0.Name = "FlagA0_" .. tostring(i)
		a0.Position = Vector3.new(cfgF.baseX, 0, PvPConfig.RadioBacteria * 0.85)
		a0.Parent = portador

		local a1 = Instance.new("Attachment")
		a1.Name = "FlagA1_" .. tostring(i)
		a1.Position = Vector3.new(cfgF.baseX, 0, PvPConfig.RadioBacteria * 0.85 + cfgF.largo)
		a1.Parent = portador

		local beam = Instance.new("Beam")
		beam.Name = "Flagelo_" .. tostring(i)
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.Segments = 10
		beam.Width0 = cfgF.ancho0
		beam.Width1 = 0.04
		beam.LightEmission = 0.65
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, colorBase),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 255, 248)),
		})
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.75, 0.38),
			NumberSequenceKeypoint.new(1, 0.92),
		})
		beam.Parent = portador

		table.insert(flagelos, {
			beam = beam,
			a0 = a0,
			a1 = a1,
			largo = cfgF.largo,
			desfase = cfgF.desfase,
			baseX = cfgF.baseX,
		})
	end

	-- Estela orgánica de desplazamiento (Trail)
	local tA0 = Instance.new("Attachment")
	tA0.Name = "EstelaA0"
	tA0.Position = Vector3.new(-0.55, -0.05, 0.35)
	tA0.Parent = portador

	local tA1 = Instance.new("Attachment")
	tA1.Name = "EstelaA1"
	tA1.Position = Vector3.new(0.55, -0.05, 0.35)
	tA1.Parent = portador

	local estela = Instance.new("Trail")
	estela.Name = "EstelaMovimiento"
	estela.Attachment0 = tA0
	estela.Attachment1 = tA1
	estela.Lifetime = 0.30
	estela.MinLength = 0.18
	estela.FaceCamera = true
	estela.LightEmission = 0.45
	estela.Color = ColorSequence.new(colorBase)
	estela.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.62),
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
	bb.Size = UDim2.fromOffset(116, 30)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.3, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 175
	bb.Adornee = portador
	bb.Parent = portador

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 0.58)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(240, 250, 250)
	lbl.TextStrokeTransparency = 0.3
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
		membranaImg = membranaImg,
		citoplasmaFrame = citoplasmaFrame,
		nucleoideWrap = nucleoideWrap,
		danoImg = danoImg,
		escudoFrame = escudoFrame,
		auraEstadoFrame = auraEstadoFrame,
		atpOrbits = atpOrbits,
		bioFilamentos = bioFilamentos,
		ribosomas = ribosomas,
		flagelos = flagelos,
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
		nucOffX = 0,
		nucOffZ = 0,
		ultVx = 0,
		ultVz = 0,
		escalaSpawn = 1,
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
	p.Size = Vector3.new(2.2, 0.28, 2.8)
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
	halo.ImageTransparency = if texGlow then 0.1 else 1
	halo.Parent = gui

	local nucleo = Instance.new("ImageLabel")
	nucleo.Name = "Nucleo"
	nucleo.Size = UDim2.fromScale(0.42, 0.62)
	nucleo.Position = UDim2.fromScale(0.5, 0.5)
	nucleo.AnchorPoint = Vector2.new(0.5, 0.5)
	nucleo.BackgroundColor3 = Color3.fromRGB(255, 250, 210)
	nucleo.BackgroundTransparency = if texGlow then 1 else 0
	nucleo.BorderSizePixel = 0
	nucleo.Image = texGlow or ""
	nucleo.ImageColor3 = Color3.fromRGB(255, 255, 235)
	nucleo.ZIndex = 2
	nucleo.Parent = gui

	if not texGlow then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = nucleo
	end

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-0.32, 0, 0.4)
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0.32, 0, 0.4)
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
		NumberSequenceKeypoint.new(0, 0.25),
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
	local tiempoSnapshot = 0
	local idsProyectilesVistos: { [number]: boolean } = {}
	local proyectilesPrevios: { [number]: { x: number, z: number, ownerId: number } } = {}

	-- Métricas de red y rendimiento para diagnóstico F3
	local snapshotsRecibidos = 0
	local ventanaSnapInicio = os.clock()
	local frecuenciaSnapshotsHz = 0
	local calidadActual = "Alto"
	local ultimoPingMs = 0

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
		tiempoSnapshot = ahora

		snapshotsRecibidos += 1
		if ahora - ventanaSnapInicio >= 1 then
			frecuenciaSnapshotsHz = snapshotsRecibidos / (ahora - ventanaSnapInicio)
			snapshotsRecibidos = 0
			ventanaSnapInicio = ahora
		end

		if snapshot.st then
			interpolador.registrarTiempoServidor(snapshot.st)
		end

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
				interpolador.agregarMuestra(s.id, snapshot.st or ahora, s, acabaDeReaparecer)
			end

			if s.cur then
				vfx.emitirCuracion(b.visX, b.visZ)
				if s.id == localUserId then
					Sonido.reproducir("Gema")
				end
			end

			if not teniaBuff and b.buffAtaque then
				vfx.emitirActivacionBuff(b.visX, b.visZ)
			end

			if s.v < vidaAnterior and s.a then
				b.flashHasta = ahora + 0.16
				vfx.emitirDanoBacteria(b.visX, b.visZ, b.colorBase)
				if s.id == localUserId then
					Sonido.reproducir("DanoJugador")
				else
					Sonido.reproducir("Impacto")
				end
			end

			if estabaVivo and not s.a then
				vfx.emitirMuerteCelular(b.visX, b.visZ, b.colorBase)
				b.estela.Enabled = false
				Sonido.reproducir("Muerte")
			elseif not estabaVivo and s.a then
				b.visX = s.x
				b.visZ = s.z
				b.escalaSpawn = 0.22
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

		-- Detectar proyectiles que impactaron cerca de alguna bacteria para emitir destello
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
		emitirPasoFn: ((number, number, boolean) -> number?)?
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
					local rx, rz, rvx, rvz = interpolador.muestrear(uid, ahora)
					b.visX = rx
					b.visZ = rz
					b.vx = rvx
					b.vz = rvz
				end

				-- Suavizado de crecimiento al reaparecer (génesis celular)
				if b.escalaSpawn < 1 then
					b.escalaSpawn = math.min(1, b.escalaSpawn + dt * 3.8)
				end

				local rapidez = math.sqrt(b.vx * b.vx + b.vz * b.vz)
				local factorVel = math.clamp(rapidez / PvPConfig.VelocidadBase, 0, 1.15)
				if rapidez > 0.6 then
					local hx = b.vx / rapidez
					local hz = b.vz / rapidez
					local giro = math.min(1, dt * 14)
					b.headingX += (hx - b.headingX) * giro
					b.headingZ += (hz - b.headingZ) * giro
					local hm = math.sqrt(b.headingX * b.headingX + b.headingZ * b.headingZ)
					if hm > 1e-4 then
						b.headingX /= hm
						b.headingZ /= hm
					end
				end

				-- Deformación hidrodinámica + latido orgánico en reposo + contracción breve al daño
				local golpe = ahora < b.flashHasta
				local latido = 1 + (0.025 + 0.015 * factorVel) * math.sin(ahora * 5.2 + uid)
				local contraccion = if golpe then 0.88 else 1.0
				local escTotal = b.escalaSpawn * latido * contraccion
				local baseDiam = PvPConfig.RadioBacteria * 3.1 * escTotal
				local ancho = baseDiam * (1 - 0.06 * factorVel)
				local largo = baseDiam * (1 + 0.14 * factorVel)
				b.portador.Size = Vector3.new(ancho, 0.35, largo)

				-- Color base / flash de daño / tinte tóxico sutil
				local colorVisual = if golpe
					then COLOR_GOLPE
					elseif b.danoToxico then b.colorBase:Lerp(COLOR_TOXINA, 0.38)
					else b.colorBase
				b.membranaImg.ImageColor3 = colorVisual
				b.citoplasmaFrame.BackgroundColor3 =
					colorVisual:Lerp(Color3.fromRGB(10, 22, 34), 0.58)
				b.danoImg.ImageTransparency = if golpe then 0.15 else 1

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
						auraStroke.Transparency = 0.22 + 0.15 * math.sin(ahora * 10)
					end
					for idx, orb in ipairs(b.atpOrbits) do
						local ang = ahora * 3.8 + (idx / 3) * math.pi * 2
						orb.Position =
							UDim2.fromScale(0.5 + math.cos(ang) * 0.43, 0.5 + math.sin(ang) * 0.43)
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
							auraStroke.Transparency = 0.35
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
						hilo.Size = UDim2.fromScale(0.24 + wob, 0.045)
					else
						hilo.BackgroundTransparency = 1
					end
				end

				-- Inercia de organelos internos (nucleoide y ribosomas)
				local invDt = if dt > 1e-4 then 1 / dt else 60
				local accX = (b.vx - b.ultVx) * invDt
				local accZ = (b.vz - b.ultVz) * invDt
				b.ultVx, b.ultVz = b.vx, b.vz
				b.nucOffX += (math.clamp(-accX * 0.0012, -0.07, 0.07) - b.nucOffX) * math.min(
					1,
					dt * 8
				)
				b.nucOffZ += (math.clamp(-accZ * 0.0012, -0.07, 0.07) - b.nucOffZ) * math.min(
					1,
					dt * 8
				)
				b.nucleoideWrap.Position = UDim2.fromScale(0.5 + b.nucOffX, 0.5 + b.nucOffZ)
				b.nucleoideWrap.Rotation = math.sin(ahora * 1.4 + uid) * 14

				for _, rib in ipairs(b.ribosomas) do
					local ang = rib.angBase + ahora * rib.vel * (0.4 + factorVel)
					rib.frame.Position = UDim2.fromScale(
						0.5 + math.cos(ang) * rib.radio,
						0.5 + math.sin(ang) * rib.radio
					)
				end

				-- Animación sinusoidal orgánica de los 3 flagelos Beam
				local freqFlag = 4.6 + factorVel * 14.5
				local ampFlag = 0.42 + factorVel * 0.85
				for _, fl in ipairs(b.flagelos) do
					fl.beam.Enabled = true
					local fase = ahora * freqFlag + fl.desfase + uid
					local onda = math.sin(fase) * ampFlag
					local tailEndX = fl.baseX + onda * 0.8
					local tailZ = (largo * 0.42) + fl.largo * (0.86 + 0.16 * factorVel)
					fl.a0.Position = Vector3.new(fl.baseX, 0, largo * 0.38)
					fl.a1.Position = Vector3.new(tailEndX, 0, tailZ)
					fl.beam.CurveSize0 = onda * 1.15
					fl.beam.CurveSize1 = math.sin(fase + 1.8) * ampFlag * 1.45
				end

				-- Estela de nado en movimiento
				b.estela.Enabled = perfil.estelas and factorVel > 0.25 and b.escalaSpawn > 0.7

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
			else
				b.anatomiaGui.Enabled = false
				b.etiqueta.Enabled = false
				b.estela.Enabled = false
				for _, fl in ipairs(b.flagelos) do
					fl.beam.Enabled = false
				end
				ponerCF(b.portador, CFrame.new(b.visX, -40, b.visZ))
			end
		end

		-- Proyectiles modernos orientados según su vector de velocidad autoritativo
		local projLista = if ultimoSnapshot then (ultimoSnapshot.p or {}) else {}
		local dtExtrap = math.min(0.10, math.max(0, ahora - tiempoSnapshot))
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
		local esVistaCombate = (estado == PvPConfig.Estados.Running and localViva)
			or (estado == PvPConfig.Estados.Waiting and hayBacteriaLocal)

		camara.actualizar(dt, objetivoCamX, objetivoCamZ, camVelX, camVelZ, esVistaCombate)
	end

	function api.obtenerTelemetria(): { [string]: any }
		local telPred = prediccion.obtenerTelemetria()
		local modoInterp, edadSnapMs = interpolador.obtenerEstadoResumen()
		local localPlr = Players.LocalPlayer
		if localPlr then
			local ok, pVal = pcall(function()
				return localPlr:GetNetworkPing()
			end)
			if ok and type(pVal) == "number" then
				ultimoPingMs = pVal * 1000
			end
		end
		return {
			seqLocal = telPred.seqLocal,
			seqConfirmada = telPred.seqConfirmada,
			pendientes = telPred.pendientes,
			errorUltimo = telPred.errorUltimo,
			errorPico = telPred.errorPico,
			visX = telPred.visX,
			visZ = telPred.visZ,
			authX = telPred.authX,
			authZ = telPred.authZ,
			vx = telPred.vx,
			vz = telPred.vz,
			snapshotHz = frecuenciaSnapshotsHz,
			edadSnapMs = edadSnapMs,
			pingMs = ultimoPingMs,
			modoInterp = modoInterp,
			vfxActivos = vfx.obtenerConteoActivos(),
			calidad = calidadActual,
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
