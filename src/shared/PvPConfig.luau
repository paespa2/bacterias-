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

PvPConfig.FrecuenciaSnapshot = 12
PvPConfig.IntervaloSnapshot = 1 / PvPConfig.FrecuenciaSnapshot

PvPConfig.FrecuenciaEntradaMax = 15
PvPConfig.IntervaloEntradaMin = 1 / PvPConfig.FrecuenciaEntradaMax
PvPConfig.MaxEntradasPorSegundo = 25
PvPConfig.TimeoutEntrada = 0.35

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
