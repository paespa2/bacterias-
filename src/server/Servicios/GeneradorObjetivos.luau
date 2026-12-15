--[[
	GeneradorObjetivos.luau
	Construye la geometría visual vinculada 1:1 con PvPConfig.Mapa en ColoniaArena.Objetivos:
	- NucleoATP central (radio captura 16).
	- 4 Reservorios de nutrientes recogibles (radio 5.5).
	- 2 Zonas irregulares de biopelícula (-20% velocidad).
	- 2 Depósitos irregulares tóxicos (daño ambiental).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local Assets = require(carpetaShared:WaitForChild("Assets"))

local GeneradorObjetivos = {}

local ROT_PLANO = CFrame.Angles(0, 0, math.rad(90))

local function crearParte(
	padre: Instance,
	nombre: string,
	forma: Enum.PartType,
	tamano: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	transparencia: number
): Part
	local p = Instance.new("Part")
	p.Name = nombre
	p.Shape = forma
	p.Size = tamano
	p.CFrame = cframe
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Color = color
	p.Material = material
	p.Transparency = transparencia
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = padre
	return p
end

local function aplicarCapaTexturaPlana(
	padre: Part,
	nombre: string,
	texId: string?,
	color: Color3,
	transp: number
)
	if not texId then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = nombre
	gui.Face = Enum.NormalId.Right
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(256, 256)
	gui.LightInfluence = 0
	gui.Parent = padre

	local img = Instance.new("ImageLabel")
	img.Name = "Img"
	img.Size = UDim2.fromScale(1, 1)
	img.BackgroundTransparency = 1
	img.Image = texId
	img.ImageColor3 = color
	img.ImageTransparency = transp
	img.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = img
end

local function construirNucleoATP(carpeta: Folder)
	local cfg = PvPConfig.Mapa.NucleoATP
	local cx, cz = cfg.Posicion.x, cfg.Posicion.z
	local modelo = Instance.new("Folder")
	modelo.Name = "NucleoATP"
	modelo.Parent = carpeta

	-- Membrana base texturizada con anillo energético y anillos rotatorios
	local memBase = crearParte(
		modelo,
		"MembranaBase",
		Enum.PartType.Cylinder,
		Vector3.new(0.08, cfg.RadioCaptura * 2, cfg.RadioCaptura * 2),
		CFrame.new(cx, 0.04, cz) * ROT_PLANO,
		Color3.fromRGB(22, 68, 86),
		Enum.Material.SmoothPlastic,
		0.42
	)
	aplicarCapaTexturaPlana(
		memBase,
		"AnilloEnergiaTex",
		Assets.resolver(Assets.PvP.Efectos.EnergyRing),
		Color3.fromRGB(85, 240, 225),
		0.25
	)

	local segs = 16
	local largoSeg = 2 * cfg.RadioCaptura * math.sin(math.pi / segs) + 0.35
	for i = 1, segs do
		local ang = ((i - 1) / segs) * math.pi * 2
		crearParte(
			modelo,
			"AnilloCaptura_" .. tostring(i),
			Enum.PartType.Block,
			Vector3.new(0.75, 0.16, largoSeg),
			CFrame.new(
				cx + math.cos(ang) * cfg.RadioCaptura,
				0.1,
				cz + math.sin(ang) * cfg.RadioCaptura
			) * CFrame.Angles(0, -ang, 0),
			Color3.fromRGB(70, 235, 225),
			Enum.Material.Neon,
			0.22
		)
	end

	-- Lóbulos orgánicos de membrana celular rodeando el núcleo
	for i = 1, 6 do
		local ang = ((i - 1) / 6) * math.pi * 2
		crearParte(
			modelo,
			"LobuloMembrana_" .. tostring(i),
			Enum.PartType.Ball,
			Vector3.new(6.4, 0.42, 6.4),
			CFrame.new(cx + math.cos(ang) * 7.2, 0.18, cz + math.sin(ang) * 7.2),
			Color3.fromRGB(36, 120, 128),
			Enum.Material.SmoothPlastic,
			0.18
		)
	end

	-- Nodos energéticos que orbitan alrededor del núcleo ATP (animados en RenderizadorMapaPvP)
	for i = 1, 4 do
		local ang = ((i - 1) / 4) * math.pi * 2
		crearParte(
			modelo,
			"OrbitaATP_" .. tostring(i),
			Enum.PartType.Ball,
			Vector3.new(2.0, 0.7, 2.0),
			CFrame.new(cx + math.cos(ang) * 11.2, 0.34, cz + math.sin(ang) * 11.2),
			Color3.fromRGB(165, 255, 225),
			Enum.Material.Neon,
			0.1
		)
	end

	-- Anillo interior energético y núcleo luminoso ATP
	crearParte(
		modelo,
		"AnilloInterior",
		Enum.PartType.Cylinder,
		Vector3.new(0.22, 11.5, 11.5),
		CFrame.new(cx, 0.15, cz) * ROT_PLANO,
		Color3.fromRGB(48, 172, 165),
		Enum.Material.SmoothPlastic,
		0.18
	)
	local centro = crearParte(
		modelo,
		"Centro",
		Enum.PartType.Cylinder,
		Vector3.new(0.4, 6.8, 6.8),
		CFrame.new(cx, 0.28, cz) * ROT_PLANO,
		Color3.fromRGB(115, 255, 220),
		Enum.Material.Neon,
		0.05
	)

	local luz = Instance.new("PointLight")
	luz.Name = "LuzATP"
	luz.Range = 36
	luz.Brightness = 0.85
	luz.Color = Color3.fromRGB(100, 255, 225)
	luz.Parent = centro

	local emisor = Instance.new("ParticleEmitter")
	emisor.Name = "ParticulasATP"
	emisor.Texture = Assets.resolver(Assets.PvP.Efectos.ProjectileGlow)
		or "rbxasset://textures/particles/sparkles_main.dds"
	emisor.Color = ColorSequence.new(Color3.fromRGB(140, 255, 220))
	emisor.Rate = 8
	emisor.Speed = NumberRange.new(1.5, 4.5)
	emisor.Lifetime = NumberRange.new(0.6, 1.2)
	emisor.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	emisor.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emisor.LightEmission = 0.85
	emisor.SpreadAngle = Vector2.new(180, 180)
	emisor.Parent = centro

	-- Etiqueta de estado visible directamente sobre el núcleo
	local bb = Instance.new("BillboardGui")
	bb.Name = "EtiquetaNucleo"
	bb.Size = UDim2.fromOffset(170, 42)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 380
	bb.Adornee = centro
	bb.Parent = centro

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Texto"
	lbl.Size = UDim2.fromScale(1, 0.58)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(160, 255, 235)
	lbl.TextStrokeTransparency = 0.25
	lbl.Text = "⚡ NÚCLEO ATP"
	lbl.Parent = bb

	local barraFondo = Instance.new("Frame")
	barraFondo.Name = "BarraFondo"
	barraFondo.Size = UDim2.new(0.84, 0, 0, 6)
	barraFondo.Position = UDim2.fromScale(0.08, 0.68)
	barraFondo.BackgroundColor3 = Color3.fromRGB(12, 24, 34)
	barraFondo.BorderSizePixel = 0
	barraFondo.Visible = false
	barraFondo.Parent = bb

	local barraRelleno = Instance.new("Frame")
	barraRelleno.Name = "Relleno"
	barraRelleno.Size = UDim2.fromScale(0, 1)
	barraRelleno.BackgroundColor3 = Color3.fromRGB(255, 215, 80)
	barraRelleno.BorderSizePixel = 0
	barraRelleno.Parent = barraFondo
end

local function construirReservorios(carpeta: Folder)
	local cfg = PvPConfig.Mapa.Reservorios
	local grupo = Instance.new("Folder")
	grupo.Name = "Reservorios"
	grupo.Parent = carpeta
	local texNutriente = Assets.resolver(Assets.PvP.Mapa.Nutrient)

	for _, nodo in ipairs(cfg.Nodos) do
		local f = Instance.new("Folder")
		f.Name = "Reservorio_" .. tostring(nodo.id)
		f.Parent = grupo

		local anExt = crearParte(
			f,
			"AnilloExterior",
			Enum.PartType.Cylinder,
			Vector3.new(0.1, cfg.RadioRecoleccion * 2, cfg.RadioRecoleccion * 2),
			CFrame.new(nodo.x, 0.06, nodo.z) * ROT_PLANO,
			Color3.fromRGB(48, 165, 110),
			Enum.Material.SmoothPlastic,
			0.35
		)
		aplicarCapaTexturaPlana(
			anExt,
			"NutrienteTex",
			texNutriente,
			Color3.fromRGB(155, 255, 130),
			0.1
		)
		crearParte(
			f,
			"Aura",
			Enum.PartType.Cylinder,
			Vector3.new(0.16, 8.2, 8.2),
			CFrame.new(nodo.x, 0.12, nodo.z) * ROT_PLANO,
			Color3.fromRGB(72, 210, 130),
			Enum.Material.SmoothPlastic,
			0.45
		)
		local centro = crearParte(
			f,
			"Centro",
			Enum.PartType.Cylinder,
			Vector3.new(0.32, 4.6, 4.6),
			CFrame.new(nodo.x, 0.22, nodo.z) * ROT_PLANO,
			Color3.fromRGB(145, 255, 90),
			Enum.Material.Neon,
			0.05
		)
		local luz = Instance.new("PointLight")
		luz.Name = "LuzNutriente"
		luz.Range = 14
		luz.Brightness = 0.45
		luz.Color = Color3.fromRGB(130, 255, 110)
		luz.Parent = centro

		local em = Instance.new("ParticleEmitter")
		em.Name = "ParticulasNutriente"
		em.Texture = Assets.resolver(Assets.PvP.Efectos.ProjectileGlow)
			or "rbxasset://textures/particles/sparkles_main.dds"
		em.Color = ColorSequence.new(Color3.fromRGB(155, 255, 115))
		em.Rate = 4
		em.Speed = NumberRange.new(0.8, 2.2)
		em.Lifetime = NumberRange.new(0.5, 0.9)
		em.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.42),
			NumberSequenceKeypoint.new(1, 0),
		})
		em.LightEmission = 0.7
		em.SpreadAngle = Vector2.new(180, 180)
		em.Parent = centro

		for k = 1, 3 do
			local ang = (k / 3) * math.pi * 2
			crearParte(
				f,
				"Chispa_" .. tostring(k),
				Enum.PartType.Ball,
				Vector3.new(1.2, 0.58, 1.2),
				CFrame.new(nodo.x + math.cos(ang) * 4.2, 0.26, nodo.z + math.sin(ang) * 4.2),
				Color3.fromRGB(220, 255, 120),
				Enum.Material.Neon,
				0.15
			)
		end
	end
