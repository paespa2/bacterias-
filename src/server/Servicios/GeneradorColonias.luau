--[[
	GeneradorColonias.luau
	Construye la identidad orgánica diferenciada de los 4 sectores de la arena:
	- Región A (NE +X,-Z): Jardín de nutrientes (vesículas luminosas, cristales, simbiontes).
	- Región B (NW -X,-Z): Bosque de biopelícula (capas celulares, vesículas adheridas).
	- Región C (SE +X,+Z): Depósitos tóxicos (formaciones necróticas, esporas moradas/rojas).
	- Región D (SW -X,+Z): Colonia bacteriana (macrocolonias de cocos, bacilos y espirales).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local Assets = require(carpetaShared:WaitForChild("Assets"))
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))

local GeneradorColonias = {}

local ROT_PLANO = CFrame.Angles(0, 0, math.rad(90))
local RADIO_DESPEJE_SPAWN = 24

local function estaCercaDeSpawnONucleo(x: number, z: number): boolean
	local r = PvPConfig.RadioSpawnInicial
	local puntos = {
		{ x = r, z = 0 },
		{ x = -r, z = 0 },
		{ x = 0, z = r },
		{ x = 0, z = -r },
		{ x = 0, z = 0 },
	}
	local minSq = RADIO_DESPEJE_SPAWN * RADIO_DESPEJE_SPAWN
	for _, p in ipairs(puntos) do
		local dx = x - p.x
		local dz = z - p.z
		if dx * dx + dz * dz < minSq then
			return true
		end
	end
	return false
end

