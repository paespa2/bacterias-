--[[
	InterpoladorRemoto.luau
	Interpolación temporal real para bacterias remotas mediante buffer de snapshots,
	spline cúbico de Hermite (usando posición + velocidad del servidor) y extrapolación
	acotada ante micro-cortes de red. Reinicia el buffer al morir o reaparecer.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local CinematicaPvP = require(carpetaShared:WaitForChild("CinematicaPvP"))

local InterpoladorRemoto = {}

type Muestra = {
	st: number,
	x: number,
	z: number,
	vx: number,
	vz: number,
}

type PistaJugador = {
	muestras: { Muestra },
	vivo: boolean,
	ultimoModo: string,
}

local MAX_MUESTRAS = 16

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

function InterpoladorRemoto.crear()
	local pistas: { [number]: PistaJugador } = {}
	local relojSincronizado = false
	local offsetReloj = 0
	local ultimoSnapshotLocal = 0
	local ultimoEstadoGlobal = "Idle"

	local api = {}

	function api.registrarTiempoServidor(tiempoSrv: number)
		local ahoraLocal = os.clock()
		ultimoSnapshotLocal = ahoraLocal
		local medido = tiempoSrv - ahoraLocal
		if not relojSincronizado or math.abs(medido - offsetReloj) > 0.75 then
			offsetReloj = medido
			relojSincronizado = true
		else
			offsetReloj += (medido - offsetReloj) * 0.12
		end
	end

	function api.agregarMuestra(userId: number, st: number, s: any, acabaDeReaparecer: boolean)
		local pista = pistas[userId]
		if not pista then
			pista = {
				muestras = {},
				vivo = s.a == true,
				ultimoModo = "Buffer",
			}
			pistas[userId] = pista
		end

		local vx = s.vx or 0
		local vz = s.vz or 0
		local lista = pista.muestras

		if acabaDeReaparecer or (not s.a and pista.vivo) then
			table.clear(lista)
		elseif #lista > 0 then
			local ultima = lista[#lista]
			local dx = s.x - ultima.x
			local dz = s.z - ultima.z
			if dx * dx + dz * dz > 784 then
				-- Salto > 28 studs (reaparición o reset legítimo): limpiar cola
				table.clear(lista)
			elseif st <= ultima.st then
				-- Descartar muestras duplicadas o fuera de orden
				pista.vivo = s.a == true
				return
			end
		end

		pista.vivo = s.a == true
		table.insert(lista, {
			st = st,
			x = s.x,
			z = s.z,
			vx = vx,
			vz = vz,
		})
		if #lista > MAX_MUESTRAS then
			table.remove(lista, 1)
		end
	end

	function api.eliminar(userId: number)
		pistas[userId] = nil
	end

	function api.limpiar()
		table.clear(pistas)
		relojSincronizado = false
		ultimoEstadoGlobal = "Idle"
	end

	function api.muestrear(
		userId: number,
		ahoraLocal: number
	): (number, number, number, number, string)
		local pista = pistas[userId]
		if not pista or #pista.muestras == 0 then
			return 0, 0, 0, 0, "SinDatos"
		end

		local lista = pista.muestras
		local n = #lista
		if not relojSincronizado or n == 1 then
			local m = lista[n]
			pista.ultimoModo = "Unico"
			return m.x, m.z, m.vx, m.vz, "Unico"
		end

		local tRender = (ahoraLocal + offsetReloj) - PvPConfig.Movimiento.RetrasoInterpolacion

		-- Si tRender es anterior a la muestra más vieja disponible, anclar al inicio
		if tRender <= lista[1].st then
			local m = lista[1]
			pista.ultimoModo = "Inicio"
			ultimoEstadoGlobal = "Inicio"
			return m.x, m.z, m.vx, m.vz, "Inicio"
		end

		-- Buscar par de muestras [i, i+1] que encierren tRender
		for i = 1, n - 1 do
			local a = lista[i]
			local b = lista[i + 1]
			if tRender >= a.st and tRender <= b.st then
				local dt = b.st - a.st
				local u = if dt > 1e-5 then (tRender - a.st) / dt else 1
				local px, vx = evaluarHermite(a.x, a.vx, b.x, b.vx, dt, u)
				local pz, vz = evaluarHermite(a.z, a.vz, b.z, b.vz, dt, u)
				local cx, cz, cvx, cvz = CinematicaPvP.limitarEnArena(px, pz, vx, vz)
				pista.ultimoModo = "Hermite"
				ultimoEstadoGlobal = "Hermite"
				return cx, cz, cvx, cvz, "Hermite"
			end
		end

		-- Extrapolación acotada si faltaron snapshots brevemente
		local ult = lista[n]
		local dtExtrap = tRender - ult.st
		local maxEx = PvPConfig.Movimiento.MaxExtrapolacion
		if dtExtrap > 0 and dtExtrap <= maxEx then
			local atenuacion = 1 - (dtExtrap / maxEx) * 0.45
			local px = ult.x + ult.vx * dtExtrap * atenuacion
			local pz = ult.z + ult.vz * dtExtrap * atenuacion
			local cx, cz, cvx, cvz =
				CinematicaPvP.limitarEnArena(px, pz, ult.vx * atenuacion, ult.vz * atenuacion)
			pista.ultimoModo = "Extrap"
			ultimoEstadoGlobal = "Extrap"
			return cx, cz, cvx, cvz, "Extrap"
		end

		pista.ultimoModo = "Hold"
		ultimoEstadoGlobal = "Hold"
		return ult.x, ult.z, 0, 0, "Hold"
	end

	function api.obtenerEstadoResumen(): (string, number)
		local edadMs = if ultimoSnapshotLocal > 0
			then (os.clock() - ultimoSnapshotLocal) * 1000
			else 0
		return ultimoEstadoGlobal, edadMs
	end

	return api
end

return InterpoladorRemoto
