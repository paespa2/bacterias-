--[[
	PanelDiagnosticoPvP.luau
	Panel de telemetría activable mediante F3 con cuatro bloques diferenciados:
	1) Rendimiento (FPS actual/promedio/mínimo, dt promedio y variación, calidad, VFX).
	2) Red (Ping RTT, Snapshots/s, intervalo medio, jitter de llegada, edad real y bytes).
	3) Predicción local (secuencias, error actual / p95 / pico, stalls, posición y velocidad).
	4) Interpolación remota (UserId, buffer, retraso adaptativo, modo y porcentajes, edad, extrap y saltos).
]]

local Players = game:GetService("Players")

local PanelDiagnosticoPvP = {}

local VENTANA_FPS = 45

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
	panel.Size = UDim2.fromOffset(396, 338)
	panel.Position = UDim2.fromOffset(14, 120)
	panel.BackgroundColor3 = Color3.fromRGB(10, 16, 24)
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(70, 210, 215)
	stroke.Transparency = 0.42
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
	titulo.Text = "DIAGNÓSTICO DE MOVIMIENTO Y RED [F3]"
	titulo.Parent = panel

	local cuerpo = Instance.new("TextLabel")
	cuerpo.Name = "Cuerpo"
	cuerpo.Size = UDim2.new(1, -16, 1, -34)
	cuerpo.Position = UDim2.fromOffset(8, 28)
	cuerpo.BackgroundTransparency = 1
	cuerpo.Font = Enum.Font.Code
	cuerpo.TextSize = 11
	cuerpo.TextXAlignment = Enum.TextXAlignment.Left
	cuerpo.TextYAlignment = Enum.TextYAlignment.Top
	cuerpo.TextColor3 = Color3.fromRGB(220, 238, 242)
	cuerpo.Text = ""
	cuerpo.Parent = panel

	local visible = false
	local dts: { number } = {}
	local idxDt = 0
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
		local dtClamped = math.clamp(dt, 0.001, 0.5)
		idxDt = (idxDt % VENTANA_FPS) + 1
		dts[idxDt] = dtClamped

		if not visible or not tel then
			return
		end

		local ahora = os.clock()
		if ahora < proxRefresco then
			return
		end
		proxRefresco = ahora + 0.125 -- 8 Hz controlado

		local suma = 0
		local maxDt = 0
		local count = #dts
		for i = 1, count do
			local d = dts[i]
			suma += d
			if d > maxDt then
				maxDt = d
			end
		end
		local dtProm = suma / math.max(1, count)
		local varSuma = 0
		for i = 1, count do
			local dif = dts[i] - dtProm
			varSuma += dif * dif
		end
		local jitterFrameMs = math.sqrt(varSuma / math.max(1, count)) * 1000
		local fpsActual = 1 / dtClamped
		local fpsProm = 1 / dtProm
		local fpsMin = 1 / math.max(1e-4, maxDt)

		local velMag = math.sqrt((tel.vx or 0) ^ 2 + (tel.vz or 0) ^ 2)
		local rem = tel.remoto or {}
		local txtAssets = if tel.assetsListos
			then string.format("%d/%d OK", tel.assetsCargados or 0, tel.assetsTotal or 0)
			else string.format(
				"%d/%d (err %d)",
				tel.assetsCargados or 0,
				tel.assetsTotal or 0,
				tel.assetsFallidos or 0
			)

		cuerpo.Text = string.format(
			"[RENDIMIENTO] Cal: %s | Assets: %s\n"
				.. "FPS: %.0f | Prom: %.0f | Min: %.0f (%.1f±%.1f ms)\n"
				.. "VFX activos: %d | Anim: %s [F%d]\n"
				.. "[RED] Ping RTT: %.0f ms | Snap: %.1f Hz (%d B)\n"
				.. "Int: %.1f ms | Jitter: %.1f ms | Edad: %.0f ms\n"
				.. "[PREDICCIÓN] Seq: %d / Conf: %d (%d pend)\n"
				.. "Err: %.3f | p95: %.3f | Pico: %.3f st (Stall:%d)\n"
				.. "Vis:(%.1f,%.1f) Auth:(%.1f,%.1f) Vel:%.1f st/s\n"
				.. "[REMOTO %s] Buf: %d | Retraso: %.0f ms\n"
				.. "Modo: %s (H:%.0f%% L:%.0f%% E:%.0f%% Hold:%.0f%%)\n"
				.. "tRnd: %.2f | EdadM: %.0f ms | Extrap: %.0f ms\n"
				.. "Rechazadas: %d | Reinicios: %d | Saltos/s: %.2f",
			tostring(tel.calidad or "Alto"),
			txtAssets,
			fpsActual,
			fpsProm,
			fpsMin,
			dtProm * 1000,
			jitterFrameMs,
			tel.vfxActivos or 0,
			tostring(tel.estadoVisual or "-"),
			tel.cuadroAnim or 0,
			tel.pingMs or 0,
			tel.snapshotHz or 0,
			math.floor((tel.bytesSnapProm or 0) + 0.5),
			tel.intervaloSnapMs or 0,
			tel.jitterSnapMs or 0,
			tel.edadSnapMs or 0,
			tel.seqLocal or 0,
			tel.seqConfirmada or 0,
			tel.pendientes or 0,
			tel.errorUltimo or 0,
			tel.errorP95 or 0,
			tel.errorPico or 0,
			tel.stallsAcumulador or 0,
			tel.visX or 0,
			tel.visZ or 0,
			tel.authX or 0,
			tel.authZ or 0,
			velMag,
			if (rem.userId or 0) ~= 0 then tostring(rem.userId) else "Ninguno",
			rem.profundidad or 0,
			rem.retrasoMs or 0,
			tostring(rem.modo or tel.modoInterp or "-"),
			rem.pctHermite or 0,
			rem.pctLineal or 0,
			rem.pctExtrap or 0,
			rem.pctHold or 0,
			rem.tRender or 0,
			rem.edadMuestraMs or 0,
			rem.extrapMs or 0,
			rem.rechazadas or 0,
			rem.reinicios or 0,
			rem.saltosPorSeg or 0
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
