--[[
	EntradaPvP.luau
	Captura la entrada de movimiento en PC (WASD/Flechas) y móvil (joystick virtual),
	normaliza la dirección y la envía al servidor como máximo a 15 Hz.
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

	local ultimoEnvio = 0
	local ultimoDx = 0
	local ultimoDz = 0
	local dirActualX = 0
	local dirActualZ = 0

	local api = {}

	function api.actualizar(puedeMoverse: boolean)
		local dx, dz = 0, 0
		if puedeMoverse then
			dx, dz = leerVectorCrudo()
		end
		dirActualX = dx
		dirActualZ = dz

		local ahora = os.clock()
		if ahora - ultimoEnvio < PvPConfig.IntervaloEntradaMin then
			return
		end

		local estaQuieto = (dx == 0 and dz == 0)
		local estabaQuieto = (ultimoDx == 0 and ultimoDz == 0)
		if estaQuieto and estabaQuieto then
			return
		end

		ultimoEnvio = ahora
		ultimoDx = dx
		ultimoDz = dz
		remotoEntrada:FireServer(dx, dz)
	end

	function api.obtenerDireccionLocal(): (number, number)
		return dirActualX, dirActualZ
	end

	function api.reiniciar()
		dirActualX = 0
		dirActualZ = 0
		if ultimoDx ~= 0 or ultimoDz ~= 0 then
			ultimoDx = 0
			ultimoDz = 0
			ultimoEnvio = os.clock()
			remotoEntrada:FireServer(0, 0)
		end
	end

	return api
end

return EntradaPvP
