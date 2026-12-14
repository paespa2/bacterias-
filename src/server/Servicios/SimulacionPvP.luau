--[[
	SimulacionPvP.luau
	Contiene las tablas de estado autoritativo de la arena PvP,
	construye snapshots compactos para los clientes y calcula la clasificación.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))
local MovimientoPvP = require(script.Parent:WaitForChild("MovimientoPvP"))
local CombatePvP = require(script.Parent:WaitForChild("CombatePvP"))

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
	v: number,
	vm: number,
	k: number,
	d: number,
	a: boolean,
	p: boolean,
	r: number,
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
	j: { SnapshotJugador },
	p: { SnapshotProyectil },
}

local function redondear(valor: number): number
	return math.floor(valor * 100 + 0.5) / 100
end

function SimulacionPvP.crearEstado(): EstadoSim
	return {
		participantes = {},
		proyectiles = {},
		proximoIdProyectil = 1,
	}
end

--[[
	Inicializa los participantes en posiciones iniciales separadas dentro de la arena.
]]
function SimulacionPvP.prepararParticipantes(
	estadoSim: EstadoSim,
	jugadores: { JugadorInfo },
	ahora: number
)
	estadoSim.participantes = {}
	estadoSim.proyectiles = {}
	estadoSim.proximoIdProyectil = 1

	local total = #jugadores
	local radioSpawn = math.min(60, PvPConfig.RadioArena * 0.35)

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
			dirX = 0,
			dirZ = 0,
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
	dx: any,
	dz: any,
	ahora: number
): (boolean, string?)
	local p = estadoSim.participantes[userId]
	if not p then
		return false, "no_participante"
	end
	return MovimientoPvP.validarEntrada(p, dx, dz, ahora)
end

function SimulacionPvP.pasoFijo(estadoSim: EstadoSim, dt: number, ahora: number)
	MovimientoPvP.avanzar(estadoSim.participantes, dt, ahora)
	CombatePvP.actualizar(estadoSim, dt, ahora)
end

function SimulacionPvP.construirSnapshot(
	estadoSim: EstadoSim,
	ahora: number,
	tiempoRestante: number
): Snapshot
	local listaJugadores: { SnapshotJugador } = {}
	for _, p in pairs(estadoSim.participantes) do
		local restanteRespawn = 0
		if not p.vivo and p.reapareceEn then
			restanteRespawn = math.max(0, redondear(p.reapareceEn - ahora))
		end
		table.insert(listaJugadores, {
			id = p.userId,
			n = p.nombre,
			c = p.colorIdx,
			x = redondear(p.x),
			z = redondear(p.z),
			v = math.ceil(p.vida),
			vm = p.vidaMax,
			k = p.eliminaciones,
			d = p.muertes,
			a = p.vivo,
			p = p.vivo and ahora < p.protegidoHasta,
			r = restanteRespawn,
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

	return {
		t = math.max(0, math.ceil(tiempoRestante)),
		j = listaJugadores,
		p = listaProyectiles,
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
