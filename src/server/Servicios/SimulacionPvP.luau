--[[
	SimulacionPvP.luau
	Contiene las tablas de estado autoritativo de la arena PvP, integra
	InteraccionMapaPvP, construye snapshots compactos y calcula la clasificación.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))
local MovimientoPvP = require(script.Parent:WaitForChild("MovimientoPvP"))
local CombatePvP = require(script.Parent:WaitForChild("CombatePvP"))
local InteraccionMapaPvP = require(script.Parent:WaitForChild("InteraccionMapaPvP"))

local SimulacionPvP = {}

export type Participante = MovimientoPvP.Participante
export type EstadoSim = CombatePvP.EstadoSim

export type JugadorInfo = {
	userId: number,
	nombre: string,
}

export type EntradaClasificacion = {
	userId: number,
	nombre: string,
	colorIdx: number,
	eliminaciones: number,
	muertes: number,
}

export type SnapshotJugador = {
	id: number,
	n: string,
	c: number,
	x: number,
	z: number,
	vx: number,
	vz: number,
	seq: number,
	rg: number,
	v: number,
	vm: number,
	k: number,
	d: number,
	a: boolean,
	p: boolean,
	r: number,
	ba: boolean,
	br: number,
	bp: boolean,
	tx: boolean,
	ta: boolean,
	cur: boolean,
}

export type SnapshotProyectil = {
	id: number,
	o: number,
	x: number,
	z: number,
	vx: number,
	vz: number,
}

export type Snapshot = {
	t: number,
	st: number,
	ts: number,
	j: { SnapshotJugador },
	p: { SnapshotProyectil },
	m: {
		n: {
			e: string,
			p: number,
			c: number?,
			u: string?,
			cd: number,
		},
		r: { { id: number, d: boolean, cd: number } },
	},
}

local function redondear(valor: number): number
	return math.floor(valor * 100 + 0.5) / 100
end

function SimulacionPvP.crearEstado(): EstadoSim
	return {
		participantes = {},
		proyectiles = {},
		proximoIdProyectil = 1,
		mapa = InteraccionMapaPvP.crearEstadoMapa(),
	}
end

