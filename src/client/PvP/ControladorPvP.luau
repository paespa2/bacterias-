--[[
	ControladorPvP.luau
	Orquesta el cliente PvP: conecta EstadoPvP/SnapshotPvP/EntradaPvP, coordina el sistema
	compartido EfectosVisualesPvP, el renderizador con predicción/interpolación/cámara Spring,
	la animación del mapa, los perfiles de calidad [G] y el panel diagnóstico [F3].
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local Sonido = require(carpetaShared:WaitForChild("Sonido"))

local EntradaPvP = require(script.Parent:WaitForChild("EntradaPvP"))
local EfectosVisualesPvP = require(script.Parent:WaitForChild("EfectosVisualesPvP"))
local RenderizadorPvP = require(script.Parent:WaitForChild("RenderizadorPvP"))
local RenderizadorMapaPvP = require(script.Parent:WaitForChild("RenderizadorMapaPvP"))
local InterfazPvP = require(script.Parent:WaitForChild("InterfazPvP"))
local PanelDiagnosticoPvP = require(script.Parent:WaitForChild("PanelDiagnosticoPvP"))

local ControladorPvP = {}

local activo = false
local conexiones: { RBXScriptConnection } = {}
local vfxActivo: any = nil
local renderizadorActivo: any = nil
local renderizadorMapaActivo: any = nil
local interfazActiva: any = nil
local diagnosticoActivo: any = nil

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

	local vfx = EfectosVisualesPvP.crear()
	local entrada = EntradaPvP.crear(entradaRemoto)
	local renderizador = RenderizadorPvP.crear(jugador.UserId, vfx)
	local renderizadorMapa = RenderizadorMapaPvP.crear(vfx)
	local interfaz = InterfazPvP.crear(jugador.UserId)
	local diagnostico = PanelDiagnosticoPvP.crear()

	vfxActivo = vfx
	renderizadorActivo = renderizador
	renderizadorMapaActivo = renderizadorMapa
	interfazActiva = interfaz
	diagnosticoActivo = diagnostico

	local ordenCalidad = PvPConfig.Calidad.Orden
	local idxCalidad = #ordenCalidad -- "Alto" por defecto

	local function aplicarCalidad(idx: number)
		idxCalidad = ((idx - 1) % #ordenCalidad) + 1
		local nombre = ordenCalidad[idxCalidad]
		renderizador.establecerCalidad(nombre)
		renderizadorMapa.establecerCalidad(nombre)
		interfaz.establecerCalidadTexto(nombre)
	end

	local function ciclarCalidad()
		aplicarCalidad(idxCalidad + 1)
	end

	interfaz.onCambiarCalidad(ciclarCalidad)
	aplicarCalidad(idxCalidad)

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
			if procesado then
				return
			end
			if input.KeyCode == Enum.KeyCode.M then
				Sonido.alternarSilencio()
			elseif input.KeyCode == Enum.KeyCode.F3 then
				diagnostico.alternar()
			elseif input.KeyCode == Enum.KeyCode.G then
				ciclarCalidad()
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
			local dx, dz = entrada.muestrear(puedeMoverse)
			renderizador.dibujar(
				dt,
				dx,
				dz,
				puedeMoverse,
				estadoActual,
				function(sx: number, sz: number, enMov: boolean): (number?, number?, number?)
					return entrada.emitirPaso(sx, sz, enMov)
				end
			)
			renderizadorMapa.actualizar(os.clock())
			diagnostico.actualizar(
				dt,
				if diagnostico.estaVisible() then renderizador.obtenerTelemetria() else nil
			)
		end)
	)
end

function ControladorPvP.obtenerTelemetria(): { [string]: any }?
	if renderizadorActivo then
		return renderizadorActivo.obtenerTelemetria()
	end
	return nil
end

function ControladorPvP.alternarDiagnostico(estado: boolean?)
	if not diagnosticoActivo then
		return
	end
	if estado ~= nil then
		diagnosticoActivo.establecerVisible(estado)
	else
		diagnosticoActivo.alternar()
	end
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
	if vfxActivo then
		vfxActivo.destruir()
		vfxActivo = nil
	end
	if interfazActiva then
		interfazActiva.destruir()
		interfazActiva = nil
	end
	if diagnosticoActivo then
		diagnosticoActivo.destruir()
		diagnosticoActivo = nil
	end
end

return ControladorPvP