end

local function construirZonasBiopelicula(carpeta: Folder)
	local grupo = Instance.new("Folder")
	grupo.Name = "Biopelicula"
	grupo.Parent = carpeta
	local texBio = Assets.resolver(Assets.PvP.Mapa.Biofilm)

	for _, zona in ipairs(PvPConfig.Mapa.Biopelicula.Zonas) do
		local f = Instance.new("Folder")
		f.Name = "Biopelicula_" .. tostring(zona.id)
		f.Parent = grupo

		local anclas = {} :: { Part }
		for lIdx, lob in ipairs(zona.lobulos) do
			local mem = crearParte(
				f,
				"Membrana_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.08, lob.r * 2, lob.r * 2),
				CFrame.new(lob.x, 0.04, lob.z) * ROT_PLANO,
				Color3.fromRGB(16, 78, 82),
				Enum.Material.SmoothPlastic,
				0.2
			)
			aplicarCapaTexturaPlana(mem, "BioTex", texBio, Color3.fromRGB(68, 210, 192), 0.14)
			local gel = crearParte(
				f,
				"Gel_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.12, lob.r * 1.82, lob.r * 1.82),
				CFrame.new(lob.x, 0.08, lob.z) * ROT_PLANO,
				Color3.fromRGB(34, 136, 128),
				Enum.Material.SmoothPlastic,
				0.3
			)
			table.insert(anclas, gel)
			crearParte(
				f,
				"NucleoGel_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.14, lob.r * 1.1, lob.r * 1.1),
				CFrame.new(lob.x + 2, 0.11, lob.z - 2) * ROT_PLANO,
				Color3.fromRGB(48, 168, 152),
				Enum.Material.SmoothPlastic,
				0.42
			)
		end

		-- Red de filamentos orgánicos (Beam) uniendo los lóbulos de la biopelícula
		for i = 1, #anclas - 1 do
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0.1, 0, 0)
			a0.Parent = anclas[i]
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0.1, 0, 0)
			a1.Parent = anclas[i + 1]
			local beam = Instance.new("Beam")
			beam.Name = "RedBio_" .. tostring(i)
			beam.Attachment0 = a0
			beam.Attachment1 = a1
			beam.FaceCamera = true
			beam.Width0 = 1.6
			beam.Width1 = 1.2
			beam.CurveSize0 = 8
			beam.CurveSize1 = -8
			beam.Color = ColorSequence.new(Color3.fromRGB(70, 225, 200))
			beam.Transparency = NumberSequence.new(0.45)
			beam.Parent = anclas[i]
		end
	end
