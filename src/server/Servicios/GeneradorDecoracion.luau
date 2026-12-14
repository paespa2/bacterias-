--[[
	GeneradorDecoracion.luau
	Genera redes de filamentos orgánicos (concentrados en Región B Bosque de biopelícula),
	partículas de nutrientes ambientales y microburbujas celulares.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))

local GeneradorDecoracion = {}

local RADIO_DESPEJE_SPAWN = 20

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

-- Redes de filamentos curvos (énfasis en Bosque de biopelícula y perímetro)
local function construirFilamentos(carpeta: Folder, rng: Random)
	local trazos = {
		{ x = -114, z = -66, ang = 0.55, segs = 4 },
		{ x = -68, z = -114, ang = 2.15, segs = 4 },
		{ x = -142, z = -22, ang = 1.3, segs = 3 },
		{ x = 112, z = -124, ang = -0.65, segs = 3 },
		{ x = -108, z = 114, ang = 0.95, segs = 3 },
	}

	local idx = 0
	for _, trazo in ipairs(trazos) do
		local px = trazo.x
		local pz = trazo.z
		local ang = trazo.ang
		for _ = 1, trazo.segs do
			idx += 1
			local largo = rng:NextNumber(9, 13)
			local nx = px + math.cos(ang) * largo
			local nz = pz + math.sin(ang) * largo
			local mx = (px + nx) * 0.5
			local mz = (pz + nz) * 0.5

			crearParte(
				carpeta,
				"Filamento_" .. tostring(idx),
				Enum.PartType.Cylinder,
				Vector3.new(largo, 1.0, 1.0),
				CFrame.new(mx, 0.14, mz) * CFrame.Angles(0, -ang, 0),
				Color3.fromRGB(58, 178, 174),
				Enum.Material.SmoothPlastic,
				0.32
			)

			px = nx
			pz = nz
			ang += rng:NextNumber(-0.45, 0.45)
		end
	end
end

-- Puntos luminosos sutiles alrededor de la Región A (Jardín de nutrientes)
local function construirNutrientesDecorativos(carpeta: Folder, rng: Random)
	local creados = 0
	local intentos = 0
	while creados < 12 and intentos < 50 do
		intentos += 1
		local ang = rng:NextNumber(-math.pi * 0.45, -math.pi * 0.05)
		local r = rng:NextNumber(48, PvPConfig.RadioArena - 24)
		local x = math.cos(ang) * r
		local z = math.sin(ang) * r
		if not estaCercaDeSpawn(x, z) then
			creados += 1
			local diam = rng:NextNumber(1.3, 2.0)
			crearParte(
				carpeta,
				"ParticulaJardin_" .. tostring(creados),
				Enum.PartType.Ball,
				Vector3.new(diam, diam * 0.5, diam),
				CFrame.new(x, 0.2, z),
				if creados % 2 == 0
					then Color3.fromRGB(130, 235, 90)
					else Color3.fromRGB(70, 215, 200),
				Enum.Material.Neon,
				0.28
			)
		end
	end
end

-- Microburbujas translúcidas en el agar
local function construirMicroburbujas(carpeta: Folder, rng: Random)
	local creadas = 0
	local intentos = 0
	while creadas < 12 and intentos < 50 do
		intentos += 1
		local ang = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(34, PvPConfig.RadioArena - 22)
		local x = math.cos(ang) * r
		local z = math.sin(ang) * r
		if not estaCercaDeSpawn(x, z) then
			creadas += 1
			local diam = rng:NextNumber(3.4, 6.0)
			crearParte(
				carpeta,
				"Microburbuja_" .. tostring(creadas),
				Enum.PartType.Ball,
				Vector3.new(diam, diam * 0.32, diam),
				CFrame.new(x, 0.16, z),
				Color3.fromRGB(72, 168, 184),
				Enum.Material.SmoothPlastic,
				rng:NextNumber(0.55, 0.72)
			)
		end
	end
end

function GeneradorDecoracion.construir(
	carpetaFilamentos: Folder,
	carpetaNutrientes: Folder,
	carpetaBurbujas: Folder
)
	local rng = Random.new(202612148)
	construirFilamentos(carpetaFilamentos, rng)
	construirNutrientesDecorativos(carpetaNutrientes, rng)
	construirMicroburbujas(carpetaBurbujas, rng)
end

return GeneradorDecoracion
