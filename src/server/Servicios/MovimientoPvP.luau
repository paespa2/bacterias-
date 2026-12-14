--[[
	MovimientoPvP.luau
	Validación de entradas de dirección y simulación autoritativa de movimiento X-Z.
	El servidor nunca acepta coordenadas ni desplazamientos del cliente.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))

local MovimientoPvP = {}

export type Participante = {
	userId: number,
	nombre: string,
	colorIdx: number,
	x: number,
	z: number,
	dirX: number,
	dirZ: number,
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
	Valida un vector de dirección (dx, dz) enviado por el cliente.
	Aplica límite de frecuencia, rechaza NaN/Inf/magnitudes excesivas y normaliza diagonales.
	Devuelve (aceptado, motivoRechazo).
]]
function MovimientoPvP.validarEntrada(
	p: Participante,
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

	p.ultimaEntrada = ahora
	return true, nil
end

--[[
	Limita una posición (x, z) dentro del radio útil de la placa de Petri.
]]
function MovimientoPvP.limitarEnArena(x: number, z: number): (number, number)
	local limite = PvPConfig.RadioArena - PvPConfig.RadioBacteria
	local distSq = x * x + z * z
	if distSq > limite * limite then
		local dist = math.sqrt(distSq)
		local factor = limite / dist
		return x * factor, z * factor
	end
	return x, z
end

--[[
	Avanza la posición de los participantes vivos usando velocidad fija y paso temporal del servidor.
	Si el cliente deja de enviar entradas durante TimeoutEntrada, detiene el movimiento.
]]
function MovimientoPvP.avanzar(participantes: { [number]: Participante }, dt: number, ahora: number)
	local velocidad = PvPConfig.VelocidadBase
	local multBio = PvPConfig.Mapa.Biopelicula.MultiplicadorVelocidad
	for _, p in pairs(participantes) do
		if p.vivo then
			if ahora - p.ultimaEntrada > PvPConfig.TimeoutEntrada then
				p.dirX = 0
				p.dirZ = 0
			end
			if p.dirX ~= 0 or p.dirZ ~= 0 then
				local velEfectiva = if p.enBiopelicula then velocidad * multBio else velocidad
				local nx = p.x + p.dirX * velEfectiva * dt
				local nz = p.z + p.dirZ * velEfectiva * dt
				p.x, p.z = MovimientoPvP.limitarEnArena(nx, nz)
			end
		else
			p.dirX = 0
			p.dirZ = 0
		end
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
