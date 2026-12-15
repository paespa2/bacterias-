--[[
	EfectosVisualesPvP.luau
	Sistema centralizado y con pooling de efectos visuales en cliente:
	impacto de proyectiles, daño, muerte celular, reaparición, curación,
	captura de Núcleo ATP, buff y pulsos tóxicos, respetando perfiles de calidad.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local Assets = require(carpetaShared:WaitForChild("Assets"))
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))

local EfectosVisualesPvP = {}

local FALLBACK_SPARK = "rbxasset://textures/particles/sparkles_main.dds"

type OndaSprite = {
	parte: Part,
	img: ImageLabel,
	x: number,
	z: number,
	y: number,
	tamIni: number,
	tamFin: number,
	color: Color3,
	inicio: number,
	duracion: number,
	rotIni: number,
	rotVel: number,
}

type NodoChispa = {
	parte: Part,
	emisor: ParticleEmitter,
	expiraEn: number,
}

local function texturaO(id: string?, respaldo: string): string
	local res = Assets.resolver(id)
	return res or respaldo
end

function EfectosVisualesPvP.crear()
	local anterior = Workspace:FindFirstChild("BacteriasVfxLocal")
	if anterior then
		anterior:Destroy()
	end
	local carpeta = Instance.new("Folder")
	carpeta.Name = "BacteriasVfxLocal"
	carpeta.Parent = Workspace

	local calidadActual = "Alto"
	local cfgCalidad = PvPConfig.Calidad.Perfiles.Alto

	local poolOndas: { Part } = {}
	local ondasActivas: { OndaSprite } = {}
	local poolChispas: { { parte: Part, emisor: ParticleEmitter } } = {}
	local chispasActivas: { NodoChispa } = {}

	local function crearParteOnda(): Part
		local p = Instance.new("Part")
		p.Name = "OndaFx"
		p.Shape = Enum.PartType.Block
		p.Size = Vector3.new(2, 0.1, 2)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Transparency = 1

		local gui = Instance.new("SurfaceGui")
		gui.Name = "FxGui"
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(128, 128)
		gui.LightInfluence = 0
		gui.Parent = p

		local img = Instance.new("ImageLabel")
		img.Name = "Img"
		img.Size = UDim2.fromScale(1, 1)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.BackgroundTransparency = 1
		img.Parent = gui

		return p
	end

	local function obtenerOnda(): (Part, ImageLabel)
		local p = table.remove(poolOndas)
		if not p then
			p = crearParteOnda()
		end
		local gui = p:FindFirstChild("FxGui") :: SurfaceGui
		local img = gui:FindFirstChild("Img") :: ImageLabel
		p.Parent = carpeta
		return p, img
	end

	local function soltarOnda(p: Part)
		p.Parent = nil
		table.insert(poolOndas, p)
	end

	local function crearNodoChispa(): { parte: Part, emisor: ParticleEmitter }
		local p = Instance.new("Part")
		p.Name = "ChispaFx"
		p.Size = Vector3.new(0.4, 0.4, 0.4)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Transparency = 1

		local em = Instance.new("ParticleEmitter")
		em.Enabled = false
		em.LightEmission = 0.7
		em.Rate = 0
		em.Parent = p

		return { parte = p, emisor = em }
	end

	local function emitirParticulas(
		x: number,
		y: number,
		z: number,
		cantidadBase: number,
		color: Color3,
		velMin: number,
		velMax: number,
		vidaMin: number,
		vidaMax: number,
		tamIni: number,
		textura: string
	)
		local cantidad = math.max(1, math.floor(cantidadBase * cfgCalidad.multParticulas + 0.5))
		if #ondasActivas + #chispasActivas >= cfgCalidad.maxEfectos then
			return
		end

		local nodo = table.remove(poolChispas) or crearNodoChispa()
		local em = nodo.emisor
		nodo.parte.CFrame = CFrame.new(x, y, z)
		nodo.parte.Parent = carpeta

		em.Texture = textura
		em.Color = ColorSequence.new(color)
		em.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, tamIni),
			NumberSequenceKeypoint.new(0.7, tamIni * 0.65),
			NumberSequenceKeypoint.new(1, 0),
		})
		em.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		})
		em.Lifetime = NumberRange.new(vidaMin, vidaMax)
		em.Speed = NumberRange.new(velMin, velMax)
		em.SpreadAngle = Vector2.new(180, 180)
		em.Drag = 4.5
		em:Emit(cantidad)

		table.insert(chispasActivas, {
			parte = nodo.parte,
			emisor = em,
			expiraEn = os.clock() + vidaMax + 0.12,
		})
	end

	local function lanzarOnda(
		x: number,
		y: number,
		z: number,
		tamIni: number,
		tamFin: number,
		color: Color3,
		duracion: number,
		imgId: string,
		rotVel: number?
	)
		if #ondasActivas + #chispasActivas >= cfgCalidad.maxEfectos then
			return
		end
		local p, img = obtenerOnda()
		img.Image = imgId
		img.ImageColor3 = color
		img.ImageTransparency = 0
		img.Rotation = math.random(0, 359)
		p.Size = Vector3.new(tamIni, 0.1, tamIni)
		p.CFrame = CFrame.new(x, y, z)

		table.insert(ondasActivas, {
			parte = p,
			img = img,
			x = x,
			z = z,
			y = y,
			tamIni = tamIni,
			tamFin = tamFin,
			color = color,
			inicio = os.clock(),
			duracion = duracion,
			rotIni = img.Rotation,
			rotVel = rotVel or 0,
		})
	end

	local fx = Assets.PvP.Efectos
	local texEnergy = texturaO(fx.EnergyRing, FALLBACK_SPARK)
	local texImpact = texturaO(fx.ImpactBurst, FALLBACK_SPARK)
	local texCollect = texturaO(fx.CollectionBurst, FALLBACK_SPARK)
	local texDissolve = texturaO(fx.CellDissolve, FALLBACK_SPARK)
	local texGlow = texturaO(fx.ProjectileGlow, FALLBACK_SPARK)
	local texHeal = texturaO(fx.HealingParticles, texGlow)
	local texToxic = texturaO(fx.ToxicParticles, FALLBACK_SPARK)

	local api = {}

	function api.establecerCalidad(nombre: string)
		local perfil = PvPConfig.Calidad.Perfiles[nombre]
		if perfil then
			calidadActual = nombre
			cfgCalidad = perfil
		end
	end

	function api.obtenerCalidad(): string
		return calidadActual
	end

	function api.emitirImpactoProyectil(x: number, z: number, color: Color3)
		lanzarOnda(x, 2.25, z, 2.4, 7.6, color, 0.24, texImpact, 110)
		lanzarOnda(x, 2.2, z, 2.0, 6.2, Color3.fromRGB(255, 250, 200), 0.2, texEnergy, 0)
		emitirParticulas(x, 2.3, z, 10, color, 8, 19, 0.18, 0.34, 0.55, texGlow)
	end

	function api.emitirDanoBacteria(x: number, z: number, color: Color3)
		lanzarOnda(x, 2.35, z, 3.2, 6.8, Color3.fromRGB(255, 130, 145), 0.22, texImpact, -90)
		emitirParticulas(x, 2.35, z, 7, color, 6, 14, 0.18, 0.32, 0.45, FALLBACK_SPARK)
	end

	function api.emitirMuerteCelular(x: number, z: number, color: Color3)
		lanzarOnda(x, 2.15, z, 3.4, 13.5, color, 0.42, texDissolve, 65)
		lanzarOnda(x, 2.1, z, 2.8, 12.0, Color3.fromRGB(240, 255, 250), 0.36, texEnergy, 0)
		emitirParticulas(x, 2.3, z, 18, color, 10, 26, 0.28, 0.55, 0.72, texGlow)
	end

	function api.emitirReaparicion(x: number, z: number, color: Color3)
		lanzarOnda(x, 2.1, z, 1.4, 9.8, Color3.fromRGB(125, 235, 255), 0.38, texEnergy, 0)
		lanzarOnda(x, 2.15, z, 2.2, 7.4, color, 0.3, texCollect, 95)
		emitirParticulas(
			x,
			2.2,
			z,
			12,
			Color3.fromRGB(155, 250, 255),
			5,
			15,
			0.22,
			0.42,
			0.52,
			texGlow
		)
	end

	function api.emitirCuracion(x: number, z: number)
		local col = Color3.fromRGB(130, 255, 145)
		lanzarOnda(x, 2.05, z, 3.0, 10.5, col, 0.38, texCollect, 75)
		emitirParticulas(x, 2.1, z, 12, col, 4, 13, 0.25, 0.48, 0.58, texHeal)
	end

	function api.emitirCapturaNucleo(x: number, z: number, destX: number?, destZ: number?)
		local col = Color3.fromRGB(255, 225, 95)
		lanzarOnda(x, 2.0, z, 5.0, 32.0, col, 0.55, texEnergy, 0)
		lanzarOnda(x, 2.05, z, 4.5, 22.0, Color3.fromRGB(255, 245, 180), 0.42, texCollect, 90)
		emitirParticulas(x, 2.4, z, 24, col, 12, 30, 0.32, 0.65, 0.85, texGlow)
		if destX and destZ then
			lanzarOnda(destX, 2.25, destZ, 3.0, 12.0, col, 0.42, texEnergy, 0)
			emitirParticulas(
				(x + destX) * 0.5,
				2.35,
				(z + destZ) * 0.5,
				10,
				Color3.fromRGB(255, 240, 140),
				8,
				18,
				0.22,
				0.42,
				0.65,
				texGlow
			)
		end
	end

	function api.emitirActivacionBuff(x: number, z: number)
		lanzarOnda(x, 2.15, z, 3.0, 9.5, Color3.fromRGB(255, 220, 85), 0.34, texEnergy, 0)
	end

	function api.emitirPulsoToxico(x: number, z: number, intenso: boolean)
		local col = if intenso then Color3.fromRGB(245, 70, 135) else Color3.fromRGB(175, 65, 225)
		emitirParticulas(
			x,
			2.1,
			z,
			if intenso then 5 else 2,
			col,
			2.5,
			7.5,
			0.25,
			0.45,
			0.42,
			texToxic
		)
	end

	function api.actualizar(ahora: number)
		local partesMove: { Part } = {}
		local cfsMove: { CFrame } = {}
		local n = 0

		for i = #ondasActivas, 1, -1 do
			local o = ondasActivas[i]
			local prog = (ahora - o.inicio) / o.duracion
			if prog >= 1 then
				soltarOnda(o.parte)
				table.remove(ondasActivas, i)
			else
				local ease = 1 - (1 - prog) * (1 - prog)
				local tam = o.tamIni + (o.tamFin - o.tamIni) * ease
				o.parte.Size = Vector3.new(tam, 0.1, tam)
				o.img.ImageTransparency = prog * prog
				if o.rotVel ~= 0 then
					o.img.Rotation = o.rotIni + o.rotVel * (ahora - o.inicio)
				end
				n += 1
				partesMove[n] = o.parte
				cfsMove[n] = CFrame.new(o.x, o.y, o.z)
			end
		end

		if n > 0 then
			Workspace:BulkMoveTo(partesMove, cfsMove, Enum.BulkMoveMode.FireCFrameChanged)
		end

		for i = #chispasActivas, 1, -1 do
			local c = chispasActivas[i]
			if ahora >= c.expiraEn then
				c.parte.Parent = nil
				table.insert(poolChispas, { parte = c.parte, emisor = c.emisor })
				table.remove(chispasActivas, i)
			end
		end
	end

	function api.obtenerConteoActivos(): number
		return #ondasActivas + #chispasActivas
	end

	function api.limpiar()
		for i = #ondasActivas, 1, -1 do
			soltarOnda(ondasActivas[i].parte)
			ondasActivas[i] = nil
		end
		for i = #chispasActivas, 1, -1 do
			local c = chispasActivas[i]
			c.parte.Parent = nil
			table.insert(poolChispas, { parte = c.parte, emisor = c.emisor })
			chispasActivas[i] = nil
		end
	end

	function api.destruir()
		api.limpiar()
		for _, p in ipairs(poolOndas) do
			p:Destroy()
		end
		for _, c in ipairs(poolChispas) do
			c.parte:Destroy()
		end
		table.clear(poolOndas)
		table.clear(poolChispas)
		carpeta:Destroy()
	end

	return api
end

return EfectosVisualesPvP
