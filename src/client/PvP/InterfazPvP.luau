--[[
	InterfazPvP.luau
	HUD microscópico para el modo PvP: temporizador, vida, eliminaciones/muertes,
	estado de partida, cuenta regresiva, tabla de posiciones, reaparición y resultados.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local Assets = require(carpetaShared:WaitForChild("Assets"))

local InterfazPvP = {}

local FUENTE = Enum.Font.GothamBold
local Estados = PvPConfig.Estados

local function crear(clase: string, props: { [string]: any }, padre: Instance?): any
	local inst = Instance.new(clase)
	for k, v in pairs(props) do
		(inst :: any)[k] = v
	end
	inst.Parent = padre
	return inst
end

local function redondear(inst: Instance, radio: number)
	crear("UICorner", { CornerRadius = UDim.new(0, radio) }, inst)
end

local function bordeGlass(inst: Instance, color: Color3?, transp: number?)
	crear("UIStroke", {
		Color = color or Color3.fromRGB(68, 200, 215),
		Transparency = transp or 0.58,
		Thickness = 1.2,
	}, inst)
end

local function formatoTiempo(seg: number): string
	local s = math.max(0, math.floor(seg))
	return string.format("%02d:%02d", s // 60, s % 60)
end

function InterfazPvP.crear(localUserId: number)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local anterior = playerGui:FindFirstChild("ColoniaPvPHud")
	if anterior then
		anterior:Destroy()
	end

	local gui = crear("ScreenGui", {
		Name = "ColoniaPvPHud",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
	}, playerGui) :: ScreenGui

	-- Barra superior: estado y temporizador
	local barraTop = crear("Frame", {
		Size = UDim2.fromOffset(330, 58),
		Position = UDim2.new(0.5, -165, 0, 14),
		BackgroundColor3 = Color3.fromRGB(11, 20, 30),
		BackgroundTransparency = 0.14,
		BorderSizePixel = 0,
	}, gui) :: Frame
	redondear(barraTop, 14)
	bordeGlass(barraTop, Color3.fromRGB(78, 220, 225), 0.52)

	local lblEstado = crear("TextLabel", {
		Size = UDim2.new(1, -16, 0, 20),
		Position = UDim2.fromOffset(8, 4),
		BackgroundTransparency = 1,
		Font = FUENTE,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(130, 235, 205),
		Text = "ESPERANDO JUGADORES",
	}, barraTop) :: TextLabel

	local lblTiempo = crear("TextLabel", {
		Size = UDim2.new(1, -16, 0, 28),
		Position = UDim2.fromOffset(8, 24),
		BackgroundTransparency = 1,
		Font = FUENTE,
		TextSize = 24,
		TextColor3 = Color3.fromRGB(245, 250, 250),
		Text = "03:00",
	}, barraTop) :: TextLabel

	-- Etiqueta espectador / espera
	local lblEspectador = crear("TextLabel", {
		Size = UDim2.fromOffset(380, 28),
		Position = UDim2.new(0.5, -190, 0, 76),
		BackgroundColor3 = Color3.fromRGB(24, 32, 44),
		BackgroundTransparency = 0.2,
		Font = FUENTE,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(255, 215, 110),
		Text = "",
		Visible = false,
	}, gui) :: TextLabel
	redondear(lblEspectador, 10)

	-- Tabla de posiciones en vivo (arriba derecha)
	local panelTabla = crear("Frame", {
		Size = UDim2.fromOffset(244, 158),
		Position = UDim2.new(1, -258, 0, 14),
		BackgroundColor3 = Color3.fromRGB(11, 20, 30),
		BackgroundTransparency = 0.18,
		BorderSizePixel = 0,
	}, gui) :: Frame
	redondear(panelTabla, 12)
	bordeGlass(panelTabla, Color3.fromRGB(78, 210, 215), 0.6)

	local btnCalidad = crear("TextButton", {
		Name = "BtnCalidad",
		Size = UDim2.fromOffset(146, 26),
		Position = UDim2.new(1, -160, 0, 178),
		BackgroundColor3 = Color3.fromRGB(12, 22, 34),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Font = FUENTE,
		TextSize = 12,
		TextColor3 = Color3.fromRGB(150, 230, 225),
		Text = "Calidad: Alto [G]",
		AutoButtonColor = true,
	}, gui) :: TextButton
	redondear(btnCalidad, 8)
	bordeGlass(btnCalidad, Color3.fromRGB(70, 195, 205), 0.55)

	crear("TextLabel", {
		Size = UDim2.new(1, -12, 0, 24),
		Position = UDim2.fromOffset(8, 4),
		BackgroundTransparency = 1,
		Font = FUENTE,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(160, 215, 200),
		Text = "🧬 CLASIFICACIÓN (K / D)",
	}, panelTabla)

	local filasTabla: { TextLabel } = {}
	for i = 1, PvPConfig.MaxJugadores do
		local fila = crear("TextLabel", {
			Size = UDim2.new(1, -16, 0, 26),
			Position = UDim2.fromOffset(8, 30 + (i - 1) * 30),
			BackgroundColor3 = Color3.fromRGB(22, 34, 46),
			BackgroundTransparency = 0.3,
			Font = FUENTE,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.fromRGB(235, 245, 245),
			Text = "",
			Visible = false,
		}, panelTabla) :: TextLabel
		redondear(fila, 6)
		filasTabla[i] = fila
	end

	-- HUD inferior del jugador local (vida, kills, muertes)
	local panelJugador = crear("Frame", {
		Size = UDim2.fromOffset(360, 72),
		Position = UDim2.new(0.5, -180, 1, -88),
		BackgroundColor3 = Color3.fromRGB(11, 20, 30),
		BackgroundTransparency = 0.14,
		BorderSizePixel = 0,
	}, gui) :: Frame
	redondear(panelJugador, 14)
	bordeGlass(panelJugador, Color3.fromRGB(78, 220, 225), 0.55)

	local vidaFondo = crear("Frame", {
		Size = UDim2.new(1, -24, 0, 22),
		Position = UDim2.fromOffset(12, 10),
		BackgroundColor3 = Color3.fromRGB(26, 36, 46),
		BorderSizePixel = 0,
	}, panelJugador) :: Frame
	redondear(vidaFondo, 8)

	local vidaRelleno = crear("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(80, 235, 160),
		BorderSizePixel = 0,
	}, vidaFondo) :: Frame
	redondear(vidaRelleno, 8)

	local lblVida = crear("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = FUENTE,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextStrokeTransparency = 0.4,
		Text = "100 / 100",
	}, vidaFondo) :: TextLabel

	local lblStats = crear("TextLabel", {
		Size = UDim2.new(1, -24, 0, 24),
		Position = UDim2.fromOffset(12, 38),
		BackgroundTransparency = 1,
		Font = FUENTE,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(220, 235, 235),
		Text = "☠ 0   ·   💀 0   ·   WASD / Joystick",
	}, panelJugador) :: TextLabel

	-- Cuenta regresiva central
	local lblCuenta = crear("TextLabel", {
		Size = UDim2.fromOffset(280, 110),
		Position = UDim2.new(0.5, -140, 0.35, -55),
		BackgroundColor3 = Color3.fromRGB(10, 18, 26),
		BackgroundTransparency = 0.25,
		Font = FUENTE,
		TextSize = 48,
		TextColor3 = Color3.fromRGB(110, 255, 210),
		Text = "",
		Visible = false,
	}, gui) :: TextLabel
	redondear(lblCuenta, 18)

	-- Aviso de muerte / reaparición
	local lblReaparicion = crear("TextLabel", {
		Size = UDim2.fromOffset(360, 64),
		Position = UDim2.new(0.5, -180, 0.42, -32),
		BackgroundColor3 = Color3.fromRGB(35, 14, 22),
		BackgroundTransparency = 0.2,
		Font = FUENTE,
		TextSize = 20,
		TextColor3 = Color3.fromRGB(255, 130, 145),
		Text = "",
		Visible = false,
	}, gui) :: TextLabel
	redondear(lblReaparicion, 14)

	-- Panel de fin de ronda (ganador y clasificación)
	local panelFin = crear("Frame", {
		Size = UDim2.fromOffset(420, 290),
		Position = UDim2.new(0.5, -210, 0.5, -145),
		BackgroundColor3 = Color3.fromRGB(12, 20, 28),
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Visible = false,
	}, gui) :: Frame
	redondear(panelFin, 18)

	local lblGanador = crear("TextLabel", {
		Size = UDim2.new(1, -24, 0, 48),
		Position = UDim2.fromOffset(12, 14),
		BackgroundTransparency = 1,
		Font = FUENTE,
		TextSize = 24,
		TextColor3 = Color3.fromRGB(255, 220, 100),
		Text = "🏆 FIN DE RONDA",
	}, panelFin) :: TextLabel

	local lblSubFin = crear("TextLabel", {
		Size = UDim2.new(1, -24, 0, 24),
		Position = UDim2.fromOffset(12, 62),
		BackgroundTransparency = 1,
		Font = FUENTE,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(165, 215, 205),
		Text = "",
	}, panelFin) :: TextLabel

	local lblClasifFin = crear("TextLabel", {
		Size = UDim2.new(1, -32, 0, 150),
		Position = UDim2.fromOffset(16, 96),
		BackgroundColor3 = Color3.fromRGB(18, 28, 38),
		BackgroundTransparency = 0.3,
		Font = FUENTE,
		TextSize = 15,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = Color3.fromRGB(240, 248, 248),
		Text = "",
	}, panelFin) :: TextLabel
	redondear(lblClasifFin, 10)

	local lblSiguiente = crear("TextLabel", {
		Size = UDim2.new(1, -24, 0, 24),
		Position = UDim2.new(0, 12, 1, -34),
		BackgroundTransparency = 1,
		Font = FUENTE,
		TextSize = 13,
		TextColor3 = Color3.fromRGB(140, 185, 185),
		Text = "",
	}, panelFin) :: TextLabel

	-- Leyenda compacta de elementos del mapa con iconos reales (arriba izquierda)
	local panelLeyenda = crear("Frame", {
		Size = UDim2.fromOffset(260, 102),
		Position = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(11, 20, 30),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
	}, gui) :: Frame
	redondear(panelLeyenda, 10)
	bordeGlass(panelLeyenda, Color3.fromRGB(72, 205, 210), 0.58)

	local filasLeyenda = {
		{
			icon = Assets.resolver(Assets.PvP.IconosUI.ATP),
			txt = "Núcleo ATP: +20% ataque (8s)",
			col = Color3.fromRGB(255, 225, 110),
		},
		{
			icon = Assets.resolver(Assets.PvP.IconosUI.Nutrient),
			txt = "Nutriente: +20 vida",
			col = Color3.fromRGB(135, 255, 145),
		},
		{
			icon = Assets.resolver(Assets.PvP.IconosUI.Biofilm),
			txt = "Biopelícula: -20% velocidad",
			col = Color3.fromRGB(90, 235, 220),
		},
		{
			icon = Assets.resolver(Assets.PvP.IconosUI.Toxic),
			txt = "Toxina: -4 vida/s tras 0.75s",
			col = Color3.fromRGB(245, 110, 160),
		},
	}
	for idx, item in ipairs(filasLeyenda) do
		local yOff = 6 + (idx - 1) * 23
		if item.icon then
			crear("ImageLabel", {
				Size = UDim2.fromOffset(18, 18),
				Position = UDim2.fromOffset(8, yOff + 1),
				BackgroundTransparency = 1,
				Image = item.icon,
			}, panelLeyenda)
		end
		crear("TextLabel", {
			Size = UDim2.new(1, -34, 0, 20),
			Position = UDim2.fromOffset(30, yOff),
			BackgroundTransparency = 1,
			Font = FUENTE,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = item.col,
			Text = item.txt,
		}, panelLeyenda)
	end

	-- Notificación breve de eventos ambientales / objetivos (auto-oculta)
	local lblAlerta = crear("TextLabel", {
		Size = UDim2.fromOffset(360, 34),
		Position = UDim2.new(0.5, -180, 0, 108),
		BackgroundColor3 = Color3.fromRGB(14, 24, 36),
		BackgroundTransparency = 0.15,
		Font = FUENTE,
		TextSize = 15,
		TextColor3 = Color3.fromRGB(255, 225, 110),
		Text = "",
		Visible = false,
	}, gui) :: TextLabel
	redondear(lblAlerta, 10)

	local ultimoEstado: any = nil
	local alertaHasta = 0
	local ultimoCapturador: string? = nil
	local estadoNucleoPrevio = "Disponible"
	local estabaEnBio = false
	local estabaEnTox = false
	local estabaDanadoTox = false

	local function mostrarAlerta(texto: string, color: Color3, duracion: number?)
		lblAlerta.Text = texto
		lblAlerta.TextColor3 = color
		lblAlerta.Visible = true
		alertaHasta = os.clock() + (duracion or 2.4)
	end

	local callbackCalidad: (() -> ())? = nil
	btnCalidad.MouseButton1Click:Connect(function()
		if callbackCalidad then
			callbackCalidad()
		end
	end)

	local api = {}

	function api.onCambiarCalidad(cb: () -> ())
		callbackCalidad = cb
	end

	function api.establecerCalidadTexto(nombre: string)
		btnCalidad.Text = string.format("Calidad: %s [G]", nombre)
	end

	function api.actualizarEstado(payload: any)
		ultimoEstado = payload
		local est = payload.estado

		if est == Estados.Waiting then
			lblEstado.Text = string.format(
				"ESPERANDO JUGADORES (%d/%d) · PRÁCTICA",
				payload.conectados or 0,
				payload.minJugadores or PvPConfig.MinJugadores
			)
			lblTiempo.Text = formatoTiempo(PvPConfig.DuracionPartida)
			lblCuenta.Visible = false
			lblReaparicion.Visible = false
			panelFin.Visible = false
			lblEspectador.Visible = false
		elseif est == Estados.Countdown then
			lblEstado.Text = "PREPARANDO COMBATE"
			lblTiempo.Text = formatoTiempo(PvPConfig.DuracionPartida)
			lblCuenta.Text = tostring(payload.restante or 0)
			lblCuenta.Visible = true
			lblReaparicion.Visible = false
			panelFin.Visible = false
		elseif est == Estados.Running then
			lblEstado.Text = "COMBATE PvP"
			lblTiempo.Text = formatoTiempo(payload.restante or 0)
			lblCuenta.Visible = false
			panelFin.Visible = false
		elseif est == Estados.Finished then
			lblEstado.Text = "RONDA FINALIZADA"
			lblTiempo.Text = "00:00"
			lblCuenta.Visible = false
			lblReaparicion.Visible = false

			local g = payload.ganador
			if g then
				local sufijo = if g.porAbandono then " (por abandono)" else ""
				lblGanador.Text = string.format("🏆 %s%s", g.nombre, sufijo)
				lblSubFin.Text = string.format("%d eliminaciones", g.eliminaciones)
			else
				lblGanador.Text = "RONDA TERMINADA"
				lblSubFin.Text = "Sin ganador"
			end

			local lineas = {}
			for idx, fila in ipairs(payload.clasificacion or {}) do
				table.insert(
					lineas,
					string.format(
						" #%d  %s   —   ☠ %d  /  💀 %d",
						idx,
						fila.nombre,
						fila.eliminaciones,
						fila.muertes
					)
				)
			end
			lblClasifFin.Text = if #lineas > 0
				then table.concat(lineas, "\n")
				else "Sin participantes"
			lblSiguiente.Text = string.format("Siguiente ronda en %d s...", payload.restante or 0)
			panelFin.Visible = true
		end

		if est == Estados.Countdown or est == Estados.Running then
			local participa = false
			for _, uid in ipairs(payload.participantes or {}) do
				if uid == localUserId then
					participa = true
					break
				end
			end
			if not participa then
				lblEspectador.Text = "👁️ MODO ESPECTADOR · Entrarás en la siguiente ronda"
				lblEspectador.Visible = true
			else
				lblEspectador.Visible = false
			end
		end
	end

	function api.actualizarSnapshot(snapshot: any)
		if ultimoEstado and ultimoEstado.estado == Estados.Running then
			lblTiempo.Text = formatoTiempo(snapshot.t or 0)
		end

		local jugadores = snapshot.j or {}
		local localData: any = nil

		for i = 1, PvPConfig.MaxJugadores do
			local s = jugadores[i]
			local fila = filasTabla[i]
			if s then
				local marca = if s.id == localUserId then "▶ " else "  "
				local vivoTag = if s.a then "" else " 💀"
				fila.Text = string.format("%s%d. %s  (%d/%d)%s", marca, i, s.n, s.k, s.d, vivoTag)
				fila.BackgroundColor3 = if s.id == localUserId
					then Color3.fromRGB(32, 62, 66)
					else Color3.fromRGB(22, 34, 46)
				fila.Visible = true
			else
				fila.Visible = false
			end
		end

		for _, s in ipairs(jugadores) do
			if s.id == localUserId then
				localData = s
				break
			end
		end

		if localData then
			panelJugador.Visible = true
			local frac = math.clamp(localData.v / math.max(1, localData.vm), 0, 1)
			vidaRelleno.Size = UDim2.fromScale(frac, 1)
			vidaRelleno.BackgroundColor3 = if localData.p
				then Color3.fromRGB(115, 220, 255)
				elseif frac > 0.5 then Color3.fromRGB(80, 235, 160)
				elseif frac > 0.25 then Color3.fromRGB(255, 200, 70)
				else Color3.fromRGB(255, 90, 110)

			lblVida.Text = string.format("%d / %d", localData.v, localData.vm)
			local tags = {}
			if localData.p then
				table.insert(tags, "🛡️ PROTEGIDO")
			end
			if localData.ba then
				table.insert(tags, string.format("⚡ +20%% ATQ %.0fs", localData.br or 0))
			end
			if localData.bp then
				table.insert(tags, "🌀 LENTO -20%")
			end
			if localData.tx then
				table.insert(tags, if localData.ta then "☣️ DAÑO TÓXICO" else "☣️ TOXINA")
			end
			local sufijoTags = if #tags > 0 then "  ·  " .. table.concat(tags, " · ") else ""
			lblStats.Text =
				string.format("☠ %d   ·   💀 %d%s", localData.k, localData.d, sufijoTags)

			-- Avisos breves reactivos de objetivos y terreno
			if localData.cur then
				mostrarAlerta(
					"💚 +20 VIDA (Reservorio de nutrientes)",
					Color3.fromRGB(125, 255, 130),
					2.0
				)
			elseif localData.tx and not estabaEnTox then
				mostrarAlerta(
					"☣️ ZONA TÓXICA · Sal antes de 0.75 s",
					Color3.fromRGB(255, 110, 155),
					2.2
				)
			elseif localData.ta and not estabaDanadoTox then
				mostrarAlerta(
					"☣️ ¡RECIBIENDO DAÑO TÓXICO!",
					Color3.fromRGB(255, 75, 115),
					2.0
				)
			elseif localData.bp and not estabaEnBio then
				mostrarAlerta(
					"🌀 BIOPELÍCULA · Velocidad -20%",
					Color3.fromRGB(90, 235, 220),
					2.0
				)
			end
			estabaEnBio = localData.bp == true
			estabaEnTox = localData.tx == true
			estabaDanadoTox = localData.ta == true

			if not localData.a and ultimoEstado and ultimoEstado.estado == Estados.Running then
				lblReaparicion.Text =
					string.format("💀 ELIMINADO · Reapareces en %.1f s", localData.r or 0)
				lblReaparicion.Visible = true
			else
				lblReaparicion.Visible = false
			end
		else
			panelJugador.Visible = false
			lblReaparicion.Visible = false
			estabaEnBio = false
			estabaEnTox = false
			estabaDanadoTox = false
		end

		-- Alerta global cuando alguien captura el NucleoATP
		local mapa = snapshot.m
		if mapa and mapa.n then
			local nuc = mapa.n
			if
				nuc.e == "Enfriamiento"
				and estadoNucleoPrevio ~= "Enfriamiento"
				and nuc.u
				and nuc.u ~= ""
			then
				ultimoCapturador = nuc.u
				mostrarAlerta(
					string.format(
						"⚡ %s capturó el Núcleo ATP (+20%% ataque)",
						ultimoCapturador :: string
					),
					Color3.fromRGB(255, 225, 95),
					2.8
				)
			elseif nuc.e == "Disponible" and estadoNucleoPrevio == "Enfriamiento" then
				mostrarAlerta(
					"⚡ ¡Núcleo ATP disponible en el centro!",
					Color3.fromRGB(115, 255, 225),
					2.4
				)
			end
			estadoNucleoPrevio = nuc.e
		end

		if lblAlerta.Visible and os.clock() >= alertaHasta then
			lblAlerta.Visible = false
		end
	end

	function api.destruir()
		if gui then
			gui:Destroy()
		end
	end

	return api
end

return InterfazPvP
