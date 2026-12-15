--[[
	PartidaPvP.luau
	Servicio autoritativo del ciclo de partida PvP:
	Waiting -> Countdown (5 s) -> Running (180 s) -> Finished (8 s) -> Waiting.
	Controla participantes (2..4), espectadores, reloj fijo (20 Hz) y snapshots (20 Hz reales).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))
local SimulacionPvP = require(script.Parent:WaitForChild("SimulacionPvP"))

local PartidaPvP = {}

local Estados = PvPConfig.Estados

export type ContextoPartida = {
	estado: string,
	inicioFase: number,
	tiempoFase: number,
	acumulador: number,
	acumuladorSnapshot: number,
	ultimoSnapshot: number,
	reloj: number,
	tiempoRecortado: number,
	pasosTotales: number,
	snapshotsEnviados: number,
	costoPasoMs: number,
	costoSnapMs: number,
	sim: SimulacionPvP.EstadoSim,
	conectados: { { userId: number, nombre: string } },
	esParticipante: { [number]: boolean },
	ganador: { userId: number, nombre: string, eliminaciones: number, porAbandono: boolean }?,
	clasificacion: { SimulacionPvP.EntradaClasificacion },
	motivoFin: string?,
}

local function crearContextoInicial(ahora: number): ContextoPartida
	return {
		estado = Estados.Waiting,
		inicioFase = ahora,
		tiempoFase = 0,
		acumulador = 0,
		acumuladorSnapshot = 0,
		ultimoSnapshot = 0,
		reloj = ahora,
		tiempoRecortado = 0,
		pasosTotales = 0,
		snapshotsEnviados = 0,
		costoPasoMs = 0,
		costoSnapMs = 0,
		sim = SimulacionPvP.crearEstado(),
		conectados = {},
		esParticipante = {},
		ganador = nil,
		clasificacion = {},
		motivoFin = nil,
	}
end

local function buscarIndiceConectado(ctx: ContextoPartida, userId: number): number?
	for i, j in ipairs(ctx.conectados) do
		if j.userId == userId then
			return i
		end
	end
	return nil
end

local function construirPayloadEstado(ctx: ContextoPartida): { [string]: any }
	local idsParticipantes = {}
	for uid in pairs(ctx.esParticipante) do
		table.insert(idsParticipantes, uid)
	end
	table.sort(idsParticipantes)

	local restante = 0
	if ctx.estado == Estados.Countdown then
		restante = math.max(0, math.ceil(PvPConfig.DuracionCuentaRegresiva - ctx.tiempoFase))
	elseif ctx.estado == Estados.Running then
		restante = math.max(0, math.ceil(PvPConfig.DuracionPartida - ctx.tiempoFase))
	elseif ctx.estado == Estados.Finished then
		restante = math.max(0, math.ceil(PvPConfig.DuracionFin - ctx.tiempoFase))
	end

	return {
		estado = ctx.estado,
		restante = restante,
		conectados = #ctx.conectados,
		minJugadores = PvPConfig.MinJugadores,
		maxJugadores = PvPConfig.MaxJugadores,
		participantes = idsParticipantes,
		ganador = ctx.ganador,
		clasificacion = ctx.clasificacion,
		motivo = ctx.motivoFin,
	}
end

