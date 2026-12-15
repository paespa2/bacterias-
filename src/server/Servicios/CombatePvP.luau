--[[
	CombatePvP.luau
	Combate autoritativo en servidor: ataque automático al enemigo cercano,
	proyectiles con detección por segmento recorrido, daño, muertes y reaparición.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))
local MovimientoPvP = require(script.Parent:WaitForChild("MovimientoPvP"))

local CombatePvP = {}

export type Participante = MovimientoPvP.Participante

export type Proyectil = {
	id: number,
	ownerId: number,
	x: number,
	z: number,
	vx: number,
	vz: number,
	dano: number,
	creadoEn: number,
	expiraEn: number,
}

export type EstadoSim = {
	participantes: { [number]: Participante },
	proyectiles: { Proyectil },
	proximoIdProyectil: number,
	mapa: any,
}

--[[
	Distancia normalizada t in [0, 1] de primer contacto entre el segmento (ax, az)->(bx, bz)
	y un círculo centrado en (cx, cz) de radio `radio`, o nil si no intersecta.
]]
local function interseccionSegmentoCirculo(
	ax: number,
	az: number,
	bx: number,
	bz: number,
	cx: number,
	cz: number,
	radio: number
): number?
	local dx = bx - ax
	local dz = bz - az
	local fx = ax - cx
	local fz = az - cz

	local rSq = radio * radio
	-- Si el inicio ya está dentro del círculo, el impacto ocurre en t = 0
	if fx * fx + fz * fz <= rSq then
		return 0
	end

	local a = dx * dx + dz * dz
	if a < 1e-8 then
		return nil
	end

	local b = 2 * (fx * dx + fz * dz)
	local c = (fx * fx + fz * fz) - rSq
	local disc = b * b - 4 * a * c
	if disc < 0 then
		return nil
	end

	local raiz = math.sqrt(disc)
	local t1 = (-b - raiz) / (2 * a)
	local t2 = (-b + raiz) / (2 * a)

	if t1 >= 0 and t1 <= 1 then
		return t1
	end
	if t2 >= 0 and t2 <= 1 then
		return 0
	end
	return nil
end

local function buscarEnemigoMasCercano(
	participantes: { [number]: Participante },
	atacante: Participante,
	alcanceMax: number
): Participante?
	local mejor: Participante? = nil
	local mejorDistSq = alcanceMax * alcanceMax

	for uid, otro in pairs(participantes) do
		if uid ~= atacante.userId and otro.vivo then
			local dx = otro.x - atacante.x
			local dz = otro.z - atacante.z
			local dSq = dx * dx + dz * dz
			if dSq <= mejorDistSq then
				mejorDistSq = dSq
				mejor = otro
			end
		end
	end

	return mejor
end

--[[
	Elimina inmediatamente todos los proyectiles activos pertenecientes a un UserId.
]]
function CombatePvP.eliminarProyectilesDe(estadoSim: EstadoSim, userId: number)
	local lista = estadoSim.proyectiles
	for i = #lista, 1, -1 do
		if lista[i].ownerId == userId then
			table.remove(lista, i)
		end
	end
end

local function procesarReapariciones(
	participantes: { [number]: Participante },
	ahora: number,
	esPosSeguraFn: ((number, number) -> boolean)?
)
	for uid, p in pairs(participantes) do
		if not p.vivo and p.reapareceEn and ahora >= p.reapareceEn then
			local rx, rz =
				MovimientoPvP.elegirPosicionReaparicion(participantes, uid, esPosSeguraFn)
			p.x = rx
			p.z = rz
			p.vx = 0
			p.vz = 0
			p.dirX = 0
			p.dirZ = 0
			p.vida = p.vidaMax
			p.vivo = true
			p.generacionSpawn = (p.generacionSpawn or 1) + 1
			p.reapareceEn = nil
			p.protegidoHasta = ahora + PvPConfig.DuracionProteccion
			p.ultimoDisparo = ahora
			p.buffAtaqueHasta = 0
			p.enBiopelicula = false
			p.enToxina = false
			p.danoToxicoActivo = false
			p.tiempoEnToxina = 0
		end
	end
end

