--[[
	MundoArena.luau
	Construye la placa de Petri, configura la iluminación cenital e inmoviliza
	los avatares físicos de Roblox para que no interfieran con la simulación PvP.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PvPConfig = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("PvPConfig"))

local MundoArena = {}

local iniciado = false

local function crearDisco(
	nombre: string,
	diametro: number,
	grosor: number,
	y: number,
	color: Color3
): Part
	local existente = Workspace:FindFirstChild(nombre)
	if existente and existente:IsA("Part") then
		return existente
	end

	local p = Instance.new("Part")
	p.Name = nombre
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(grosor, diametro, diametro)
	p.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90))
	p.Anchored = true
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = Workspace
	return p
end

local function desactivarColisionParte(instancia: Instance)
	if instancia:IsA("BasePart") then
		instancia.CanCollide = false
		instancia.CanTouch = false
		instancia.CanQuery = false
	end
end

local function prepararPersonaje(personaje: Model)
	for _, desc in ipairs(personaje:GetDescendants()) do
		desactivarColisionParte(desc)
	end
	personaje.DescendantAdded:Connect(desactivarColisionParte)

	local humanoid = personaje:WaitForChild("Humanoid") :: Humanoid
	humanoid.WalkSpeed = 0
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	local raiz = personaje:FindFirstChild("HumanoidRootPart")
	if raiz and raiz:IsA("BasePart") then
		raiz.Anchored = true
	end
end

local function vincularJugador(player: Player)
	player.CharacterAdded:Connect(prepararPersonaje)
	if player.Character then
		task.spawn(prepararPersonaje, player.Character)
	end
end

function MundoArena.iniciar()
	if iniciado then
		return
	end
	iniciado = true

	Lighting.ClockTime = 14
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(170, 190, 185)
	Lighting.OutdoorAmbient = Color3.fromRGB(170, 190, 185)
	Lighting.GlobalShadows = false

	if not Workspace:FindFirstChild("FondoOscuro") then
		local fondo = Instance.new("Part")
		fondo.Name = "FondoOscuro"
		fondo.Size = Vector3.new(3000, 1, 3000)
		fondo.Position = Vector3.new(0, -8, 0)
		fondo.Anchored = true
		fondo.Color = Color3.fromRGB(10, 14, 20)
		fondo.Material = Enum.Material.SmoothPlastic
		fondo.Parent = Workspace
	end

	local radio = PvPConfig.RadioArena
	crearDisco("BordePlaca", radio * 2 + 30, 3, -1.8, Color3.fromRGB(95, 170, 150))
	crearDisco("Placa", radio * 2 + 8, 2, -1, Color3.fromRGB(205, 235, 215))

	if not Workspace:FindFirstChild("Aparicion") then
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Aparicion"
		spawn.Size = Vector3.new(6, 1, 6)
		spawn.Position = Vector3.new(0, 0.5, 0)
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Transparency = 1
		spawn.CanCollide = true
		spawn.Parent = Workspace
	end

	Players.PlayerAdded:Connect(vincularJugador)
	for _, player in ipairs(Players:GetPlayers()) do
		vincularJugador(player)
	end
end

return MundoArena
