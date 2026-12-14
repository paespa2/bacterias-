--[[
	Servidor.server.luau
	Punto de entrada modular del servidor de "Colonia: Mutación".
	Orquesta la inicialización de remotos, arena, persistencia y partida PvP autoritativa.
]]

local servicios = script.Parent:WaitForChild("Servicios")

local RemotosPvP = require(servicios:WaitForChild("RemotosPvP"))
local MundoArena = require(servicios:WaitForChild("MundoArena"))
local DatosJugador = require(servicios:WaitForChild("DatosJugador"))
local PartidaPvP = require(servicios:WaitForChild("PartidaPvP"))

local remotos = RemotosPvP.asegurar()
MundoArena.iniciar()
DatosJugador.iniciar(remotos)
PartidaPvP.iniciar(remotos.carpeta)

print("[Colonia: Mutación] Servidor PvP autoritativo listo.")
