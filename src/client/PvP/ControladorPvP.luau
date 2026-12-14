--[[
	ControladorPvP.luau
	Orquesta el cliente PvP: conecta los remotos EstadoPvP/SnapshotPvP/EntradaPvP,
	actualiza entrada, renderizado, sonido e interfaz en un único bucle RenderStepped.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local Sonido = require(carpetaShared:WaitForChild("Sonido"))

local EntradaPvP = require(script.Parent:WaitForChild("EntradaPvP"))
local RenderizadorPvP = require(script.Parent:WaitForChild("RenderizadorPvP"))
local RenderizadorMapaPvP = require(script.Parent:WaitForChild("RenderizadorMapaPvP"))
local InterfazPvP = require(script.Parent:WaitForChild("InterfazPvP"))

local ControladorPvP = {}

local activo = false
local conexiones: { RBXScriptConnection } = {}
local renderizadorActivo: any = nil
local renderizadorMapaActivo: any = nil
local interfazActiva: any = nil

function ControladorPvP.iniciar()
	if activo then
		return
	end
	activo = true

	local jugador = Players.LocalPlayer
	local remotos = ReplicatedStorage:WaitForChild(PvPConfig.Remotos.Carpeta)
	local entradaRemoto = remotos:WaitForChild(PvPConfig.Remotos.EntradaPvP) :: RemoteEvent
	local snapshotRemoto = remotos:WaitForChild(PvPConfig.Remotos.SnapshotPvP) :: RemoteEvent
	local estadoRemoto = remotos:WaitForChild(PvPConfig.Remotos.EstadoPvP) :: RemoteEvent

	local entrada = EntradaPvP.crear(entradaRemoto)
	local renderizador = RenderizadorPvP.crear(jugador.UserId)
	local renderizadorMapa = RenderizadorMapaPvP.crear()
	local interfaz = InterfazPvP.crear(jugador.UserId)

	renderizadorActivo = renderizador
	renderizadorMapaActivo = renderizadorMapa
	interfazActiva = interfaz

	local estadoActual = PvPConfig.Estados.Waiting
	local localParticipa = false
	local localVivo = false

	table.insert(
		conexiones,
		estadoRemoto.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then
				return
			end
			local estadoAnterior = estadoActual
			estadoActual = payload.estado or PvPConfig.Estados.Waiting

			localParticipa = false
			for _, uid in ipairs(payload.participantes or {}) do
				if uid == jugador.UserId then
					localParticipa = true
					break
				end
			end

			if
				estadoActual ~= PvPConfig.Estados.Running
				and estadoActual ~= PvPConfig.Estados.Waiting
			then
				entrada.reiniciar()
			end

			if estadoActual == PvPConfig.Estados.Waiting and (payload.conectados or 0) == 0 then
				renderizador.limpiar()
				localVivo = false
			elseif
				estadoActual == PvPConfig.Estados.Running
				and estadoAnterior ~= PvPConfig.Estados.Running
			then
				Sonido.iniciarMusica()
			elseif
				estadoActual == PvPConfig.Estados.Finished
				and estadoAnterior ~= PvPConfig.Estados.Finished
			then
				Sonido.detenerMusica()
				local g = payload.ganador
				if g and g.userId == jugador.UserId then
					Sonido.reproducir("Victoria")
				else
					Sonido.reproducir("Derrota")
				end
			end

			interfaz.actualizarEstado(payload)
		end)
	)

	table.insert(
		conexiones,
		snapshotRemoto.OnClientEvent:Connect(function(snapshot: any)
			if type(snapshot) ~= "table" then
				return
			end
			localVivo = false
			for _, s in ipairs(snapshot.j or {}) do
				if s.id == jugador.UserId then
					localVivo = s.a == true
					break
				end
			end
			renderizador.aplicarSnapshot(snapshot)
			renderizadorMapa.aplicarSnapshot(snapshot)
			interfaz.actualizarSnapshot(snapshot)
		end)
	)

	table.insert(
		conexiones,
		UserInputService.InputBegan:Connect(function(input: InputObject, procesado: boolean)
			if not procesado and input.KeyCode == Enum.KeyCode.M then
				Sonido.alternarSilencio()
			end
		end)
	)

	table.insert(
		conexiones,
		RunService.RenderStepped:Connect(function(dt: number)
			local puedeMoverse = (
				estadoActual == PvPConfig.Estados.Running
				or estadoActual == PvPConfig.Estados.Waiting
			)
				and localParticipa
				and localVivo
			entrada.actualizar(puedeMoverse)
			local dx, dz = entrada.obtenerDireccionLocal()
			renderizador.dibujar(dt, dx, dz, puedeMoverse, estadoActual)
			renderizadorMapa.actualizar(os.clock())
		end)
	)
end

function ControladorPvP.detener()
	if not activo then
		return
	end
	activo = false
	for _, conn in ipairs(conexiones) do
		conn:Disconnect()
	end
	table.clear(conexiones)
	Sonido.detenerMusica()
	if renderizadorActivo then
		renderizadorActivo.destruir()
		renderizadorActivo = nil
	end
	if renderizadorMapaActivo then
		renderizadorMapaActivo.destruir()
		renderizadorMapaActivo = nil
	end
	if interfazActiva then
		interfazActiva.destruir()
		interfazActiva = nil
	end
end

return ControladorPvP
