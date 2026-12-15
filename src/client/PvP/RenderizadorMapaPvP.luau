--[[
	RenderizadorMapaPvP.luau
	Anima los elementos dinámicos de Workspace.ColoniaArena según snapshots y reloj local:
	- NucleoATP central (pulsación, órbitas de nodos ATP, estado, progreso, explosión al capturar).
	- 4 Reservorios de nutrientes (órbita de vesículas, estado y efecto al recolectarse).
	- Zonas tóxicas (burbujas vivas, pulsos de proximidad y advertencia al activarse daño).
	- Nutrientes flotantes del Jardín de Nutrientes + ajuste de calidad/postprocesamiento.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local carpetaShared = ReplicatedStorage:WaitForChild("Bacterias")
local PvPConfig = require(carpetaShared:WaitForChild("PvPConfig"))
local Sonido = require(carpetaShared:WaitForChild("Sonido"))

local RenderizadorMapaPvP = {}

local COLOR_NUCLEO_DISP = Color3.fromRGB(115, 255, 220)
local COLOR_NUCLEO_CAP = Color3.fromRGB(255, 220, 85)
local COLOR_NUCLEO_DISP_BORDE = Color3.fromRGB(70, 235, 225)
local COLOR_NUCLEO_DISPUTA = Color3.fromRGB(255, 115, 65)
local COLOR_NUCLEO_CD = Color3.fromRGB(70, 95, 110)

type InfoBurbuja = {
	parte: Part,
	baseX: number,
	baseZ: number,
	baseDiam: number,
	fase: number,
}

type InfoFlota = {
	parte: Part,
	baseX: number,
	baseZ: number,
	fase: number,
}

function RenderizadorMapaPvP.crear(vfxCompartido: any?)
	local mapaEstado: any = nil
	local estadoReservorioAnterior: { [number]: boolean } = {}
	local estadoNucleoAnterior = "Disponible"
	local calidadActual = "Alto"

	local nucleoRefs: {
		centro: Part?,
		luz: PointLight?,
		emisor: ParticleEmitter?,
		anillos: { Part },
		orbitas: { Part },
		texto: TextLabel?,
		barraFondo: Frame?,
		barraRelleno: Frame?,
	}? =
		nil

	local reservorioRefs: {
		[number]: {
			x: number,
			z: number,
			anillo: Part?,
			aura: Part?,
			centro: Part?,
			luz: PointLight?,
			emisor: ParticleEmitter?,
			chispas: { Part },
		},
	} =
		{}

	local bordesToxicos: { Part } = {}
	local burbujasToxicas: { InfoBurbuja } = {}
	local emisoresToxicos: { ParticleEmitter } = {}
	local gelesBio: { { parte: Part, baseDiam: number, fase: number } } = {}
	local detallesSecundarios: { Part } = {}
	local texturasRuidoAgar: { Texture } = {}
	local flotantes: { InfoFlota } = {}
	local posPorJugador: { [number]: { x: number, z: number } } = {}
	local ultimoCapturadorId: number? = nil
	local respawnsAnimados: { [number]: number } = {}
	local enlazado = false
	local danoToxicoGlobal = false
	local jugadorLocalPosX, jugadorLocalPosZ = 0, 0
	local tienePosLocal = false
	local localUserId = if Players.LocalPlayer then Players.LocalPlayer.UserId else 0

	local function intentarEnlazar()
		if enlazado then
			return true
		end
		local arena = Workspace:FindFirstChild("ColoniaArena")
		if not arena then
			return false
		end
		local objetivos = arena:FindFirstChild("Objetivos")
		if not objetivos then
			return false
		end

		local nucleo = objetivos:FindFirstChild("NucleoATP")
		if nucleo then
			local anillos = {}
			local orbitas = {}
			for _, hijo in ipairs(nucleo:GetChildren()) do
				if hijo:IsA("Part") then
					if string.sub(hijo.Name, 1, 14) == "AnilloCaptura_" then
						table.insert(anillos, hijo)
					elseif string.sub(hijo.Name, 1, 10) == "OrbitaATP_" then
						table.insert(orbitas, hijo)
					end
				end
			end
			local centro = nucleo:FindFirstChild("Centro") :: Part?
			local bb = if centro then centro:FindFirstChild("EtiquetaNucleo") else nil
			local texto = if bb then bb:FindFirstChild("Texto") :: TextLabel? else nil
			local barraFondo = if bb then bb:FindFirstChild("BarraFondo") :: Frame? else nil
			local barraRelleno = if barraFondo
				then barraFondo:FindFirstChild("Relleno") :: Frame?
				else nil

			nucleoRefs = {
				centro = centro,
				luz = if centro then centro:FindFirstChildOfClass("PointLight") else nil,
				emisor = if centro then centro:FindFirstChildOfClass("ParticleEmitter") else nil,
				anillos = anillos,
				orbitas = orbitas,
				texto = texto,
				barraFondo = barraFondo,
				barraRelleno = barraRelleno,
			}
		end

		local resGrupo = objetivos:FindFirstChild("Reservorios")
		if resGrupo then
			for _, nodo in ipairs(PvPConfig.Mapa.Reservorios.Nodos) do
				local mod = resGrupo:FindFirstChild("Reservorio_" .. tostring(nodo.id))
				if mod then
					local chispas = {}
					for _, h in ipairs(mod:GetChildren()) do
						if h:IsA("Part") and string.sub(h.Name, 1, 7) == "Chispa_" then
							table.insert(chispas, h)
						end
					end
					local centro = mod:FindFirstChild("Centro") :: Part?
					reservorioRefs[nodo.id] = {
						x = nodo.x,
						z = nodo.z,
						anillo = mod:FindFirstChild("AnilloExterior") :: Part?,
						aura = mod:FindFirstChild("Aura") :: Part?,
						centro = centro,
						luz = if centro then centro:FindFirstChildOfClass("PointLight") else nil,
						emisor = if centro
							then centro:FindFirstChildOfClass("ParticleEmitter")
							else nil,
						chispas = chispas,
					}
					estadoReservorioAnterior[nodo.id] = true
				end
			end
		end

		local toxGrupo = objetivos:FindFirstChild("ZonasToxicas")
		if toxGrupo then
			for _, dep in ipairs(toxGrupo:GetChildren()) do
				for _, h in ipairs(dep:GetChildren()) do
					if h:IsA("Part") then
						if string.sub(h.Name, 1, 17) == "BordeAdvertencia_" then
							table.insert(bordesToxicos, h)
						elseif string.sub(h.Name, 1, 14) == "BurbujaToxica_" then
							table.insert(burbujasToxicas, {
								parte = h,
								baseX = h.Position.X,
								baseZ = h.Position.Z,
								baseDiam = h.Size.X,
								fase = #burbujasToxicas * 1.3,
							})
						elseif string.sub(h.Name, 1, 13) == "NucleoToxico_" then
							local em = h:FindFirstChildOfClass("ParticleEmitter")
							if em then
								table.insert(emisoresToxicos, em)
							end
						end
					end
				end
			end
		end

		local bioGrupo = objetivos:FindFirstChild("Biopelicula")
		if bioGrupo then
			for _, zona in ipairs(bioGrupo:GetChildren()) do
				for _, h in ipairs(zona:GetChildren()) do
					if h:IsA("Part") and string.sub(h.Name, 1, 10) == "NucleoGel_" then
						table.insert(gelesBio, {
							parte = h,
							baseDiam = h.Size.Y,
							fase = #gelesBio * 1.1,
						})
					end
				end
			end
		end

		local sup = arena:FindFirstChild("Superficie")
		local placa = if sup then sup:FindFirstChild("PlacaAgar") else nil
		if placa then
			local ruido = placa:FindFirstChild("AgarRuidoCelular")
			if ruido and ruido:IsA("Texture") then
				table.insert(texturasRuidoAgar, ruido)
			end
		end

		for _, carpetaSecNombre in ipairs({ "Microburbujas", "Ambientacion" }) do
			local cSec = arena:FindFirstChild(carpetaSecNombre)
			if cSec then
				for _, h in ipairs(cSec:GetChildren()) do
					if h:IsA("Part") then
						table.insert(detallesSecundarios, h)
					end
				end
			end
		end

		local nutGrupo = arena:FindFirstChild("Nutrientes")
		if nutGrupo then
			for _, h in ipairs(nutGrupo:GetChildren()) do
				if h:IsA("Part") and string.sub(h.Name, 1, 15) == "FlotaNutriente_" then
					table.insert(flotantes, {
						parte = h,
						baseX = h.Position.X,
						baseZ = h.Position.Z,
						fase = #flotantes * 0.9,
					})
				end
			end
		end

		enlazado = true
		return true
	end

	local function cercaDeZonaToxica(): boolean
		if not tienePosLocal then
			return false
		end
		for _, dep in ipairs(PvPConfig.Mapa.ZonasToxicas.Depositos) do
			for _, lob in ipairs(dep.lobulos) do
				local dx = jugadorLocalPosX - lob.x
				local dz = jugadorLocalPosZ - lob.z
				local rAviso = lob.r + 12
				if dx * dx + dz * dz <= rAviso * rAviso then
					return true
				end
			end
		end
		return false
	end

	local api = {}

	function api.establecerCalidad(nombre: string)
		local perfil = PvPConfig.Calidad.Perfiles[nombre]
		if not perfil then
			return
		end
		calidadActual = nombre
		local bloom = Lighting:FindFirstChild("ColoniaBloom") :: BloomEffect?
		if bloom and bloom:IsA("BloomEffect") then
			bloom.Enabled = perfil.bloom
			bloom.Intensity = if nombre == "Alto" then 0.25 else 0.14
		end
		for _, texR in ipairs(texturasRuidoAgar) do
			texR.Transparency = if nombre == "Bajo"
				then 0.85
				elseif nombre == "Medio" then 0.65
				else 0.52
		end
		for _, pSec in ipairs(detallesSecundarios) do
			if
				string.sub(pSec.Name, 1, 14) == "FondoParticula"
				or pSec.Name == "Microburbuja_1"
			then
				pSec.Transparency = if nombre == "Bajo" then 0.88 else 0.45
			end
		end
		if nucleoRefs and nucleoRefs.emisor then
			nucleoRefs.emisor.Enabled = perfil.multParticulas > 0.3
			nucleoRefs.emisor.Rate = math.floor(8 * perfil.multParticulas)
		end
		for _, refs in pairs(reservorioRefs) do
			if refs.emisor then
				refs.emisor.Enabled = perfil.multParticulas > 0.3
				refs.emisor.Rate = math.floor(4 * perfil.multParticulas)
			end
		end
		for _, em in ipairs(emisoresToxicos) do
			em.Enabled = perfil.multParticulas > 0.3
			em.Rate = math.floor(5 * perfil.multParticulas)
		end
	end

	function api.aplicarSnapshot(snapshot: any)
		mapaEstado = snapshot.m
		danoToxicoGlobal = false
		tienePosLocal = false
		for _, j in ipairs(snapshot.j or {}) do
			posPorJugador[j.id] = { x = j.x, z = j.z }
			if j.ta then
				danoToxicoGlobal = true
			end
			if j.id == localUserId then
				jugadorLocalPosX = j.x
				jugadorLocalPosZ = j.z
				tienePosLocal = j.a == true
			end
		end

		if not intentarEnlazar() or not mapaEstado then
			return
		end

		if mapaEstado.n and mapaEstado.n.c then
			ultimoCapturadorId = mapaEstado.n.c
		end
		if vfxCompartido and mapaEstado.n then
			if mapaEstado.n.e == "Enfriamiento" and estadoNucleoAnterior ~= "Enfriamiento" then
				local dest = if ultimoCapturadorId then posPorJugador[ultimoCapturadorId] else nil
				vfxCompartido.emitirCapturaNucleo(
					0,
					0,
					if dest then dest.x else nil,
					if dest then dest.z else nil
				)
				Sonido.reproducir("CapturaATP")
			end
			estadoNucleoAnterior = mapaEstado.n.e
		end

		for _, rState in ipairs(mapaEstado.r or {}) do
			local antes = estadoReservorioAnterior[rState.id]
			if antes == true and rState.d == false and vfxCompartido then
				local refs = reservorioRefs[rState.id]
				if refs then
					vfxCompartido.emitirCuracion(refs.x, refs.z)
				end
			elseif antes == false and rState.d == true then
				respawnsAnimados[rState.id] = os.clock() + 0.45
			end
			estadoReservorioAnterior[rState.id] = rState.d
		end
	end

	function api.actualizar(ahora: number)
		if not intentarEnlazar() then
			return
		end

		local perfil = PvPConfig.Calidad.Perfiles[calidadActual] or PvPConfig.Calidad.Perfiles.Alto
		local partesAnim: { Part } = {}
		local cfsAnim: { CFrame } = {}
		local k = 0

		-- Animación del NucleoATP central y sus nodos orbitales
		if nucleoRefs and nucleoRefs.centro then
			local nuc = if mapaEstado then mapaEstado.n else nil
			local est = if nuc then nuc.e else "Disponible"
			local prog = if nuc then (nuc.p or 0) else 0
			local cd = if nuc then (nuc.cd or 0) else 0

			local pulso = 1 + 0.08 * math.sin(ahora * 4.5)
			local colorCentro = COLOR_NUCLEO_DISP
			local colorAnillo = COLOR_NUCLEO_DISP_BORDE
			local transpAnillo = 0.25
			local velOrbita = 0.85

			if est == "Capturando" then
				pulso = 1 + 0.14 * math.sin(ahora * 10)
				colorCentro = COLOR_NUCLEO_CAP
				colorAnillo = COLOR_NUCLEO_CAP
				transpAnillo = 0.1
				velOrbita = 2.4 + prog * 2.5
			elseif est == "Disputado" then
				pulso = 1 + 0.1 * math.sin(ahora * 14)
				colorCentro = COLOR_NUCLEO_DISPUTA
				colorAnillo = COLOR_NUCLEO_DISPUTA
				transpAnillo = 0.12
				velOrbita = 0.35
			elseif est == "Enfriamiento" then
				pulso = 0.82
				colorCentro = COLOR_NUCLEO_CD
				colorAnillo = COLOR_NUCLEO_CD
				transpAnillo = 0.72
				velOrbita = 0.25
			end

			local diamCentro = 6.8 * pulso
			nucleoRefs.centro.Size = Vector3.new(0.4, diamCentro, diamCentro)
			nucleoRefs.centro.Color = colorCentro
			nucleoRefs.centro.Transparency = if est == "Enfriamiento" then 0.55 else 0.05
			if nucleoRefs.luz then
				nucleoRefs.luz.Color = colorCentro
				nucleoRefs.luz.Brightness = if est == "Enfriamiento" then 0.25 else 0.85
			end

			for _, an in ipairs(nucleoRefs.anillos) do
				an.Color = colorAnillo
				an.Transparency = transpAnillo
			end

			local totalOrb = #nucleoRefs.orbitas
			for i, orb in ipairs(nucleoRefs.orbitas) do
				local ang = ahora * velOrbita + (i / math.max(1, totalOrb)) * math.pi * 2
				local rOrb = 11.2 + math.sin(ahora * 2.5 + i) * 0.65
				orb.Color = colorCentro
				orb.Transparency = if est == "Enfriamiento" then 0.78 else 0.12
				k += 1
				partesAnim[k] = orb
				cfsAnim[k] = CFrame.new(math.cos(ang) * rOrb, 0.36, math.sin(ang) * rOrb)
			end

			if nucleoRefs.texto then
				if est == "Capturando" then
					nucleoRefs.texto.Text =
						string.format("⚡ CAPTURANDO %d%%", math.floor(prog * 100))
					nucleoRefs.texto.TextColor3 = COLOR_NUCLEO_CAP
				elseif est == "Disputado" then
					nucleoRefs.texto.Text = "⚔️ EN DISPUTA"
					nucleoRefs.texto.TextColor3 = COLOR_NUCLEO_DISPUTA
				elseif est == "Enfriamiento" then
					nucleoRefs.texto.Text = string.format("⏳ RECARGA %ds", cd)
					nucleoRefs.texto.TextColor3 = Color3.fromRGB(165, 190, 205)
				else
					nucleoRefs.texto.Text = "⚡ NÚCLEO ATP"
					nucleoRefs.texto.TextColor3 = COLOR_NUCLEO_DISP
				end
			end

			if nucleoRefs.barraFondo and nucleoRefs.barraRelleno then
				local verBarra = (est == "Capturando" or est == "Disputado") and prog > 0
				nucleoRefs.barraFondo.Visible = verBarra
				nucleoRefs.barraRelleno.Size = UDim2.fromScale(math.clamp(prog, 0, 1), 1)
				nucleoRefs.barraRelleno.BackgroundColor3 = if est == "Disputado"
					then COLOR_NUCLEO_DISPUTA
					else COLOR_NUCLEO_CAP
			end
		end

		-- Animación de los 4 reservorios de nutrientes
		local listaRes = if mapaEstado then (mapaEstado.r or {}) else {}
		for _, rState in ipairs(listaRes) do
			local refs = reservorioRefs[rState.id]
			if refs then
				if rState.d then
					local animSpawn = 1
					local finResp = respawnsAnimados[rState.id]
					if finResp and ahora < finResp then
						local tR = 1 - (finResp - ahora) / 0.45
						animSpawn = 0.25 + 0.75 * (1 - (1 - tR) * (1 - tR))
					end
					local p = (1 + 0.1 * math.sin(ahora * 5 + rState.id * 1.4)) * animSpawn
					if refs.centro then
						refs.centro.Size = Vector3.new(0.32, 4.6 * p, 4.6 * p)
						refs.centro.Transparency = 0.05
					end
					if refs.luz then
						refs.luz.Enabled = true
					end
					if refs.aura then
						refs.aura.Transparency = 0.42
					end
					if refs.anillo then
						refs.anillo.Transparency = 0.35
					end
					for cIdx, ch in ipairs(refs.chispas) do
						ch.Transparency = 0.12
						local ang = ahora * 1.6 + (cIdx / 3) * math.pi * 2 + rState.id
						k += 1
						partesAnim[k] = ch
						cfsAnim[k] = CFrame.new(
							refs.x + math.cos(ang) * 4.2,
							0.28,
							refs.z + math.sin(ang) * 4.2
						)
					end
				else
					if refs.centro then
						refs.centro.Size = Vector3.new(0.2, 2.4, 2.4)
						refs.centro.Transparency = 0.85
					end
					if refs.luz then
						refs.luz.Enabled = false
					end
					if refs.aura then
						refs.aura.Transparency = 0.88
					end
					if refs.anillo then
						refs.anillo.Transparency = 0.72
					end
					for _, ch in ipairs(refs.chispas) do
						ch.Transparency = 1
					end
				end
			end
		end

		-- Pulso de advertencia en bordes tóxicos (intensificado al acercarse)
		local alertaProx = cercaDeZonaToxica()
		local transpTox = if danoToxicoGlobal
			then 0.1 + 0.14 * math.sin(ahora * 15)
			elseif alertaProx then 0.16 + 0.14 * math.sin(ahora * 9)
			else 0.34 + 0.08 * math.sin(ahora * 3.5)
		for _, borde in ipairs(bordesToxicos) do
			borde.Transparency = transpTox
		end

		if perfil.animMapaCompleta then
			for _, g in ipairs(gelesBio) do
				local esc = 1 + 0.06 * math.sin(ahora * 2.1 + g.fase)
				g.parte.Size = Vector3.new(0.14, g.baseDiam * esc, g.baseDiam * esc)
			end

			for _, burb in ipairs(burbujasToxicas) do
				local ciclo = (ahora * 0.75 + burb.fase) % 1
				local esc = 0.65 + ciclo * 0.65
				local d = burb.baseDiam * esc
				burb.parte.Size = Vector3.new(d, d * 0.4, d)
				burb.parte.Transparency = 0.18 + ciclo * 0.65
			end

			for _, fl in ipairs(flotantes) do
				local ox = math.cos(ahora * 1.3 + fl.fase) * 1.1
				local oz = math.sin(ahora * 1.1 + fl.fase) * 1.1
				k += 1
				partesAnim[k] = fl.parte
				cfsAnim[k] = CFrame.new(fl.baseX + ox, 0.24, fl.baseZ + oz)
			end
		end

		if k > 0 then
			Workspace:BulkMoveTo(partesAnim, cfsAnim, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	function api.destruir()
		-- No posee instancias dinámicas propias cuando usa vfxCompartido
	end

	return api
end

return RenderizadorMapaPvP
