--[[
	PrediccionLocal.luau
	Implementa client-side prediction y server reconciliation para la bacteria local:
	- Paso fijo a 20 Hz con CinematicaPvP (idéntico al servidor, incluyendo biopelícula).
	- Buffer de entradas pendientes indexado por número de secuencia.
	- Al llegar SnapshotPvP, re-simula sobre el estado autoritativo las entradas aún no
	  confirmadas y amortigua diferencias menores sin teletransportar al jugador.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local CinematicaPvP = require(carpetaShared:WaitForChild("CinematicaPvP"))

local PrediccionLocal = {}

export type ComandoPendiente = {
	seq: number,
	dx: number,
	dz: number,
	dt: number,
}

export type Telemetria = {
	seqLocal: number,
	seqConfirmada: number,
	pendientes: number,
	errorUltimo: number,
	errorPico: number,
	visX: number,
	visZ: number,
	authX: number,
	authZ: number,
	vx: number,
	vz: number,
}

function PrediccionLocal.crear()
	local inicializado = false
	local authX, authZ = 0, 0
	local authVx, authVz = 0, 0
	local predX, predZ = 0, 0
	local predVx, predVz = 0, 0
	local frameX, frameZ = 0, 0
	local frameVx, frameVz = 0, 0
	local visX, visZ = 0, 0
	local errVisX, errVisZ = 0, 0
	local ultimaDirX, ultimaDirZ = 0, 0

	local seqConfirmada = 0
	local seqLocal = 0
	local acumulador = 0
	local buffer: { ComandoPendiente } = {}

	local errorUltimo = 0
	local errorPico = 0
	local picoReiniciaEn = 0

	local function recomputarSubPaso(dx: number, dz: number): (number, number, number, number)
		if acumulador <= 1e-5 then
			return predX, predZ, predVx, predVz
		end
		local enBio = CinematicaPvP.estaEnBiopelicula(predX, predZ)
		return CinematicaPvP.integrarPaso(predX, predZ, predVx, predVz, dx, dz, enBio, acumulador)
	end

	local api = {}

	function api.reiniciar(x: number?, z: number?)
		table.clear(buffer)
		acumulador = 0
		errVisX = 0
		errVisZ = 0
		ultimaDirX = 0
		ultimaDirZ = 0
		predVx = 0
		predVz = 0
		frameVx = 0
		frameVz = 0
		authVx = 0
		authVz = 0
		errorUltimo = 0
		errorPico = 0
		if x and z then
			inicializado = true
			authX, authZ = x, z
			predX, predZ = x, z
			frameX, frameZ = x, z
			visX, visZ = x, z
		else
			inicializado = false
		end
	end

	--[[
		Avanza la predicción local del jugador en cada frame de renderizado.
		`emitirPasoFn(dx, dz, enMovimiento)` se invoca una vez por cada paso fijo de 0.05 s.
	]]
	function api.avanzarFrame(
		dt: number,
		dx: number,
		dz: number,
		puedeMoverse: boolean,
		emitirPasoFn: (number, number, boolean) -> number?
	): (number, number, number, number)
		if not inicializado then
			return 0, 0, 0, 0
		end

		local dirX = if puedeMoverse then dx else 0
		local dirZ = if puedeMoverse then dz else 0
		ultimaDirX = dirX
		ultimaDirZ = dirZ

		local dtSeguro = math.clamp(dt, 0, PvPConfig.PasoFijo * PvPConfig.MaxPasosPorFrame)
		acumulador += dtSeguro

		local paso = PvPConfig.PasoFijo
		local pasos = 0
		while acumulador >= paso and pasos < PvPConfig.MaxPasosPorFrame do
			acumulador -= paso
			pasos += 1

			local enMovimiento = (predVx * predVx + predVz * predVz) > 0.01
			local seq = if puedeMoverse then emitirPasoFn(dirX, dirZ, enMovimiento) else nil
			if seq then
				seqLocal = seq
				table.insert(buffer, {
					seq = seq,
					dx = dirX,
					dz = dirZ,
					dt = paso,
				})
				if #buffer > 64 then
					table.remove(buffer, 1)
				end
			end

			local enBio = CinematicaPvP.estaEnBiopelicula(predX, predZ)
			predX, predZ, predVx, predVz =
				CinematicaPvP.integrarPaso(predX, predZ, predVx, predVz, dirX, dirZ, enBio, paso)
		end

		frameX, frameZ, frameVx, frameVz = recomputarSubPaso(dirX, dirZ)

		local decaimiento = math.exp(-PvPConfig.Movimiento.SuavizadoErrorVisual * dtSeguro)
		errVisX *= decaimiento
		errVisZ *= decaimiento
		if math.abs(errVisX) < 1e-4 then
			errVisX = 0
		end
		if math.abs(errVisZ) < 1e-4 then
			errVisZ = 0
		end

		visX, visZ = CinematicaPvP.limitarEnArena(frameX + errVisX, frameZ + errVisZ, 0, 0)
		return visX, visZ, frameVx, frameVz
	end

	--[[
		Reconcilia la predicción local con el último estado autoritativo recibido.
		Descarta entradas <= s.seq y re-simula únicamente las entradas posteriores pendientes.
	]]
	function api.reconciliarSnapshot(s: any, acabaDeReaparecer: boolean)
		authX = s.x
		authZ = s.z
		authVx = s.vx or 0
		authVz = s.vz or 0
		local seqSrv = s.seq or 0
		if seqSrv >= seqConfirmada or seqConfirmada == 0 then
			seqConfirmada = seqSrv
		end

		if not inicializado or not s.a or acabaDeReaparecer then
			api.reiniciar(authX, authZ)
			predVx = authVx
			predVz = authVz
			frameVx = authVx
			frameVz = authVz
			return
		end

		local visAntesX = visX
		local visAntesZ = visZ
		local predAntesX = frameX
		local predAntesZ = frameZ

		-- Descartar entradas ya procesadas por el servidor
		local restantes: { ComandoPendiente } = {}
		for _, cmd in ipairs(buffer) do
			if cmd.seq > seqConfirmada then
				table.insert(restantes, cmd)
			end
		end
		buffer = restantes

		-- Re-simular desde el estado autoritativo reproduciendo los comandos pendientes
		predX = authX
		predZ = authZ
		predVx = authVx
		predVz = authVz

		for _, cmd in ipairs(buffer) do
			local enBio = CinematicaPvP.estaEnBiopelicula(predX, predZ)
			predX, predZ, predVx, predVz = CinematicaPvP.integrarPaso(
				predX,
				predZ,
				predVx,
				predVz,
				cmd.dx,
				cmd.dz,
				enBio,
				cmd.dt
			)
		end

		frameX, frameZ, frameVx, frameVz = recomputarSubPaso(ultimaDirX, ultimaDirZ)

		local dxPred = predAntesX - frameX
		local dzPred = predAntesZ - frameZ
		errorUltimo = math.sqrt(dxPred * dxPred + dzPred * dzPred)
		local ahora = os.clock()
		if ahora >= picoReiniciaEn or errorUltimo > errorPico then
			errorPico = errorUltimo
			picoReiniciaEn = ahora + 2.0
		end

		-- Compensación visual suave: evita saltos repentinos salvo divergencia extrema
		local diffVisX = visAntesX - frameX
		local diffVisZ = visAntesZ - frameZ
		local umbral = PvPConfig.Movimiento.UmbralSnapReconciliacion
		if diffVisX * diffVisX + diffVisZ * diffVisZ > umbral * umbral then
			errVisX = 0
			errVisZ = 0
			visX = frameX
			visZ = frameZ
		else
			errVisX = diffVisX
			errVisZ = diffVisZ
			visX, visZ = CinematicaPvP.limitarEnArena(frameX + errVisX, frameZ + errVisZ, 0, 0)
		end
	end

	function api.obtenerTelemetria(): Telemetria
		return {
			seqLocal = seqLocal,
			seqConfirmada = seqConfirmada,
			pendientes = #buffer,
			errorUltimo = errorUltimo,
			errorPico = errorPico,
			visX = visX,
			visZ = visZ,
			authX = authX,
			authZ = authZ,
			vx = frameVx,
			vz = frameVz,
		}
	end

	return api
end

return PrediccionLocal