end

local function construirZonasToxicas(carpeta: Folder)
	local grupo = Instance.new("Folder")
	grupo.Name = "ZonasToxicas"
	grupo.Parent = carpeta
	local texTox = Assets.resolver(Assets.PvP.Mapa.Toxic)

	for _, dep in ipairs(PvPConfig.Mapa.ZonasToxicas.Depositos) do
		local f = Instance.new("Folder")
		f.Name = "ZonaToxica_" .. tostring(dep.id)
		f.Parent = grupo

		for lIdx, lob in ipairs(dep.lobulos) do
			crearParte(
				f,
				"BordeAdvertencia_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.09, lob.r * 2, lob.r * 2),
				CFrame.new(lob.x, 0.05, lob.z) * ROT_PLANO,
				Color3.fromRGB(215, 45, 95),
				Enum.Material.Neon,
				0.34
			)
			local charco = crearParte(
				f,
				"CharcoToxico_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.13, lob.r * 1.84, lob.r * 1.84),
				CFrame.new(lob.x, 0.09, lob.z) * ROT_PLANO,
				Color3.fromRGB(58, 16, 72),
				Enum.Material.SmoothPlastic,
				0.12
			)
			aplicarCapaTexturaPlana(charco, "ToxTex", texTox, Color3.fromRGB(220, 90, 145), 0.14)
			local nucTox = crearParte(
				f,
				"NucleoToxico_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.15, lob.r * 1.15, lob.r * 1.15),
				CFrame.new(lob.x - 1.5, 0.13, lob.z + 1.5) * ROT_PLANO,
				Color3.fromRGB(122, 24, 68),
				Enum.Material.SmoothPlastic,
				0.24
			)
			if lIdx == 1 then
				local em = Instance.new("ParticleEmitter")
				em.Name = "VaporToxico"
				em.Texture = Assets.resolver(Assets.PvP.Efectos.ProjectileGlow)
					or "rbxasset://textures/particles/sparkles_main.dds"
				em.Color = ColorSequence.new(Color3.fromRGB(235, 65, 130))
				em.Rate = 5
				em.Speed = NumberRange.new(1, 3)
				em.Lifetime = NumberRange.new(0.7, 1.3)
				em.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.7),
					NumberSequenceKeypoint.new(1, 0),
				})
				em.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(1, 1),
				})
				em.LightEmission = 0.65
				em.SpreadAngle = Vector2.new(180, 180)
				em.Parent = nucTox
			end
		end

		-- Burbujas tóxicas animadas sobre el depósito
		local baseLob = dep.lobulos[1]
		for b = 1, 4 do
			local ang = ((b - 1) / 4) * math.pi * 2 + dep.id * 0.6
			local d = baseLob.r * 0.55
			local diam = 2.6 + (b % 2) * 1.4
			crearParte(
				f,
				"BurbujaToxica_" .. tostring(b),
				Enum.PartType.Ball,
				Vector3.new(diam, diam * 0.4, diam),
				CFrame.new(baseLob.x + math.cos(ang) * d, 0.2, baseLob.z + math.sin(ang) * d),
				if b % 2 == 0 then Color3.fromRGB(235, 68, 122) else Color3.fromRGB(168, 52, 210),
				Enum.Material.Neon,
				0.2
			)
		end
	end
end

function GeneradorObjetivos.construir(carpetaObjetivos: Folder)
	construirNucleoATP(carpetaObjetivos)
	construirReservorios(carpetaObjetivos)
	construirZonasBiopelicula(carpetaObjetivos)
	construirZonasToxicas(carpetaObjetivos)
end

return GeneradorObjetivos
