--[[
	GeneradorSuperficie.luau
	Construye la placa de Petri (base, borde multicapa con anillo límite segmentado,
	superficie de agar con cuatro regiones diferenciadas, patrones orgánicos,
	marcadores de spawn y ambientación exterior microscópica).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))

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

	-- Fondo microscópico azul oscuro y base de laboratorio
	crearParteDecorativa(
		carpetas.Base,
		"FondoOscuro",
		Enum.PartType.Block,
		Vector3.new(3000, 1, 3000),
		CFrame.new(0, -10, 0),
		Color3.fromRGB(9, 17, 30),
		Enum.Material.SmoothPlastic,
		0
	)
	crearDisco(
		carpetas.Base,
		"SombraPlaca",
		0,
		-4.8,
		0,
		diamPlaca + 46,
		1.2,
		Color3.fromRGB(5, 10, 19),
		Enum.Material.SmoothPlastic,
		0.2
	)
	crearDisco(
		carpetas.Base,
		"BaseLaboratorio",
		0,
		-3.0,
		0,
		diamPlaca + 28,
		2.2,
		Color3.fromRGB(16, 40, 52),
		Enum.Material.SmoothPlastic,
		0
	)

	-- Superficie principal de agar (marfil/verde pálido suave sin sobreexposición)
	crearDisco(
		carpetas.Superficie,
		"PlacaAgar",
		0,
		-1.0,
		0,
		diamPlaca,
		2.0,
		Color3.fromRGB(182, 206, 198),
		Enum.Material.SmoothPlastic,
		0
	)

	-- Cuatro regiones visuales diferenciadas en sus cuadrantes (sin cruzar spawns)
	local regiones = {
		{
			nombre = "Region_Bacilos",
			x = 92,
			z = -92,
			diam = 158,
			color = Color3.fromRGB(134, 198, 176),
		},
		{
			nombre = "Region_Biofilm",
			x = -92,
			z = -92,
			diam = 158,
			color = Color3.fromRGB(118, 184, 194),
		},
		{
			nombre = "Region_Nutrientes",
			x = -92,
			z = 92,
			diam = 158,
			color = Color3.fromRGB(164, 206, 146),
		},
		{
			nombre = "Region_Cocos",
			x = 92,
			z = 92,
			diam = 158,
			color = Color3.fromRGB(178, 160, 198),
		},
	}

	for _, reg in ipairs(regiones) do
		crearDisco(
			carpetas.Superficie,
			reg.nombre,
			reg.x,
			0.025,
			reg.z,
			reg.diam,
			0.03,
			reg.color,
			Enum.Material.SmoothPlastic,
			0.62
		)
	end
end

local function construirBorde(carpetas: CarpetasArena)
	local radio = PvPConfig.RadioArena
	local diamExterior = radio * 2 + 30 -- 410 studs

	-- Capas del borde exterior de la placa de Petri
	crearDisco(
		carpetas.Borde,
		"AnilloExteriorOscuro",
		0,
		-1.7,
		0,
		diamExterior,
		2.4,
		Color3.fromRGB(20, 48, 60),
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
		Color3.fromRGB(48, 134, 138),
		Enum.Material.SmoothPlastic,
		0
	)

	-- Anillo límite jugable hueco en R = 190 construido con 16 arcos perimetrales
	local segmentos = 16
	local radioArco = radio
	local largoSeg = 2 * radioArco * math.sin(math.pi / segmentos) + 0.8
	for i = 1, segmentos do
		local ang = ((i - 1) / segmentos) * math.pi * 2
		local x = math.cos(ang) * radioArco
		local z = math.sin(ang) * radioArco
		crearParteDecorativa(
			carpetas.Borde,
			"BordeLimite_" .. tostring(i),
			Enum.PartType.Block,
			Vector3.new(1.5, 0.35, largoSeg),
			CFrame.new(x, 0.12, z) * CFrame.Angles(0, -ang, 0),
			Color3.fromRGB(72, 210, 202),
			Enum.Material.Neon,
			0.4
		)
	end

	-- 8 marcas de calibración de microscopio en el borde exterior
	local radioMarcas = radio + 9.5
	for i = 1, 8 do
		local ang = ((i - 1) / 8) * math.pi * 2
		local x = math.cos(ang) * radioMarcas
		local z = math.sin(ang) * radioMarcas
		local esCardinal = (i % 2 == 1)
		local largo = if esCardinal then 10 else 6
		local ancho = if esCardinal then 2.4 else 1.5
		crearParteDecorativa(
			carpetas.Borde,
			"MarcaBorde_" .. tostring(i),
			Enum.PartType.Block,
			Vector3.new(largo, 0.35, ancho),
			CFrame.new(x, 0.18, z) * CFrame.Angles(0, -ang, 0),
			if esCardinal then Color3.fromRGB(115, 240, 232) else Color3.fromRGB(70, 175, 178),
			Enum.Material.Neon,
			if esCardinal then 0.2 else 0.45
		)
	end
