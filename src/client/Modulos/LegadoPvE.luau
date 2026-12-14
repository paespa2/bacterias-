--[[
	LegadoPvE.luau
	Prototipo PvE legado preservado como módulo inactivo.
	No se carga ni ejecuta mientras MODO_PVP = true en Cliente.client.luau.
]]

local LegadoPvE = {}

function LegadoPvE.iniciar()
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local jugador = Players.LocalPlayer
	local Config = require(ReplicatedStorage:WaitForChild("Bacterias"):WaitForChild("Config"))
	local Assets = require(ReplicatedStorage.Bacterias:WaitForChild("Assets"))
	local Sonido = require(ReplicatedStorage.Bacterias:WaitForChild("Sonido"))
	local remotos = ReplicatedStorage:WaitForChild("BacteriasRemotos")
	local runIniciada = remotos:WaitForChild("RunIniciada")
	local runTerminada = remotos:WaitForChild("RunTerminada")

	local Jug = Config.Jugador
	local RADIO = Config.RadioArena
	local ROT = CFrame.Angles(0, 0, math.rad(90)) -- el cilindro de Roblox tiene el eje en X
	local Y_BASE = 0.6
	local PI2 = math.pi * 2

	local COLOR_JUGADOR = Color3.fromRGB(80, 230, 200)
	local COLOR_NUCLEO = Color3.fromRGB(235, 255, 250)
	local COLOR_GEMA = Color3.fromRGB(110, 255, 150)
	local COLOR_VIDA = Color3.fromRGB(255, 110, 140)
	local COLOR_GOLPE = Color3.fromRGB(255, 255, 255)

	-- ============================================================================
	-- Piezas (pool de discos)
	-- ============================================================================
	local carpeta = Instance.new("Folder")
	carpeta.Name = "BacteriasLocal"
	carpeta.Parent = Workspace

	local libres: { Part } = {}
	local imgDe: { [Part]: ImageLabel } = {} -- partes que muestran un sprite ahora mismo
	local escalaParte: { [Part]: number } = {} -- tamaño visual extra de las partes con sprite
	local escalaPorId: { [string]: number } = {}
	for nombre, id in pairs(Assets.Sprites) do
		if id ~= "" then
			local completo = if string.find(id, "rbxassetid://", 1, true)
				then id
				else "rbxassetid://" .. id
			escalaPorId[completo] = Assets.Escala[nombre] or 1
		end
	end
	local bajaPrioridad: { [string]: boolean } = {}
	for _, nombre in ipairs(Assets.SpritesBajaPrioridad) do
		local id = Assets.Sprites[nombre]
		if id and id ~= "" then
			bajaPrioridad[if string.find(id, "rbxassetid://", 1, true)
				then id
				else "rbxassetid://" .. id] =
				true
		end
	end
	local spritesActivos = 0 -- partes que muestran sprite ahora mismo

	-- Id de sprite listo para usar, o nil si no hay (entonces se usa el disco de color)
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

	-- Muestra (o quita) un sprite sobre la cara superior del disco.
	-- Si hay sprite, el disco se vuelve invisible y la imagen ocupa su lugar.
	local function aplicarSprite(p: Part, sprite: string?)
		local gui = p:FindFirstChild("Sprite") :: SurfaceGui?
		if sprite then
			if not gui then
				gui = Instance.new("SurfaceGui")
				gui.Name = "Sprite"
				gui.Face = Enum.NormalId.Right -- tras ROT, la cara +X del cilindro mira arriba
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
			if not imgDe[p] then
				spritesActivos += 1
			end
			imgDe[p] = img
			p.Transparency = 1
		else
			if gui then
				gui.Enabled = false
			end
			if imgDe[p] then
				spritesActivos -= 1
			end
			imgDe[p] = nil
		end
	end

	local function nuevaParte(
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
			p.Material = Enum.Material.Neon
		end
		if sprite and bajaPrioridad[sprite] and spritesActivos >= Assets.MaxSpritesTotal then
			sprite = nil
		end
		local escala = if sprite then (escalaPorId[sprite] or 1) else 1
		escalaParte[p] = escala
		p.Size = Vector3.new(0.4, diametro * escala, diametro * escala)
		p.Color = color
		p.Transparency = transparencia or 0
		aplicarSprite(p, sprite)
		p.Parent = carpeta
		return p
	end

	-- Cambia el color de una pieza; con sprite solo reacciona al golpe/daño (tinte rojizo).
	local function colorear(p: Part, color: Color3, golpe: boolean?)
		local img = imgDe[p]
		if img then
			img.ImageColor3 = if golpe then Color3.fromRGB(255, 130, 130) else Color3.new(1, 1, 1)
		else
			p.Color = color
		end
	end

	local function soltarParte(p: Part?)
		if p then
			if imgDe[p] then
				aplicarSprite(p, nil)
			end
			p.Parent = nil
			table.insert(libres, p)
		end
	end

	-- ============================================================================
	-- Estado de la partida
	-- ============================================================================
	local estado = "menu" -- menu | jugando | eligiendo | fin
	local S: any = nil -- estado de la partida en curso

	-- Referencias adelantadas (se asignan en la sección de interfaz)
	local abrirEleccion: () -> ()
	local terminarRun: (boolean) -> ()
	local destelloPantalla: () -> ()
	local actualizarListaMutaciones: () -> ()
	local mostrarAviso: (string) -> ()

	local function nivelDe(id: string): number
		return S.niveles[id] or 0
	end

	-- Niveles de las mejoras permanentes (los publica el servidor como atributos)
	local function leerMejoras(): { [string]: number }
		local m = {}
		for _, def in ipairs(Config.Mejoras) do
			m[def.Id] = jugador:GetAttribute("Mej_" .. def.Id) or 0
		end
		return m
	end

	local function calcularStats()
		local st: any = {}
		local meta = S.meta
		st.vidaMax = Jug.Vida + 10 * meta.Vitalidad + 20 * nivelDe("Membrana")
		st.velocidad = Jug.Velocidad
			* (1 + 0.03 * meta.Agilidad)
			* (1 + 0.08 * nivelDe("Metabolismo"))
		st.iman = Jug.Iman * (1 + 0.1 * meta.Atraccion) * (1 + 0.3 * nivelDe("Receptor"))
		st.xpMult = 1 + 0.06 * meta.Aprendizaje
		st.regen = 0.6 * nivelDe("Regeneracion")
		st.mult = (1 + 0.05 * meta.Potencia) * (1 + 0.12 * nivelDe("Virulencia"))

		-- Sinergias activas (ambas armas al nivel mínimo) y evoluciones obtenidas
		local sin: { [string]: boolean } = {}
		for _, s in ipairs(Config.Sinergias) do
			sin[s.Id] = nivelDe(s.Armas[1]) >= Config.NivelSinergia
				and nivelDe(s.Armas[2]) >= Config.NivelSinergia
		end
		st.sinergias = sin
		local evo: { [string]: boolean } = {}
		for _, ev in ipairs(Config.Evoluciones) do
			evo[ev.Base] = nivelDe(ev.Id) > 0
		end
		st.evo = evo

		local e = nivelDe("Esporas")
		st.esporas = {
			nivel = e,
			cd = math.max(0.3, 1.1 - 0.14 * e) * (if sin.Metralla then 0.85 else 1),
			cantidad = (if e > 0 then 1 + (e - 1) // 2 else 0) + (if evo.Esporas then 2 else 0),
			dano = (5 + 2 * e) * (if evo.Esporas then 1.15 else 1),
			pierce = (if e >= 4 then 2 else 1) + (if sin.Metralla then 1 else 0) + (if evo.Esporas
				then 1
				else 0),
		}

		local c = nivelDe("Cilios")
		st.cilios = {
			cantidad = (if c > 0 then c + 1 else 0) + (if evo.Cilios then 3 else 0),
			radio = (6 + 0.6 * c) * (if evo.Cilios then 1.25 else 1),
			dano = (4 + 1.8 * c) * (if sin.NubeAbrasiva then 1.3 else 1) * (if evo.Cilios
				then 1.5
				else 1),
			velocidad = 2.6,
		}

		local t = nivelDe("Toxina")
		st.toxina = {
			nivel = t,
			radio = (6 + 1.6 * t) * (if sin.NubeAbrasiva then 1.2 else 1) * (if evo.Toxina
				then 1.6
				else 1),
			dps = (4 + 3.6 * t) * (if sin.Simbiosis then 1.25 else 1) * (if evo.Toxina
				then 2.2
				else 1),
		}

		local m = nivelDe("Mitosis")
		st.mitosis = {
			cantidad = (if m > 0 then m else 0) + (if evo.Mitosis then 3 else 0),
			dano = (4 + 2.5 * m) * (if sin.Simbiosis then 1.25 else 1) * (if evo.Mitosis
				then 2.0
				else 1),
			cd = (1.3 - 0.1 * math.max(m - 1, 0)) * (if sin.Artilleras then 0.72 else 1),
			pierce = if sin.Artilleras or evo.Mitosis then 2 else 1,
		}

		S.stats = st
	end

	local function xpNecesaria(): number
		return Config.XpNecesaria(S.nivel)
	end

	-- ============================================================================
	-- Efectos y entidades
	-- ============================================================================
	local function pop(x: number, z: number, radio: number, color: Color3)
		if #S.efectos >= 80 then
			return
		end
		table.insert(S.efectos, {
			parte = nuevaParte(radio, color, 0.3),
			x = x,
			z = z,
			radio = radio,
			t = 0,
			dur = 0.25,
		})
	end

	local function crearGema(x: number, z: number, valor: number, esVida: boolean)
		if not esVida and #S.gemas >= Config.MaxGemas then
			-- Demasiadas gemas en pantalla: el ADN se absorbe directamente.
			S.pendienteXp += valor
			return
		end
		local diametro = 0.9 + math.min(valor, 10) * 0.12
		table.insert(S.gemas, {
			parte = nuevaParte(
				diametro,
				if esVida then COLOR_VIDA else COLOR_GEMA,
				nil,
				if #S.gemas < Assets.MaxSpritesGema
					then spriteDe(if esVida then "GemaVida" else "Gema")
					else nil
			),
			x = x,
			z = z,
			valor = valor,
			esVida = esVida,
			atraida = false,
			edad = 0,
		})
	end

	local function matar(e: any)
		if e.muerto then
			return
		end
		e.muerto = true
		S.kills += 1
		Sonido.reproducir("Muerte")
		local cfg = e.cfg
		pop(e.x, e.z, cfg.Radio * 2.4, cfg.Color)
		soltarParte(e.parte)
		e.parte = nil

		if cfg.Jefe then
			for i = 1, 8 do
				local a = (i / 8) * PI2
				crearGema(e.x + math.cos(a) * 4, e.z + math.sin(a) * 4, cfg.Xp, false)
			end
			crearGema(e.x, e.z, 0, true)
		else
			crearGema(e.x, e.z, cfg.Xp, false)
			if math.random() < 0.02 then
				crearGema(e.x + 1, e.z + 1, 0, true)
			end
		end
	end

	-- `silencioso`: el daño continuo (aura de toxina) no suena como un golpe por enemigo y tick.
	local function danar(e: any, cantidad: number, silencioso: boolean?)
		if e.muerto then
			return
		end
		e.hp -= cantidad
		e.golpe = 0.08
		if e.hp <= 0 then
			matar(e)
		elseif not silencioso then
			Sonido.reproducir("Impacto")
		end
	end

	local function masCercano(x: number, z: number, maxDist: number, excluidos: any?): any?
		local mejor = nil
		local mejorD2 = maxDist * maxDist
		for _, e in ipairs(S.enemigos) do
			if not e.muerto and not (excluidos and excluidos[e]) then
				local dx, dz = e.x - x, e.z - z
				local d2 = dx * dx + dz * dz
				if d2 < mejorD2 then
					mejorD2 = d2
					mejor = e
				end
			end
		end
		return mejor
	end

	local function dispararEsporas(
		ox: number,
		oz: number,
		cantidad: number,
		dano: number,
		pierce: number
	): boolean
		local usados = {}
		local objetivos = {}
		for _ = 1, cantidad do
			local e = masCercano(ox, oz, 75, usados)
			if not e then
				break
			end
			usados[e] = true
			table.insert(objetivos, e)
		end
		if #objetivos == 0 then
			return false
		end
		Sonido.reproducir("Disparo")

		for i = 1, cantidad do
			local objetivo = objetivos[i] or objetivos[1]
			local ang = math.atan2(objetivo.z - oz, objetivo.x - ox)
			if i > #objetivos then
				-- Sin más objetivos: abanico alrededor del primero
				ang += 0.2 * (i - #objetivos) * (if i % 2 == 0 then 1 else -1)
			end
			table.insert(S.proyectiles, {
				parte = nuevaParte(1.1, Color3.fromRGB(190, 255, 120), nil, spriteDe("Espora")),
				x = ox,
				z = oz,
				dx = math.cos(ang),
				dz = math.sin(ang),
				vida = 1.25,
				dano = dano,
				pierce = pierce,
				golpeados = {},
			})
		end
		return true
	end

	local function agregarXp(valor: number)
		S.xp += valor * S.stats.xpMult
		while S.xp >= xpNecesaria() do
			S.xp -= xpNecesaria()
			S.nivel += 1
			S.nivelesPendientes += 1
			pop(S.x, S.z, 14, Color3.fromRGB(255, 240, 150))
			Sonido.reproducir("SubirNivel")
		end
	end

	local function spawnEnemigo(id: string, distMin: number?, distMax: number?)
		local cfg = Config.Enemigos[id]
		local x, z
		local encontrado = false
		local dMin = distMin or 55
		local dMax = distMax or 70
		for _ = 1, 10 do
			local a = math.random() * PI2
			local d = dMin + math.random() * (dMax - dMin)
			x = S.x + math.cos(a) * d
			z = S.z + math.sin(a) * d
			if x * x + z * z <= (RADIO - 3) ^ 2 then
				encontrado = true
				break
			end
		end
		if not encontrado then
			return
		end
		local escala = 1 + S.t / 150
		table.insert(S.enemigos, {
			id = id,
			cfg = cfg,
			x = x,
			z = z,
			hp = cfg.Vida * escala,
			parte = nuevaParte(cfg.Radio * 2, cfg.Color, nil, spriteDe(id)),
			cdGolpe = 0,
			cdCilio = 0,
			golpe = 0,
			blanco = false,
			fase = math.random() * PI2,
		})
	end

	local function elegirTipoEnemigo(): string
		local t = S.t
		local r = math.random()
		if t < 40 then
			return "Fago"
		elseif t < 100 then
			return if r < 0.75 then "Fago" else "Capsula"
		elseif t < 180 then
			return if r < 0.55 then "Fago" elseif r < 0.9 then "Capsula" else "Macrofago"
		end
		return if r < 0.4 then "Fago" elseif r < 0.75 then "Capsula" else "Macrofago"
	end

	-- Tras un golpe hay una breve invulnerabilidad: un enjambre no te mata de golpe.
	local function recibirDano(cantidad: number): boolean
		if S.invul > 0 then
			return false
		end
		S.vida -= cantidad
		S.invul = 0.35
		Sonido.reproducir("DanoJugador")
		S.flashJugador = 0.15
		S.temblor = math.max(S.temblor, 0.6)
		destelloPantalla()
		return true
	end

	-- ============================================================================
	-- Sincronizar piezas de armas con los niveles
	-- ============================================================================
	local function sincronizarPiezas()
		local st = S.stats

		-- Cilios
		while #S.cilios < st.cilios.cantidad do
			table.insert(
				S.cilios,
				nuevaParte(1.8, Color3.fromRGB(170, 240, 255), nil, spriteDe("Cilio"))
			)
		end

		-- Aliadas (Mitosis)
		while #S.aliadas < st.mitosis.cantidad do
			table.insert(S.aliadas, {
				parte = nuevaParte(1.6, Color3.fromRGB(140, 255, 210), nil, spriteDe("Aliada")),
				cd = math.random(),
			})
		end

		-- Aura de toxina
		if st.toxina.nivel > 0 and not S.aura then
			S.aura = nuevaParte(10, Color3.fromRGB(120, 255, 90), 0.88)
		end

		-- Las armas evolucionadas se ven distintas (tono dorado / violeta)
		for _, parte in ipairs(S.cilios) do
			parte.Color = if st.evo.Cilios
				then Color3.fromRGB(255, 215, 100)
				else Color3.fromRGB(170, 240, 255)
		end
		if S.aura then
			S.aura.Color = if st.evo.Toxina
				then Color3.fromRGB(200, 90, 255)
				else Color3.fromRGB(120, 255, 90)
		end
		for _, a in ipairs(S.aliadas) do
			a.parte.Color = if st.evo.Mitosis
				then Color3.fromRGB(255, 235, 140)
				else Color3.fromRGB(140, 255, 210)
		end
	end

	local function limpiarPartida()
		if not S then
			return
		end
		for _, e in ipairs(S.enemigos) do
			soltarParte(e.parte)
		end
		for _, g in ipairs(S.gemas) do
			soltarParte(g.parte)
		end
		for _, p in ipairs(S.proyectiles) do
			soltarParte(p.parte)
		end
		for _, f in ipairs(S.efectos) do
			soltarParte(f.parte)
		end
		for _, c in ipairs(S.cilios) do
			soltarParte(c)
		end
		for _, a in ipairs(S.aliadas) do
			soltarParte(a.parte)
		end
		soltarParte(S.aura)
		soltarParte(S.parteJugador)
		soltarParte(S.parteNucleo)
		S = nil
	end

	-- Cepa equipada (validada contra el atributo publicado por el servidor)
	local function cepaActiva(): string
		local id = jugador:GetAttribute("CepaActiva")
		if
			type(id) == "string"
			and Config.CepaPorId[id]
			and jugador:GetAttribute("Cepa_" .. id)
		then
			return id
		end
		return Config.CepaInicial
	end

	local function nuevaPartida()
		limpiarPartida()
		S = {
			t = 0,
			kills = 0,
			nivel = 1,
			xp = 0,
			pendienteXp = 0,
			nivelesPendientes = 0,
			vida = Jug.Vida,
			x = 0,
			z = 0,
			niveles = { [cepaActiva()] = 1 },
			enemigos = {},
			gemas = {},
			proyectiles = {},
			efectos = {},
			cilios = {},
			aliadas = {},
			aura = nil,
			acumSpawn = 0,
			jefesLanzados = 0,
			cdEsporas = 0,
			cdToxina = 0,
			cdAliadas = 0,
			rotCilios = 0,
			rotAliadas = 0,
			flashJugador = 0,
			invul = 0,
			temblor = 0,
			meta = leerMejoras(),
			reaparecio = false,
			parteJugador = nuevaParte(Jug.Radio * 2, COLOR_JUGADOR, nil, spriteDe("Jugador")),
			-- Con sprite de jugador el núcleo sobra: se oculta
			parteNucleo = nuevaParte(
				Jug.Radio,
				COLOR_NUCLEO,
				if spriteDe("Jugador") then 1 else nil
			),
		}
		calcularStats()
		S.vida = S.stats.vidaMax
		sincronizarPiezas()
		-- Arranque con acción inmediata: un primer grupo cerca, sin esperar a que lleguen
		for _ = 1, 6 do
			spawnEnemigo("Fago", 30, 42)
		end
		runIniciada:FireServer()
	end

	-- ============================================================================
	-- Entrada
	-- ============================================================================
	local controles: any = nil
	task.spawn(function()
		local ok, res = pcall(function()
			local modulo =
				require(jugador:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"))
			return modulo:GetControls()
		end)
		if ok then
			controles = res
		end
	end)

	local function leerEntrada(): (number, number)
		local mx, mz = 0, 0
		if controles then
			local v = controles:GetMoveVector()
			mx, mz = v.X, v.Z
		end
		if mx == 0 and mz == 0 then
			if
				UserInputService:IsKeyDown(Enum.KeyCode.W)
				or UserInputService:IsKeyDown(Enum.KeyCode.Up)
			then
				mz -= 1
			end
			if
				UserInputService:IsKeyDown(Enum.KeyCode.S)
				or UserInputService:IsKeyDown(Enum.KeyCode.Down)
			then
				mz += 1
			end
			if
				UserInputService:IsKeyDown(Enum.KeyCode.A)
				or UserInputService:IsKeyDown(Enum.KeyCode.Left)
			then
				mx -= 1
			end
			if
				UserInputService:IsKeyDown(Enum.KeyCode.D)
				or UserInputService:IsKeyDown(Enum.KeyCode.Right)
			then
				mx += 1
			end
		end
		local mag = math.sqrt(mx * mx + mz * mz)
		if mag > 1 then
			mx /= mag
			mz /= mag
		end
		return mx, mz
	end

	-- ============================================================================
	-- Simulación
	-- ============================================================================
	local function compactar(lista: { any })
		local j = 0
		for i = 1, #lista do
			local v = lista[i]
			if not v.muerto then
				j += 1
				lista[j] = v
			end
		end
		for i = j + 1, #lista do
			lista[i] = nil
		end
	end

	local function actualizar(dt: number)
		local s = S
		local st = s.stats
		s.t += dt

		-- Movimiento del jugador
		local mx, mz = leerEntrada()
		s.x += mx * st.velocidad * dt
		s.z += mz * st.velocidad * dt
		local dist = math.sqrt(s.x * s.x + s.z * s.z)
		local limite = RADIO - 2
		if dist > limite then
			s.x = s.x / dist * limite
			s.z = s.z / dist * limite
		end

		s.vida = math.min(st.vidaMax, s.vida + st.regen * dt)
		if s.flashJugador > 0 then
			s.flashJugador -= dt
		end
		if s.invul > 0 then
			s.invul -= dt
		end

		-- Aparición de enemigos
		local tasa = 1.0 + s.t * 0.03
		s.acumSpawn += tasa * dt
		while s.acumSpawn >= 1 do
			s.acumSpawn -= 1
			if #s.enemigos < Config.MaxEnemigos then
				spawnEnemigo(elegirTipoEnemigo())
			end
		end
		local proximoJefe = Config.TiemposJefe[s.jefesLanzados + 1]
		if proximoJefe and s.t >= proximoJefe then
			s.jefesLanzados += 1
			spawnEnemigo("Leucocito")
			s.temblor = math.max(s.temblor, 1.2)
			mostrarAviso("⚠ ¡LEUCOCITO!")
			Sonido.reproducir("Jefe")
		end

		-- Separación suave entre enemigos (rejilla espacial): evita que se apilen en una sola mancha
		local rejilla: { [number]: { any } } = {}
		for _, e in ipairs(s.enemigos) do
			if not e.muerto then
				local clave = math.floor(e.x / 4) * 4096 + math.floor(e.z / 4)
				local celda = rejilla[clave]
				if celda then
					table.insert(celda, e)
				else
					rejilla[clave] = { e }
				end
			end
		end
		for _, e in ipairs(s.enemigos) do
			if not e.muerto then
				local cx, cz = math.floor(e.x / 4), math.floor(e.z / 4)
				for ix = cx - 1, cx + 1 do
					for iz = cz - 1, cz + 1 do
						local celda = rejilla[ix * 4096 + iz]
						if celda then
							for _, o in ipairs(celda) do
								if o ~= e then
									local dx, dz = e.x - o.x, e.z - o.z
									local minimo = (e.cfg.Radio + o.cfg.Radio) * 0.85
									local d2 = dx * dx + dz * dz
									if d2 < minimo * minimo and d2 > 0.0001 then
										local d = math.sqrt(d2)
										-- Los grandes casi no se mueven; los pequeños ceden
										local peso = o.cfg.Radio / (e.cfg.Radio + o.cfg.Radio)
										local empuje = (minimo - d) * 6 * dt * peso
										e.x += dx / d * empuje
										e.z += dz / d * empuje
									end
								end
							end
						end
					end
				end
			end
		end

		-- Enemigos
		for _, e in ipairs(s.enemigos) do
			if not e.muerto then
				local dx, dz = s.x - e.x, s.z - e.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d > 0.001 then
					local v = e.cfg.Velocidad * (1 + 0.15 * math.sin(s.t * 2 + e.fase))
					if e.lento and e.lento > 0 then
						v *= 0.5 -- los cilios ralentizan al jefe a la mitad mientras lo golpean
					end
					local paso = math.min(v * dt, math.max(0, d - 0.1))
					e.x += dx / d * paso
					e.z += dz / d * paso
				end
				if e.cdGolpe > 0 then
					e.cdGolpe -= dt
				end
				if e.cdCilio > 0 then
					e.cdCilio -= dt
				end
				if e.lento and e.lento > 0 then
					e.lento -= dt
				end
				if d < e.cfg.Radio + Jug.Radio and e.cdGolpe <= 0 then
					if recibirDano(e.cfg.Dano) then
						e.cdGolpe = 0.8
					end
				end
				if e.golpe > 0 then
					e.golpe -= dt
					if not e.blanco then
						e.blanco = true
						colorear(e.parte, COLOR_GOLPE, true)
					end
				elseif e.blanco then
					e.blanco = false
					colorear(e.parte, e.cfg.Color)
				end
			end
		end

		-- Esporas
		if st.esporas.nivel > 0 then
			s.cdEsporas -= dt
			if s.cdEsporas <= 0 then
				if
					dispararEsporas(
						s.x,
						s.z,
						st.esporas.cantidad,
						st.esporas.dano * st.mult,
						st.esporas.pierce
					)
				then
					s.cdEsporas = st.esporas.cd
				else
					s.cdEsporas = 0.1
				end
			end
		end

		for _, p in ipairs(s.proyectiles) do
			p.x += p.dx * 70 * dt
			p.z += p.dz * 70 * dt
			p.vida -= dt
			if p.vida <= 0 then
				p.muerto = true
			else
				for _, e in ipairs(s.enemigos) do
					if not e.muerto and not p.golpeados[e] then
						local dx, dz = e.x - p.x, e.z - p.z
						local r = e.cfg.Radio + 0.8
						if dx * dx + dz * dz < r * r then
							p.golpeados[e] = true
							danar(e, p.dano)
							if not e.cfg.Jefe then
								e.x += p.dx * 0.8
								e.z += p.dz * 0.8
							end
							p.pierce -= 1
							if p.pierce <= 0 then
								p.muerto = true
								break
							end
						end
					end
				end
			end
			if p.muerto then
				soltarParte(p.parte)
				p.parte = nil
			end
		end

		-- Cilios (orbitan y empujan)
		local nCilios = #s.cilios
		if nCilios > 0 then
			s.rotCilios += st.cilios.velocidad * dt
			for i, parte in ipairs(s.cilios) do
				local a = s.rotCilios + (i / nCilios) * PI2
				local cx = s.x + math.cos(a) * st.cilios.radio
				local cz = s.z + math.sin(a) * st.cilios.radio
				s.posCilios = s.posCilios or {}
				s.posCilios[i] = { cx, cz, parte }
				for _, e in ipairs(s.enemigos) do
					if not e.muerto and e.cdCilio <= 0 then
						local dx, dz = e.x - cx, e.z - cz
						local r = e.cfg.Radio + 1.1
						if dx * dx + dz * dz < r * r then
							e.cdCilio = 0.3
							danar(e, st.cilios.dano * st.mult)
							if e.cfg.Jefe then
								e.lento = 0.4
							end
							if not e.cfg.Jefe and not e.muerto then
								local px, pz = e.x - s.x, e.z - s.z
								local pd = math.max(0.1, math.sqrt(px * px + pz * pz))
								e.x += px / pd * 1.5
								e.z += pz / pd * 1.5
							end
						end
					end
				end
			end
		end

		-- Toxina (aura)
		if st.toxina.nivel > 0 then
			s.cdToxina -= dt
			if s.cdToxina <= 0 then
				s.cdToxina = 0.25
				local dano = st.toxina.dps * 0.25 * st.mult
				for _, e in ipairs(s.enemigos) do
					if not e.muerto then
						local dx, dz = e.x - s.x, e.z - s.z
						local r = st.toxina.radio + e.cfg.Radio
						if dx * dx + dz * dz < r * r then
							danar(e, dano, true)
						end
					end
				end
			end
		end

		-- Aliadas (Mitosis)
		local nAliadas = #s.aliadas
		if nAliadas > 0 then
			s.rotAliadas += 1.2 * dt
			for i, a in ipairs(s.aliadas) do
				local ang = s.rotAliadas + (i / nAliadas) * PI2
				a.x = s.x + math.cos(ang) * 5.5
				a.z = s.z + math.sin(ang) * 5.5
				a.cd -= dt
				if a.cd <= 0 then
					if
						dispararEsporas(a.x, a.z, 1, st.mitosis.dano * st.mult, st.mitosis.pierce)
					then
						a.cd = st.mitosis.cd
					else
						a.cd = 0.2
					end
				end
			end
		end

		-- Gemas
		for _, g in ipairs(s.gemas) do
			local dx, dz = s.x - g.x, s.z - g.z
			local d = math.sqrt(dx * dx + dz * dz)
			if not g.atraida and d < st.iman then
				g.atraida = true
			end
			if g.atraida then
				g.edad += dt
				local paso = (45 + 70 * g.edad) * dt
				if paso >= d or d < 1.8 then
					g.muerto = true
					Sonido.reproducir("Gema")
					if g.esVida then
						s.vida = math.min(st.vidaMax, s.vida + st.vidaMax * 0.2)
					else
						agregarXp(g.valor)
					end
					soltarParte(g.parte)
					g.parte = nil
				elseif d > 0.001 then
					g.x += dx / d * paso
					g.z += dz / d * paso
				end
			end
		end
		if s.pendienteXp > 0 then
			agregarXp(s.pendienteXp)
			s.pendienteXp = 0
		end

		-- Efectos "pop"
		for _, f in ipairs(s.efectos) do
			f.t += dt
			local k = f.t / f.dur
			if k >= 1 then
				f.muerto = true
				soltarParte(f.parte)
				f.parte = nil
			else
				local d = f.radio * (0.5 + 0.9 * k)
				f.parte.Size = Vector3.new(0.2, d, d)
				f.parte.Transparency = 0.3 + 0.7 * k
			end
		end

		compactar(s.enemigos)
		compactar(s.gemas)
		compactar(s.proyectiles)
		compactar(s.efectos)

		-- Fin de partida
		if s.vida <= 0 and s.meta.Reaparicion > 0 and not s.reaparecio then
			-- Reaparición: revives una vez y revientas lo que te rodea
			s.reaparecio = true
			s.vida = st.vidaMax * 0.5
			s.invul = 2
			s.temblor = 1.2
			pop(s.x, s.z, 60, COLOR_JUGADOR)
			for _, e in ipairs(s.enemigos) do
				if not e.muerto and not e.cfg.Jefe then
					local dx, dz = e.x - s.x, e.z - s.z
					if dx * dx + dz * dz < 30 * 30 then
						matar(e)
					end
				end
			end
			compactar(s.enemigos)
			mostrarAviso("🔁 ¡REAPARICIÓN!")
			Sonido.reproducir("Reaparicion")
		elseif s.vida <= 0 then
			s.vida = 0
			terminarRun(false)
		elseif s.t >= Config.Duracion then
			terminarRun(true)
		elseif s.nivelesPendientes > 0 then
			abrirEleccion()
		end
	end

	-- ============================================================================
	-- Dibujo
	-- ============================================================================
	local camara = Workspace.CurrentCamera
	local listaPartes: { Part } = {}
	local listaCFs: { CFrame } = {}
	local ultimoN = 0

	local function dibujar(dt: number)
		local s = S
		local n = 0
		local function poner(parte: Part?, x: number, z: number, y: number?)
			if parte then
				n += 1
				listaPartes[n] = parte
				listaCFs[n] = CFrame.new(x, y or Y_BASE, z) * ROT
			end
		end

		if s then
			if s.aura then
				local d = s.stats.toxina.radio * 2
				s.aura.Size = Vector3.new(0.1, d, d)
				poner(s.aura, s.x, s.z, 0.1)
			end
			for _, g in ipairs(s.gemas) do
				poner(g.parte, g.x, g.z, 0.35)
			end
			for _, e in ipairs(s.enemigos) do
				poner(e.parte, e.x, e.z, Y_BASE + (if e.cfg.Jefe then 0.4 else 0))
			end
			for _, p in ipairs(s.proyectiles) do
				poner(p.parte, p.x, p.z, 1.0)
			end
			for _, f in ipairs(s.efectos) do
				poner(f.parte, f.x, f.z, 1.2)
			end
			for _, a in ipairs(s.aliadas) do
				poner(a.parte, a.x or s.x, a.z or s.z, 1.1)
			end
			if s.posCilios then
				for i, datos in ipairs(s.posCilios) do
					if s.cilios[i] then
						poner(datos[3], datos[1], datos[2], 1.2)
					end
				end
			end

			local latido = 1 + 0.04 * math.sin(s.t * 7)
			local dJ = Jug.Radio * 2 * latido
			local dibujoJ = dJ * (escalaParte[s.parteJugador] or 1)
			s.parteJugador.Size = Vector3.new(0.5, dibujoJ, dibujoJ)
			colorear(
				s.parteJugador,
				if s.flashJugador > 0 then Color3.fromRGB(255, 90, 90) else COLOR_JUGADOR,
				s.flashJugador > 0
			)
			poner(s.parteJugador, s.x, s.z, 1.4)
			poner(s.parteNucleo, s.x, s.z, 1.7)
		end

		for i = n + 1, ultimoN do
			listaPartes[i] = nil
			listaCFs[i] = nil
		end
		ultimoN = n
		if n > 0 then
			Workspace:BulkMoveTo(listaPartes, listaCFs, Enum.BulkMoveMode.FireCFrameChanged)
		end

		-- Cámara cenital fija: arriba de la pantalla = -Z, derecha = +X
		local cx = if s then s.x else 0
		local cz = if s then s.z else 0
		local ox, oz = 0, 0
		if s and s.temblor > 0 then
			ox = (math.random() - 0.5) * 2 * s.temblor
			oz = (math.random() - 0.5) * 2 * s.temblor
			s.temblor = math.max(0, s.temblor - dt * 2.5)
		end
		camara.CameraType = Enum.CameraType.Scriptable
		camara.FieldOfView = 70
		camara.CFrame = CFrame.lookAt(
			Vector3.new(cx + ox, Config.AlturaCamara, cz + oz),
			Vector3.new(cx + ox, 0, cz + oz),
			Vector3.new(0, 0, -1)
		)
	end

	-- ============================================================================
	-- Interfaz
	-- ============================================================================
	local FUENTE = Enum.Font.GothamBold

	local function crear(clase: string, props: { [string]: any }, padre: Instance?): any
		local o = Instance.new(clase)
		for k, v in pairs(props) do
			(o :: any)[k] = v
		end
		o.Parent = padre
		return o
	end

	local function redondear(obj: Instance, radio: number)
		crear("UICorner", { CornerRadius = UDim.new(0, radio) }, obj)
	end

	local function etiqueta(props: { [string]: any }, padre: Instance): TextLabel
		local base = {
			BackgroundTransparency = 1,
			Font = FUENTE,
			TextColor3 = Color3.fromRGB(235, 245, 245),
			TextScaled = true,
		}
		for k, v in pairs(props) do
			base[k] = v
		end
		return crear("TextLabel", base, padre)
	end

	local pg = jugador:WaitForChild("PlayerGui")
	local gui = crear("ScreenGui", {
		Name = "ColoniaGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, pg)

	-- HUD
	local hud = crear(
		"Frame",
		{ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false },
		gui
	)

	local xpFondo = crear("Frame", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundColor3 = Color3.fromRGB(15, 22, 30),
		BorderSizePixel = 0,
	}, hud)
	local xpRelleno = crear("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = COLOR_GEMA,
		BorderSizePixel = 0,
	}, xpFondo)
	local lblNivel = etiqueta({
		Size = UDim2.fromScale(0.2, 1),
		Position = UDim2.fromScale(0.4, 0),
		Text = "NV 1",
		TextColor3 = Color3.fromRGB(10, 20, 20),
	}, xpFondo)

	local lblTiempo = etiqueta({
		Size = UDim2.fromOffset(150, 38),
		Position = UDim2.new(0.5, -75, 0, 26),
		Text = "00:00",
	}, hud)
	local lblKills = etiqueta({
		Size = UDim2.fromOffset(130, 30),
		Position = UDim2.new(1, -140, 0, 26),
		Text = "☠ 0",
		TextXAlignment = Enum.TextXAlignment.Right,
	}, hud)
	local lblMutaciones = etiqueta({
		Size = UDim2.fromOffset(300, 28),
		Position = UDim2.fromOffset(10, 26),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
	}, hud)

	local vidaFondo = crear("Frame", {
		Size = UDim2.fromOffset(300, 24),
		Position = UDim2.new(0.5, -150, 1, -50),
		BackgroundColor3 = Color3.fromRGB(15, 22, 30),
		BorderSizePixel = 0,
	}, hud)
	redondear(vidaFondo, 8)
	local vidaRelleno = crear("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 90, 120),
		BorderSizePixel = 0,
	}, vidaFondo)
	redondear(vidaRelleno, 8)
	local lblVida = etiqueta({ Size = UDim2.fromScale(1, 1), Text = "100/100" }, vidaFondo)

	local velo = crear("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(255, 40, 60),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
	}, hud)

	local lblAviso = etiqueta({
		Size = UDim2.fromOffset(420, 52),
		Position = UDim2.new(0.5, -210, 0.22, 0),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 120, 140),
		TextTransparency = 1,
	}, hud)
	local inicioAviso = -10
	mostrarAviso = function(texto: string)
		lblAviso.Text = texto
		inicioAviso = os.clock()
	end

	-- Contador de depuración (F3): enemigos vivos y FPS
	local lblDebug = etiqueta({
		Size = UDim2.fromOffset(260, 20),
		Position = UDim2.new(0, 10, 1, -30),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = false,
		TextTransparency = 0.3,
	}, hud)

	local ultimoDestello = 0
	destelloPantalla = function()
		ultimoDestello = os.clock()
	end

	-- Menú principal
	local menu = crear("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 14, 20),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, gui)
	etiqueta({
		Size = UDim2.fromScale(0.8, 0.14),
		Position = UDim2.fromScale(0.1, 0.12),
		Text = "🦠 COLONIA: MUTACIÓN",
		TextColor3 = COLOR_JUGADOR,
	}, menu)
	etiqueta({
		Size = UDim2.fromScale(0.8, 0.06),
		Position = UDim2.fromScale(0.1, 0.27),
		Text = "Sobrevive 5 minutos. Recoge ADN. Muta.",
	}, menu)
	local lblRecord = etiqueta({
		Size = UDim2.fromScale(0.8, 0.07),
		Position = UDim2.fromScale(0.1, 0.4),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 220, 110),
	}, menu)
	local lblCepa = etiqueta({
		Size = UDim2.fromScale(0.8, 0.05),
		Position = UDim2.fromScale(0.1, 0.47),
		Text = "",
		TextColor3 = Color3.fromRGB(190, 235, 225),
	}, menu)
	local btnJugar = crear("TextButton", {
		Size = UDim2.fromScale(0.34, 0.11),
		Position = UDim2.fromScale(0.33, 0.54),
		BackgroundColor3 = COLOR_JUGADOR,
		Font = FUENTE,
		Text = "JUGAR",
		TextScaled = true,
		TextColor3 = Color3.fromRGB(10, 25, 25),
		AutoButtonColor = true,
	}, menu)
	redondear(btnJugar, 14)
	local btnCepas = crear("TextButton", {
		Size = UDim2.fromScale(0.34, 0.09),
		Position = UDim2.fromScale(0.33, 0.67),
		BackgroundColor3 = Color3.fromRGB(120, 220, 255),
		Font = FUENTE,
		Text = "🧪 CEPAS",
		TextScaled = true,
		TextColor3 = Color3.fromRGB(8, 30, 40),
		AutoButtonColor = true,
	}, menu)
	redondear(btnCepas, 14)
	local btnMejoras = crear("TextButton", {
		Size = UDim2.fromScale(0.34, 0.09),
		Position = UDim2.fromScale(0.33, 0.77),
		BackgroundColor3 = Color3.fromRGB(255, 200, 90),
		Font = FUENTE,
		Text = "🧬 MEJORAS",
		TextScaled = true,
		TextColor3 = Color3.fromRGB(40, 28, 5),
		AutoButtonColor = true,
	}, menu)
	redondear(btnMejoras, 14)
	etiqueta({
		Size = UDim2.fromScale(0.8, 0.04),
		Position = UDim2.fromScale(0.1, 0.89),
		Text = "Mueve con WASD / joystick. Atacas automáticamente.",
		TextTransparency = 0.3,
	}, menu)

	-- Elección de mutación
	local panelMut = crear("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(5, 10, 16),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Visible = false,
	}, gui)
	etiqueta({
		Size = UDim2.fromScale(0.8, 0.1),
		Position = UDim2.fromScale(0.1, 0.1),
		Text = "🧬 ¡MUTACIÓN!",
		TextColor3 = Color3.fromRGB(255, 220, 110),
	}, panelMut)

	local opcionesActuales: { any } = {}
	local tarjetas: { any } = {}
	local elegirOpcion: (number) -> ()

	for i = 1, 3 do
		local b = crear("TextButton", {
			Size = UDim2.fromScale(0.29, 0.52),
			Position = UDim2.fromScale(0.03 + (i - 1) * 0.32 + 0.0, 0.25),
			BackgroundColor3 = Color3.fromRGB(22, 36, 48),
			Text = "",
			AutoButtonColor = true,
		}, panelMut)
		redondear(b, 14)
		crear("UIStroke", { Color = COLOR_JUGADOR, Thickness = 2 }, b)
		local icono = etiqueta({
			Size = UDim2.fromScale(1, 0.26),
			Position = UDim2.fromScale(0, 0.04),
		}, b)
		local nombre = etiqueta({
			Size = UDim2.fromScale(0.9, 0.12),
			Position = UDim2.fromScale(0.05, 0.31),
		}, b)
		local nivel = etiqueta({
			Size = UDim2.fromScale(0.9, 0.08),
			Position = UDim2.fromScale(0.05, 0.44),
			TextColor3 = Color3.fromRGB(255, 220, 110),
		}, b)
		local desc = etiqueta({
			Size = UDim2.fromScale(0.9, 0.36),
			Position = UDim2.fromScale(0.05, 0.56),
			TextWrapped = true,
			TextColor3 = Color3.fromRGB(200, 220, 225),
		}, b)
		crear("UITextSizeConstraint", { MaxTextSize = 22 }, desc)
		tarjetas[i] = { boton = b, icono = icono, nombre = nombre, nivel = nivel, desc = desc }
		b.Activated:Connect(function()
			elegirOpcion(i)
		end)
	end
	etiqueta({
		Size = UDim2.fromScale(0.8, 0.05),
		Position = UDim2.fromScale(0.1, 0.84),
		Text = "Toca una tarjeta, o pulsa 1 · 2 · 3",
		TextTransparency = 0.3,
	}, panelMut)

	-- Pantalla final
	local panelFin = crear("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 14, 20),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Visible = false,
	}, gui)
	local lblFinTitulo = etiqueta({
		Size = UDim2.fromScale(0.8, 0.12),
		Position = UDim2.fromScale(0.1, 0.14),
		Text = "",
	}, panelFin)
	local lblFinDatos = etiqueta({
		Size = UDim2.fromScale(0.8, 0.2),
		Position = UDim2.fromScale(0.1, 0.32),
		Text = "",
		TextWrapped = true,
	}, panelFin)
	crear("UITextSizeConstraint", { MaxTextSize = 34 }, lblFinDatos)
	local lblFinAdn = etiqueta({
		Size = UDim2.fromScale(0.8, 0.08),
		Position = UDim2.fromScale(0.1, 0.55),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 220, 110),
	}, panelFin)
	local btnMenu = crear("TextButton", {
		Size = UDim2.fromScale(0.26, 0.11),
		Position = UDim2.fromScale(0.58, 0.7),
		BackgroundColor3 = Color3.fromRGB(255, 200, 90),
		Font = FUENTE,
		Text = "MENÚ",
		TextScaled = true,
		TextColor3 = Color3.fromRGB(40, 28, 5),
	}, panelFin)
	redondear(btnMenu, 14)
	crear("UITextSizeConstraint", { MaxTextSize = 30 }, btnMenu)
	local btnOtraVez = crear("TextButton", {
		Size = UDim2.fromScale(0.38, 0.11),
		Position = UDim2.fromScale(0.16, 0.7),
		BackgroundColor3 = COLOR_JUGADOR,
		Font = FUENTE,
		Text = "JUGAR DE NUEVO",
		TextScaled = true,
		TextColor3 = Color3.fromRGB(10, 25, 25),
	}, panelFin)
	redondear(btnOtraVez, 14)
	crear("UITextSizeConstraint", { MaxTextSize = 30 }, btnOtraVez)

	local function formatoTiempo(seg: number): string
		seg = math.floor(seg)
		return string.format("%02d:%02d", seg // 60, seg % 60)
	end

	local function actualizarMenu()
		local adn = jugador:GetAttribute("ADN") or 0
		local mejor = jugador:GetAttribute("MejorTiempo") or 0
		lblRecord.Text =
			string.format("🧬 ADN: %d    🏆 Mejor tiempo: %s", adn, formatoTiempo(mejor))
		local cepa = Config.CepaPorId[cepaActiva()]
		lblCepa.Text = string.format("Cepa: %s %s", cepa.Icono, cepa.Nombre)
	end
	jugador:GetAttributeChangedSignal("CepaActiva"):Connect(actualizarMenu)
	jugador:GetAttributeChangedSignal("ADN"):Connect(actualizarMenu)
	jugador:GetAttributeChangedSignal("MejorTiempo"):Connect(actualizarMenu)
	actualizarMenu()

	actualizarListaMutaciones = function()
		if not S then
			lblMutaciones.Text = ""
			return
		end
		local partes = {}
		for _, m in ipairs(Config.Mutaciones) do
			local n = S.niveles[m.Id]
			if n and n > 0 then
				table.insert(partes, m.Icono .. n)
			end
		end
		for _, ev in ipairs(Config.Evoluciones) do
			if (S.niveles[ev.Id] or 0) > 0 then
				table.insert(partes, ev.Icono .. "★")
			end
		end
		for _, sg in ipairs(Config.Sinergias) do
			if S.stats.sinergias[sg.Id] then
				table.insert(partes, sg.Icono)
			end
		end
		lblMutaciones.Text = table.concat(partes, "  ")
	end

	local function mostrarHud(visible: boolean)
		hud.Visible = visible
	end

	local function empezar()
		menu.Visible = false
		panelFin.Visible = false
		panelMut.Visible = false
		nuevaPartida()
		estado = "jugando"
		mostrarHud(true)
		actualizarListaMutaciones()
		Sonido.iniciarMusica()
	end

	btnJugar.Activated:Connect(empezar)
	btnOtraVez.Activated:Connect(empezar)

	-- Panel de mejoras permanentes
	local comprarMejora = remotos:WaitForChild("ComprarMejora")

	local panelMejoras = crear("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 14, 20),
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Visible = false,
	}, gui)
	etiqueta({
		Size = UDim2.fromScale(0.8, 0.09),
		Position = UDim2.fromScale(0.1, 0.04),
		Text = "🧬 MEJORAS PERMANENTES",
		TextColor3 = Color3.fromRGB(255, 200, 90),
	}, panelMejoras)
	local lblAdnMejoras = etiqueta({
		Size = UDim2.fromScale(0.6, 0.06),
		Position = UDim2.fromScale(0.2, 0.135),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 220, 110),
	}, panelMejoras)

	local lista = crear("ScrollingFrame", {
		Size = UDim2.fromScale(0.9, 0.62),
		Position = UDim2.fromScale(0.05, 0.21),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, panelMejoras)
	crear("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, lista)

	local filasMejoras: { [string]: any } = {}
	for indice, def in ipairs(Config.Mejoras) do
		local fila = crear("Frame", {
			Size = UDim2.new(1, -10, 0, 80),
			BackgroundColor3 = Color3.fromRGB(22, 36, 48),
			BorderSizePixel = 0,
			LayoutOrder = indice,
		}, lista)
		redondear(fila, 12)
		etiqueta({
			Size = UDim2.fromScale(0.1, 0.7),
			Position = UDim2.fromScale(0.015, 0.15),
			Text = def.Icono,
		}, fila)
		etiqueta({
			Size = UDim2.fromScale(0.52, 0.28),
			Position = UDim2.fromScale(0.13, 0.06),
			Text = def.Nombre,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, fila)
		local desc = etiqueta({
			Size = UDim2.fromScale(0.52, 0.36),
			Position = UDim2.fromScale(0.13, 0.34),
			Text = def.Desc,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.fromRGB(190, 210, 215),
		}, fila)
		crear("UITextSizeConstraint", { MaxTextSize = 15 }, desc)
		local nivel = etiqueta({
			Size = UDim2.fromScale(0.52, 0.2),
			Position = UDim2.fromScale(0.13, 0.74),
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.fromRGB(255, 220, 110),
		}, fila)
		local boton = crear("TextButton", {
			Size = UDim2.fromScale(0.28, 0.66),
			Position = UDim2.fromScale(0.69, 0.17),
			BackgroundColor3 = COLOR_JUGADOR,
			Font = FUENTE,
			Text = "",
			TextScaled = true,
			TextColor3 = Color3.fromRGB(10, 25, 25),
		}, fila)
		redondear(boton, 10)
		crear("UITextSizeConstraint", { MaxTextSize = 22 }, boton)
		filasMejoras[def.Id] = { nivel = nivel, boton = boton }
		boton.Activated:Connect(function()
			local actual = jugador:GetAttribute("Mej_" .. def.Id) or 0
			local costo = Config.CostoMejora(def.Id, actual)
			local adn = jugador:GetAttribute("ADN") or 0
			if costo and adn >= costo then
				comprarMejora:FireServer(def.Id)
			end
		end)
	end

	local function refrescarMejoras()
		local adn = jugador:GetAttribute("ADN") or 0
		lblAdnMejoras.Text = string.format("ADN disponible: %d", adn)
		for _, def in ipairs(Config.Mejoras) do
			local fila = filasMejoras[def.Id]
			local nivel = jugador:GetAttribute("Mej_" .. def.Id) or 0
			local costo = Config.CostoMejora(def.Id, nivel)
			fila.nivel.Text = string.rep("●", nivel) .. string.rep("○", def.Max - nivel)
			if costo then
				fila.boton.Text = costo .. " 🧬"
				fila.boton.BackgroundColor3 = if adn >= costo
					then COLOR_JUGADOR
					else Color3.fromRGB(60, 72, 82)
			else
				fila.boton.Text = "MÁX"
				fila.boton.BackgroundColor3 = Color3.fromRGB(255, 200, 90)
			end
		end
	end

	jugador:GetAttributeChangedSignal("ADN"):Connect(refrescarMejoras)
	for _, def in ipairs(Config.Mejoras) do
		jugador:GetAttributeChangedSignal("Mej_" .. def.Id):Connect(refrescarMejoras)
	end
	refrescarMejoras()

	local btnVolver = crear("TextButton", {
		Size = UDim2.fromScale(0.34, 0.09),
		Position = UDim2.fromScale(0.33, 0.87),
		BackgroundColor3 = COLOR_JUGADOR,
		Font = FUENTE,
		Text = "VOLVER",
		TextScaled = true,
		TextColor3 = Color3.fromRGB(10, 25, 25),
	}, panelMejoras)
	redondear(btnVolver, 14)
	crear("UITextSizeConstraint", { MaxTextSize = 28 }, btnVolver)

	btnMejoras.Activated:Connect(function()
		menu.Visible = false
		panelMejoras.Visible = true
		refrescarMejoras()
	end)
	btnVolver.Activated:Connect(function()
		panelMejoras.Visible = false
		menu.Visible = true
	end)
	btnMenu.Activated:Connect(function()
		panelFin.Visible = false
		limpiarPartida()
		mostrarHud(false)
		estado = "menu"
		actualizarMenu()
		menu.Visible = true
	end)

	-- Panel de cepas iniciales
	local comprarCepa = remotos:WaitForChild("ComprarCepa")
	local elegirCepa = remotos:WaitForChild("ElegirCepa")

	local panelCepas = crear("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 14, 20),
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Visible = false,
	}, gui)
	etiqueta({
		Size = UDim2.fromScale(0.8, 0.09),
		Position = UDim2.fromScale(0.1, 0.04),
		Text = "🧪 CEPAS",
		TextColor3 = Color3.fromRGB(120, 220, 255),
	}, panelCepas)
	local lblAdnCepas = etiqueta({
		Size = UDim2.fromScale(0.6, 0.06),
		Position = UDim2.fromScale(0.2, 0.135),
		Text = "",
		TextColor3 = Color3.fromRGB(255, 220, 110),
	}, panelCepas)
	local listaCepas = crear("Frame", {
		Size = UDim2.fromScale(0.9, 0.62),
		Position = UDim2.fromScale(0.05, 0.21),
		BackgroundTransparency = 1,
	}, panelCepas)
	crear("UIListLayout", {
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, listaCepas)

	local filasCepas: { [string]: any } = {}
	for indice, def in ipairs(Config.Cepas) do
		local fila = crear("Frame", {
			Size = UDim2.new(1, -10, 0, 80),
			BackgroundColor3 = Color3.fromRGB(22, 36, 48),
			BorderSizePixel = 0,
			LayoutOrder = indice,
		}, listaCepas)
		redondear(fila, 10)
		etiqueta({
			Size = UDim2.fromScale(0.12, 0.8),
			Position = UDim2.fromScale(0.01, 0.1),
			Text = def.Icono,
		}, fila)
		etiqueta({
			Size = UDim2.fromScale(0.52, 0.3),
			Position = UDim2.fromScale(0.13, 0.06),
			Text = def.Nombre,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, fila)
		local desc = etiqueta({
			Size = UDim2.fromScale(0.52, 0.55),
			Position = UDim2.fromScale(0.13, 0.38),
			Text = def.Desc,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.fromRGB(190, 210, 215),
		}, fila)
		crear("UITextSizeConstraint", { MaxTextSize = 15 }, desc)
		local boton = crear("TextButton", {
			Size = UDim2.fromScale(0.28, 0.66),
			Position = UDim2.fromScale(0.69, 0.17),
			BackgroundColor3 = COLOR_JUGADOR,
			Font = FUENTE,
			Text = "",
			TextScaled = true,
			TextColor3 = Color3.fromRGB(10, 25, 25),
		}, fila)
		redondear(boton, 10)
		crear("UITextSizeConstraint", { MaxTextSize = 22 }, boton)
		filasCepas[def.Id] = boton
		boton.Activated:Connect(function()
			if jugador:GetAttribute("Cepa_" .. def.Id) then
				elegirCepa:FireServer(def.Id)
			elseif (jugador:GetAttribute("ADN") or 0) >= def.Costo then
				comprarCepa:FireServer(def.Id)
			end
		end)
	end

	local function refrescarCepas()
		local adn = jugador:GetAttribute("ADN") or 0
		local activa = cepaActiva()
		lblAdnCepas.Text = string.format("ADN disponible: %d", adn)
		for _, def in ipairs(Config.Cepas) do
			local boton = filasCepas[def.Id]
			if def.Id == activa then
				boton.Text = "✔ EQUIPADA"
				boton.BackgroundColor3 = Color3.fromRGB(255, 200, 90)
			elseif jugador:GetAttribute("Cepa_" .. def.Id) then
				boton.Text = "EQUIPAR"
				boton.BackgroundColor3 = COLOR_JUGADOR
			else
				boton.Text = def.Costo .. " 🧬"
				boton.BackgroundColor3 = if adn >= def.Costo
					then COLOR_JUGADOR
					else Color3.fromRGB(60, 72, 82)
			end
		end
	end

	jugador:GetAttributeChangedSignal("ADN"):Connect(refrescarCepas)
	jugador:GetAttributeChangedSignal("CepaActiva"):Connect(refrescarCepas)
	for _, def in ipairs(Config.Cepas) do
		jugador:GetAttributeChangedSignal("Cepa_" .. def.Id):Connect(refrescarCepas)
	end
	refrescarCepas()

	local btnVolverCepas = crear("TextButton", {
		Size = UDim2.fromScale(0.34, 0.09),
		Position = UDim2.fromScale(0.33, 0.87),
		BackgroundColor3 = COLOR_JUGADOR,
		Font = FUENTE,
		Text = "VOLVER",
		TextScaled = true,
		TextColor3 = Color3.fromRGB(10, 25, 25),
	}, panelCepas)
	redondear(btnVolverCepas, 14)
	crear("UITextSizeConstraint", { MaxTextSize = 28 }, btnVolverCepas)

	btnCepas.Activated:Connect(function()
		menu.Visible = false
		panelCepas.Visible = true
		refrescarCepas()
	end)
	btnVolverCepas.Activated:Connect(function()
		panelCepas.Visible = false
		menu.Visible = true
	end)

	abrirEleccion = function()
		-- Candidatas: mutaciones que aún no están al máximo
		local candidatas = {}
		for _, m in ipairs(Config.Mutaciones) do
			if (S.niveles[m.Id] or 0) < m.Max then
				table.insert(candidatas, m)
			end
		end
		-- Evoluciones disponibles: arma al máximo + pasiva requerida. Siempre se ofrecen primero.
		local evoluciones = {}
		for _, ev in ipairs(Config.Evoluciones) do
			local base = Config.MutacionPorId[ev.Base]
			if
				(S.niveles[ev.Id] or 0) == 0
				and (S.niveles[ev.Base] or 0) >= base.Max
				and (S.niveles[ev.Requiere] or 0) >= 1
			then
				table.insert(evoluciones, ev)
			end
		end
		if #candidatas == 0 and #evoluciones == 0 then
			-- Todo al máximo: premio de vida en lugar de elegir
			S.nivelesPendientes = 0
			S.vida = S.stats.vidaMax
			return
		end
		for i = #candidatas, 2, -1 do
			local j = math.random(1, i)
			candidatas[i], candidatas[j] = candidatas[j], candidatas[i]
		end
		for i = #evoluciones, 1, -1 do
			table.insert(candidatas, 1, evoluciones[i])
		end
		opcionesActuales = {}
		for i = 1, 3 do
			local m = candidatas[i]
			local tarjeta = tarjetas[i]
			tarjeta.boton.Visible = m ~= nil
			if m then
				local nuevoNivel = (S.niveles[m.Id] or 0) + 1
				opcionesActuales[i] = m
				tarjeta.icono.Text = m.Icono
				tarjeta.nombre.Text = m.Nombre
				tarjeta.nivel.Text = if m.Tipo == "Evolucion"
					then "★ ¡EVOLUCIÓN!"
					elseif nuevoNivel == 1 then "¡NUEVA!"
					else ("Nivel " .. nuevoNivel)
				tarjeta.desc.Text = m.Desc[nuevoNivel]
			end
		end
		estado = "eligiendo"
		panelMut.Visible = true
	end

	elegirOpcion = function(i: number)
		if estado ~= "eligiendo" then
			return
		end
		local m = opcionesActuales[i]
		if not m then
			return
		end
		local vidaMaxAntes = S.stats.vidaMax
		local sinAntes = S.stats.sinergias
		S.niveles[m.Id] = (S.niveles[m.Id] or 0) + 1
		calcularStats()
		if m.Tipo == "Evolucion" then
			mostrarAviso("★ ¡" .. string.upper(m.Nombre) .. "!")
			Sonido.reproducir("Evolucion")
			destelloPantalla()
			S.temblor = math.max(S.temblor, 0.6)
		else
			for _, sg in ipairs(Config.Sinergias) do
				if S.stats.sinergias[sg.Id] and not sinAntes[sg.Id] then
					mostrarAviso(sg.Icono .. " SINERGIA: " .. sg.Nombre)
				end
			end
		end
		S.vida += S.stats.vidaMax - vidaMaxAntes
		sincronizarPiezas()
		actualizarListaMutaciones()
		S.nivelesPendientes -= 1
		panelMut.Visible = false
		estado = "jugando"
		if S.nivelesPendientes > 0 then
			abrirEleccion()
		end
	end

	UserInputService.InputBegan:Connect(function(input, _procesado)
		if input.KeyCode == Enum.KeyCode.F3 then
			lblDebug.Visible = not lblDebug.Visible
		elseif input.KeyCode == Enum.KeyCode.M then
			local mudo = Sonido.alternarSilencio()
			if S then
				mostrarAviso(if mudo then "🔇 Sonido apagado (M)" else "🔊 Sonido activado (M)")
			end
		end
		if estado ~= "eligiendo" then
			return
		end
		if input.KeyCode == Enum.KeyCode.One then
			elegirOpcion(1)
		elseif input.KeyCode == Enum.KeyCode.Two then
			elegirOpcion(2)
		elseif input.KeyCode == Enum.KeyCode.Three then
			elegirOpcion(3)
		end
	end)

	terminarRun = function(gano: boolean)
		estado = "fin"
		local t = math.min(S.t, Config.Duracion)
		local adn = Config.CalcularAdn(t, S.kills, S.nivel, gano)
		runTerminada:FireServer(t, S.kills, S.nivel, gano)
		Sonido.detenerMusica()
		Sonido.reproducir(if gano then "Victoria" else "Derrota")

		lblFinTitulo.Text = if gano then "🏆 ¡COLONIA SUPREMA!" else "💀 COLONIA ELIMINADA"
		lblFinTitulo.TextColor3 = if gano
			then Color3.fromRGB(255, 220, 110)
			else Color3.fromRGB(255, 90, 120)
		lblFinDatos.Text = string.format(
			"Tiempo %s   ·   Nivel %d   ·   Eliminados %d",
			formatoTiempo(t),
			S.nivel,
			S.kills
		)
		lblFinAdn.Text = string.format("+%d 🧬 ADN", adn)
		panelFin.Visible = true
	end

	-- ============================================================================
	-- Bucle principal
	-- ============================================================================
	-- Clic en todos los botones de la interfaz
	for _, objeto in ipairs(gui:GetDescendants()) do
		if objeto:IsA("TextButton") then
			objeto.Activated:Connect(function()
				Sonido.reproducir("Clic")
			end)
		end
	end

	local ultimoHud = { xp = -1, vida = -1, seg = -1, kills = -1, nivel = -1 }
	local dtUltimo = 1 / 60

	local function refrescarHud()
		if not S then
			return
		end
		local fraccion = math.clamp(S.xp / xpNecesaria(), 0, 1)
		xpRelleno.Size = UDim2.fromScale(fraccion, 1)

		local vida = math.ceil(S.vida)
		if vida ~= ultimoHud.vida then
			ultimoHud.vida = vida
			vidaRelleno.Size = UDim2.fromScale(math.clamp(S.vida / S.stats.vidaMax, 0, 1), 1)
			lblVida.Text = string.format("%d/%d", vida, S.stats.vidaMax)
		end
		local seg = math.floor(S.t)
		if seg ~= ultimoHud.seg then
			ultimoHud.seg = seg
			lblTiempo.Text = formatoTiempo(seg)
		end
		if S.kills ~= ultimoHud.kills then
			ultimoHud.kills = S.kills
			lblKills.Text = "☠ " .. S.kills
		end
		if S.nivel ~= ultimoHud.nivel then
			ultimoHud.nivel = S.nivel
			lblNivel.Text = "NV " .. S.nivel
		end

		local desde = os.clock() - ultimoDestello
		velo.BackgroundTransparency = if desde < 0.25 then 0.75 + desde * 1.0 else 1

		local desdeAviso = os.clock() - inicioAviso
		lblAviso.TextTransparency = if desdeAviso < 2.5
			then math.clamp((desdeAviso - 1.8) / 0.7, 0, 1)
			else 1

		if lblDebug.Visible then
			lblDebug.Text = string.format(
				"enemigos %d · gemas %d · %d fps",
				#S.enemigos,
				#S.gemas,
				1 / math.max(dtUltimo, 0.001)
			)
		end
	end

	RunService.RenderStepped:Connect(function(dt)
		dtUltimo = dt
		if estado == "jugando" then
			actualizar(math.min(dt, 1 / 20))
		end
		dibujar(dt)
		if estado ~= "menu" then
			refrescarHud()
		end
	end)

	-- Ocultar el personaje real (solo localmente): la bacteria lo reemplaza
	local function ocultarPersonaje(personaje: Model)
		local function ocultar(o: Instance)
			if o:IsA("BasePart") or o:IsA("Decal") then
				(o :: any).Transparency = 1
			end
		end
		for _, d in ipairs(personaje:GetDescendants()) do
			ocultar(d)
		end
		personaje.DescendantAdded:Connect(ocultar)
		local humanoid = personaje:WaitForChild("Humanoid") :: Humanoid
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	jugador.CharacterAdded:Connect(ocultarPersonaje)
	if jugador.Character then
		task.spawn(ocultarPersonaje, jugador.Character)
	end
end

return LegadoPvE
