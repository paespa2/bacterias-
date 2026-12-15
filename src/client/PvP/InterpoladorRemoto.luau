--[[
	InterpoladorRemoto.luau
	Interpolación temporal para bacterias remotas sincronizada con `Workspace:GetServerTimeNow()`:
	- Misma referencia temporal entre servidor y cliente (sin estimar offsets con `os.clock()`).
	- Buffer cronológico por UserId que rechaza duplicados/antiguos y reinicia al morir/reaparecer.
	- Retraso adaptativo suavizado según intervalo, jitter y tasa de extrapolaciones.
	- Spline cúbico de Hermite con respaldo lineal automático ante giros bruscos o gaps grandes.
	- Extrapolación acotada con atenuación de velocidad y límite estricto dentro de la arena.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local CinematicaPvP = require(carpetaShared:WaitForChild("CinematicaPvP"))

local InterpoladorRemoto = {}

type Muestra = {
	ts: number,
	st: number,
	x: number,
	z: number,
	vx: number,
	vz: number,
}

type PistaJugador = {
	muestras: { Muestra },
	vivo: boolean,
	rg: number,
	ultimoModo: string,
	ultimoExtrapMs: number,
	rechazadas: number,
	reinicios: number,
	ultimoSaltoX: number?,
	ultimoSaltoZ: number?,
}

export type TelemetriaRemoto = {
	userId: number,
	profundidad: number,
	modo: string,
	tRender: number,
	edadMuestraMs: number,
	extrapMs: number,
	rechazadas: number,
	reinicios: number,
	retrasoMs: number,
	intervaloMs: number,
	jitterMs: number,
	edadSnapMs: number,
	pctHermite: number,
	pctLineal: number,
	pctExtrap: number,
	pctHold: number,
	saltosPorSeg: number,
}

local MAX_MUESTRAS = 20

local function evaluarHermite(
	p0: number,
	m0: number,
	p1: number,
	m1: number,
	dt: number,
	t: number
): (number, number)
	local t2 = t * t
	local t3 = t2 * t
	local h00 = 2 * t3 - 3 * t2 + 1
	local h10 = t3 - 2 * t2 + t
	local h01 = -2 * t3 + 3 * t2
	local h11 = t3 - t2
	local pos = h00 * p0 + h10 * (m0 * dt) + h01 * p1 + h11 * (m1 * dt)

	local invDt = if dt > 1e-5 then 1 / dt else 0
	local dh00 = 6 * t2 - 6 * t
	local dh10 = 3 * t2 - 4 * t + 1
	local dh01 = -6 * t2 + 6 * t
	local dh11 = 3 * t2 - 2 * t
	local vel = (dh00 * p0 + dh01 * p1) * invDt + dh10 * m0 + dh11 * m1
	return pos, vel
end

local function debeUsarLineal(a: Muestra, b: Muestra, dt: number): boolean
	if dt <= 1e-4 or dt > 0.30 then
		return true
	end
	local dot = a.vx * b.vx + a.vz * b.vz
	if dot < -12 then
		return true
	end
	local hMidX = evaluarHermite(a.x, a.vx, b.x, b.vx, dt, 0.5)
	local hMidZ = evaluarHermite(a.z, a.vz, b.z, b.vz, dt, 0.5)
	local linMidX = (a.x + b.x) * 0.5
	local linMidZ = (a.z + b.z) * 0.5
	local dx = hMidX - linMidX
	local dz = hMidZ - linMidZ
	return (dx * dx + dz * dz) > 1.21
end

function InterpoladorRemoto.crear(relojServidorFn: (() -> number)?)
	local obtenerRelojServidor = relojServidorFn
		or function(): number
			return Workspace:GetServerTimeNow()
		end

	local cfg = PvPConfig.Movimiento
	local pistas: { [number]: PistaJugador } = {}
	local ultimoTsSnapshot = 0
	local ultimaLlegadaLocal = 0
	local ultimoEstadoGlobal = "Idle"

	-- Métricas adaptativas sobre ventana de snapshots
	local retrasoActual = cfg.RetrasoInterpolacionInicial
	local retrasoObjetivo = cfg.RetrasoInterpolacionInicial
	local intervaloMedio = PvPConfig.IntervaloSnapshot
	local edadLlegadaMedia = 0.025
	local jitterMedio = 0
	local extrapRecientes = 0
	local muestrasVentana = 0
	local tardiasRecientes = 0
	local ultimoTRender = -math.huge

	-- Contadores de modo y saltos para diagnóstico
	local framesTotales = 0
	local framesHermite = 0
	local framesLineal = 0
	local framesExtrap = 0
	local framesHold = 0
	local ventanaSaltosInicio = os.clock()
	local saltosEnVentana = 0
	local saltosPorSeg = 0

	local function actualizarObjetivoRetraso()
		local ratioExtrap = if muestrasVentana > 4 then extrapRecientes / muestrasVentana else 0
		local extraExtrap = math.min(0.06, ratioExtrap * 0.12)
		local extraTardia = math.min(0.03, tardiasRecientes * 0.008)
		local base = edadLlegadaMedia + math.max(intervaloMedio * 1.35, 0.060)
		local calc = base + jitterMedio * 2.2 + extraExtrap + extraTardia
		retrasoObjetivo = math.clamp(calc, cfg.RetrasoInterpolacionMin, cfg.RetrasoInterpolacionMax)
	end

	local function reiniciarEstadisticas()
		ultimoTsSnapshot = 0
		ultimaLlegadaLocal = 0
		ultimoEstadoGlobal = "Idle"
		retrasoActual = cfg.RetrasoInterpolacionInicial
		retrasoObjetivo = cfg.RetrasoInterpolacionInicial
		intervaloMedio = PvPConfig.IntervaloSnapshot
		edadLlegadaMedia = 0.025
		jitterMedio = 0
		extrapRecientes = 0
		muestrasVentana = 0
		tardiasRecientes = 0
		ultimoTRender = -math.huge
		framesTotales = 0
		framesHermite = 0
		framesLineal = 0
		framesExtrap = 0
		framesHold = 0
		saltosEnVentana = 0
		saltosPorSeg = 0
	end

	local api = {}

	function api.registrarTiempoServidor(tsServidor: number)
		local ahoraSrv = obtenerRelojServidor()
		local edadLlegada = math.clamp(ahoraSrv - tsServidor, 0, 0.25)
		edadLlegadaMedia = if muestrasVentana == 0
			then edadLlegada
			else edadLlegadaMedia + (edadLlegada - edadLlegadaMedia) * 0.16

		if ultimaLlegadaLocal > 0 then
			local dtLlegada = ahoraSrv - ultimaLlegadaLocal
			if dtLlegada > 0.001 and dtLlegada < 1.0 then
				local diff = math.abs(dtLlegada - intervaloMedio)
				intervaloMedio += (dtLlegada - intervaloMedio) * 0.14
				jitterMedio += (diff - jitterMedio) * 0.18
			end
		end
		ultimaLlegadaLocal = ahoraSrv

		if tsServidor > ultimoTsSnapshot then
			ultimoTsSnapshot = tsServidor
		else
			tardiasRecientes += 1
		end
		muestrasVentana = math.min(24, muestrasVentana + 1)
		if muestrasVentana >= 24 then
			extrapRecientes *= 0.85
			tardiasRecientes *= 0.85
		end
		actualizarObjetivoRetraso()
	end

	function api.agregarMuestra(
		userId: number,
		tsServidor: number,
		stLogico: number,
		s: any,
		acabaDeReaparecer: boolean
	)
		local pista = pistas[userId]
		if not pista then
			pista = {
				muestras = {},
				vivo = s.a ~= false,
				rg = s.rg or 1,
				ultimoModo = "Buffer",
				ultimoExtrapMs = 0,
				rechazadas = 0,
				reinicios = 0,
			}
			pistas[userId] = pista
		end

		local lista = pista.muestras
		local rgActual = s.rg or pista.rg
		local vivoAhora = (s.a ~= false)
		local saltoReinicia = acabaDeReaparecer
			or (not vivoAhora and pista.vivo)
			or (rgActual ~= pista.rg)

		if not saltoReinicia and #lista > 0 then
			local ultima = lista[#lista]
			local dx = s.x - ultima.x
			local dz = s.z - ultima.z
			if dx * dx + dz * dz > 784 then
				saltoReinicia = true
			end
		end

		if saltoReinicia then
			table.clear(lista)
			pista.reinicios += 1
			pista.rg = rgActual
			pista.vivo = vivoAhora
			pista.ultimoExtrapMs = 0
			table.insert(lista, {
				ts = tsServidor,
				st = stLogico,
				x = s.x,
				z = s.z,
				vx = s.vx or 0,
				vz = s.vz or 0,
			})
			return
		end

		pista.vivo = vivoAhora
		pista.rg = rgActual

		if #lista > 0 then
			-- Rechazar muestras demasiado viejas respecto al inicio del buffer o ya renderizadas
			if
				(ultimoTRender > -1e8 and tsServidor <= ultimoTRender)
				or tsServidor < lista[1].ts - 1e-4
			then
				pista.rechazadas += 1
				return
			end
			-- Rechazar duplicados e insertar en orden cronológico real
			for i = #lista, 1, -1 do
				local diff = tsServidor - lista[i].ts
				if math.abs(diff) <= 5e-4 then
					pista.rechazadas += 1
					return
				elseif diff > 5e-4 then
					table.insert(lista, i + 1, {
						ts = tsServidor,
						st = stLogico,
						x = s.x,
						z = s.z,
						vx = s.vx or 0,
						vz = s.vz or 0,
					})
					if #lista > MAX_MUESTRAS then
						table.remove(lista, 1)
					end
					return
				end
			end
		end

		table.insert(lista, {
			ts = tsServidor,
			st = stLogico,
			x = s.x,
			z = s.z,
			vx = s.vx or 0,
			vz = s.vz or 0,
		})
	end

	function api.eliminar(userId: number)
		pistas[userId] = nil
	end

	function api.limpiar()
		table.clear(pistas)
		reiniciarEstadisticas()
	end

	function api.muestrear(
		userId: number,
		dtFrame: number?
	): (number, number, number, number, string)
		local pista = pistas[userId]
		if not pista or #pista.muestras == 0 then
			return 0, 0, 0, 0, "SinDatos"
		end

		local dtSeg = math.clamp(dtFrame or (1 / 60), 0.0005, 0.1)
		local omega = if retrasoObjetivo > retrasoActual then 3.0 else 0.85
		retrasoActual += (retrasoObjetivo - retrasoActual) * (1 - math.exp(-omega * dtSeg))

		local ahoraSrv = obtenerRelojServidor()
		local tRender = ahoraSrv - retrasoActual
		if ultimoTRender > -1e8 and tRender < ultimoTRender then
			-- Mantener monotonía estricta de tRender al reducirse el retraso adaptativo
			tRender = ultimoTRender
		end
		ultimoTRender = tRender

		local ahoraClk = os.clock()
		if ahoraClk - ventanaSaltosInicio >= 1 then
			saltosPorSeg = saltosEnVentana / (ahoraClk - ventanaSaltosInicio)
			saltosEnVentana = 0
			ventanaSaltosInicio = ahoraClk
		end

		local lista = pista.muestras
		local n = #lista

		local function registrarSalida(px: number, pz: number, mode: string)
			if
				pista.ultimoSaltoX
				and pista.ultimoSaltoZ
				and mode ~= "Unico"
				and mode ~= "Inicio"
			then
				local sx = px - pista.ultimoSaltoX
				local sz = pz - pista.ultimoSaltoZ
				if sx * sx + sz * sz > 16 then
					saltosEnVentana += 1
				end
			end
			pista.ultimoSaltoX = px
			pista.ultimoSaltoZ = pz
			pista.ultimoModo = mode
			ultimoEstadoGlobal = mode
			framesTotales += 1
			if mode == "Hermite" then
				framesHermite += 1
			elseif mode == "Lineal" then
				framesLineal += 1
			elseif mode == "Extrap" then
				framesExtrap += 1
			elseif mode == "Hold" then
				framesHold += 1
			end
		end

		if n == 1 then
			local m = lista[1]
			pista.ultimoExtrapMs = 0
			registrarSalida(m.x, m.z, "Unico")
			return m.x, m.z, m.vx, m.vz, "Unico"
		end

		-- Descartar muestras pasadas obsoletas conservando el par activo
		while #lista > 2 and lista[2].ts <= tRender do
			table.remove(lista, 1)
		end
		n = #lista

		if tRender <= lista[1].ts then
			local m = lista[1]
			pista.ultimoExtrapMs = 0
			registrarSalida(m.x, m.z, "Inicio")
			return m.x, m.z, m.vx, m.vz, "Inicio"
		end

		for i = 1, n - 1 do
			local a = lista[i]
			local b = lista[i + 1]
			if tRender >= a.ts and tRender <= b.ts then
				local dt = b.ts - a.ts
				local u = if dt > 1e-5 then (tRender - a.ts) / dt else 1
				pista.ultimoExtrapMs = 0
				if debeUsarLineal(a, b, dt) then
					local px = a.x + (b.x - a.x) * u
					local pz = a.z + (b.z - a.z) * u
					local vx = (b.x - a.x) / math.max(1e-3, dt)
					local vz = (b.z - a.z) / math.max(1e-3, dt)
					local cx, cz, cvx, cvz = CinematicaPvP.limitarEnArena(px, pz, vx, vz)
					registrarSalida(cx, cz, "Lineal")
					return cx, cz, cvx, cvz, "Lineal"
				else
					local px, vx = evaluarHermite(a.x, a.vx, b.x, b.vx, dt, u)
					local pz, vz = evaluarHermite(a.z, a.vz, b.z, b.vz, dt, u)
					local cx, cz, cvx, cvz = CinematicaPvP.limitarEnArena(px, pz, vx, vz)
					registrarSalida(cx, cz, "Hermite")
					return cx, cz, cvx, cvz, "Hermite"
				end
			end
		end

		-- Extrapolación acotada con atenuación de velocidad cuando aún no llega el próximo snapshot
		local ult = lista[n]
		local dtExtrap = tRender - ult.ts
		local maxEx = cfg.MaxExtrapolacion
		if dtExtrap > 0 and dtExtrap <= maxEx then
			extrapRecientes += 1
			local frac = dtExtrap / maxEx
			local escPos = 1 - 0.5 * frac
			local escVel = math.max(0, 1 - frac)
			local px = ult.x + ult.vx * dtExtrap * escPos
			local pz = ult.z + ult.vz * dtExtrap * escPos
			local cx, cz, cvx, cvz =
				CinematicaPvP.limitarEnArena(px, pz, ult.vx * escVel, ult.vz * escVel)
			pista.ultimoExtrapMs = dtExtrap * 1000
			registrarSalida(cx, cz, "Extrap")
			return cx, cz, cvx, cvz, "Extrap"
		end

		pista.ultimoExtrapMs = maxEx * 1000
		registrarSalida(ult.x, ult.z, "Hold")
		return ult.x, ult.z, 0, 0, "Hold"
	end

	function api.obtenerEstadoResumen(): (string, number, number)
		local edadMs = if ultimoTsSnapshot > 0
			then math.max(0, (obtenerRelojServidor() - ultimoTsSnapshot) * 1000)
			else 0
		return ultimoEstadoGlobal, edadMs, retrasoActual * 1000
	end

	function api.obtenerTelemetriaRemota(): TelemetriaRemoto
		local ahoraSrv = obtenerRelojServidor()
		local mejorUid = 0
		local mejorPista: PistaJugador? = nil
		for uid, p in pairs(pistas) do
			if not mejorPista or uid < mejorUid then
				mejorUid = uid
				mejorPista = p
			end
		end

		local tot = math.max(1, framesTotales)
		local edadSnapMs = if ultimoTsSnapshot > 0
			then math.max(0, (ahoraSrv - ultimoTsSnapshot) * 1000)
			else 0
		local edadMuestraMs = 0
		if mejorPista and #mejorPista.muestras > 0 then
			local ult = mejorPista.muestras[#mejorPista.muestras]
			edadMuestraMs = math.max(0, (ahoraSrv - ult.ts) * 1000)
		end

		return {
			userId = mejorUid,
			profundidad = if mejorPista then #mejorPista.muestras else 0,
			modo = if mejorPista then mejorPista.ultimoModo else "SinRemoto",
			tRender = if ultimoTRender > -1e8 then ultimoTRender else ahoraSrv - retrasoActual,
			edadMuestraMs = edadMuestraMs,
			extrapMs = if mejorPista then mejorPista.ultimoExtrapMs else 0,
			rechazadas = if mejorPista then mejorPista.rechazadas else 0,
			reinicios = if mejorPista then mejorPista.reinicios else 0,
			retrasoMs = retrasoActual * 1000,
			intervaloMs = intervaloMedio * 1000,
			jitterMs = jitterMedio * 1000,
			edadSnapMs = edadSnapMs,
			pctHermite = (framesHermite / tot) * 100,
			pctLineal = (framesLineal / tot) * 100,
			pctExtrap = (framesExtrap / tot) * 100,
			pctHold = (framesHold / tot) * 100,
			saltosPorSeg = saltosPorSeg,
		}
	end

	return api
end

return InterpoladorRemoto