local function procesarAtaquesAutomaticos(estadoSim: EstadoSim, ahora: number)
	local cfg = PvPConfig.Combate
	local multBuff = PvPConfig.Mapa.NucleoATP.MultiplicadorCadencia

	for _, atacante in pairs(estadoSim.participantes) do
		local cadenciaEfectiva = if ahora < atacante.buffAtaqueHasta
			then cfg.Cadencia * multBuff
			else cfg.Cadencia
		local intervalo = 1 / cadenciaEfectiva

		if atacante.vivo and ahora - atacante.ultimoDisparo >= intervalo then
			local objetivo = buscarEnemigoMasCercano(estadoSim.participantes, atacante, cfg.Alcance)
			if objetivo then
				local dx = objetivo.x - atacante.x
				local dz = objetivo.z - atacante.z
				local dist = math.sqrt(dx * dx + dz * dz)
				local dirX = if dist > 1e-4 then dx / dist else 1
				local dirZ = if dist > 1e-4 then dz / dist else 0

				atacante.ultimoDisparo = ahora
				local id = estadoSim.proximoIdProyectil
				estadoSim.proximoIdProyectil += 1

				table.insert(estadoSim.proyectiles, {
					id = id,
					ownerId = atacante.userId,
					x = atacante.x,
					z = atacante.z,
					vx = dirX * cfg.VelocidadProyectil,
					vz = dirZ * cfg.VelocidadProyectil,
					dano = cfg.Dano,
					creadoEn = ahora,
					expiraEn = ahora + cfg.DuracionProyectil,
				})
			end
		end
	end
end

local function aplicarImpacto(
	estadoSim: EstadoSim,
	proyectil: Proyectil,
	objetivo: Participante,
	ahora: number
)
	-- Un jugador protegido tras reaparecer no recibe daño, pero consume el proyectil.
	if ahora < objetivo.protegidoHasta then
		return
	end

	objetivo.vida = math.max(0, objetivo.vida - proyectil.dano)
	if objetivo.vida <= 0 then
		objetivo.vivo = false
		objetivo.vx = 0
		objetivo.vz = 0
		objetivo.dirX = 0
		objetivo.dirZ = 0
		objetivo.muertes += 1
		objetivo.reapareceEn = ahora + PvPConfig.TiempoReaparicion
		objetivo.buffAtaqueHasta = 0
		objetivo.enBiopelicula = false
		objetivo.enToxina = false
		objetivo.danoToxicoActivo = false
		objetivo.tiempoEnToxina = 0
		CombatePvP.eliminarProyectilesDe(estadoSim, objetivo.userId)

		local atacante = estadoSim.participantes[proyectil.ownerId]
		if atacante and atacante.userId ~= objetivo.userId then
			atacante.eliminaciones += 1
		end
	end
end

local function avanzarProyectiles(estadoSim: EstadoSim, dt: number, ahora: number)
	local radioImpacto = PvPConfig.RadioBacteria + PvPConfig.Combate.RadioProyectil
	local limiteArena = PvPConfig.RadioArena + PvPConfig.Combate.RadioProyectil
	local lista = estadoSim.proyectiles

	local i = 1
	while i <= #lista do
		local proj = lista[i]
		if ahora >= proj.expiraEn then
			table.remove(lista, i)
		else
			local ax = proj.x
			local az = proj.z
			local bx = ax + proj.vx * dt
			local bz = az + proj.vz * dt

			local mejorObjetivo: Participante? = nil
			local mejorT = math.huge

			for uid, candidato in pairs(estadoSim.participantes) do
				if uid ~= proj.ownerId and candidato.vivo then
					local t = interseccionSegmentoCirculo(
						ax,
						az,
						bx,
						bz,
						candidato.x,
						candidato.z,
						radioImpacto
					)
					if t and t < mejorT then
						mejorT = t
						mejorObjetivo = candidato
					end
				end
			end

			if mejorObjetivo then
				table.remove(lista, i)
				aplicarImpacto(estadoSim, proj, mejorObjetivo, ahora)
			elseif bx * bx + bz * bz > limiteArena * limiteArena then
				table.remove(lista, i)
			else
				proj.x = bx
				proj.z = bz
				i += 1
			end
		end
	end
end

--[[
	Ejecuta un paso de combate autoritativo: reapariciones, disparo automático y proyectiles.
]]
function CombatePvP.actualizar(
	estadoSim: EstadoSim,
	dt: number,
	ahora: number,
	esPosSeguraFn: ((number, number) -> boolean)?
)
	procesarReapariciones(estadoSim.participantes, ahora, esPosSeguraFn)
	procesarAtaquesAutomaticos(estadoSim, ahora)
	avanzarProyectiles(estadoSim, dt, ahora)
end

return CombatePvP