end

local function construirPatrones(carpetas: CarpetasArena)
	local rng = Random.new(202612141)

	-- Anillos concéntricos sutiles de escala microscópica (10 arcos discontinuos cada uno)
	local radiosAnillo = { 60, 125 }
	local segs = 10
	for rIdx, rad in ipairs(radiosAnillo) do
		local largo = (2 * rad * math.pi / segs) * 0.5
		for i = 1, segs do
			local ang = ((i - 1) / segs) * math.pi * 2 + rIdx * 0.2
			crearParteDecorativa(
				carpetas.Patrones,
				string.format("TrazoAnillo_%d_%d", rIdx, i),
				Enum.PartType.Block,
				Vector3.new(0.7, 0.04, largo),
				CFrame.new(math.cos(ang) * rad, 0.04, math.sin(ang) * rad)
					* CFrame.Angles(0, -ang, 0),
				Color3.fromRGB(130, 178, 170),
				Enum.Material.SmoothPlastic,
				0.55
			)
		end
	end

	-- Manchas orgánicas de agar distribuidas de forma determinista
	local paletaManchas = {
		Color3.fromRGB(142, 194, 178),
		Color3.fromRGB(156, 200, 158),
		Color3.fromRGB(128, 184, 190),
		Color3.fromRGB(204, 218, 204),
		Color3.fromRGB(172, 164, 196),
	}
	for i = 1, 12 do
		local ang = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(25, PvPConfig.RadioArena - 24)
		local x = math.cos(ang) * r
		local z = math.sin(ang) * r
		local diam = rng:NextNumber(16, 36)
		local color = paletaManchas[(i % #paletaManchas) + 1]
		crearDisco(
			carpetas.Patrones,
			"ManchaAgar_" .. tostring(i),
			x,
			0.035,
			z,
			diam,
			0.03,
			color,
			Enum.Material.SmoothPlastic,
			rng:NextNumber(0.55, 0.72)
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
			0.05,
			sp.z,
			18,
			0.04,
			sp.color,
			Enum.Material.SmoothPlastic,
			0.55
		)
		crearDisco(
			carpetas.MarcadoresSpawn,
			"SpawnNucleo_" .. tostring(i),
			sp.x,
			0.07,
			sp.z,
			6,
			0.04,
			sp.color,
			Enum.Material.Neon,
			0.45
		)
	end
end

local function construirAmbientacionExterior(carpetas: CarpetasArena)
	local rng = Random.new(202612142)

	-- Anillo halo sutil alrededor de la placa sobre el fondo azul oscuro
	crearDisco(
		carpetas.Ambientacion,
		"HaloMicroscopio",
		0,
		-8.8,
		0,
		PvPConfig.RadioArena * 2 + 125,
		0.4,
		Color3.fromRGB(16, 48, 66),
		Enum.Material.SmoothPlastic,
		0.5
	)

	-- Partículas bokeh y puntos luminosos suaves en el fondo microscópico exterior
	for i = 1, 14 do
		local ang = ((i - 1) / 14) * math.pi * 2 + rng:NextNumber(-0.18, 0.18)
		local r = rng:NextNumber(PvPConfig.RadioArena + 36, PvPConfig.RadioArena + 150)
		local x = math.cos(ang) * r
		local z = math.sin(ang) * r
		local esLuminoso = (i % 3 == 0)
		local diam = if esLuminoso then rng:NextNumber(4, 7) else rng:NextNumber(14, 30)
		crearDisco(
			carpetas.Ambientacion,
			"FondoParticula_" .. tostring(i),
			x,
			rng:NextNumber(-7.5, -5.2),
			z,
			diam,
			0.35,
			if esLuminoso then Color3.fromRGB(70, 205, 198) else Color3.fromRGB(22, 62, 82),
			if esLuminoso then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			if esLuminoso then 0.35 else 0.55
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