local function iniciarCuentaRegresiva(ctx: ContextoPartida)
	local elegidos: { SimulacionPvP.JugadorInfo } = {}
	ctx.esParticipante = {}
	local limite = math.min(#ctx.conectados, PvPConfig.MaxJugadores)
	for i = 1, limite do
		local j = ctx.conectados[i]
		table.insert(elegidos, { userId = j.userId, nombre = j.nombre })
		ctx.esParticipante[j.userId] = true
	end

	SimulacionPvP.prepararParticipantes(ctx.sim, elegidos, ctx.reloj)
	ctx.estado = Estados.Countdown
	ctx.inicioFase = ctx.reloj
	ctx.tiempoFase = 0
	ctx.ganador = nil
	ctx.clasificacion = {}
	ctx.motivoFin = nil
end

local function finalizarRonda(ctx: ContextoPartida, motivo: string)
	ctx.clasificacion = SimulacionPvP.calcularClasificacion(ctx.sim)
	local primero = ctx.clasificacion[1]
	if primero then
		ctx.ganador = {
			userId = primero.userId,
			nombre = primero.nombre,
			eliminaciones = primero.eliminaciones,
			porAbandono = motivo == "abandono",
		}
	else
		ctx.ganador = nil
	end
	ctx.motivoFin = motivo
	ctx.estado = Estados.Finished
	ctx.inicioFase = ctx.reloj
	ctx.tiempoFase = 0
	ctx.acumulador = 0
	ctx.acumuladorSnapshot = 0
end

local function volverAEsperar(ctx: ContextoPartida)
	ctx.estado = Estados.Waiting
	ctx.inicioFase = ctx.reloj
	ctx.tiempoFase = 0
	ctx.acumulador = 0
	ctx.acumuladorSnapshot = 0
	ctx.sim = SimulacionPvP.crearEstado()
	ctx.esParticipante = {}
	ctx.ganador = nil
	ctx.clasificacion = {}
	ctx.motivoFin = nil
end

--[[
	Crea una instancia controlable de la máquina de estados PvP.
	Permite correrla conectada a Roblox o en pruebas unitarias sin dependencias externas.
]]
function PartidaPvP.crearControlador(
	enviarEstadoFn: ((Player?, { [string]: any }) -> ())?,
	enviarSnapshotFn: ((SimulacionPvP.Snapshot) -> ())?
)
	local ctx = crearContextoInicial(0)
	local estadoSucio = true
	local snapshotSucio = false

	local function emitirEstado(destino: Player?)
		if enviarEstadoFn then
			enviarEstadoFn(destino, construirPayloadEstado(ctx))
		end
	end

	local function emitirSnapshot(timestampFn: (() -> number)?)
		if not enviarSnapshotFn then
			return
		end
		local tIni = os.clock()
		local restante = if ctx.estado == Estados.Running
			then math.max(0, PvPConfig.DuracionPartida - ctx.tiempoFase)
			elseif ctx.estado == Estados.Countdown then PvPConfig.DuracionPartida
			else 0
		local tsSrv = if timestampFn then timestampFn() else Workspace:GetServerTimeNow()
		local snap = SimulacionPvP.construirSnapshot(ctx.sim, ctx.reloj, restante, tsSrv)
		enviarSnapshotFn(snap)
		ctx.snapshotsEnviados += 1
		ctx.costoSnapMs = ctx.costoSnapMs * 0.8 + (os.clock() - tIni) * 1000 * 0.2
	end

	local function prepararPracticaSolitaria()
		ctx.esParticipante = {}
		if #ctx.conectados == 1 then
			local j = ctx.conectados[1]
			ctx.esParticipante[j.userId] = true
			SimulacionPvP.prepararParticipantes(
				ctx.sim,
				{ { userId = j.userId, nombre = j.nombre } },
				ctx.reloj
			)
		else
			ctx.sim = SimulacionPvP.crearEstado()
		end
	end

	local api = {}

	function api.registrarJugador(userId: number, nombre: string, playerObj: Player?)
		if buscarIndiceConectado(ctx, userId) then
			return
		end
		table.insert(ctx.conectados, { userId = userId, nombre = nombre })

		if
			(ctx.estado == Estados.Waiting and #ctx.conectados >= PvPConfig.MinJugadores)
			or (ctx.estado == Estados.Countdown and #ctx.conectados <= PvPConfig.MaxJugadores)
		then
			iniciarCuentaRegresiva(ctx)
			estadoSucio = true
			snapshotSucio = true
		elseif ctx.estado == Estados.Waiting and #ctx.conectados == 1 then
			-- Con 1 solo jugador permanece en Waiting (sin iniciar ronda), pero con su bacteria activa
			prepararPracticaSolitaria()
			estadoSucio = true
			snapshotSucio = true
		else
			-- Entra como espectador hasta la próxima ronda
			if playerObj then
				emitirEstado(playerObj)
			else
				estadoSucio = true
			end
		end
	end

	function api.desconectarJugador(userId: number)
		local idx = buscarIndiceConectado(ctx, userId)
		if idx then
			table.remove(ctx.conectados, idx)
		end

		local eraParticipante = ctx.esParticipante[userId] == true
		ctx.esParticipante[userId] = nil

		if not eraParticipante then
			estadoSucio = true
			return
		end

		SimulacionPvP.removerParticipante(ctx.sim, userId)
		local activos = SimulacionPvP.contarParticipantes(ctx.sim)

		if ctx.estado == Estados.Countdown then
			if activos < PvPConfig.MinJugadores then
				volverAEsperar(ctx)
				if #ctx.conectados == 1 then
					prepararPracticaSolitaria()
				end
			end
			estadoSucio = true
			snapshotSucio = true
		elseif ctx.estado == Estados.Running then
			if activos == 1 then
				finalizarRonda(ctx, "abandono")
			elseif activos == 0 then
				finalizarRonda(ctx, "sin_jugadores")
			end
			estadoSucio = true
			snapshotSucio = true
		else
			estadoSucio = true
		end
	end

	function api.recibirEntrada(userId: number, seq: any, dx: any, dz: any): (boolean, string?)
		if ctx.estado ~= Estados.Running and ctx.estado ~= Estados.Waiting then
			return false, "fuera_de_ronda"
		end
		if not ctx.esParticipante[userId] then
			return false, "espectador"
		end
		return SimulacionPvP.recibirEntrada(ctx.sim, userId, seq, dx, dz, ctx.reloj)
	end

	function api.avanzarTiempo(dt: number, timestampFn: (() -> number)?)
		local dtReal = math.max(0, dt)
		local dtFase = math.min(dtReal, 0.5)
		local maxAcum = PvPConfig.PasoFijo * PvPConfig.MaxPasosPorFrame
		ctx.tiempoFase += dtFase

		local function ejecutarPasosFijos()
			local entradaDt =
				math.min(dtReal, PvPConfig.PasoFijo * (PvPConfig.MaxPasosPorFrame + 1))
			if dtReal > entradaDt then
				ctx.tiempoRecortado += dtReal - entradaDt
			end
			ctx.acumulador += entradaDt
			local pasos = 0
			while ctx.acumulador >= PvPConfig.PasoFijo and pasos < PvPConfig.MaxPasosPorFrame do
				ctx.acumulador -= PvPConfig.PasoFijo
				ctx.reloj += PvPConfig.PasoFijo
				pasos += 1
				ctx.pasosTotales += 1
				local tPaso = os.clock()
				SimulacionPvP.pasoFijo(ctx.sim, PvPConfig.PasoFijo, ctx.reloj)
				ctx.costoPasoMs = ctx.costoPasoMs * 0.8 + (os.clock() - tPaso) * 1000 * 0.2
			end
			if ctx.acumulador > maxAcum then
				ctx.tiempoRecortado += ctx.acumulador - maxAcum
				ctx.acumulador = maxAcum
			end
		end

		if ctx.estado == Estados.Waiting then
			if #ctx.conectados >= PvPConfig.MinJugadores then
				iniciarCuentaRegresiva(ctx)
				estadoSucio = true
				snapshotSucio = true
			elseif #ctx.conectados == 1 then
				if SimulacionPvP.contarParticipantes(ctx.sim) == 0 then
					prepararPracticaSolitaria()
					estadoSucio = true
					snapshotSucio = true
				end
				ejecutarPasosFijos()
			else
				ctx.reloj += dtFase
			end
		elseif ctx.estado == Estados.Countdown then
			ctx.reloj += dtFase
			if SimulacionPvP.contarParticipantes(ctx.sim) < PvPConfig.MinJugadores then
				volverAEsperar(ctx)
				if #ctx.conectados == 1 then
					prepararPracticaSolitaria()
				end
				estadoSucio = true
				snapshotSucio = true
			elseif ctx.tiempoFase >= PvPConfig.DuracionCuentaRegresiva then
				ctx.estado = Estados.Running
				ctx.inicioFase = ctx.reloj
				ctx.tiempoFase = 0
				ctx.acumulador = 0
				ctx.acumuladorSnapshot = 0
				estadoSucio = true
				snapshotSucio = true
			end
		elseif ctx.estado == Estados.Running then
			ejecutarPasosFijos()

			if ctx.tiempoFase >= PvPConfig.DuracionPartida then
				finalizarRonda(ctx, "tiempo")
				estadoSucio = true
				snapshotSucio = true
			end
		elseif ctx.estado == Estados.Finished then
			ctx.reloj += dtFase
			if ctx.tiempoFase >= PvPConfig.DuracionFin then
				volverAEsperar(ctx)
				if #ctx.conectados >= PvPConfig.MinJugadores then
					iniciarCuentaRegresiva(ctx)
				elseif #ctx.conectados == 1 then
					prepararPracticaSolitaria()
				end
				estadoSucio = true
				snapshotSucio = true
			end
		end

		if estadoSucio then
			estadoSucio = false
			emitirEstado(nil)
		end

		local hayPractica = (ctx.estado == Estados.Waiting and #ctx.conectados == 1)
		local intervaloSnap = PvPConfig.IntervaloSnapshot
		ctx.acumuladorSnapshot += dtFase
		if snapshotSucio then
			snapshotSucio = false
			ctx.acumuladorSnapshot = 0
			ctx.ultimoSnapshot = ctx.reloj
			emitirSnapshot(timestampFn)
		elseif
			(ctx.estado == Estados.Running or ctx.estado == Estados.Countdown or hayPractica)
			and ctx.acumuladorSnapshot >= intervaloSnap
		then
			ctx.acumuladorSnapshot -= intervaloSnap
			if ctx.acumuladorSnapshot >= intervaloSnap then
				ctx.acumuladorSnapshot %= intervaloSnap
			end
			ctx.ultimoSnapshot = ctx.reloj
			emitirSnapshot(timestampFn)
		end
	end

	function api.obtenerContexto(): ContextoPartida
		return ctx
	end

	function api.obtenerEstadoPayload(): { [string]: any }
		return construirPayloadEstado(ctx)
	end

	return api
end

local controladorActivo: any = nil
local conexiones: { RBXScriptConnection } = {}

--[[
	Inicia el servicio autoritativo PvP sobre la carpeta BacteriasRemotos.
]]
function PartidaPvP.iniciar(carpetaRemotos: Folder)
	if controladorActivo then
		return controladorActivo
	end

	local entradaRemoto = carpetaRemotos:WaitForChild(PvPConfig.Remotos.EntradaPvP) :: RemoteEvent
	local snapshotRemoto = carpetaRemotos:WaitForChild(PvPConfig.Remotos.SnapshotPvP) :: RemoteEvent
	local estadoRemoto = carpetaRemotos:WaitForChild(PvPConfig.Remotos.EstadoPvP) :: RemoteEvent

	local controlador = PartidaPvP.crearControlador(
		function(destino: Player?, payload: { [string]: any })
			if destino then
				estadoRemoto:FireClient(destino, payload)
			else
				estadoRemoto:FireAllClients(payload)
			end
		end,
		function(snapshot: SimulacionPvP.Snapshot)
			snapshotRemoto:FireAllClients(snapshot)
		end
	)

	controladorActivo = controlador

	table.insert(
		conexiones,
		entradaRemoto.OnServerEvent:Connect(function(player: Player, seq: any, dx: any, dz: any)
			controlador.recibirEntrada(player.UserId, seq, dx, dz)
		end)
	)

	table.insert(
		conexiones,
		Players.PlayerAdded:Connect(function(player: Player)
			controlador.registrarJugador(player.UserId, player.DisplayName, player)
		end)
	)

	table.insert(
		conexiones,
		Players.PlayerRemoving:Connect(function(player: Player)
			controlador.desconectarJugador(player.UserId)
		end)
	)

	for _, player in ipairs(Players:GetPlayers()) do
		controlador.registrarJugador(player.UserId, player.DisplayName, player)
	end

	table.insert(
		conexiones,
		RunService.Heartbeat:Connect(function(dt: number)
			controlador.avanzarTiempo(dt)
		end)
	)

	return controlador
end

function PartidaPvP.detener()
	for _, conn in ipairs(conexiones) do
		conn:Disconnect()
	end
	table.clear(conexiones)
	controladorActivo = nil
end

function PartidaPvP.obtenerEstado(): { [string]: any }?
	if controladorActivo then
		return controladorActivo.obtenerEstadoPayload()
	end
	return nil
end

return PartidaPvP
