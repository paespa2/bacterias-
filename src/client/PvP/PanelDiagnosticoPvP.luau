--[[
	PanelDiagnosticoPvP.luau
	Panel de telemetría activable mediante F3 para inspeccionar en vivo:
	FPS, tasa y edad de snapshots, ping, secuencia local/confirmada, error de predicción,
	posición visual vs autoritativa, velocidad, modo de interpolación, VFX y calidad.
]]

local Players = game:GetService("Players")

local PanelDiagnosticoPvP = {}

function PanelDiagnosticoPvP.crear()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local previo = playerGui:FindFirstChild("ColoniaDiagnosticoF3")
	if previo then
		previo:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "ColoniaDiagnosticoF3"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.Parent = playerGui

	local panel = Instance.new("Frame")
	panel.Name = "PanelF3"
	panel.Size = UDim2.fromOffset(315, 224)
	panel.Position = UDim2.fromOffset(14, 120)
	panel.BackgroundColor3 = Color3.fromRGB(10, 16, 24)
	panel.BackgroundTransparency = 0.14
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(70, 210, 215)
	stroke.Transparency = 0.45
	stroke.Thickness = 1.5
	stroke.Parent = panel

	local titulo = Instance.new("TextLabel")
	titulo.Size = UDim2.new(1, -16, 0, 22)
	titulo.Position = UDim2.fromOffset(8, 6)
	titulo.BackgroundTransparency = 1
	titulo.Font = Enum.Font.Code
	titulo.TextSize = 13
	titulo.TextXAlignment = Enum.TextXAlignment.Left
	titulo.TextColor3 = Color3.fromRGB(120, 245, 225)
	titulo.Text = "DIAGNÓSTICO DE MOVIMIENTO [F3]"
	titulo.Parent = panel

	local cuerpo = Instance.new("TextLabel")
	cuerpo.Name = "Cuerpo"
	cuerpo.Size = UDim2.new(1, -16, 1, -34)
	cuerpo.Position = UDim2.fromOffset(8, 28)
	cuerpo.BackgroundTransparency = 1
	cuerpo.Font = Enum.Font.Code
	cuerpo.TextSize = 12
	cuerpo.TextXAlignment = Enum.TextXAlignment.Left
	cuerpo.TextYAlignment = Enum.TextYAlignment.Top
	cuerpo.TextColor3 = Color3.fromRGB(220, 238, 242)
	cuerpo.Text = ""
	cuerpo.Parent = panel

	local visible = false
	local dtSuave = 1 / 60
	local proxRefresco = 0

	gui:GetAttributeChangedSignal("MostrarF3"):Connect(function()
		local val = gui:GetAttribute("MostrarF3") == true
		visible = val
		panel.Visible = val
		proxRefresco = 0
	end)

	local api = {}

	function api.alternar(): boolean
		visible = not visible
		panel.Visible = visible
		return visible
	end

	function api.establecerVisible(v: boolean)
		visible = v
		panel.Visible = v
	end

	function api.estaVisible(): boolean
		return visible
	end

	function api.actualizar(dt: number, tel: { [string]: any }?)
		dtSuave += (math.clamp(dt, 0.001, 0.25) - dtSuave) * 0.1
		if not visible or not tel then
			return
		end

		local ahora = os.clock()
		if ahora < proxRefresco then
			return
		end
		proxRefresco = ahora + 0.12

		local fps = 1 / math.max(1e-4, dtSuave)
		local velMag = math.sqrt((tel.vx or 0) ^ 2 + (tel.vz or 0) ^ 2)
		cuerpo.Text = string.format(
			"FPS: %.0f (%.1f ms) | Cal: %s\n"
				.. "Snapshots: %.1f Hz | Edad: %.0f ms\n"
				.. "Ping estimado: %.0f ms | Interp: %s\n"
				.. "Seq local: %d | Conf: %d (%d pend)\n"
				.. "Error pred: %.3f (pico %.3f) st\n"
				.. "Vis: (%.1f, %.1f) | Auth: (%.1f, %.1f)\n"
				.. "Vel: %.1f st/s (%.1f, %.1f)\n"
				.. "VFX activos: %d",
			fps,
			dtSuave * 1000,
			tostring(tel.calidad or "Alto"),
			tel.snapshotHz or 0,
			tel.edadSnapMs or 0,
			tel.pingMs or 0,
			tostring(tel.modoInterp or "-"),
			tel.seqLocal or 0,
			tel.seqConfirmada or 0,
			tel.pendientes or 0,
			tel.errorUltimo or 0,
			tel.errorPico or 0,
			tel.visX or 0,
			tel.visZ or 0,
			tel.authX or 0,
			tel.authZ or 0,
			velMag,
			tel.vx or 0,
			tel.vz or 0,
			tel.vfxActivos or 0
		)
	end

	function api.destruir()
		if gui then
			gui:Destroy()
		end
	end

	return api
end

return PanelDiagnosticoPvP
