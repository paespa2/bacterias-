--[[
	Cliente.client.luau
	Punto de entrada modular del cliente de "Colonia: Mutación".
	Inicia exclusivamente el modo PvP autoritativo y evita ejecutar el legado PvE.
]]

local MODO_PVP = true

if MODO_PVP then
	local ControladorPvP = require(script.Parent:WaitForChild("PvP"):WaitForChild("ControladorPvP"))
	ControladorPvP.iniciar()
else
	local LegadoPvE = require(script.Parent:WaitForChild("Modulos"):WaitForChild("LegadoPvE"))
	LegadoPvE.iniciar()
end
