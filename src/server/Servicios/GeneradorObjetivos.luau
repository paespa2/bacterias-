--[[
	GeneradorObjetivos.luau
	Construye la geometría visual vinculada 1:1 con PvPConfig.Mapa en ColoniaArena.Objetivos:
	- NucleoATP central (radio captura 16).
	- 4 Reservorios de nutrientes recogibles (radio 5.5).
	- 2 Zonas irregulares de biopelícula (-20% velocidad).
	- 2 Depósitos irregulares tóxicos (daño ambiental).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))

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

local function construirNucleoATP(carpeta: Folder)
	local cfg = PvPConfig.Mapa.NucleoATP
	local cx, cz = cfg.Posicion.x, cfg.Posicion.z
	local modelo = Instance.new("Folder")
	modelo.Name = "NucleoATP"
	modelo.Parent = carpeta

	-- Membrana base y anillo de área de captura (16 arcos en R = 16)
	crearParte(
		modelo,
		"MembranaBase",
		Enum.PartType.Cylinder,
		Vector3.new(0.08, cfg.RadioCaptura * 2, cfg.RadioCaptura * 2),
		CFrame.new(cx, 0.04, cz) * ROT_PLANO,
		Color3.fromRGB(24, 70, 88),
		Enum.Material.SmoothPlastic,
		0.45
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
			Vector3.new(6.2, 0.4, 6.2),
			CFrame.new(cx + math.cos(ang) * 6.8, 0.18, cz + math.sin(ang) * 6.8),
			Color3.fromRGB(36, 120, 128),
			Enum.Material.SmoothPlastic,
			0.2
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
		Vector3.new(0.38, 6.6, 6.6),
		CFrame.new(cx, 0.28, cz) * ROT_PLANO,
		Color3.fromRGB(115, 255, 220),
		Enum.Material.Neon,
		0.05
	)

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

	for _, nodo in ipairs(cfg.Nodos) do
		local f = Instance.new("Folder")
		f.Name = "Reservorio_" .. tostring(nodo.id)
		f.Parent = grupo

		crearParte(
			f,
			"AnilloExterior",
			Enum.PartType.Cylinder,
			Vector3.new(0.1, cfg.RadioRecoleccion * 2, cfg.RadioRecoleccion * 2),
			CFrame.new(nodo.x, 0.06, nodo.z) * ROT_PLANO,
			Color3.fromRGB(48, 165, 110),
			Enum.Material.SmoothPlastic,
			0.38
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
		crearParte(
			f,
			"Centro",
			Enum.PartType.Cylinder,
			Vector3.new(0.3, 4.6, 4.6),
			CFrame.new(nodo.x, 0.22, nodo.z) * ROT_PLANO,
			Color3.fromRGB(145, 255, 90),
			Enum.Material.Neon,
			0.05
		)
		for k = 1, 3 do
			local ang = (k / 3) * math.pi * 2
			crearParte(
				f,
				"Chispa_" .. tostring(k),
				Enum.PartType.Ball,
				Vector3.new(1.1, 0.55, 1.1),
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

	for _, zona in ipairs(PvPConfig.Mapa.Biopelicula.Zonas) do
		local f = Instance.new("Folder")
		f.Name = "Biopelicula_" .. tostring(zona.id)
		f.Parent = grupo

		for lIdx, lob in ipairs(zona.lobulos) do
			-- Borde oscuro orgánico de membrana + relleno gelatinoso turquesa
			crearParte(
				f,
				"Membrana_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.08, lob.r * 2, lob.r * 2),
				CFrame.new(lob.x, 0.04, lob.z) * ROT_PLANO,
				Color3.fromRGB(16, 78, 82),
				Enum.Material.SmoothPlastic,
				0.18
			)
			crearParte(
				f,
				"Gel_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.12, lob.r * 1.82, lob.r * 1.82),
				CFrame.new(lob.x, 0.08, lob.z) * ROT_PLANO,
				Color3.fromRGB(34, 136, 128),
				Enum.Material.SmoothPlastic,
				0.26
			)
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
	end
end

local function construirZonasToxicas(carpeta: Folder)
	local grupo = Instance.new("Folder")
	grupo.Name = "ZonasToxicas"
	grupo.Parent = carpeta

	for _, dep in ipairs(PvPConfig.Mapa.ZonasToxicas.Depositos) do
		local f = Instance.new("Folder")
		f.Name = "ZonaToxica_" .. tostring(dep.id)
		f.Parent = grupo

		for lIdx, lob in ipairs(dep.lobulos) do
			-- Anillo exterior de advertencia rojizo/magenta + charco morado oscuro
			crearParte(
				f,
				"BordeAdvertencia_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.09, lob.r * 2, lob.r * 2),
				CFrame.new(lob.x, 0.05, lob.z) * ROT_PLANO,
				Color3.fromRGB(215, 45, 95),
				Enum.Material.Neon,
				0.32
			)
			crearParte(
				f,
				"CharcoToxico_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.13, lob.r * 1.84, lob.r * 1.84),
				CFrame.new(lob.x, 0.09, lob.z) * ROT_PLANO,
				Color3.fromRGB(58, 16, 72),
				Enum.Material.SmoothPlastic,
				0.1
			)
			crearParte(
				f,
				"NucleoToxico_" .. tostring(lIdx),
				Enum.PartType.Cylinder,
				Vector3.new(0.15, lob.r * 1.15, lob.r * 1.15),
				CFrame.new(lob.x - 1.5, 0.13, lob.z + 1.5) * ROT_PLANO,
				Color3.fromRGB(122, 24, 68),
				Enum.Material.SmoothPlastic,
				0.2
			)
		end

		-- Burbujas tóxicas características sobre el depósito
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
