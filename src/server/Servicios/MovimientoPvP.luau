--[[
	MovimientoPvP.luau
	Validación de entradas secuenciales (seq, dx, dz) y simulación autoritativa de
	movimiento X-Z usando CinematicaPvP (aceleración, desaceleración y fricción lateral).
	El servidor nunca acepta coordenadas ni velocidades calculadas por el cliente.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local CinematicaPvP = require(carpetaShared:WaitForChild("CinematicaPvP"))

local MovimientoPvP = {}

export type Participante = {
	userId: number,
	nombre: string,
	colorIdx: number,
	x: number,
	z: number,
	vx: number,
	vz: number,
	dirX: number,
	dirZ: number,
	dirActualX: number,
	dirActualZ: number,
	ultimaSecuenciaRecibida: number,
	ultimaSecuenciaProcesada: number,
	generacionSpawn: number,
	vida: number,
	vidaMax: number,
	vivo: boolean,
	eliminaciones: number,
	muertes: number,
	protegidoHasta: number,
	reapareceEn: number?,
	ultimoDisparo: number,
	ultimaEntrada: number,
	ventanaInicio: number,
	entradasEnVentana: number,
	buffAtaqueHasta: number,
	enBiopelicula: boolean,
	enToxina: boolean,
	danoToxicoActivo: boolean,
	tiempoEnToxina: number,
	ultimaCuracionEn: number,
}

local function esNumeroFinito(v: any): boolean
	return type(v) == "number" and v == v and math.abs(v) ~= math.huge
end

--[[
	Valida un paquete secuencial (seq, dx, dz) enviado por el cliente.
	Rechaza secuencias duplicadas/antiguas, NaN/Inf, magnitudes excesivas y exceso de tasa.
	Devuelve (aceptado, motivoRechazo).
]]
function MovimientoPvP.validarEntrada(
	p: Participante,
	seq: any,
	dx: any,
	dz: any,
	ahora: number
): (boolean, string?)
	if ahora - p.ventanaInicio >= 1 then
		p.ventanaInicio = ahora
		p.entradasEnVentana = 0
	end
	p.entradasEnVentana += 1
	if p.entradasEnVentana > PvPConfig.MaxEntradasPorSegundo then
		return false, "frecuencia_excesiva"
	end

	if not esNumeroFinito(seq) then
		return false, "secuencia_invalida"
	end
	local sNum = seq :: number
	if sNum ~= math.floor(sNum) or sNum < 1 or sNum > 1e9 then
		return false, "secuencia_invalida"
	end
	if p.ultimaSecuenciaRecibida > 0 then
		if sNum <= p.ultimaSecuenciaRecibida then
			return false, "secuencia_antigua"
		end
		if sNum > p.ultimaSecuenciaRecibida + 600 then
			return false, "secuencia_invalida"
		end
	end

	if not esNumeroFinito(dx) or not esNumeroFinito(dz) then
		return false, "valor_invalido"
	end

	local vx = dx :: number
	local vz = dz :: number
	if math.abs(vx) > 1.5 or math.abs(vz) > 1.5 then
		return false, "magnitud_excesiva"
	end

	local mag = math.sqrt(vx * vx + vz * vz)
	if mag > 1.5 then
		return false, "magnitud_excesiva"
	end

	if mag < 0.05 then
		p.dirX = 0
		p.dirZ = 0
	elseif mag > 1 then
		p.dirX = vx / mag
		p.dirZ = vz / mag
	else
		p.dirX = vx
		p.dirZ = vz
	end

	p.ultimaSecuenciaRecibida = sNum
	p.ultimaEntrada = ahora
	return true, nil
end

--[[
	Limita una posición (x, z) dentro del radio útil de la placa de Petri.
]]
function MovimientoPvP.limitarEnArena(x: number, z: number): (number, number)
	local px, pz = CinematicaPvP.limitarEnArena(x, z, 0, 0)
	return px, pz
end

--[[
	Avanza la cinemática de los participantes con paso fijo del servidor.
	Si el cliente deja de enviar entradas durante TimeoutEntrada, la intención pasa a (0,0)
	y la bacteria desacelera progresivamente según PvPConfig.Movimiento.Desaceleracion.
]]
function MovimientoPvP.avanzar(participantes: { [number]: Participante }, dt: number, ahora: number)
	for _, p in pairs(participantes) do
		if p.vivo then
			if ahora - p.ultimaEntrada > PvPConfig.TimeoutEntrada then
				p.dirX = 0
				p.dirZ = 0
			end
			p.x, p.z, p.vx, p.vz = CinematicaPvP.integrarPaso(
				p.x,
				p.z,
				p.vx,
				p.vz,
				p.dirX,
				p.dirZ,
				p.enBiopelicula,
				dt
			)
			local rapidez = math.sqrt(p.vx * p.vx + p.vz * p.vz)
			if rapidez > 0.25 then
				p.dirActualX = p.vx / rapidez
				p.dirActualZ = p.vz / rapidez
			end
		else
			p.dirX = 0
			p.dirZ = 0
			p.vx = 0
			p.vz = 0
		end
		p.ultimaSecuenciaProcesada = p.ultimaSecuenciaRecibida
	end
end

--[[
	Elige una posición de reaparición válida dentro de la arena maximizando la distancia
	al enemigo vivo más cercano y evitando zonas peligrosas si se proporciona filtro.
]]
function MovimientoPvP.elegirPosicionReaparicion(
	participantes: { [number]: Participante },
	excluirUserId: number,
	esPosSeguraFn: ((number, number) -> boolean)?
): (number, number)
	local radioMax = math.max(10, PvPConfig.RadioArena - PvPConfig.MargenSpawn)
	local mejorX = PvPConfig.RadioSpawnInicial
	local mejorZ = 0
	local mejorDistSq = -1
	local respaldoX = mejorX
	local respaldoZ = mejorZ
	local respaldoDistSq = -1

	local candidatos = 16
	for i = 1, candidatos do
		local ang = ((i - 1) / candidatos) * math.pi * 2 + (i % 3) * 0.17
		local r = radioMax * (0.45 + 0.45 * ((i % 2) * 0.7 + 0.3))
		local cx = math.cos(ang) * r
		local cz = math.sin(ang) * r
		local segura = if esPosSeguraFn then esPosSeguraFn(cx, cz) else true

		local minDistSq = math.huge
		local hayEnemigosVivos = false
		for uid, otro in pairs(participantes) do
			if uid ~= excluirUserId and otro.vivo then
				hayEnemigosVivos = true
				local dx = cx - otro.x
				local dz = cz - otro.z
				local dSq = dx * dx + dz * dz
				if dSq < minDistSq then
					minDistSq = dSq
				end
			end
		end

		if not hayEnemigosVivos then
			if segura then
				return cx, cz
			end
			respaldoX = cx
			respaldoZ = cz
		else
			if minDistSq > respaldoDistSq then
				respaldoDistSq = minDistSq
				respaldoX = cx
				respaldoZ = cz
			end
			if segura and minDistSq > mejorDistSq then
				mejorDistSq = minDistSq
				mejorX = cx
				mejorZ = cz
			end
		end
	end

	if mejorDistSq >= 0 then
		return mejorX, mejorZ
	end
	return respaldoX, respaldoZ
end

return MovimientoPvP
