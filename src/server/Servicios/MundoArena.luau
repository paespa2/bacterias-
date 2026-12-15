--[[
	MundoArena.luau
	Construye de forma idempotente y determinista el escenario microscópico
	Workspace.ColoniaArena (incluyendo objetivos y zonas interactivas) y
	neutraliza la física de los avatares de Roblox.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local GeneradorSuperficie = require(script.Parent:WaitForChild("GeneradorSuperficie"))
local GeneradorObjetivos = require(script.Parent:WaitForChild("GeneradorObjetivos"))
local GeneradorColonias = require(script.Parent:WaitForChild("GeneradorColonias"))
local GeneradorDecoracion = require(script.Parent:WaitForChild("GeneradorDecoracion"))

local MundoArena = {}

local NOMBRE_CARPETA = "ColoniaArena"
local SUBCARPETAS = {
	"Base",
	"Borde",
	"Superficie",
	"Patrones",
	"ColoniasBacterianas",
	"Filamentos",
	"Nutrientes",
	"Microburbujas",
	"Ambientacion",
	"MarcadoresSpawn",
	"Objetivos",
}
local PIEZAS_LEGADAS = { "FondoOscuro", "BordePlaca", "Placa", "Aparicion" }

local personajesVinculados = false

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

local function configurarIluminacion()
	Lighting.ClockTime = 0
	Lighting.Brightness = 1.6
	Lighting.Ambient = Color3.fromRGB(120, 165, 185)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 165, 185)
	Lighting.EnvironmentSpecularScale = 0
	Lighting.EnvironmentDiffuseScale = 0
	Lighting.GlobalShadows = false

	local cc = Lighting:FindFirstChild("ColoniaColor") :: ColorCorrectionEffect?
	if not cc or not cc:IsA("ColorCorrectionEffect") then
		if cc then
			cc:Destroy()
		end
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "ColoniaColor"
		cc.Parent = Lighting
	end
	cc.Enabled = true
	cc.Brightness = 0.02
	cc.Contrast = 0.14
	cc.Saturation = 0.16
	cc.TintColor = Color3.fromRGB(238, 251, 255)

	local bloom = Lighting:FindFirstChild("ColoniaBloom") :: BloomEffect?
	if not bloom or not bloom:IsA("BloomEffect") then
		if bloom then
			bloom:Destroy()
		end
		bloom = Instance.new("BloomEffect")
		bloom.Name = "ColoniaBloom"
		bloom.Parent = Lighting
	end
	bloom.Enabled = true
	bloom.Intensity = 0.34
	bloom.Size = 22
	bloom.Threshold = 0.88
end

local function limpiarPiezasLegadas()
	for _, nombre in ipairs(PIEZAS_LEGADAS) do
		local obj = Workspace:FindFirstChild(nombre)
		if obj then
			obj:Destroy()
		end
	end
end

local function construirMapa()
	limpiarPiezasLegadas()

	local raiz = Instance.new("Folder")
	raiz.Name = NOMBRE_CARPETA

	local carpetas = {} :: { [string]: Folder }
	for _, nombre in ipairs(SUBCARPETAS) do
		local sub = Instance.new("Folder")
		sub.Name = nombre
		sub.Parent = raiz
		carpetas[nombre] = sub
	end

	GeneradorSuperficie.construir(carpetas :: any)
	GeneradorObjetivos.construir(carpetas.Objetivos)
	GeneradorColonias.construir(carpetas.ColoniasBacterianas)
	GeneradorDecoracion.construir(carpetas.Filamentos, carpetas.Nutrientes, carpetas.Microburbujas)

	-- Punto de aparición técnico invisible para los avatares de Roblox
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Aparicion"
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.Position = Vector3.new(0, 0.5, 0)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanTouch = false
	spawn.CanQuery = false
	spawn.CastShadow = false
	spawn.Parent = carpetas.Base

	raiz.Parent = Workspace
	return raiz
end

--[[
	Construye el mapa solo si aún no existe en Workspace (idempotente).
]]
function MundoArena.iniciar()
	configurarIluminacion()

	if not Workspace:FindFirstChild(NOMBRE_CARPETA) then
		construirMapa()
	end

	if not personajesVinculados then
		personajesVinculados = true
		Players.PlayerAdded:Connect(vincularJugador)
		for _, player in ipairs(Players:GetPlayers()) do
			vincularJugador(player)
		end
	end
end

--[[
	Limpia cualquier versión anterior de ColoniaArena y reconstruye el mapa completo.
]]
function MundoArena.reconstruir()
	local anterior = Workspace:FindFirstChild(NOMBRE_CARPETA)
	if anterior then
		anterior:Destroy()
	end
	configurarIluminacion()
	return construirMapa()
end

return MundoArena
