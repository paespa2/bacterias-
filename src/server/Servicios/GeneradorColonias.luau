--[[
	GeneradorColonias.luau
	Genera colonias bacterianas ambientales deterministas repartidas en las
	cuatro regiones del mapa: bacilos, biofilm, espirales y cocos.
	Respeta zonas despejadas alrededor de los spawns iniciales y mantiene altura baja.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))

local GeneradorColonias = {}

local ROT_PLANO = CFrame.Angles(0, 0, math.rad(90))
local RADIO_DESPEJE_SPAWN = 26

local function estaCercaDeSpawn(x: number, z: number): boolean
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
	p.Transparency = transparencia or 0.2
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = padre
	return p
end

-- Región 1 (+X, -Z): colonias de bacilos (cilindros alargados en grupos irregulares)
local function construirBacilos(carpeta: Folder, rng: Random)
	local centros = {
		{ x = 86, z = -56 },
		{ x = 128, z = -98 },
		{ x = 58, z = -128 },
		{ x = 140, z = -34 },
	}
	local colores = {
		Color3.fromRGB(98, 186, 162),
		Color3.fromRGB(122, 202, 174),
		Color3.fromRGB(82, 168, 152),
	}

	local idx = 0
	for _, c in ipairs(centros) do
		if not estaCercaDeSpawn(c.x, c.z) then
			for j = 1, 4 do
				idx += 1
				local ox = rng:NextNumber(-10, 10)
				local oz = rng:NextNumber(-10, 10)
				local yaw = rng:NextNumber(0, math.pi * 2)
				local largo = rng:NextNumber(5.5, 9.0)
				local diam = rng:NextNumber(1.8, 2.5)
				crearParte(
					carpeta,
					"Bacilo_" .. tostring(idx),
					Enum.PartType.Cylinder,
					Vector3.new(largo, diam, diam),
					CFrame.new(c.x + ox, 0.22, c.z + oz) * CFrame.Angles(0, yaw, 0),
					colores[(j % #colores) + 1],
					Enum.Material.SmoothPlastic,
					0.15
				)
			end
		end
	end
end

-- Región 2 (-X, -Z): biopelículas translúcidas y vesículas adheridas
local function construirBiofilm(carpeta: Folder, rng: Random)
	local centros = {
		{ x = -94, z = -66 },
		{ x = -132, z = -104 },
		{ x = -62, z = -134 },
	}
	local colores = {
		Color3.fromRGB(96, 178, 188),
		Color3.fromRGB(126, 166, 198),
		Color3.fromRGB(112, 196, 192),
	}

	local idx = 0
	for _, c in ipairs(centros) do
		if not estaCercaDeSpawn(c.x, c.z) then
			idx += 1
			crearParte(
				carpeta,
				"BiofilmCapa_" .. tostring(idx),
				Enum.PartType.Cylinder,
				Vector3.new(0.12, rng:NextNumber(20, 28), rng:NextNumber(20, 28)),
				CFrame.new(c.x, 0.09, c.z) * ROT_PLANO,
				colores[1],
				Enum.Material.Glass,
				0.58
			)
			for j = 1, 3 do
				idx += 1
				local ang = (j / 3) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
				local d = rng:NextNumber(4, 11)
				local diam = rng:NextNumber(4.5, 8.5)
				crearParte(
					carpeta,
					"BiofilmNodo_" .. tostring(idx),
					Enum.PartType.Cylinder,
					Vector3.new(0.22, diam, diam),
					CFrame.new(c.x + math.cos(ang) * d, 0.16, c.z + math.sin(ang) * d) * ROT_PLANO,
					colores[(j % #colores) + 1],
					Enum.Material.SmoothPlastic,
					0.42
				)
			end
		end
	end
end

-- Región 3 (-X, +Z): microorganismos espirales estilizados (segmentos curvos)
local function construirEspirales(carpeta: Folder, rng: Random)
	local centros = {
		{ x = -92, z = 62 },
		{ x = -132, z = 96 },
		{ x = -56, z = 132 },
	}

	local idx = 0
	for _, c in ipairs(centros) do
		if not estaCercaDeSpawn(c.x, c.z) then
			local baseAng = rng:NextNumber(0, math.pi * 2)
			local coloresEsp = {
				Color3.fromRGB(92, 168, 128),
				Color3.fromRGB(110, 182, 142),
			}
			for s = 1, 4 do
				idx += 1
				local t = (s - 2.5) * 3.8
				local onda = math.sin(s * 1.45) * 2.2
				local rx = t * math.cos(baseAng) - onda * math.sin(baseAng)
				local rz = t * math.sin(baseAng) + onda * math.cos(baseAng)
				local segYaw = baseAng + math.cos(s * 1.45) * 0.55
				crearParte(
					carpeta,
					"Espiral_" .. tostring(idx),
					Enum.PartType.Cylinder,
					Vector3.new(4.2, 1.45, 1.45),
					CFrame.new(c.x + rx, 0.2, c.z + rz) * CFrame.Angles(0, segYaw, 0),
					coloresEsp[(s % 2) + 1],
					Enum.Material.SmoothPlastic,
					0.18
				)
			end
		end
	end
end

-- Región 4 (+X, +Z): colonias de cocos (cadenas y racimos esféricos)
local function construirCocos(carpeta: Folder, rng: Random)
	local centros = {
		{ x = 92, z = 58 },
		{ x = 130, z = 100 },
		{ x = 62, z = 134 },
		{ x = 142, z = 34 },
	}
	local colores = {
		Color3.fromRGB(178, 138, 196),
		Color3.fromRGB(204, 148, 178),
		Color3.fromRGB(152, 168, 206),
	}

	local idx = 0
	for cIdx, c in ipairs(centros) do
		if not estaCercaDeSpawn(c.x, c.z) then
			local esCadena = (cIdx % 2 == 0)
			local baseAng = rng:NextNumber(0, math.pi * 2)
			for j = 1, 4 do
				idx += 1
				local ox, oz
				if esCadena then
					local paso = (j - 2.5) * 2.5
					ox = math.cos(baseAng) * paso + rng:NextNumber(-0.4, 0.4)
					oz = math.sin(baseAng) * paso + rng:NextNumber(-0.4, 0.4)
				else
					local ang = (j / 4) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
					local d = rng:NextNumber(1.6, 3.6)
					ox = math.cos(ang) * d
					oz = math.sin(ang) * d
				end
				local diam = rng:NextNumber(2.4, 3.3)
				crearParte(
					carpeta,
					"Coco_" .. tostring(idx),
					Enum.PartType.Ball,
					Vector3.new(diam, diam * 0.45, diam),
					CFrame.new(c.x + ox, 0.24, c.z + oz),
					colores[(j % #colores) + 1],
					Enum.Material.SmoothPlastic,
					0.14
				)
			end
		end
	end
end

function GeneradorColonias.construir(carpetaColonias: Folder)
	local rng = Random.new(202612143)
	construirBacilos(carpetaColonias, rng)
	construirBiofilm(carpetaColonias, rng)
	construirEspirales(carpetaColonias, rng)
	construirCocos(carpetaColonias, rng)
end

return GeneradorColonias
