--[[
	Assets.luau
	Ids de imágenes (sprites) y audio de "Colonia: Mutación".
	Contiene tanto la tabla legada del prototipo PvE como el paquete moderno `Assets.PvP`
	publicado en Roblox a partir de `assets/` (ver `assets/MANIFEST.json`).
	Si cualquier campo se deja vacío "", el renderizador conserva un respaldo vectorial funcional.
]]

local Assets = {}

-- Paquete moderno PvP (34 PNG publicados en Roblox, ver assets/MANIFEST.json)
Assets.PvP = {
	Bacteria = {
		PlayerIdle = "rbxassetid://130010210381704", -- PNG fuente 2048x512; Roblox CDN sirve 1024x256 (4 cuadros de 256x256)
		PlayerMove = "rbxassetid://80987106399744", -- PNG fuente 2048x512; Roblox CDN sirve 1024x256 (4 cuadros de 256x256)
		Membrane = "rbxassetid://109065399248478",
		Nucleoid = "rbxassetid://102734036853981",
		Flagella = "rbxassetid://94802867190388",
		Damage = "rbxassetid://90869790622916",
		Cocci = "rbxassetid://125813409798283",
		Bacillus = "rbxassetid://128392366381224",
		Spirillum = "rbxassetid://120111517924720",
	},
	Colonias = {
		CocciCluster = "rbxassetid://70504749646527",
		BacillusCluster = "rbxassetid://106244576504284",
		SpirillumCluster = "rbxassetid://118926964590083",
		Vesicles = "rbxassetid://100793313754895",
		BiofilmPatch = "rbxassetid://97539692944804",
	},
	Mapa = {
		AgarBase = "rbxassetid://87437302219372",
		AgarNoise = "rbxassetid://138468064951980",
		AgarMicrostructures = "rbxassetid://135270358460289",
		Biofilm = "rbxassetid://77524523214187",
		Toxic = "rbxassetid://107531242835826",
		Nutrient = "rbxassetid://137048482874651",
	},
	Efectos = {
		ProjectileGlow = "rbxassetid://131938288308951",
		ImpactBurst = "rbxassetid://74667873141990",
		CollectionBurst = "rbxassetid://96660807690815",
		EnergyRing = "rbxassetid://98026318822133",
		CellDissolve = "rbxassetid://100325586595747",
		HealingParticles = "rbxassetid://82563093186930",
		ToxicParticles = "rbxassetid://92689557167550",
		MembraneShield = "rbxassetid://131773747770123",
	},
	IconosUI = {
		ATP = "rbxassetid://134668494475173",
		Nutrient = "rbxassetid://120076851401158",
		Biofilm = "rbxassetid://101313040850657",
		Toxic = "rbxassetid://74780676667718",
		Health = "rbxassetid://101414250895896",
		Elimination = "rbxassetid://94560294606050",
	},
	Animacion = {
		Cuadros = 4,
		TamanoCuadro = 256, -- Roblox CDN reescala hojas de 2048x512 a 1024x256 -> 256x256 por cuadro
		FPSIdle = 6,
		FPSMove = 12,
	},
}

function Assets.resolver(id: string?): string?
	if not id or id == "" then
		return nil
	end
	if string.find(id, "rbxassetid://", 1, true) then
		return id
	end
	return "rbxassetid://" .. id
end

-- Sprites legados del modo PvE (compatibilidad)
Assets.Sprites = {
	Jugador = "",
	Fago = "",
	Capsula = "",
	Macrofago = "",
	Leucocito = "", -- jefe
	Gema = "",
	GemaVida = "",
	Espora = Assets.PvP.Efectos.ProjectileGlow,
	Cilio = "",
	Aliada = "",
}

Assets.Escala = {
	Jugador = 1.25,
	Fago = 1.3,
	Capsula = 1.25,
	Macrofago = 1.1,
	Leucocito = 1.0,
	Gema = 1.3,
	GemaVida = 1.3,
	Espora = 1.3,
	Cilio = 1.3,
	Aliada = 1.25,
}

Assets.MaxSpritesGema = 150
Assets.MaxSpritesTotal = 320
Assets.SpritesBajaPrioridad = { "Fago", "Gema", "GemaVida", "Espora", "Cilio" }
Assets.RotacionSprite = 0

Assets.Sonidos = {
	Propulsion = {
		Id = "rbxassetid://9112872235",
		Volumen = 0.14,
		Variacion = 0.14,
		Intervalo = 0.58,
	},
	Disparo = { Id = "rbxassetid://9113263454", Volumen = 0.20, Variacion = 0.12, Intervalo = 0.12 },
	Impacto = { Id = "rbxassetid://9125607211", Volumen = 0.16, Variacion = 0.14, Intervalo = 0.14 },
	Muerte = { Id = "rbxassetid://9113263647", Volumen = 0.26, Variacion = 0.12, Intervalo = 0.12 },
	Gema = { Id = "rbxassetid://9126075967", Volumen = 0.22, Variacion = 0.16, Intervalo = 0.12 },
	Curacion = {
		Id = "rbxassetid://9126076030",
		Volumen = 0.28,
		Variacion = 0.10,
		Intervalo = 0.15,
	},
	CapturaATP = {
		Id = "rbxassetid://9125786547",
		Volumen = 0.34,
		Variacion = 0.05,
		Intervalo = 0.5,
	},
	ActivacionBuff = {
		Id = "rbxassetid://9126076151",
		Volumen = 0.32,
		Variacion = 0.06,
		Intervalo = 0.4,
	},
	EntradaToxica = {
		Id = "rbxassetid://9112872239",
		Volumen = 0.20,
		Variacion = 0.10,
		Intervalo = 0.45,
	},
	SubirNivel = {
		Id = "rbxassetid://9126076151",
		Volumen = 0.35,
		Variacion = 0,
		Intervalo = 0.3,
		BajaMusica = true,
	},
	DanoJugador = {
		Id = "rbxassetid://9117360029",
		Volumen = 0.28,
		Variacion = 0.08,
		Intervalo = 0.12,
	},
	Jefe = {
		Id = "rbxassetid://9125786547",
		Volumen = 0.40,
		Variacion = 0,
		Intervalo = 1,
		BajaMusica = true,
	},
	Evolucion = {
		Id = "rbxassetid://9126076151",
		Volumen = 0.40,
		Variacion = 0,
		Intervalo = 0.5,
		BajaMusica = true,
	},
	Reaparicion = {
		Id = "rbxassetid://9112872058",
		Volumen = 0.30,
		Variacion = 0.08,
		Intervalo = 0.4,
	},
	Victoria = {
		Id = "rbxassetid://9117320784",
		Volumen = 0.38,
		Variacion = 0,
		Intervalo = 1,
		BajaMusica = true,
	},
	Derrota = {
		Id = "rbxassetid://9113263647",
		Volumen = 0.32,
		Variacion = 0,
		Intervalo = 1,
		BajaMusica = true,
	},
	Clic = { Id = "rbxassetid://9126075967", Volumen = 0.22, Variacion = 0.05, Intervalo = 0.05 },
}

Assets.Musica = { Id = "", Volumen = 0.25, VolumenBajado = 0.08, Recupera = 1.5 }

return Assets
