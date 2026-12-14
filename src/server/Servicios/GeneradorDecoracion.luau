--[[
	GeneradorDecoracion.luau
	Genera filamentos orgánicos curvos/segmentados, nutrientes luminosos,
	microcristales y microburbujas translúcidas de forma determinista.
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

-- Filamentos curvos segmentados (énfasis en Región 2 Biofilm + acentos en bordes)
local function construirFilamentos(carpeta: Folder, rng: Random)
	local trazos = {
		{ x = -112, z = -42, ang = 0.5, segs = 4 },
		{ x = -72, z = -102, ang = 2.1, segs = 4 },
		{ x = -148, z = -54, ang = 1.2, segs = 3 },
		{ x = 114, z = -124, ang = -0.7, segs = 3 },
		{ x = -108, z = 116, ang = 0.9, segs = 3 },
		{ x = 118, z = 118, ang = 2.4, segs = 3 },
	}

	local idx = 0
	for _, trazo in ipairs(trazos) do
		local px = trazo.x
		local pz = trazo.z
		local ang = trazo.ang
		for _ = 1, trazo.segs do
			idx += 1
			local largo = rng:NextNumber(8, 12)
			local nx = px + math.cos(ang) * largo
			local nz = pz + math.sin(ang) * largo
			local mx = (px + nx) * 0.5
			local mz = (pz + nz) * 0.5

			crearParte(
				carpeta,
				"Filamento_" .. tostring(idx),
				Enum.PartType.Cylinder,
				Vector3.new(largo, 0.95, 0.95),
				CFrame.new(mx, 0.14, mz) * CFrame.Angles(0, -ang, 0),
				Color3.fromRGB(92, 182, 178),
				Enum.Material.SmoothPlastic,
				0.38
			)

			px = nx
			pz = nz
			ang += rng:NextNumber(-0.45, 0.45)
		end
	end
end

-- Nutrientes luminosos y microcristales (concentrados en Región 3 + dispersión sutil)
local function construirNutrientes(carpeta: Folder, rng: Random)
	local limite = PvPConfig.RadioArena - 20
	local creados = 0
	local intentos = 0

	while creados < 20 and intentos < 80 do
		intentos += 1
		local x: number
		local z: number
		if creados < 12 then
			-- Región 3: Zona de nutrientes (-X, +Z)
			local ang = rng:NextNumber(math.pi * 0.54, math.pi * 0.96)
			local r = rng:NextNumber(42, limite)
			x = math.cos(ang) * r
			z = math.sin(ang) * r
		else
			-- Dispersión sutil por el resto de la placa
			local ang = rng:NextNumber(0, math.pi * 2)
			local r = rng:NextNumber(30, limite)
			x = math.cos(ang) * r
			z = math.sin(ang) * r
		end

		if not estaCercaDeSpawn(x, z) then
			creados += 1
			local esCristal = (creados % 3 == 0)
			if esCristal then
				local s = rng:NextNumber(1.6, 2.5)
				crearParte(
					carpeta,
					"Microcristal_" .. tostring(creados),
					Enum.PartType.Block,
					Vector3.new(s, 0.45, s),
					CFrame.new(x, 0.22, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
					Color3.fromRGB(96, 212, 198),
					Enum.Material.SmoothPlastic,
					0.22
				)
			else
				local diam = rng:NextNumber(1.4, 2.2)
				crearParte(
					carpeta,
					"Nutriente_" .. tostring(creados),
					Enum.PartType.Ball,
					Vector3.new(diam, diam * 0.6, diam),
					CFrame.new(x, 0.24, z),
					if creados % 2 == 0
						then Color3.fromRGB(145, 225, 65)
						else Color3.fromRGB(75, 208, 196),
					Enum.Material.Neon,
					0.15
				)
			end
		end
	end
end

-- Microburbujas y vesículas translúcidas
local function construirMicroburbujas(carpeta: Folder, rng: Random)
	local limite = PvPConfig.RadioArena - 18
	local creadas = 0
	local intentos = 0

	while creadas < 14 and intentos < 60 do
		intentos += 1
		local ang = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(32, limite)
		local x = math.cos(ang) * r
		local z = math.sin(ang) * r

		if not estaCercaDeSpawn(x, z) then
			creadas += 1
			local diam = rng:NextNumber(3.2, 5.8)
			crearParte(
				carpeta,
				"Microburbuja_" .. tostring(creadas),
				Enum.PartType.Ball,
				Vector3.new(diam, diam * 0.35, diam),
				CFrame.new(x, 0.24, z),
				Color3.fromRGB(185, 238, 236),
				Enum.Material.SmoothPlastic,
				rng:NextNumber(0.42, 0.6)
			)
		end
	end
end

function GeneradorDecoracion.construir(
	carpetaFilamentos: Folder,
	carpetaNutrientes: Folder,
	carpetaBurbujas: Folder
)
	local rng = Random.new(202612144)
	construirFilamentos(carpetaFilamentos, rng)
	construirNutrientes(carpetaNutrientes, rng)
	construirMicroburbujas(carpetaBurbujas, rng)
end

return GeneradorDecoracion
