--[[
	PvPConfig.luau
	Única fuente de configuración para el modo PvP autoritativo de "Colonia: Mutación".
]]

local PvPConfig = {}

-- Ciclo de partida
PvPConfig.MinJugadores = 2
PvPConfig.MaxJugadores = 4
PvPConfig.DuracionCuentaRegresiva = 5
PvPConfig.DuracionPartida = 180
PvPConfig.DuracionFin = 8

-- Simulación y red
PvPConfig.FrecuenciaSimulacion = 20
PvPConfig.PasoFijo = 1 / PvPConfig.FrecuenciaSimulacion
PvPConfig.MaxPasosPorFrame = 4

PvPConfig.FrecuenciaSnapshot = 20
PvPConfig.IntervaloSnapshot = 1 / PvPConfig.FrecuenciaSnapshot

PvPConfig.FrecuenciaEntradaMax = 20
PvPConfig.IntervaloEntradaMin = 1 / PvPConfig.FrecuenciaEntradaMax
PvPConfig.MaxEntradasPorSegundo = 35
PvPConfig.TimeoutEntrada = 0.30

-- Cinemática de movimiento (compartida servidor/cliente)
PvPConfig.Movimiento = {
	VelocidadMaxima = 18,
	Aceleracion = 115,
	Desaceleracion = 145,
	AceleracionGiro = 195,
	FriccionLateral = 12,
	RetrasoInterpolacionMin = 0.080,
	RetrasoInterpolacionInicial = 0.120,
	RetrasoInterpolacionMax = 0.250,
	RetrasoInterpolacion = 0.120,
	MaxExtrapolacion = 0.125,
	UmbralSnapReconciliacion = 12,
	SuavizadoErrorVisual = 18,
}

-- Cámara cenital amortiguada con Spring
PvPConfig.Camara = {
	AlturaGeneral = 340,
	AlturaCombate = 95,
	OmegaPosicion = 7.8,
	OmegaZoom = 4.4,
	OmegaAnticipacion = 5.5,
	FactorAnticipacion = 0.34,
	MaxAnticipacion = 6.5,
	ZonaMuerta = 0.32,
	AspectoReferencia = 1.45,
}

-- Perfiles de calidad visual (cliente)
PvPConfig.Calidad = {
	Orden = { "Bajo", "Medio", "Alto" },
	Perfiles = {
		Bajo = {
			maxEfectos = 12,
			multParticulas = 0.25,
			bloom = false,
			estelas = false,
			animMapaCompleta = false,
		},
		Medio = {
			maxEfectos = 28,
			multParticulas = 0.65,
			bloom = true,
			estelas = true,
			animMapaCompleta = true,
		},
		Alto = {
			maxEfectos = 48,
			multParticulas = 1.0,
			bloom = true,
			estelas = true,
			animMapaCompleta = true,
		},
	},
}

-- Bacteria y arena (plano X-Z)
PvPConfig.VidaInicial = 100
PvPConfig.VelocidadBase = 18
PvPConfig.RadioBacteria = 1.6
PvPConfig.RadioArena = 190
PvPConfig.MargenSpawn = 30
PvPConfig.DistanciaMinSpawnEnemigo = 55
PvPConfig.TiempoReaparicion = 3
PvPConfig.DuracionProteccion = 2
PvPConfig.AlturaCamaraGeneral = 340
PvPConfig.AlturaCamaraCombate = 95
PvPConfig.AlturaCamara = PvPConfig.AlturaCamaraCombate
PvPConfig.VelocidadTransicionCamara = 4.5
PvPConfig.RadioSpawnInicial = math.min(60, PvPConfig.RadioArena * 0.35)

-- Combate automático inicial
PvPConfig.Combate = {
	Dano = 20,
	Cadencia = 1, -- disparos por segundo
	Alcance = 85, -- studs
	VelocidadProyectil = 75,
	RadioProyectil = 1,
	DuracionProyectil = 1.5,
}

-- Objetivos y mecánicas ambientales del mapa
PvPConfig.Mapa = {
	NucleoATP = {
		Posicion = { x = 0, z = 0 },
		RadioCaptura = 16,
		TiempoCaptura = 3.0,
		VelocidadDecaimiento = 1.5,
		TiempoReutilizacion = 20.0,
		DuracionBuff = 8.0,
		MultiplicadorCadencia = 1.2,
	},
	Reservorios = {
		RadioRecoleccion = 5.5,
		Curacion = 20,
		TiempoReaparicion = 18.0,
		Nodos = {
			{ id = 1, x = 102, z = -52, sector = "JardinNutrientes" },
			{ id = 2, x = 52, z = -102, sector = "JardinNutrientes" },
			{ id = 3, x = -102, z = 52, sector = "ColoniaBacteriana" },
			{ id = 4, x = -52, z = 102, sector = "ColoniaBacteriana" },
		},
	},
	Biopelicula = {
		MultiplicadorVelocidad = 0.8,
		Zonas = {
			{
				id = 1,
				sector = "BosqueBiopelicula",
				lobulos = {
					{ x = -94, z = -94, r = 27 },
					{ x = -118, z = -74, r = 20 },
					{ x = -74, z = -118, r = 20 },
				},
			},
			{
				id = 2,
				sector = "PeriferiaOeste",
				lobulos = {
					{ x = -136, z = -12, r = 22 },
					{ x = -128, z = 16, r = 18 },
				},
			},
		},
	},
	ZonasToxicas = {
		RetrasoActivacion = 0.75,
		DanoPorSegundo = 4.0,
		Depositos = {
			{
				id = 1,
				sector = "DepositosToxicos",
				lobulos = {
					{ x = 106, z = 58, r = 21 },
					{ x = 122, z = 44, r = 15 },
				},
			},
			{
				id = 2,
				sector = "DepositosToxicos",
				lobulos = {
					{ x = 58, z = 106, r = 21 },
					{ x = 44, z = 122, r = 15 },
				},
			},
		},
	},
}

-- Paleta para distinguir hasta 4 participantes en la arena
PvPConfig.ColoresJugadores = {
	Color3.fromRGB(80, 230, 200),
	Color3.fromRGB(255, 110, 140),
	Color3.fromRGB(255, 205, 80),
	Color3.fromRGB(150, 140, 255),
}

-- Estados del ciclo de partida
PvPConfig.Estados = {
	Waiting = "Waiting",
	Countdown = "Countdown",
	Running = "Running",
	Finished = "Finished",
}

-- Nombres de remotos bajo ReplicatedStorage.BacteriasRemotos
PvPConfig.Remotos = {
	Carpeta = "BacteriasRemotos",
	EntradaPvP = "EntradaPvP",
	SnapshotPvP = "SnapshotPvP",
	EstadoPvP = "EstadoPvP",
}

return PvPConfig
