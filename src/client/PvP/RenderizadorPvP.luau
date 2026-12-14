--[[
	RenderizadorPvP.luau
	Representación visual independiente del estado autoritativo:
	- Dibuja bacterias (propias y remotas) y proyectiles con PoolPiezas + BulkMoveTo.
	- Interpola jugadores remotos y aplica predicción visual ligera corregida al jugador local.
	- Mantiene la cámara cenital fija y delega la ocultación de avatares a OcultarAvatares.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local Assets = require(carpetaShared:WaitForChild("Assets"))
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local Sonido = require(carpetaShared:WaitForChild("Sonido"))

local modulos = script.Parent.Parent:WaitForChild("Modulos")
local PoolPiezas = require(modulos:WaitForChild("PoolPiezas"))
local OcultarAvatares = require(modulos:WaitForChild("OcultarAvatares"))

local RenderizadorPvP = {}

local ROT = CFrame.Angles(0, 0, math.rad(90))
local Y_BASE = 0.6
local COLOR_NUCLEO = Color3.fromRGB(235, 255, 250)
local COLOR_ESCUDO = Color3.fromRGB(120, 225, 255)
local COLOR_BUFF_ATP = Color3.fromRGB(255, 220, 85)
local COLOR_BIO_LENTO = Color3.fromRGB(55, 200, 185)
local COLOR_TOXINA = Color3.fromRGB(235, 65, 130)
local COLOR_PROYECTIL = Color3.fromRGB(255, 235, 110)
local COLOR_GOLPE = Color3.fromRGB(255, 255, 255)

type VisualBacteria = {
	userId: number,
	nombre: string,
	colorBase: Color3,
	cuerpo: Part,
	nucleo: Part,
	escudo: Part,
	auraEstado: Part,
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
	buffAtaque: boolean,
	enBiopelicula: boolean,
	enToxina: boolean,
	danoToxico: boolean,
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
	local existente = Workspace:FindFirstChild("BacteriasPvPLocal")
	if existente then
		existente:Destroy()
	end
	local carpeta = Instance.new("Folder")
	carpeta.Name = "BacteriasPvPLocal"
	carpeta.Parent = Workspace

	local pool = PoolPiezas.crear(carpeta)
	local ocultador = OcultarAvatares.iniciar()

	local bacterias: { [number]: VisualBacteria } = {}
	local partesProyectil: { Part } = {}
	local pops: { EfectoPop } = {}
	local ultimoSnapshot: any = nil
	local tiempoSnapshot = 0
	local idsProyectilesVistos: { [number]: boolean } = {}
	local camActualX = 0
	local camActualY = PvPConfig.AlturaCamaraGeneral
	local camActualZ = 0

	local spriteJugador = PoolPiezas.spriteDe("Jugador")
	local spriteEspora = PoolPiezas.spriteDe("Espora")
	local escalaJugador = if spriteJugador then (Assets.Escala.Jugador or 1) else 1
	local escalaEspora = if spriteEspora then (Assets.Escala.Espora or 1) else 1

	local function crearPop(x: number, z: number, color: Color3)
		local p = pool.obtener(2, color, 0.25, nil)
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

	local function eliminarVisualBacteria(uid: number)
		local b = bacterias[uid]
		if not b then
			return
		end
		pool.soltar(b.cuerpo)
		pool.soltar(b.nucleo)
		pool.soltar(b.escudo)
		pool.soltar(b.auraEstado)
		bacterias[uid] = nil
	end

	local function limpiarTodo()
		for uid in pairs(bacterias) do
			eliminarVisualBacteria(uid)
		end
		for i = #partesProyectil, 1, -1 do
			pool.soltar(partesProyectil[i])
			partesProyectil[i] = nil
		end
		for i = #pops, 1, -1 do
			pool.soltar(pops[i].parte)
			pops[i] = nil
		end
		table.clear(idsProyectilesVistos)
		ultimoSnapshot = nil
	end

	local function asegurarVisualBacteria(s: any): VisualBacteria
		local prev = bacterias[s.id]
		if prev then
			return prev
		end

		local colorBase = PvPConfig.ColoresJugadores[s.c] or PvPConfig.ColoresJugadores[1]
		local diam = PvPConfig.RadioBacteria * 2 * escalaJugador
		local cuerpo = pool.obtener(diam, colorBase, 0, spriteJugador)
		local nucleo = pool.obtener(PvPConfig.RadioBacteria * 0.85, COLOR_NUCLEO, 0, nil)
		local escudo = pool.obtener(PvPConfig.RadioBacteria * 2.7, COLOR_ESCUDO, 0.6, nil)
		local auraEstado = pool.obtener(PvPConfig.RadioBacteria * 3.1, COLOR_BUFF_ATP, 1, nil)
		local bb, lbl, relleno = crearEtiquetaBacteria(cuerpo, s.n)

		local nuevo: VisualBacteria = {
			userId = s.id,
			nombre = s.n,
			colorBase = colorBase,
			cuerpo = cuerpo,
			nucleo = nucleo,
			escudo = escudo,
			auraEstado = auraEstado,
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
			buffAtaque = s.ba == true,
			enBiopelicula = s.bp == true,
			enToxina = s.tx == true,
			danoToxico = s.ta == true,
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
			b.buffAtaque = s.ba == true
			b.enBiopelicula = s.bp == true
			b.enToxina = s.tx == true
			b.danoToxico = s.ta == true
			b.nombre = s.n
			b.lblNombre.Text = s.n

			if s.cur and s.id == localUserId then
				Sonido.reproducir("Gema")
			end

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

	function api.dibujar(
		dt: number,
		localDirX: number,
		localDirZ: number,
		enCombate: boolean,
		estadoPartida: string?
	)
		local ahora = os.clock()
		local listaPartes: { Part } = {}
		local listaCFs: { CFrame } = {}
		local n = 0

		local function poner(parte: Part, x: number, z: number, yOffset: number)
			n += 1
			listaPartes[n] = parte
			listaCFs[n] = CFrame.new(x, Y_BASE + yOffset, z) * ROT
		end

		local objetivoCamX = 0
		local objetivoCamZ = 0
		local camFijada = false

		for uid, b in pairs(bacterias) do
			if b.vivo then
				if uid == localUserId and enCombate then
					local velMov = if b.enBiopelicula
						then PvPConfig.VelocidadBase * PvPConfig.Mapa.Biopelicula.MultiplicadorVelocidad
						else PvPConfig.VelocidadBase
					b.visX += localDirX * velMov * dt
					b.visZ += localDirZ * velMov * dt
					local errX = b.objX - b.visX
					local errZ = b.objZ - b.visZ
					if errX * errX + errZ * errZ > 144 then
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

				local hayAura = b.buffAtaque or b.enToxina or b.enBiopelicula
				if b.buffAtaque then
					b.auraEstado.Color = COLOR_BUFF_ATP
					b.auraEstado.Transparency = 0.45 + 0.15 * math.sin(ahora * 12)
				elseif b.enToxina then
					b.auraEstado.Color = COLOR_TOXINA
					b.auraEstado.Transparency = if b.danoToxico
						then 0.35 + 0.2 * math.sin(ahora * 16)
						else 0.62
				elseif b.enBiopelicula then
					b.auraEstado.Color = COLOR_BIO_LENTO
					b.auraEstado.Transparency = 0.58
				else
					b.auraEstado.Transparency = 1
				end
				b.etiqueta.Enabled = true

				poner(b.cuerpo, b.visX, b.visZ, 1.4)
				poner(b.nucleo, b.visX, b.visZ, 1.7)
				poner(b.escudo, b.visX, b.visZ, if b.protegido then 1.1 else -40)
				poner(b.auraEstado, b.visX, b.visZ, if hayAura then 1.0 else -40)

				if uid == localUserId then
					objetivoCamX = b.visX
					objetivoCamZ = b.visZ
					camFijada = true
				elseif not camFijada then
					objetivoCamX = b.visX
					objetivoCamZ = b.visZ
				end
			else
				b.etiqueta.Enabled = false
				b.cuerpo.Transparency = 1
				b.nucleo.Transparency = 1
				b.escudo.Transparency = 1
				b.auraEstado.Transparency = 1
				poner(b.cuerpo, b.objX, b.objZ, -40)
				poner(b.nucleo, b.objX, b.objZ, -40)
				poner(b.escudo, b.objX, b.objZ, -40)
				poner(b.auraEstado, b.objX, b.objZ, -40)
			end
		end

		local projLista = if ultimoSnapshot then ultimoSnapshot.p else {}
		local dtExtrap = math.min(0.12, math.max(0, ahora - tiempoSnapshot))
		local totalProj = #projLista
		local diamProj = PvPConfig.Combate.RadioProyectil * 2 * escalaEspora

		for i = 1, totalProj do
			local p = projLista[i]
			local parte = partesProyectil[i]
			if not parte then
				parte = pool.obtener(diamProj, COLOR_PROYECTIL, 0, spriteEspora)
				partesProyectil[i] = parte
			end
			parte.Size = Vector3.new(0.4, diamProj, diamProj)
			poner(parte, p.x + p.vx * dtExtrap, p.z + p.vz * dtExtrap, 1.55)
		end

		for i = #partesProyectil, totalProj + 1, -1 do
			pool.soltar(partesProyectil[i])
			partesProyectil[i] = nil
		end

		for i = #pops, 1, -1 do
			local pop = pops[i]
			local prog = (ahora - pop.inicio) / pop.duracion
			if prog >= 1 then
				pool.soltar(pop.parte)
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

		local estado = estadoPartida
			or (if enCombate then PvPConfig.Estados.Running else PvPConfig.Estados.Waiting)
		local hayBacteriaLocal = (bacterias[localUserId] ~= nil)
		local esVistaCombate = (estado == PvPConfig.Estados.Running)
			or (estado == PvPConfig.Estados.Waiting and hayBacteriaLocal)
		local objetivoY = if esVistaCombate
			then PvPConfig.AlturaCamaraCombate
			else PvPConfig.AlturaCamaraGeneral
		local objetivoX = if esVistaCombate then objetivoCamX else 0
		local objetivoZ = if esVistaCombate then objetivoCamZ else 0

		local mezcla = 1 - math.exp(-PvPConfig.VelocidadTransicionCamara * math.max(dt, 0))
		camActualY += (objetivoY - camActualY) * mezcla
		local mezclaPos = if esVistaCombate then 1 - math.exp(-10 * math.max(dt, 0)) else mezcla
		camActualX += (objetivoX - camActualX) * mezclaPos
		camActualZ += (objetivoZ - camActualZ) * mezclaPos

		local camara = Workspace.CurrentCamera
		if camara then
			camara.CameraType = Enum.CameraType.Scriptable
			camara.FieldOfView = 70
			camara.CFrame = CFrame.lookAt(
				Vector3.new(camActualX, camActualY, camActualZ),
				Vector3.new(camActualX, 0, camActualZ),
				Vector3.new(0, 0, -1)
			)
		end
	end

	function api.destruir()
		ocultador.destruir()
		limpiarTodo()
		pool.destruir()
		carpeta:Destroy()
	end

	return api
end

return RenderizadorPvP
