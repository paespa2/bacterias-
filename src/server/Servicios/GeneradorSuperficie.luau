--[[
	GeneradorSuperficie.luau
	Construye la placa de Petri bioluminiscente: fondo abisal azul oscuro,
	base de laboratorio, superficie de agar oscura de alto contraste, borde multicapa,
	anillos de escala microscópica, marcadores de spawn y partículas exteriores.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local Assets = require(carpetaShared:WaitForChild("Assets"))

local GeneradorSuperficie = {}

local ROT_PLANO = CFrame.Angles(0, 0, math.rad(90))

export type CarpetasArena = {
	Base: Folder,
	Borde: Folder,
	Superficie: Folder,
	Patrones: Folder,
	ColoniasBacterianas: Folder,
	Filamentos: Folder,
	Nutrientes: Folder,
	Microburbujas: Folder,
	Ambientacion: Folder,
	MarcadoresSpawn: Folder,
	Objetivos: Folder,
}

local function crearParteDecorativa(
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
	p.Transparency = transparencia or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = padre
	return p
end

local function crearDisco(
	padre: Instance,
	nombre: string,
	x: number,
	y: number,
	z: number,
	diametro: number,
	grosor: number,
	color: Color3,
	material: Enum.Material?,
	transparencia: number?
): Part
	return crearParteDecorativa(
		padre,
		nombre,
		Enum.PartType.Cylinder,
		Vector3.new(grosor, diametro, diametro),
		CFrame.new(x, y, z) * ROT_PLANO,
		color,
		material,
		transparencia
	)
end

local function construirBaseYSuperficie(carpetas: CarpetasArena)
	local radio = PvPConfig.RadioArena
	local diamPlaca = radio * 2 + 8 -- 388 studs

	-- Fondo oscuro microscópico azul profundo
	crearParteDecorativa(
		carpetas.Base,
		"FondoOscuro",
		Enum.PartType.Block,
		Vector3.new(3000, 1, 3000),
		CFrame.new(0, -10, 0),
		Color3.fromRGB(6, 11, 20),
		Enum.Material.SmoothPlastic,
		0
	)
	crearDisco(
		carpetas.Base,
		"SombraPlaca",
		0,
		-4.8,
		0,
		diamPlaca + 48,
		1.2,
		Color3.fromRGB(3, 6, 12),
		Enum.Material.SmoothPlastic,
		0.15
	)
	crearDisco(
		carpetas.Base,
		"BaseLaboratorio",
		0,
		-3.0,
		0,
		diamPlaca + 28,
		2.2,
		Color3.fromRGB(11, 25, 38),
		Enum.Material.SmoothPlastic,
		0
	)

	-- Agar oscuro bioluminiscente con textura celular microscópica real
	local placaAgar = crearDisco(
		carpetas.Superficie,
		"PlacaAgar",
		0,
		-1.0,
		0,
		diamPlaca,
		2.0,
		Color3.fromRGB(16, 36, 52),
		Enum.Material.SmoothPlastic,
		0
	)
	local texBase = Assets.resolver(Assets.PvP.Mapa.AgarBase)
	local texNoise = Assets.resolver(Assets.PvP.Mapa.AgarNoise)
	local texMicro = Assets.resolver(Assets.PvP.Mapa.AgarMicrostructures)
	if texBase then
		local t1 = Instance.new("Texture")
		t1.Name = "AgarTexturaBase"
		t1.Face = Enum.NormalId.Right -- cara superior del cilindro rotado 90°
		t1.Texture = texBase
		t1.StudsPerTileU = 46
		t1.StudsPerTileV = 46
		t1.Transparency = 0.22
		t1.Parent = placaAgar
	end
	if texNoise then
		local t2 = Instance.new("Texture")
		t2.Name = "AgarRuidoCelular"
		t2.Face = Enum.NormalId.Right
		t2.Texture = texNoise
		t2.StudsPerTileU = 34
		t2.StudsPerTileV = 34
		t2.Transparency = 0.55
		t2.Parent = placaAgar
	end
	if texMicro then
		local t3 = Instance.new("Texture")
		t3.Name = "AgarMicroestructuras"
		t3.Face = Enum.NormalId.Right
		t3.Texture = texMicro
		t3.StudsPerTileU = 58
		t3.StudsPerTileV = 58
		t3.Transparency = 0.42
		t3.Parent = placaAgar
	end

	-- Capa sutil de profundidad orgánica sin reflejo especular
	crearDisco(
		carpetas.Superficie,
		"EstratoCentral",
		0,
		0.012,
		0,
		132,
		0.03,
		Color3.fromRGB(20, 46, 64),
		Enum.Material.SmoothPlastic,
		0.55
	)

	-- Transiciones regionales orgánicas sutiles bajo los 4 sectores del mapa
	local gradientes = {
		{ nombre = "GradJardin", x = 88, z = -88, d = 148, col = Color3.fromRGB(16, 62, 58) },
		{ nombre = "GradBiofilm", x = -94, z = -76, d = 152, col = Color3.fromRGB(14, 58, 72) },
		{ nombre = "GradToxico", x = 86, z = 86, d = 148, col = Color3.fromRGB(54, 18, 56) },
		{ nombre = "GradColonia", x = -84, z = 88, d = 148, col = Color3.fromRGB(24, 42, 74) },
	}
	for _, g in ipairs(gradientes) do
		crearDisco(
			carpetas.Superficie,
			g.nombre,
			g.x,
			0.008,
			g.z,
			g.d,
			0.02,
			g.col,
			Enum.Material.SmoothPlastic,
			0.82
		)
	end
end

local function construirBorde(carpetas: CarpetasArena)
	local radio = PvPConfig.RadioArena
	local diamExterior = radio * 2 + 30 -- 410 studs

	crearDisco(
		carpetas.Borde,
		"AnilloExteriorOscuro",
		0,
		-1.7,
		0,
		diamExterior,
		2.4,
		Color3.fromRGB(12, 30, 44),
		Enum.Material.SmoothPlastic,
		0
	)
	crearDisco(
		carpetas.Borde,
		"AnilloMedioTurquesa",
		0,
		-1.2,
		0,
		diamExterior - 10,
		2.1,
		Color3.fromRGB(24, 82, 94),
		Enum.Material.SmoothPlastic,
		0
	)

	-- Límite jugable hueco en R = 190 (24 arcos cian luminosos)
	local segmentos = 24
	local radioArco = radio
	local largoSeg = 2 * radioArco * math.sin(math.pi / segmentos) + 0.6
	for i = 1, segmentos do
		local ang = ((i - 1) / segmentos) * math.pi * 2
		local x = math.cos(ang) * radioArco
		local z = math.sin(ang) * radioArco
		crearParteDecorativa(
			carpetas.Borde,
			"BordeLimite_" .. tostring(i),
			Enum.PartType.Block,
			Vector3.new(1.4, 0.35, largoSeg),
			CFrame.new(x, 0.12, z) * CFrame.Angles(0, -ang, 0),
			Color3.fromRGB(56, 212, 224),
			Enum.Material.Neon,
			0.25
		)
	end

	-- 8 marcas cardinales/diagonales de calibración microscópica
	local radioMarcas = radio + 9.5
	for i = 1, 8 do
		local ang = ((i - 1) / 8) * math.pi * 2
		local x = math.cos(ang) * radioMarcas
		local z = math.sin(ang) * radioMarcas
		local esCardinal = (i % 2 == 1)
		local largo = if esCardinal then 10 else 6
		local ancho = if esCardinal then 2.2 else 1.4
		crearParteDecorativa(
			carpetas.Borde,
			"MarcaBorde_" .. tostring(i),
			Enum.PartType.Block,
			Vector3.new(largo, 0.35, ancho),
			CFrame.new(x, 0.18, z) * CFrame.Angles(0, -ang, 0),
			if esCardinal then Color3.fromRGB(92, 238, 240) else Color3.fromRGB(45, 140, 152),
			Enum.Material.Neon,
			if esCardinal then 0.15 else 0.4
		)
	end
end

local function construirPatrones(carpetas: CarpetasArena)
	local rng = Random.new(202612145)

	-- Anillos concéntricos sutiles de lectura táctica (radio spawns 60 y anillo medio 122)
	local radiosAnillo = { 60, 122 }
	local segs = 12
	for rIdx, rad in ipairs(radiosAnillo) do
		local largo = (2 * rad * math.pi / segs) * 0.42
		for i = 1, segs do
			local ang = ((i - 1) / segs) * math.pi * 2 + rIdx * 0.25
			crearParteDecorativa(
				carpetas.Patrones,
				string.format("TrazoAnillo_%d_%d", rIdx, i),
				Enum.PartType.Block,
				Vector3.new(0.6, 0.03, largo),
				CFrame.new(math.cos(ang) * rad, 0.03, math.sin(ang) * rad)
					* CFrame.Angles(0, -ang, 0),
				Color3.fromRGB(40, 96, 114),
				Enum.Material.SmoothPlastic,
				0.48
			)
		end
	end

	-- 4 rutas visuales sutiles desde los spawns hacia el núcleo central
	for i = 1, 4 do
		local ang = ((i - 1) / 4) * math.pi * 2
		local rMid = 38
		crearParteDecorativa(
			carpetas.Patrones,
			"RutaCentral_" .. tostring(i),
			Enum.PartType.Block,
			Vector3.new(24, 0.03, 2.2),
			CFrame.new(math.cos(ang) * rMid, 0.025, math.sin(ang) * rMid)
				* CFrame.Angles(0, -ang, 0),
			Color3.fromRGB(28, 72, 92),
			Enum.Material.SmoothPlastic,
			0.45
		)
	end

	-- Manchas celulares discretas de textura orgánica en el agar
	local paletaManchas = {
		Color3.fromRGB(20, 48, 66),
		Color3.fromRGB(22, 54, 68),
		Color3.fromRGB(18, 44, 62),
	}
	for i = 1, 10 do
		local ang = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(30, PvPConfig.RadioArena - 30)
		local diam = rng:NextNumber(14, 28)
		crearDisco(
			carpetas.Patrones,
			"CeldaAgar_" .. tostring(i),
			math.cos(ang) * r,
			0.02,
			math.sin(ang) * r,
			diam,
			0.03,
			paletaManchas[(i % #paletaManchas) + 1],
			Enum.Material.SmoothPlastic,
			0.45
		)
	end
end

local function construirMarcadoresSpawn(carpetas: CarpetasArena)
	local r = PvPConfig.RadioSpawnInicial
	local spawns = {
		{ x = r, z = 0, color = PvPConfig.ColoresJugadores[1] },
		{ x = 0, z = r, color = PvPConfig.ColoresJugadores[2] },
		{ x = -r, z = 0, color = PvPConfig.ColoresJugadores[3] },
		{ x = 0, z = -r, color = PvPConfig.ColoresJugadores[4] },
	}

	for i, sp in ipairs(spawns) do
		crearDisco(
			carpetas.MarcadoresSpawn,
			"SpawnAnillo_" .. tostring(i),
			sp.x,
			0.04,
			sp.z,
			16,
			0.04,
			sp.color,
			Enum.Material.SmoothPlastic,
			0.82
		)
		crearDisco(
			carpetas.MarcadoresSpawn,
			"SpawnNucleo_" .. tostring(i),
			sp.x,
			0.06,
			sp.z,
			4.6,
			0.04,
			sp.color,
			Enum.Material.SmoothPlastic,
			0.74
		)
	end
end

local function construirAmbientacionExterior(carpetas: CarpetasArena)
	local rng = Random.new(202612146)

	crearDisco(
		carpetas.Ambientacion,
		"HaloMicroscopio",
		0,
		-8.8,
		0,
		PvPConfig.RadioArena * 2 + 128,
		0.4,
		Color3.fromRGB(12, 34, 52),
		Enum.Material.SmoothPlastic,
		0.45
	)

	for i = 1, 14 do
		local ang = ((i - 1) / 14) * math.pi * 2 + rng:NextNumber(-0.18, 0.18)
		local r = rng:NextNumber(PvPConfig.RadioArena + 36, PvPConfig.RadioArena + 155)
		local esLuminoso = (i % 3 == 0)
		local diam = if esLuminoso then rng:NextNumber(3.5, 6) else rng:NextNumber(14, 30)
		crearDisco(
			carpetas.Ambientacion,
			"FondoParticula_" .. tostring(i),
			math.cos(ang) * r,
			rng:NextNumber(-7.5, -5.2),
			math.sin(ang) * r,
			diam,
			0.35,
			if esLuminoso then Color3.fromRGB(56, 204, 216) else Color3.fromRGB(16, 46, 68),
			if esLuminoso then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			if esLuminoso then 0.3 else 0.55
		)
	end
end

function GeneradorSuperficie.construir(carpetas: CarpetasArena)
	construirBaseYSuperficie(carpetas)
	construirBorde(carpetas)
	construirPatrones(carpetas)
	construirMarcadoresSpawn(carpetas)
	construirAmbientacionExterior(carpetas)
end

return GeneradorSuperficie
