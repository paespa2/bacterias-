--[[
	PrediccionLocal.luau
	Implementa client-side prediction y server reconciliation para la bacteria local:
	- Estado predictivo separado del offset visual suavizado (nunca se acumula sin límite).
	- Paso fijo a 20 Hz idéntico al servidor mediante CinematicaPvP.
	- Manejo controlado de acumuladores ante caídas de FPS (> 200 ms) y saltos por respawn.
	- Cálculo de error p95 sobre ventana deslizante para el diagnóstico F3.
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
	errorP95: number,
	errorPico: number,
	stallsAcumulador: number,
	visX: number,
	visZ: number,
	authX: number,
	authZ: number,
	vx: number,
	vz: number,
}

local VENTANA_P95 = 120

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
	local ultimaRg = 1

	local seqConfirmada = 0
	local seqLocal = 0
	local acumulador = 0
	local buffer: { ComandoPendiente } = {}

	local errorUltimo = 0
	local errorPico = 0
	local errorP95 = 0
	local picoReiniciaEn = 0
	local stallsAcumulador = 0
	local historialErr: { number } = {}
	local idxHist = 0

	local function registrarError(err: number)
		errorUltimo = err
		idxHist = (idxHist % VENTANA_P95) + 1
		historialErr[idxHist] = err

		local copia = table.clone(historialErr)
		table.sort(copia)
		local n = #copia
		if n > 0 then
			local pos = math.max(1, math.ceil(n * 0.95))
			errorP95 = copia[pos]
		end

		local ahora = os.clock()
		if ahora >= picoReiniciaEn or err > errorPico then
			errorPico = err
			picoReiniciaEn = ahora + 2.5
		end
	end

	local function recomputarSubPaso(dx: number, dz: number): (number, number, number, number)
		local dtSub = math.min(acumulador, PvPConfig.PasoFijo)
		if dtSub <= 1e-5 then
			return predX, predZ, predVx, predVz
		end
		local enBio = CinematicaPvP.estaEnBiopelicula(predX, predZ)
		return CinematicaPvP.integrarPaso(predX, predZ, predVx, predVz, dx, dz, enBio, dtSub)
	end

	local function acotarOffsetVisual()
		local maxOff = PvPConfig.Movimiento.UmbralSnapReconciliacion
		local magSq = errVisX * errVisX + errVisZ * errVisZ
		if magSq > maxOff * maxOff then
			errVisX = 0
			errVisZ = 0
		end
	end

	local api = {}

	function api.reiniciar(x: number?, z: number?)
		table.clear(buffer)
		table.clear(historialErr)
		idxHist = 0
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
		errorP95 = 0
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

	function api.avanzarFrame(
		dt: number,
		dx: number,
		dz: number,
		puedeMoverse: boolean,
		emitirPasoFn: (number, number, boolean) -> (number?, number?, number?)
	): (number, number, number, number)
		if not inicializado then
			return 0, 0, 0, 0
		end

		local dirX = if puedeMoverse then dx else 0
		local dirZ = if puedeMoverse then dz else 0

		local paso = PvPConfig.PasoFijo
		local maxSim = paso * PvPConfig.MaxPasosPorFrame
		if dt > 0.20 then
			stallsAcumulador += 1
		end
		if dt > 0.50 then
			-- Recuperación controlada ante congelamiento extremo sin arrastrar deuda
			acumulador = 0
			predX = authX
			predZ = authZ
			predVx = authVx
			predVz = authVz
			frameX = authX
			frameZ = authZ
			frameVx = authVx
			frameVz = authVz
			table.clear(buffer)
			visX, visZ = CinematicaPvP.limitarEnArena(authX, authZ, 0, 0)
			return visX, visZ, frameVx, frameVz
		end

		local dtSeguro = math.clamp(dt, 0, maxSim)
		acumulador += dtSeguro

		local pasos = 0
		while acumulador >= paso and pasos < PvPConfig.MaxPasosPorFrame do
			acumulador -= paso
			pasos += 1

			local enMovimiento = (predVx * predVx + predVz * predVz) > 0.01
			local seq, dirUsadaX, dirUsadaZ
			if puedeMoverse then
				seq, dirUsadaX, dirUsadaZ = emitirPasoFn(dirX, dirZ, enMovimiento)
			end
			local ux = if dirUsadaX ~= nil then dirUsadaX else dirX
			local uz = if dirUsadaZ ~= nil then dirUsadaZ else dirZ
			ultimaDirX = ux
			ultimaDirZ = uz

			if seq then
				seqLocal = seq
				table.insert(buffer, {
					seq = seq,
					dx = ux,
					dz = uz,
					dt = paso,
				})
				if #buffer > 64 then
					table.remove(buffer, 1)
				end
			end

			local enBio = CinematicaPvP.estaEnBiopelicula(predX, predZ)
			predX, predZ, predVx, predVz =
				CinematicaPvP.integrarPaso(predX, predZ, predVx, predVz, ux, uz, enBio, paso)
		end

		if acumulador > paso * 2 then
			acumulador = paso * 2
			stallsAcumulador += 1
		end

		frameX, frameZ, frameVx, frameVz = recomputarSubPaso(ultimaDirX, ultimaDirZ)

		local decaimiento = math.exp(-PvPConfig.Movimiento.SuavizadoErrorVisual * dtSeguro)
		errVisX *= decaimiento
		errVisZ *= decaimiento
		if math.abs(errVisX) < 1e-4 then
			errVisX = 0
		end
		if math.abs(errVisZ) < 1e-4 then
			errVisZ = 0
		end
		acotarOffsetVisual()

		visX, visZ = CinematicaPvP.limitarEnArena(frameX + errVisX, frameZ + errVisZ, 0, 0)
		return visX, visZ, frameVx, frameVz
	end

	function api.reconciliarSnapshot(s: any, acabaDeReaparecer: boolean)
		authX = s.x
		authZ = s.z
		authVx = s.vx or 0
		authVz = s.vz or 0
		local seqSrv = s.seq or 0
		if seqSrv >= seqConfirmada or seqConfirmada == 0 then
			seqConfirmada = seqSrv
		end

		local rgSrv = s.rg or ultimaRg
		local cambioSpawn = (rgSrv ~= ultimaRg)
		ultimaRg = rgSrv

		if not inicializado or not s.a or acabaDeReaparecer or cambioSpawn then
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

		-- Descartar entradas ya confirmadas por el servidor
		local restantes: { ComandoPendiente } = {}
		for _, cmd in ipairs(buffer) do
			if cmd.seq > seqConfirmada then
				table.insert(restantes, cmd)
			end
		end
		buffer = restantes

		-- Re-simular sobre la base autoritativa únicamente las entradas pendientes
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
		registrarError(math.sqrt(dxPred * dxPred + dzPred * dzPred))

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
			acotarOffsetVisual()
			visX, visZ = CinematicaPvP.limitarEnArena(frameX + errVisX, frameZ + errVisZ, 0, 0)
		end
	end

	function api.obtenerTelemetria(): Telemetria
		return {
			seqLocal = seqLocal,
			seqConfirmada = seqConfirmada,
			pendientes = #buffer,
			errorUltimo = errorUltimo,
			errorP95 = errorP95,
			errorPico = errorPico,
			stallsAcumulador = stallsAcumulador,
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
