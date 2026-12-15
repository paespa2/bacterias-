--[[
	CamaraPvP.luau
	Cámara cenital amortiguada con Spring analítico críticamente amortiguado:
	- Transición suave entre Vista General (mapa completo) y Vista de Combate.
	- Anticipación sutil según la velocidad de la bacteria con zona muerta en reposo.
	- Adaptación automática a la relación de aspecto de pantalla sin vibraciones.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))

local CamaraPvP = {}

local function pasoResorteCritico(
	pos: number,
	vel: number,
	objetivo: number,
	omega: number,
	dt: number
): (number, number)
	local err = pos - objetivo
	local expFactor = math.exp(-omega * dt)
	local temp = (vel + omega * err) * dt
	local nuevaVel = (vel - omega * temp) * expFactor
	local nuevaPos = objetivo + (err + temp) * expFactor
	return nuevaPos, nuevaVel
end

function CamaraPvP.crear()
	local cfg = PvPConfig.Camara

	local camX, camVelX = 0, 0
	local camZ, camVelZ = 0, 0
	local camY = cfg.AlturaGeneral
	local camVelY = 0
	local lookX, lookZ = 0, 0
	local ultimoFocoX, ultimoFocoZ = 0, 0
	local inicializada = false

	local api = {}

	function api.reiniciar(x: number?, z: number?)
		camX = x or 0
		camZ = z or 0
		camVelX = 0
		camVelZ = 0
		lookX = 0
		lookZ = 0
		ultimoFocoX = camX
		ultimoFocoZ = camZ
		inicializada = true
	end

	function api.actualizar(
		dt: number,
		objetivoX: number,
		objetivoZ: number,
		velX: number,
		velZ: number,
		esVistaCombate: boolean
	): (number, number, number)
		local dtSeguro = math.clamp(dt, 0, 0.1)
		local camara = Workspace.CurrentCamera
		local aspecto = cfg.AspectoReferencia
		if camara and camara.ViewportSize.Y > 0 then
			aspecto = camara.ViewportSize.X / camara.ViewportSize.Y
		end

		local escalaAncho = math.max(1, cfg.AspectoReferencia / math.max(0.55, aspecto))
		local alturaObjetivo
		local destinoX = 0
		local destinoZ = 0

		if esVistaCombate then
			alturaObjetivo = cfg.AlturaCombate * (1 + (escalaAncho - 1) * 0.35)

			-- Zona muerta suave para evitar micro-seguimiento durante pulsación idle
			local dFocoX = objetivoX - ultimoFocoX
			local dFocoZ = objetivoZ - ultimoFocoZ
			local distFoco = math.sqrt(dFocoX * dFocoX + dFocoZ * dFocoZ)
			if distFoco > cfg.ZonaMuerta then
				local exceso = (distFoco - cfg.ZonaMuerta) / distFoco
				ultimoFocoX += dFocoX * exceso
				ultimoFocoZ += dFocoZ * exceso
			end

			-- Anticipación suavizada que amortigua cambios bruscos en 4 direcciones
			local antObjX = velX * cfg.FactorAnticipacion
			local antObjZ = velZ * cfg.FactorAnticipacion
			local antMag = math.sqrt(antObjX * antObjX + antObjZ * antObjZ)
			if antMag > cfg.MaxAnticipacion then
				local esc = cfg.MaxAnticipacion / antMag
				antObjX *= esc
				antObjZ *= esc
			end
			local inverso = (antObjX * lookX + antObjZ * lookZ) < -0.5
			local omegaAnt = if inverso then cfg.OmegaAnticipacion * 1.45 else cfg.OmegaAnticipacion
			local mezclaLook = 1 - math.exp(-omegaAnt * dtSeguro)
			lookX += (antObjX - lookX) * mezclaLook
			lookZ += (antObjZ - lookZ) * mezclaLook

			destinoX = ultimoFocoX + lookX
			destinoZ = ultimoFocoZ + lookZ
		else
			alturaObjetivo = cfg.AlturaGeneral * math.min(1.45, escalaAncho)
			ultimoFocoX = objetivoX
			ultimoFocoZ = objetivoZ
			lookX *= math.exp(-8 * dtSeguro)
			lookZ *= math.exp(-8 * dtSeguro)
			destinoX = 0
			destinoZ = 0
		end

		if not inicializada then
			camX = destinoX
			camZ = destinoZ
			camY = alturaObjetivo
			inicializada = true
		else
			local zoomAttr = Workspace:GetAttribute("ColoniaCamZoom")
			if type(zoomAttr) == "number" then
				alturaObjetivo *= math.clamp(zoomAttr, 0.16, 1.5)
			end
			local omegaPos = if esVistaCombate then cfg.OmegaPosicion else cfg.OmegaZoom
			camX, camVelX = pasoResorteCritico(camX, camVelX, destinoX, omegaPos, dtSeguro)
			camZ, camVelZ = pasoResorteCritico(camZ, camVelZ, destinoZ, omegaPos, dtSeguro)
			camY, camVelY =
				pasoResorteCritico(camY, camVelY, alturaObjetivo, cfg.OmegaZoom, dtSeguro)
		end

		local vistaFija = Workspace:GetAttribute("ColoniaVistaFija")
		if typeof(vistaFija) == "Vector3" then
			camX, camZ, camY = vistaFija.X, vistaFija.Z, math.max(12, vistaFija.Y)
		end

		if camara then
			camara.CameraType = Enum.CameraType.Scriptable
			camara.FieldOfView = 70
			-- Desplazamiento 0.02 studs evita singularidad Cross(Y,-Y) en BillboardGui cenital
			camara.CFrame = CFrame.lookAt(
				Vector3.new(camX, camY, camZ + 0.02),
				Vector3.new(camX, 0, camZ),
				Vector3.new(0, 0, -1)
			)
		end

		return camX, camY, camZ
	end

	return api
end

return CamaraPvP