--[[
	Inicializa los participantes en posiciones iniciales separadas dentro de la arena
	y reinicia el estado del núcleo central y de los reservorios de nutrientes.
]]
function SimulacionPvP.prepararParticipantes(
	estadoSim: EstadoSim,
	jugadores: { JugadorInfo },
	ahora: number
)
	estadoSim.participantes = {}
	estadoSim.proyectiles = {}
	estadoSim.proximoIdProyectil = 1
	estadoSim.mapa = InteraccionMapaPvP.crearEstadoMapa()

	local total = #jugadores
	local radioSpawn = PvPConfig.RadioSpawnInicial

	for i, info in ipairs(jugadores) do
		local ang = if total > 0 then ((i - 1) / total) * math.pi * 2 else 0
		local x = math.cos(ang) * radioSpawn
		local z = math.sin(ang) * radioSpawn

		estadoSim.participantes[info.userId] = {
			userId = info.userId,
			nombre = info.nombre,
			colorIdx = ((i - 1) % #PvPConfig.ColoresJugadores) + 1,
			x = x,
			z = z,
			vx = 0,
			vz = 0,
			dirX = 0,
			dirZ = 0,
			dirActualX = if x ~= 0 then -x / math.abs(x) else 1,
			dirActualZ = if z ~= 0 then -z / math.abs(z) else 0,
			ultimaSecuenciaRecibida = 0,
			ultimaSecuenciaProcesada = 0,
			generacionSpawn = 1,
			vida = PvPConfig.VidaInicial,
			vidaMax = PvPConfig.VidaInicial,
			vivo = true,
			eliminaciones = 0,
			muertes = 0,
			protegidoHasta = 0,
			reapareceEn = nil,
			ultimoDisparo = ahora - 1 / PvPConfig.Combate.Cadencia,
			ultimaEntrada = ahora,
			ventanaInicio = ahora,
			entradasEnVentana = 0,
			buffAtaqueHasta = 0,
			enBiopelicula = false,
			enToxina = false,
			danoToxicoActivo = false,
			tiempoEnToxina = 0,
			ultimaCuracionEn = -10,
		}
	end
end

function SimulacionPvP.removerParticipante(estadoSim: EstadoSim, userId: number): boolean
	if not estadoSim.participantes[userId] then
		return false
	end
	estadoSim.participantes[userId] = nil
	CombatePvP.eliminarProyectilesDe(estadoSim, userId)
	return true
end

function SimulacionPvP.contarParticipantes(estadoSim: EstadoSim): number
	local n = 0
	for _ in pairs(estadoSim.participantes) do
		n += 1
	end
	return n
end

function SimulacionPvP.recibirEntrada(
	estadoSim: EstadoSim,
	userId: number,
	seq: any,
	dx: any,
	dz: any,
	ahora: number
): (boolean, string?)
	local p = estadoSim.participantes[userId]
	if not p then
		return false, "no_participante"
	end
	return MovimientoPvP.validarEntrada(p, seq, dx, dz, ahora)
end

function SimulacionPvP.pasoFijo(estadoSim: EstadoSim, dt: number, ahora: number)
	InteraccionMapaPvP.actualizar(estadoSim, estadoSim.mapa, dt, ahora)
	MovimientoPvP.avanzar(estadoSim.participantes, dt, ahora)
	CombatePvP.actualizar(estadoSim, dt, ahora, InteraccionMapaPvP.esPosicionSeguraSpawn)
end

function SimulacionPvP.construirSnapshot(
	estadoSim: EstadoSim,
	ahora: number,
	tiempoRestante: number,
	timestampServidor: number?
): Snapshot
	local listaJugadores: { SnapshotJugador } = {}
	for _, p in pairs(estadoSim.participantes) do
		local restanteRespawn = 0
		if not p.vivo and p.reapareceEn then
			restanteRespawn = math.max(0, redondear(p.reapareceEn - ahora))
		end
		local buffActivo = p.vivo and ahora < p.buffAtaqueHasta
		table.insert(listaJugadores, {
			id = p.userId,
			n = p.nombre,
			c = p.colorIdx,
			x = redondear(p.x),
			z = redondear(p.z),
			vx = redondear(p.vx),
			vz = redondear(p.vz),
			seq = p.ultimaSecuenciaProcesada,
			rg = p.generacionSpawn or 1,
			v = math.ceil(p.vida),
			vm = p.vidaMax,
			k = p.eliminaciones,
			d = p.muertes,
			a = p.vivo,
			p = p.vivo and ahora < p.protegidoHasta,
			r = restanteRespawn,
			ba = buffActivo,
			br = if buffActivo then redondear(p.buffAtaqueHasta - ahora) else 0,
			bp = p.enBiopelicula == true,
			tx = p.enToxina == true,
			ta = p.danoToxicoActivo == true,
			cur = (ahora - p.ultimaCuracionEn) <= 0.4,
		})
	end

	table.sort(listaJugadores, function(a, b)
		if a.k ~= b.k then
			return a.k > b.k
		end
		if a.d ~= b.d then
			return a.d < b.d
		end
		return a.id < b.id
	end)

	local listaProyectiles: { SnapshotProyectil } = {}
	for _, proj in ipairs(estadoSim.proyectiles) do
		table.insert(listaProyectiles, {
			id = proj.id,
			o = proj.ownerId,
			x = redondear(proj.x),
			z = redondear(proj.z),
			vx = redondear(proj.vx),
			vz = redondear(proj.vz),
		})
	end

	local mapa = estadoSim.mapa :: InteraccionMapaPvP.EstadoMapa
	local nucleo = mapa.nucleo
	local listaReservorios = {}
	for _, nodo in ipairs(mapa.reservorios) do
		table.insert(listaReservorios, {
			id = nodo.id,
			d = nodo.disponible,
			cd = if nodo.disponible then 0 else math.max(0, math.ceil(nodo.reapareceEn - ahora)),
		})
	end

	return {
		t = math.max(0, math.ceil(tiempoRestante)),
		st = math.floor(ahora * 1000 + 0.5) / 1000,
		ts = timestampServidor or Workspace:GetServerTimeNow(),
		j = listaJugadores,
		p = listaProyectiles,
		m = {
			n = {
				e = nucleo.estado,
				p = redondear(
					math.clamp(nucleo.progreso / PvPConfig.Mapa.NucleoATP.TiempoCaptura, 0, 1)
				),
				c = nucleo.capturandoId,
				u = nucleo.ultimoCapturadorNombre,
				cd = math.max(0, math.ceil(nucleo.disponibleEn - ahora)),
			},
			r = listaReservorios,
		},
	}
end

function SimulacionPvP.calcularClasificacion(estadoSim: EstadoSim): { EntradaClasificacion }
	local tabla: { EntradaClasificacion } = {}
	for _, p in pairs(estadoSim.participantes) do
		table.insert(tabla, {
			userId = p.userId,
			nombre = p.nombre,
			colorIdx = p.colorIdx,
			eliminaciones = p.eliminaciones,
			muertes = p.muertes,
		})
	end

	table.sort(tabla, function(a, b)
		if a.eliminaciones ~= b.eliminaciones then
			return a.eliminaciones > b.eliminaciones
		end
		if a.muertes ~= b.muertes then
			return a.muertes < b.muertes
		end
		return a.userId < b.userId
	end)

	return tabla
end

return SimulacionPvP
