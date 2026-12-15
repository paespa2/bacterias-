--[[
	CinematicaPvP.luau
	Cinemática determinista compartida entre servidor (MovimientoPvP) y cliente (PrediccionLocal).
	Implementa aceleración, desaceleración, respuesta de giro, fricción lateral,
	modificador de biopelícula y deslizamiento suave contra el borde de la placa.
]]

local PvPConfig = require(script.Parent:WaitForChild("PvPConfig"))

local CinematicaPvP = {}

--[[
	Comprueba si una posición (x, z) cae dentro de alguna zona de biopelícula.
]]
function CinematicaPvP.estaEnBiopelicula(x: number, z: number): boolean
	for _, zona in ipairs(PvPConfig.Mapa.Biopelicula.Zonas) do
		for _, lob in ipairs(zona.lobulos) do
			local dx = x - lob.x
			local dz = z - lob.z
			if dx * dx + dz * dz <= lob.r * lob.r then
				return true
			end
		end
	end
	return false
end

--[[
	Restringe (x, z) al radio útil de la placa de Petri y proyecta cualquier componente
	de velocidad saliente para permitir deslizamiento suave a lo largo del borde.
]]
function CinematicaPvP.limitarEnArena(
	x: number,
	z: number,
	vx: number?,
	vz: number?
): (number, number, number, number)
	local nvx = vx or 0
	local nvz = vz or 0
	local limite = PvPConfig.RadioArena - PvPConfig.RadioBacteria
	local distSq = x * x + z * z
	if distSq > limite * limite then
		local dist = math.sqrt(distSq)
		local nx = x / dist
		local nz = z / dist
		local px = nx * limite
		local pz = nz * limite
		local radDot = nvx * nx + nvz * nz
		if radDot > 0 then
			nvx -= radDot * nx
			nvz -= radDot * nz
		end
		return px, pz, nvx, nvz
	end
	return x, z, nvx, nvz
end

--[[
	Avanza exactamente `dt` segundos el estado cinemático (x, z, vx, vz) hacia (dirX, dirZ).
	Usado idénticamente por el servidor y por la predicción/reconciliación del cliente.
]]
function CinematicaPvP.integrarPaso(
	x: number,
	z: number,
	vx: number,
	vz: number,
	dirX: number,
	dirZ: number,
	enBiopelicula: boolean,
	dt: number
): (number, number, number, number)
	local cfgMov = PvPConfig.Movimiento
	local dx = dirX
	local dz = dirZ
	local mag = math.sqrt(dx * dx + dz * dz)
	if mag < 0.05 then
		dx = 0
		dz = 0
	elseif mag > 1 then
		dx /= mag
		dz /= mag
	end

	local multBio = if enBiopelicula then PvPConfig.Mapa.Biopelicula.MultiplicadorVelocidad else 1
	local velMax = cfgMov.VelocidadMaxima * multBio
	local tx = dx * velMax
	local tz = dz * velMax

	local nvx = vx
	local nvz = vz
	local tieneEntrada = (dx ~= 0 or dz ~= 0)

	-- Amortiguamiento lateral al cambiar de dirección para evitar patinamiento
	if tieneEntrada and mag > 0.05 then
		local ux = dx / (if mag > 1 then 1 else mag)
		local uz = dz / (if mag > 1 then 1 else mag)
		local vParalela = nvx * ux + nvz * uz
		local vLatX = nvx - vParalela * ux
		local vLatZ = nvz - vParalela * uz
		local decaimientoLat = math.exp(-cfgMov.FriccionLateral * dt)
		nvx = vParalela * ux + vLatX * decaimientoLat
		nvz = vParalela * uz + vLatZ * decaimientoLat
	end

	local dvx = tx - nvx
	local dvz = tz - nvz
	local dvMag = math.sqrt(dvx * dvx + dvz * dvz)

	if dvMag > 1e-6 then
		local giroOpuesto = tieneEntrada and (nvx * dx + nvz * dz) < 0
		local tasa
		if giroOpuesto then
			tasa = cfgMov.AceleracionGiro
		elseif not tieneEntrada or (nvx * nvx + nvz * nvz) > (velMax * velMax + 0.5) then
			tasa = cfgMov.Desaceleracion
		else
			tasa = cfgMov.Aceleracion
		end

		local maxPaso = tasa * dt
		if dvMag <= maxPaso then
			nvx = tx
			nvz = tz
		else
			local esc = maxPaso / dvMag
			nvx += dvx * esc
			nvz += dvz * esc
		end
	else
		nvx = tx
		nvz = tz
	end

	local nx = x + nvx * dt
	local nz = z + nvz * dt
	return CinematicaPvP.limitarEnArena(nx, nz, nvx, nvz)
end

return CinematicaPvP
