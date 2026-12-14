--[[
	Sonido.luau
	Reproduce los sonidos definidos en Assets.Sonidos (solo cliente).
	Un sonido con Id vacío se ignora sin errores. M silencia / reactiva todo.
]]

local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Assets = require(script.Parent:WaitForChild("Assets"))

local Sonido = {}

local VOCES = 3 -- instancias por sonido para que puedan solaparse
local carpeta = Instance.new("Folder")
carpeta.Name = "BacteriasSonido"
carpeta.Parent = SoundService

local voces: { [string]: { Sound } } = {}
local turno: { [string]: number } = {}
local ultimo: { [string]: number } = {}
local musica: Sound? = nil
local tweenMusica: Tween? = nil
local silenciado = false
local musicaActiva = false

local function normalizar(id: string): string
	if id == "" then
		return ""
	end
	if string.find(id, "rbxassetid://", 1, true) then
		return id
	end
	return "rbxassetid://" .. id
end

local function crearSonido(id: string, volumen: number): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volumen
	s.Parent = carpeta
	return s
end

local function inicializar()
	local pendientes = {}
	for nombre, def in pairs(Assets.Sonidos) do
		local id = normalizar(def.Id)
		if id ~= "" then
			voces[nombre] = {}
			for _ = 1, VOCES do
				local s = crearSonido(id, def.Volumen)
				table.insert(voces[nombre], s)
				table.insert(pendientes, s)
			end
		end
	end
	local idMusica = normalizar(Assets.Musica.Id)
	if idMusica ~= "" then
		local m = crearSonido(idMusica, Assets.Musica.Volumen)
		m.Looped = true
		musica = m
		table.insert(pendientes, m)
	end
	if #pendientes > 0 then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(pendientes)
			end)
		end)
	end
end

-- Baja la música de golpe y la devuelve poco a poco, para que los efectos grandes se oigan
local function bajarMusica()
	if not musica then
		return
	end
	if tweenMusica then
		tweenMusica:Cancel()
	end
	musica.Volume = Assets.Musica.VolumenBajado
	tweenMusica = TweenService:Create(
		musica,
		TweenInfo.new(Assets.Musica.Recupera, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Volume = Assets.Musica.Volumen }
	)
	tweenMusica:Play()
end

function Sonido.reproducir(nombre: string)
	if silenciado then
		return
	end
	local lista = voces[nombre]
	if not lista then
		return
	end
	local def = Assets.Sonidos[nombre]
	local ahora = os.clock()
	if ahora - (ultimo[nombre] or 0) < def.Intervalo then
		return
	end
	ultimo[nombre] = ahora
	local i = (turno[nombre] or 0) % #lista + 1
	turno[nombre] = i
	local s = lista[i]
	s.PlaybackSpeed = 1 + (math.random() * 2 - 1) * def.Variacion
	s:Play()
	if def.BajaMusica then
		bajarMusica()
	end
end

function Sonido.iniciarMusica()
	musicaActiva = true
	if musica and tweenMusica then
		tweenMusica:Cancel()
		musica.Volume = Assets.Musica.Volumen
	end
	if musica and not silenciado then
		musica:Play()
	end
end

function Sonido.detenerMusica()
	musicaActiva = false
	if musica then
		musica:Stop()
	end
end

-- Devuelve true si queda silenciado
function Sonido.alternarSilencio(): boolean
	silenciado = not silenciado
	if musica then
		if silenciado then
			musica:Stop()
		elseif musicaActiva then
			musica:Play()
		end
	end
	return silenciado
end

inicializar()

return Sonido
