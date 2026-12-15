--[[
	EntradaPvP.luau
	Captura entradas en PC (WASD/Flechas) y móvil (joystick virtual vía PlayerModule),
	normaliza la dirección y envía comandos secuenciales (seq, dx, dz) hacia el servidor
	en sincronía con el paso fijo de 20 Hz.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))

local EntradaPvP = {}

local controles: any = nil
local iniciadoControl = false

local function asegurarControles()
	if iniciadoControl then
		return
	end
	iniciadoControl = true
	task.spawn(function()
		local player = Players.LocalPlayer
		local playerScripts = player:WaitForChild("PlayerScripts", 5)
		if not playerScripts then
			return
		end
		local moduloInst = playerScripts:WaitForChild("PlayerModule", 5)
		if moduloInst and moduloInst:IsA("ModuleScript") then
			local modulo = require(moduloInst) :: any
			if modulo and type(modulo.GetControls) == "function" then
				controles = modulo:GetControls()
			end
		end
	end)
end

local function leerVectorCrudo(): (number, number)
	local mx, mz = 0, 0
	if controles then
		local v = controles:GetMoveVector()
		mx, mz = v.X, v.Z
	end

	if mx == 0 and mz == 0 then
		if
			UserInputService:IsKeyDown(Enum.KeyCode.W)
			or UserInputService:IsKeyDown(Enum.KeyCode.Up)
		then
			mz -= 1
		end
		if
			UserInputService:IsKeyDown(Enum.KeyCode.S)
			or UserInputService:IsKeyDown(Enum.KeyCode.Down)
		then
			mz += 1
		end
		if
			UserInputService:IsKeyDown(Enum.KeyCode.A)
			or UserInputService:IsKeyDown(Enum.KeyCode.Left)
		then
			mx -= 1
		end
		if
			UserInputService:IsKeyDown(Enum.KeyCode.D)
			or UserInputService:IsKeyDown(Enum.KeyCode.Right)
		then
			mx += 1
		end
	end

	local mag = math.sqrt(mx * mx + mz * mz)
	if mag > 1 then
		mx /= mag
		mz /= mag
	elseif mag < 0.05 then
		mx, mz = 0, 0
	end

	return mx, mz
end

function EntradaPvP.crear(remotoEntrada: RemoteEvent)
	asegurarControles()

	local secuencia = 0
	local ultimoDx = 0
	local ultimoDz = 0
	local dirActualX = 0
	local dirActualZ = 0
	local rafagaInicio = 0
	local enviadosEnVentana = 0
	local silencioPendiente = 0

	local api = {}

	function api.muestrear(puedeMoverse: boolean): (number, number)
		local dx, dz = 0, 0
		if puedeMoverse then
			dx, dz = leerVectorCrudo()
		end
		dirActualX = dx
		dirActualZ = dz
		return dx, dz
	end

	--[[
		Invocado en cada paso fijo (20 Hz). Si existe intención de movimiento o frenado,
		incrementa la secuencia, transmite al servidor y devuelve `(seq, dirUsadaX, dirUsadaZ)`.
		Si el límite de ráfaga impide transmitir, no inventa secuencia y devuelve la última
		dirección realmente confirmada hacia el servidor.
	]]
	function api.emitirPaso(
		dx: number,
		dz: number,
		enMovimiento: boolean
	): (number?, number, number)
		local estaQuieto = (dx == 0 and dz == 0)
		local estabaQuieto = (ultimoDx == 0 and ultimoDz == 0)
		if estaQuieto and estabaQuieto and not enMovimiento then
			if silencioPendiente <= 0 then
				return nil, 0, 0
			end
			silencioPendiente -= 1
		else
			silencioPendiente = 2
		end

		local ahora = os.clock()
		if ahora - rafagaInicio >= 1 then
			rafagaInicio = ahora
			enviadosEnVentana = 0
		end
		if enviadosEnVentana >= PvPConfig.MaxEntradasPorSegundo - 2 then
			return nil, ultimoDx, ultimoDz
		end

		secuencia += 1
		enviadosEnVentana += 1
		ultimoDx = dx
		ultimoDz = dz
		remotoEntrada:FireServer(secuencia, dx, dz)
		return secuencia, dx, dz
	end

	function api.obtenerDireccionLocal(): (number, number)
		return dirActualX, dirActualZ
	end

	function api.obtenerUltimaSecuencia(): number
		return secuencia
	end

	function api.reiniciar()
		dirActualX = 0
		dirActualZ = 0
		silencioPendiente = 0
		if ultimoDx ~= 0 or ultimoDz ~= 0 then
			ultimoDx = 0
			ultimoDz = 0
			secuencia += 1
			remotoEntrada:FireServer(secuencia, 0, 0)
		end
	end

	return api
end

return EntradaPvP
