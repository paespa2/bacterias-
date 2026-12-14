--[[
	RenderizadorPvP.luau
	Representación visual independiente del estado autoritativo:
	- Dibuja bacterias (propias y remotas) y proyectiles con object pooling + BulkMoveTo.
	- Interpola jugadores remotos y aplica predicción visual ligera corregida al jugador local.
	- Oculta los avatares humanos de Roblox para todos los jugadores y mantiene la cámara cenital.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local Assets = require(carpetaShared:WaitForChild("Assets"))
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local Sonido = require(carpetaShared:WaitForChild("Sonido"))

local RenderizadorPvP = {}

local ROT = CFrame.Angles(0, 0, math.rad(90))
local Y_BASE = 0.6
local COLOR_NUCLEO = Color3.fromRGB(235, 255, 250)
local COLOR_ESCUDO = Color3.fromRGB(120, 225, 255)
local COLOR_PROYECTIL = Color3.fromRGB(255, 235, 110)
local COLOR_GOLPE = Color3.fromRGB(255, 255, 255)

type VisualBacteria = {
	userId: number,
	nombre: string,
	colorBase: Color3,
	cuerpo: Part,
	nucleo: Part,
	escudo: Part,
	etiqueta: BillboardGui,
	lblNombre: TextLabel,
	barraRelleno: Frame,
	visX: number,
	visZ: number,
	objX: number,
	objZ: number,
	vida: number,
	vidaMax: number,
	vivo: boolean,
	protegido: boolean,
	flashHasta: number,
}

type EfectoPop = {
	parte: Part,
	x: number,
	z: number,
	radio: number,
	color: Color3,
	inicio: number,
	duracion: number,
}

local function spriteDe(nombre: string): string?
	local id = Assets.Sprites[nombre]
	if not id or id == "" then
		return nil
	end
	if string.find(id, "rbxassetid://", 1, true) then
		return id
	end
	return "rbxassetid://" .. id
end

local function aplicarSprite(p: Part, sprite: string?)
	local gui = p:FindFirstChild("Sprite") :: SurfaceGui?
	if sprite then
		if not gui then
			gui = Instance.new("SurfaceGui")
			gui.Name = "Sprite"
			gui.Face = Enum.NormalId.Right
			gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
			gui.CanvasSize = Vector2.new(128, 128)
			gui.LightInfluence = 0
			gui.Parent = p

			local img = Instance.new("ImageLabel")
			img.Name = "Img"
			img.Size = UDim2.fromScale(1, 1)
			img.BackgroundTransparency = 1
			img.Rotation = Assets.RotacionSprite
			img.Parent = gui
		end
		local img = (gui :: SurfaceGui):FindFirstChild("Img") :: ImageLabel
		img.Image = sprite
		img.ImageColor3 = Color3.new(1, 1, 1);
		(gui :: SurfaceGui).Enabled = true
		p.Transparency = 1
	elseif gui then
		gui.Enabled = false
	end
end

local function crearEtiquetaBacteria(cuerpo: Part, nombre: string): (BillboardGui, TextLabel, Frame)
	local bb = Instance.new("BillboardGui")
	bb.Name = "EtiquetaPvP"
	bb.Size = UDim2.fromOffset(110, 30)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 160
	bb.Adornee = cuerpo
	bb.Parent = cuerpo

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 0.58)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(240, 250, 250)
	lbl.TextStrokeTransparency = 0.35
	lbl.Text = nombre
	lbl.Parent = bb

	local fondoBarra = Instance.new("Frame")
	fondoBarra.Size = UDim2.new(0.8, 0, 0, 5)
	fondoBarra.Position = UDim2.fromScale(0.1, 0.68)
	fondoBarra.BackgroundColor3 = Color3.fromRGB(20, 28, 36)
	fondoBarra.BorderSizePixel = 0
	fondoBarra.Parent = bb

	local relleno = Instance.new("Frame")
	relleno.Size = UDim2.fromScale(1, 1)
	relleno.BackgroundColor3 = Color3.fromRGB(80, 235, 160)
	relleno.BorderSizePixel = 0
	relleno.Parent = fondoBarra

	return bb, lbl, relleno
end

function RenderizadorPvP.crear(localUserId: number)
	local carpeta = Workspace:FindFirstChild("BacteriasPvPLocal") :: Folder?
	if carpeta then
		carpeta:Destroy()
	end
	carpeta = Instance.new("Folder")
	carpeta.Name = "BacteriasPvPLocal"
	carpeta.Parent = Workspace

	local libres: { Part } = {}
	local bacterias: { [number]: VisualBacteria } = {}
	local partesProyectil: { Part } = {}
	local pops: { EfectoPop } = {}
	local ultimoSnapshot: any = nil
	local tiempoSnapshot = 0
	local idsProyectilesVistos: { [number]: boolean } = {}
	local conexiones: { RBXScriptConnection } = {}

	local spriteJugador = spriteDe("Jugador")
	local spriteEspora = spriteDe("Espora")
	local escalaJugador = if spriteJugador then (Assets.Escala.Jugador or 1) else 1
	local escalaEspora = if spriteEspora then (Assets.Escala.Espora or 1) else 1

	local function obtenerParte(
		diametro: number,
		color: Color3,
		transparencia: number?,
		sprite: string?
	): Part
		local p = table.remove(libres)
		if not p then
			p = Instance.new("Part")
			p.Shape = Enum.PartType.Cylinder
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
		end
		p.Size = Vector3.new(0.45, diametro, diametro)
		p.Color = color
		p.Transparency = transparencia or 0
		aplicarSprite(p, sprite)
		p.Parent = carpeta
		return p
	end

	local function soltarParte(p: Part?)
		if not p then
			return
		end
		aplicarSprite(p, nil)
		local bb = p:FindFirstChild("EtiquetaPvP")
		if bb then
			bb:Destroy()
		end
		p.Parent = nil
		table.insert(libres, p)
	end

	local function crearPop(x: number, z: number, color: Color3)
		local p = obtenerParte(2, color, 0.25, nil)
		table.insert(pops, {
			parte = p,
			x = x,
			z = z,
			radio = PvPConfig.RadioBacteria * 1.4,
			color = color,
			inicio = os.clock(),
			duracion = 0.28,
		})
	end

	local function ocultarInstancia(inst: Instance)
		if inst:IsA("BasePart") or inst:IsA("Decal") then
			(inst :: any).Transparency = 1
			if inst:IsA("BasePart") then
				inst.CanCollide = false
			end
		end
	end

	local function ocultarPersonaje(personaje: Model)
		for _, desc in ipairs(personaje:GetDescendants()) do
			ocultarInstancia(desc)
		end
		table.insert(conexiones, personaje.DescendantAdded:Connect(ocultarInstancia))
		local hum = personaje:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		else
			table.insert(
				conexiones,
				personaje.ChildAdded:Connect(function(hijo)
					if hijo:IsA("Humanoid") then
						hijo.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
					end
				end)
			)
		end
	end

	local function observarJugador(player: Player)
		table.insert(conexiones, player.CharacterAdded:Connect(ocultarPersonaje))
		if player.Character then
			ocultarPersonaje(player.Character)
		end
	end

	for _, player in ipairs(Players:GetPlayers()) do
		observarJugador(player)
	end
	table.insert(conexiones, Players.PlayerAdded:Connect(observarJugador))

	local function eliminarVisualBacteria(uid: number)
		local b = bacterias[uid]
		if not b then
			return
		end
		soltarParte(b.cuerpo)
		soltarParte(b.nucleo)
		soltarParte(b.escudo)
		bacterias[uid] = nil
	end

	local function limpiarTodo()
		for uid in pairs(bacterias) do
			eliminarVisualBacteria(uid)
		end
		for i = #partesProyectil, 1, -1 do
			soltarParte(partesProyectil[i])
			partesProyectil[i] = nil
		end
		for i = #pops, 1, -1 do
			soltarParte(pops[i].parte)
			pops[i] = nil
		end
		table.clear(idsProyectilesVistos)
		ultimoSnapshot = nil
	end

	local function asegurarVisualBacteria(s: any): VisualBacteria
		local existente = bacterias[s.id]
		if existente then
			return existente
		end

		local colorBase = PvPConfig.ColoresJugadores[s.c] or PvPConfig.ColoresJugadores[1]
		local diam = PvPConfig.RadioBacteria * 2 * escalaJugador
		local cuerpo = obtenerParte(diam, colorBase, 0, spriteJugador)
		local nucleo = obtenerParte(PvPConfig.RadioBacteria * 0.85, COLOR_NUCLEO, 0, nil)
		local escudo = obtenerParte(PvPConfig.RadioBacteria * 2.7, COLOR_ESCUDO, 0.6, nil)
		local bb, lbl, relleno = crearEtiquetaBacteria(cuerpo, s.n)

		local nuevo: VisualBacteria = {
			userId = s.id,
			nombre = s.n,
			colorBase = colorBase,
			cuerpo = cuerpo,
			nucleo = nucleo,
			escudo = escudo,
			etiqueta = bb,
			lblNombre = lbl,
			barraRelleno = relleno,
			visX = s.x,
			visZ = s.z,
			objX = s.x,
			objZ = s.z,
			vida = s.v,
			vidaMax = s.vm,
			vivo = s.a,
			protegido = s.p,
			flashHasta = 0,
		}
		bacterias[s.id] = nuevo
		return nuevo
	end

	local api = {}

	function api.aplicarSnapshot(snapshot: any)
		ultimoSnapshot = snapshot
		tiempoSnapshot = os.clock()

		local presentes: { [number]: boolean } = {}
		local nuevosIdsProyectil: { [number]: boolean } = {}

		for _, s in ipairs(snapshot.j) do
			presentes[s.id] = true
			local b = asegurarVisualBacteria(s)
			local estabaVivo = b.vivo
			local vidaAnterior = b.vida

			b.objX = s.x
			b.objZ = s.z
			b.vida = s.v
			b.vidaMax = s.vm
			b.vivo = s.a
			b.protegido = s.p
			b.nombre = s.n
			b.lblNombre.Text = s.n

			if s.v < vidaAnterior and s.a then
				b.flashHasta = os.clock() + 0.14
				if s.id == localUserId then
					Sonido.reproducir("DanoJugador")
				else
					Sonido.reproducir("Impacto")
				end
			end

			if estabaVivo and not s.a then
				crearPop(b.visX, b.visZ, b.colorBase)
				Sonido.reproducir("Muerte")
			elseif not estabaVivo and s.a then
				b.visX = s.x
				b.visZ = s.z
				if s.id == localUserId then
					Sonido.reproducir("Reaparicion")
				end
			end

			local frac = math.clamp(s.v / math.max(1, s.vm), 0, 1)
			b.barraRelleno.Size = UDim2.fromScale(frac, 1)
			b.barraRelleno.BackgroundColor3 = if frac > 0.5
				then Color3.fromRGB(80, 235, 160)
				elseif frac > 0.25 then Color3.fromRGB(255, 200, 70)
				else Color3.fromRGB(255, 90, 110)
		end

		for uid in pairs(bacterias) do
			if not presentes[uid] then
				eliminarVisualBacteria(uid)
			end
		end

		for _, p in ipairs(snapshot.p) do
			nuevosIdsProyectil[p.id] = true
			if not idsProyectilesVistos[p.id] and p.o == localUserId then
				Sonido.reproducir("Disparo")
			end
		end
		idsProyectilesVistos = nuevosIdsProyectil
	end

	function api.limpiar()
		limpiarTodo()
	end

	function api.dibujar(dt: number, localDirX: number, localDirZ: number, enCombate: boolean)
		local ahora = os.clock()
		local listaPartes: { Part } = {}
		local listaCFs: { CFrame } = {}
		local n = 0

		local function poner(parte: Part, x: number, z: number, yOffset: number)
			n += 1
			listaPartes[n] = parte
			listaCFs[n] = CFrame.new(x, Y_BASE + yOffset, z) * ROT
		end

		local camX = 0
		local camZ = 0
		local camFijada = false

		for uid, b in pairs(bacterias) do
			if b.vivo then
				if uid == localUserId and enCombate then
					-- Predicción visual ligera + corrección continua hacia la posición autoritativa
					b.visX += localDirX * PvPConfig.VelocidadBase * dt
					b.visZ += localDirZ * PvPConfig.VelocidadBase * dt
					local errX = b.objX - b.visX
					local errZ = b.objZ - b.visZ
					local errSq = errX * errX + errZ * errZ
					if errSq > 144 then
						b.visX = b.objX
						b.visZ = b.objZ
					else
						local corr = math.min(1, dt * 12)
						b.visX += errX * corr
						b.visZ += errZ * corr
					end
					local lim = PvPConfig.RadioArena - PvPConfig.RadioBacteria
					local dSq = b.visX * b.visX + b.visZ * b.visZ
					if dSq > lim * lim then
						local fac = lim / math.sqrt(dSq)
						b.visX *= fac
						b.visZ *= fac
					end
				else
					-- Interpolación suave para jugadores remotos
					local dx = b.objX - b.visX
					local dz = b.objZ - b.visZ
					if dx * dx + dz * dz > 324 then
						b.visX = b.objX
						b.visZ = b.objZ
					else
						local alfa = 1 - math.exp(-16 * dt)
						b.visX += dx * alfa
						b.visZ += dz * alfa
					end
				end

				local latido = 1 + 0.04 * math.sin(ahora * 7 + uid)
				local diam = PvPConfig.RadioBacteria * 2 * latido * escalaJugador
				b.cuerpo.Size = Vector3.new(0.5, diam, diam)

				local golpe = ahora < b.flashHasta
				b.cuerpo.Color = if golpe then COLOR_GOLPE else b.colorBase
				if spriteJugador then
					b.cuerpo.Transparency = 1
					local gui = b.cuerpo:FindFirstChild("Sprite") :: SurfaceGui?
					if gui then
						local img = gui:FindFirstChild("Img") :: ImageLabel?
						if img then
							img.ImageColor3 = if golpe then COLOR_GOLPE else b.colorBase
						end
					end
				else
					b.cuerpo.Transparency = 0
				end

				b.nucleo.Transparency = 0
				b.escudo.Transparency = if b.protegido
					then 0.55 + 0.15 * math.sin(ahora * 14)
					else 1
				b.etiqueta.Enabled = true

				poner(b.cuerpo, b.visX, b.visZ, 1.4)
				poner(b.nucleo, b.visX, b.visZ, 1.7)
				poner(b.escudo, b.visX, b.visZ, if b.protegido then 1.1 else -40)

				if uid == localUserId then
					camX = b.visX
					camZ = b.visZ
					camFijada = true
				elseif not camFijada then
					camX = b.visX
					camZ = b.visZ
				end
			else
				b.etiqueta.Enabled = false
				b.cuerpo.Transparency = 1
				b.nucleo.Transparency = 1
				b.escudo.Transparency = 1
				poner(b.cuerpo, b.objX, b.objZ, -40)
				poner(b.nucleo, b.objX, b.objZ, -40)
				poner(b.escudo, b.objX, b.objZ, -40)
			end
		end

		-- Proyectiles autoritativos extrapolados visualmente entre snapshots
		local projLista = if ultimoSnapshot then ultimoSnapshot.p else {}
		local dtExtrap = math.min(0.12, math.max(0, ahora - tiempoSnapshot))
		local totalProj = #projLista
		local diamProj = PvPConfig.Combate.RadioProyectil * 2 * escalaEspora

		for i = 1, totalProj do
			local p = projLista[i]
			local parte = partesProyectil[i]
			if not parte then
				parte = obtenerParte(diamProj, COLOR_PROYECTIL, 0, spriteEspora)
				partesProyectil[i] = parte
			end
			parte.Size = Vector3.new(0.4, diamProj, diamProj)
			local px = p.x + p.vx * dtExtrap
			local pz = p.z + p.vz * dtExtrap
			poner(parte, px, pz, 1.55)
		end

		for i = #partesProyectil, totalProj + 1, -1 do
			soltarParte(partesProyectil[i])
			partesProyectil[i] = nil
		end

		-- Efectos de eliminación
		for i = #pops, 1, -1 do
			local pop = pops[i]
			local prog = (ahora - pop.inicio) / pop.duracion
			if prog >= 1 then
				soltarParte(pop.parte)
				table.remove(pops, i)
			else
				local d = pop.radio * 2 * (1 + prog * 1.4)
				pop.parte.Size = Vector3.new(0.25, d, d)
				pop.parte.Transparency = 0.25 + 0.75 * prog
				poner(pop.parte, pop.x, pop.z, 1.2)
			end
		end

		if n > 0 then
			Workspace:BulkMoveTo(listaPartes, listaCFs, Enum.BulkMoveMode.FireCFrameChanged)
		end

		local camara = Workspace.CurrentCamera
		if camara then
			camara.CameraType = Enum.CameraType.Scriptable
			camara.FieldOfView = 70
			camara.CFrame = CFrame.lookAt(
				Vector3.new(camX, PvPConfig.AlturaCamara, camZ),
				Vector3.new(camX, 0, camZ),
				Vector3.new(0, 0, -1)
			)
		end
	end

	function api.destruir()
		for _, conn in ipairs(conexiones) do
			conn:Disconnect()
		end
		table.clear(conexiones)
		limpiarTodo()
		if carpeta then
			carpeta:Destroy()
		end
	end

	return api
end

return RenderizadorPvP