local function crearParte(
	padre: Instance,
	nombre: string,
	forma: Enum.PartType,
	tamano: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material?,
	transparencia: number?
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
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparencia or 0.15
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = padre
	return p
end

-- Región A (NE: +X, -Z): Jardín de nutrientes (enmarcando Reservorios 1 y 2)
local function construirJardinNutrientes(carpeta: Folder, rng: Random)
	local grupos = {
		{ x = 136, z = -88 },
		{ x = 88, z = -136 },
		{ x = 148, z = -42 },
	}

	local idx = 0
	for _, g in ipairs(grupos) do
		if not estaCercaDeSpawnONucleo(g.x, g.z) then
			idx += 1
			crearParte(
				carpeta,
				"JardinBase_" .. tostring(idx),
				Enum.PartType.Cylinder,
				Vector3.new(0.08, 22, 22),
				CFrame.new(g.x, 0.06, g.z) * ROT_PLANO,
				Color3.fromRGB(24, 78, 66),
				Enum.Material.SmoothPlastic,
				0.28
			)
			for j = 1, 3 do
				idx += 1
				local ang = (j / 3) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
				local d = rng:NextNumber(4, 9)
				local s = rng:NextNumber(3.0, 4.4)
				crearParte(
					carpeta,
					"CristalOrganico_" .. tostring(idx),
					Enum.PartType.Ball,
					Vector3.new(s, s * 0.42, s * 0.65),
					CFrame.new(g.x + math.cos(ang) * d, 0.18, g.z + math.sin(ang) * d)
						* CFrame.Angles(0, ang, 0),
					if j == 1 then Color3.fromRGB(130, 240, 120) else Color3.fromRGB(68, 205, 165),
					Enum.Material.SmoothPlastic,
					0.18
				)
			end
		end
	end
end

-- Región B (NW: -X, -Z): Bosque de biopelícula (capas celulares y vesículas adheridas)
local function construirBosqueBiopelicula(carpeta: Folder, rng: Random)
	local grupos = {
		{ x = -136, z = -114 },
		{ x = -54, z = -146 },
		{ x = -148, z = -58 },
	}

	local idx = 0
	for _, g in ipairs(grupos) do
		if not estaCercaDeSpawnONucleo(g.x, g.z) then
			idx += 1
			crearParte(
				carpeta,
				"MembranaBosque_" .. tostring(idx),
				Enum.PartType.Cylinder,
				Vector3.new(0.1, 24, 24),
				CFrame.new(g.x, 0.06, g.z) * ROT_PLANO,
				Color3.fromRGB(24, 92, 98),
				Enum.Material.SmoothPlastic,
				0.25
			)
			for j = 1, 3 do
				idx += 1
				local ang = (j / 3) * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
				local d = rng:NextNumber(5, 10)
				local diam = rng:NextNumber(5.5, 8.5)
				crearParte(
					carpeta,
					"VesiculaBosque_" .. tostring(idx),
					Enum.PartType.Cylinder,
					Vector3.new(0.2, diam, diam),
					CFrame.new(g.x + math.cos(ang) * d, 0.14, g.z + math.sin(ang) * d) * ROT_PLANO,
					Color3.fromRGB(48, 152, 148),
					Enum.Material.SmoothPlastic,
					0.25
				)
			end
		end
	end
end

-- Región C (SE: +X, +Z): Depósitos tóxicos (formaciones necróticas y esporas)
local function construirSectorToxico(carpeta: Folder, rng: Random)
	local grupos = {
		{ x = 136, z = 112 },
		{ x = 148, z = 44 },
		{ x = 44, z = 148 },
	}

	local idx = 0
	for _, g in ipairs(grupos) do
		if not estaCercaDeSpawnONucleo(g.x, g.z) then
			idx += 1
			crearParte(
				carpeta,
				"ResiduoNecrotico_" .. tostring(idx),
				Enum.PartType.Cylinder,
				Vector3.new(0.08, 22, 22),
				CFrame.new(g.x, 0.06, g.z) * ROT_PLANO,
				Color3.fromRGB(48, 14, 58),
				Enum.Material.SmoothPlastic,
				0.22
			)
			for j = 1, 3 do
				idx += 1
				local ang = (j / 3) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
				local d = rng:NextNumber(4, 9)
				local diam = rng:NextNumber(3.4, 5.2)
				crearParte(
					carpeta,
					"EsporaToxica_" .. tostring(idx),
					Enum.PartType.Ball,
					Vector3.new(diam, diam * 0.4, diam),
					CFrame.new(g.x + math.cos(ang) * d, 0.18, g.z + math.sin(ang) * d),
					if j == 1 then Color3.fromRGB(190, 42, 92) else Color3.fromRGB(115, 34, 142),
					Enum.Material.SmoothPlastic,
					0.18
				)
			end
		end
	end
end

-- Región D (SW: -X, +Z): Colonia bacteriana (macrocolonias de cocos, bacilos y espirales)
local function construirColoniaBacteriana(carpeta: Folder, rng: Random)
	-- Macro-colonia de Cocos en racimo y cadena
	local centrosCocos = {
		{ x = -132, z = 98, cadena = false },
		{ x = -84, z = 142, cadena = true },
	}
	local idx = 0
	for _, c in ipairs(centrosCocos) do
		if not estaCercaDeSpawnONucleo(c.x, c.z) then
			local baseAng = rng:NextNumber(0, math.pi * 2)
			for j = 1, 5 do
				idx += 1
				local ox, oz
				if c.cadena then
					local paso = (j - 3) * 4.2
					ox = math.cos(baseAng) * paso
					oz = math.sin(baseAng) * paso
				else
					local ang = (j / 5) * math.pi * 2
					local d = if j == 5 then 0 else 4.6
					ox = math.cos(ang) * d
					oz = math.sin(ang) * d
				end
				local diam = rng:NextNumber(3.8, 5.2)
				local coco = crearParte(
					carpeta,
					"MacroCoco_" .. tostring(idx),
					Enum.PartType.Ball,
					Vector3.new(diam, diam * 0.42, diam),
					CFrame.new(c.x + ox, 0.2, c.z + oz),
					Color3.fromRGB(132, 96, 178),
					Enum.Material.SmoothPlastic,
					0.12
				)
				crearParte(
					coco,
					"NucleoCoco_" .. tostring(idx),
					Enum.PartType.Ball,
					Vector3.new(diam * 0.45, diam * 0.26, diam * 0.45),
					CFrame.new(c.x + ox, 0.26, c.z + oz),
					Color3.fromRGB(210, 175, 248),
					Enum.Material.SmoothPlastic,
					0.1
				)
			end
		end
	end

	-- Macro-colonia de Bacilos alargados
	local centrosBacilos = {
		{ x = -142, z = 44 },
		{ x = -46, z = 148 },
	}
	for _, b in ipairs(centrosBacilos) do
		if not estaCercaDeSpawnONucleo(b.x, b.z) then
			for j = 1, 4 do
				idx += 1
				local ox = rng:NextNumber(-9, 9)
				local oz = rng:NextNumber(-9, 9)
				local yaw = rng:NextNumber(0, math.pi * 2)
				crearParte(
					carpeta,
					"MacroBacilo_" .. tostring(idx),
					Enum.PartType.Cylinder,
					Vector3.new(rng:NextNumber(8.5, 12.5), 2.5, 2.5),
					CFrame.new(b.x + ox, 0.22, b.z + oz) * CFrame.Angles(0, yaw, 0),
					if j % 2 == 0
						then Color3.fromRGB(62, 168, 138)
						else Color3.fromRGB(82, 192, 152),
					Enum.Material.SmoothPlastic,
					0.12
				)
			end
		end
	end

	-- Espirilos curvos segmentados en Región D
	local centrosEspirilos = {
		{ x = -112, z = 132 },
		{ x = -38, z = 118 },
	}
	for _, esp in ipairs(centrosEspirilos) do
		if not estaCercaDeSpawnONucleo(esp.x, esp.z) then
			local dir = rng:NextNumber(0, math.pi * 2)
			for s = 1, 4 do
				idx += 1
				local t = (s - 2.5) * 3.4
				local px = esp.x + math.cos(dir) * t - math.sin(dir) * math.sin(s * 1.3) * 1.8
				local pz = esp.z + math.sin(dir) * t + math.cos(dir) * math.sin(s * 1.3) * 1.8
				crearParte(
					carpeta,
					"MacroEspirilo_" .. tostring(idx),
					Enum.PartType.Ball,
					Vector3.new(3.2, 0.4, 3.2),
					CFrame.new(px, 0.22, pz),
					if s % 2 == 0
						then Color3.fromRGB(115, 210, 225)
						else Color3.fromRGB(80, 175, 200),
					Enum.Material.SmoothPlastic,
					0.14
				)
			end
		end
	end
end

local function crearCalcomaniaColonia(
	carpeta: Folder,
	nombre: string,
	x: number,
	z: number,
	tamano: number,
	assetId: string?,
	rotDeg: number,
	transp: number
)
	local tex = Assets.resolver(assetId)
	if not tex or estaCercaDeSpawnONucleo(x, z) then
		return
	end
	local p = crearParte(
		carpeta,
		nombre,
		Enum.PartType.Block,
		Vector3.new(tamano, 0.08, tamano),
		CFrame.new(x, 0.14, z),
		Color3.fromRGB(255, 255, 255),
		Enum.Material.SmoothPlastic,
		1
	)
	local sg = Instance.new("SurfaceGui")
	sg.Name = "ColoniaGui"
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	sg.CanvasSize = Vector2.new(256, 256)
	sg.LightInfluence = 0
	sg.Parent = p

	local img = Instance.new("ImageLabel")
	img.Name = "Img"
	img.Size = UDim2.fromScale(1, 1)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Rotation = rotDeg
	img.BackgroundTransparency = 1
	img.Image = tex
	img.ImageTransparency = transp
	img.Parent = sg
end

local function construirSpritesColonias(carpeta: Folder)
	local col = Assets.PvP.Colonias
	local muestras = {
		{ n = "SpriteVesiculas_1", x = 122, z = -112, s = 26, id = col.Vesicles, r = 18, t = 0.18 },
		{ n = "SpriteVesiculas_2", x = 152, z = -66, s = 22, id = col.Vesicles, r = 135, t = 0.22 },
		{
			n = "SpriteBiofilm_1",
			x = -118,
			z = -124,
			s = 38,
			id = col.BiofilmPatch,
			r = 24,
			t = 0.22,
		},
		{
			n = "SpriteBiofilm_2",
			x = -148,
			z = -54,
			s = 32,
			id = col.BiofilmPatch,
			r = 190,
			t = 0.25,
		},
		{ n = "SpriteCocos_1", x = -118, z = 82, s = 30, id = col.CocciCluster, r = 32, t = 0.16 },
		{
			n = "SpriteBacilos_1",
			x = -138,
			z = 44,
			s = 30,
			id = col.BacillusCluster,
			r = -22,
			t = 0.16,
		},
		{
			n = "SpriteEspirilos_1",
			x = -84,
			z = 132,
			s = 28,
			id = col.SpirillumCluster,
			r = 64,
			t = 0.18,
		},
	}
	for _, m in ipairs(muestras) do
		crearCalcomaniaColonia(carpeta, m.n, m.x, m.z, m.s, m.id, m.r, m.t)
	end
end

function GeneradorColonias.construir(carpetaColonias: Folder)
	local rng = Random.new(202612147)
	construirJardinNutrientes(carpetaColonias, rng)
	construirBosqueBiopelicula(carpetaColonias, rng)
	construirSectorToxico(carpetaColonias, rng)
	construirColoniaBacteriana(carpetaColonias, rng)
	construirSpritesColonias(carpetaColonias)
end

return GeneradorColonias
