--[[
	InteraccionMapaPvP.luau
	Simulación autoritativa en el servidor para las mecánicas ambientales del mapa:
	- NucleoATP central (captura en 3 s, disputa, enfriamiento 20 s, buff +20% cadencia 8 s).
	- 4 Reservorios de nutrientes (+20 vida hasta 100, reaparición 18 s).
	- 2 Zonas de biopelícula (-20% velocidad, sin acumulación).
	- 2 Depósitos tóxicos (0.75 s de gracia, 4 de daño/s sin acumulación).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local CinematicaPvP = require(carpetaShared:WaitForChild("CinematicaPvP"))
local CombatePvP = require(script.Parent:WaitForChild("CombatePvP"))

local InteraccionMapaPvP = {}

export type EstadoNucleo = {
	estado: string,
	progreso: number,
	capturandoId: number?,
	ultimoCapturadorId: number?,
	ultimoCapturadorNombre: string?,
	disponibleEn: number,
}

export type EstadoReservorio = {
	id: number,
	x: number,
	z: number,
	disponible: boolean,
	reapareceEn: number,
}

export type EstadoMapa = {
	nucleo: EstadoNucleo,
	reservorios: { EstadoReservorio },
}

local function puntoEnLobulos(x: number, z: number, grupos: { any }): boolean
	for _, grupo in ipairs(grupos) do
		for _, lob in ipairs(grupo.lobulos) do
			local dx = x - lob.x
			local dz = z - lob.z
			if dx * dx + dz * dz <= lob.r * lob.r then
				return true
			end
		end
	end
	return false
end

function InteraccionMapaPvP.estaEnBiopelicula(x: number, z: number): boolean
	return CinematicaPvP.estaEnBiopelicula(x, z)
end

function InteraccionMapaPvP.estaEnZonaToxica(x: number, z: number): boolean
	return puntoEnLobulos(x, z, PvPConfig.Mapa.ZonasToxicas.Depositos)
end

--[[
	Evita reaparecer dentro de zonas tóxicas, encima de un reservorio o en el radio del NucleoATP.
]]
function InteraccionMapaPvP.esPosicionSeguraSpawn(x: number, z: number): boolean
	if InteraccionMapaPvP.estaEnZonaToxica(x, z) then
		return false
	end

	local cfgNuc = PvPConfig.Mapa.NucleoATP
	local dxN = x - cfgNuc.Posicion.x
	local dzN = z - cfgNuc.Posicion.z
	local rNuc = cfgNuc.RadioCaptura + 4
	if dxN * dxN + dzN * dzN <= rNuc * rNuc then
		return false
	end

	local rRes = PvPConfig.Mapa.Reservorios.RadioRecoleccion + 4
	local rResSq = rRes * rRes
	for _, nodo in ipairs(PvPConfig.Mapa.Reservorios.Nodos) do
		local dxR = x - nodo.x
		local dzR = z - nodo.z
		if dxR * dxR + dzR * dzR <= rResSq then
			return false
		end
	end

	return true
end

function InteraccionMapaPvP.crearEstadoMapa(): EstadoMapa
	local reservorios: { EstadoReservorio } = {}
	for _, nodo in ipairs(PvPConfig.Mapa.Reservorios.Nodos) do
		table.insert(reservorios, {
			id = nodo.id,
			x = nodo.x,
			z = nodo.z,
			disponible = true,
			reapareceEn = 0,
		})
	end

	return {
		nucleo = {
			estado = "Disponible",
			progreso = 0,
			capturandoId = nil,
			ultimoCapturadorId = nil,
			ultimoCapturadorNombre = nil,
			disponibleEn = 0,
		},
		reservorios = reservorios,
	}
end

local function actualizarTerrenoJugadores(
	estadoSim: CombatePvP.EstadoSim,
	dt: number,
	ahora: number
)
	local cfgTox = PvPConfig.Mapa.ZonasToxicas

	for _, p in pairs(estadoSim.participantes) do
		if not p.vivo then
			p.enBiopelicula = false
			p.enToxina = false
			p.danoToxicoActivo = false
			p.tiempoEnToxina = 0
			continue
		end

		p.enBiopelicula = InteraccionMapaPvP.estaEnBiopelicula(p.x, p.z)

		if InteraccionMapaPvP.estaEnZonaToxica(p.x, p.z) then
			p.enToxina = true
			p.tiempoEnToxina += dt
			if p.tiempoEnToxina > cfgTox.RetrasoActivacion and ahora >= p.protegidoHasta then
				p.danoToxicoActivo = true
				p.vida = math.max(0, p.vida - cfgTox.DanoPorSegundo * dt)
				if p.vida <= 0 then
					p.vivo = false
					p.vx = 0
					p.vz = 0
					p.dirX = 0
					p.dirZ = 0
					p.muertes += 1
					p.reapareceEn = ahora + PvPConfig.TiempoReaparicion
					p.buffAtaqueHasta = 0
					p.enBiopelicula = false
					p.enToxina = false
					p.danoToxicoActivo = false
					p.tiempoEnToxina = 0
					CombatePvP.eliminarProyectilesDe(estadoSim, p.userId)
				end
			else
				p.danoToxicoActivo = false
			end
		else
			p.enToxina = false
			p.danoToxicoActivo = false
			p.tiempoEnToxina = 0
		end
	end
end

local function actualizarReservorios(
	estadoSim: CombatePvP.EstadoSim,
	estadoMapa: EstadoMapa,
	ahora: number
)
	local cfgRes = PvPConfig.Mapa.Reservorios
	local radioSq = cfgRes.RadioRecoleccion * cfgRes.RadioRecoleccion

	for _, nodo in ipairs(estadoMapa.reservorios) do
		if not nodo.disponible then
			if ahora >= nodo.reapareceEn then
				nodo.disponible = true
				nodo.reapareceEn = 0
			end
		end

		if nodo.disponible then
			local elegido: CombatePvP.Participante? = nil
			local mejorDistSq = radioSq

			for _, p in pairs(estadoSim.participantes) do
				if p.vivo and p.vida < p.vidaMax then
					local dx = p.x - nodo.x
					local dz = p.z - nodo.z
					local dSq = dx * dx + dz * dz
					if dSq <= mejorDistSq then
						mejorDistSq = dSq
						elegido = p
					end
				end
			end

			if elegido then
				elegido.vida = math.min(elegido.vidaMax, elegido.vida + cfgRes.Curacion)
				elegido.ultimaCuracionEn = ahora
				nodo.disponible = false
				nodo.reapareceEn = ahora + cfgRes.TiempoReaparicion
			end
		end
	end
end

local function actualizarNucleoATP(
	estadoSim: CombatePvP.EstadoSim,
	estadoMapa: EstadoMapa,
	dt: number,
	ahora: number
)
	local cfgNuc = PvPConfig.Mapa.NucleoATP
	local nucleo = estadoMapa.nucleo

	if ahora < nucleo.disponibleEn then
		nucleo.estado = "Enfriamiento"
		nucleo.progreso = 0
		nucleo.capturandoId = nil
		return
	end

	local radioSq = cfgNuc.RadioCaptura * cfgNuc.RadioCaptura
	local dentroCount = 0
	local unicoJugador: CombatePvP.Participante? = nil

	for _, p in pairs(estadoSim.participantes) do
		if p.vivo then
			local dx = p.x - cfgNuc.Posicion.x
			local dz = p.z - cfgNuc.Posicion.z
			if dx * dx + dz * dz <= radioSq then
				dentroCount += 1
				unicoJugador = p
			end
		end
	end

	if dentroCount == 0 then
		nucleo.estado = "Disponible"
		nucleo.progreso = math.max(0, nucleo.progreso - dt * cfgNuc.VelocidadDecaimiento)
		if nucleo.progreso <= 0 then
			nucleo.capturandoId = nil
		end
	elseif dentroCount >= 2 then
		nucleo.estado = "Disputado"
		-- El progreso se congela mientras exista más de una bacteria en la zona
	elseif unicoJugador then
		if nucleo.capturandoId ~= unicoJugador.userId then
			nucleo.capturandoId = unicoJugador.userId
			nucleo.progreso = 0
		end
		nucleo.estado = "Capturando"
		nucleo.progreso = math.min(cfgNuc.TiempoCaptura, nucleo.progreso + dt)

		if nucleo.progreso >= cfgNuc.TiempoCaptura then
			unicoJugador.buffAtaqueHasta = ahora + cfgNuc.DuracionBuff
			nucleo.ultimoCapturadorId = unicoJugador.userId
			nucleo.ultimoCapturadorNombre = unicoJugador.nombre
			nucleo.disponibleEn = ahora + cfgNuc.TiempoReutilizacion
			nucleo.progreso = 0
			nucleo.capturandoId = nil
			nucleo.estado = "Enfriamiento"
		end
	end
end

function InteraccionMapaPvP.actualizar(
	estadoSim: CombatePvP.EstadoSim,
	estadoMapa: EstadoMapa,
	dt: number,
	ahora: number
)
	actualizarTerrenoJugadores(estadoSim, dt, ahora)
	actualizarReservorios(estadoSim, estadoMapa, ahora)
	actualizarNucleoATP(estadoSim, estadoMapa, dt, ahora)
end

return InteraccionMapaPvP
