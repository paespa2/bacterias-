--[[
	Assets.luau
	Ids de imágenes (sprites) y audio de "Colonia: Mutación".
	Todo está VACÍO a propósito: con "" el juego usa los discos de colores y se
	queda en silencio. Rellena solo lo que vayas teniendo, sin tocar código.

	Formato: "rbxassetid://123456789" (o solo el número, se completa solo).
	Sube las imágenes y los audios desde Creator Hub (Panel > Activos) a la
	cuenta o grupo dueño del lugar; si no, no cargan para otros jugadores.
]]

local Assets = {}

-- Sprites vistos desde arriba. PNG con fondo transparente, cuadrados (512x512 sirve).
Assets.Sprites = {
	Jugador = "",
	Fago = "",
	Capsula = "",
	Macrofago = "",
	Leucocito = "", -- jefe
	Gema = "",
	GemaVida = "",
	Espora = "",
	Cilio = "",
	Aliada = "",
}

-- Tamaño visual del sprite respecto a su hitbox (1 = igual). Solo cambia lo que se
-- dibuja: las colisiones usan siempre el radio de Config. Valores iniciales sin
-- probar: lo pequeño se agranda un poco para leerse, lo grande se deja tal cual.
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

-- Rendimiento: cada sprite es un SurfaceGui. Pasado este número de gemas en pantalla,
-- las nuevas se dibujan como disco de color (las gemas son lo que más se acumula).
Assets.MaxSpritesGema = 150

-- Presupuesto global: con tantos sprites activos a la vez, los de baja prioridad (los
-- numerosos y pequeños) pasan a dibujarse como disco de color. Jugador, Cápsula,
-- Macrófago, Leucocito y Aliada nunca se recortan.
Assets.MaxSpritesTotal = 320
Assets.SpritesBajaPrioridad = { "Fago", "Gema", "GemaVida", "Espora", "Cilio" }

-- Giro del sprite sobre el disco, en grados (0, 90, 180 o 270).
-- Si al probar los dibujos salen de lado o boca abajo, cambia solo este valor.
Assets.RotacionSprite = 0

-- Sonidos. Volumen 0–1. Los frecuentes (disparo, impacto, muerte, gema) llevan límites de
-- ~6-8 sonidos por segundo y volumen bajo; en el simulador llegan a 11-38 eventos por
-- segundo (p95) y hasta 89. Los raros (daño, jefe, evolución, nivel) suenan más fuerte.
-- Variacion = cuánto cambia el tono al azar (0 = siempre igual).
Assets.Sonidos = {
	Disparo = { Id = "", Volumen = 0.22, Variacion = 0.12, Intervalo = 0.12 },
	Impacto = { Id = "", Volumen = 0.15, Variacion = 0.15, Intervalo = 0.16 },
	Muerte = { Id = "", Volumen = 0.25, Variacion = 0.15, Intervalo = 0.12 },
	Gema = { Id = "", Volumen = 0.2, Variacion = 0.2, Intervalo = 0.12 },
	SubirNivel = { Id = "", Volumen = 0.6, Variacion = 0, Intervalo = 0.3, BajaMusica = true },
	DanoJugador = { Id = "", Volumen = 0.5, Variacion = 0.08, Intervalo = 0.1 },
	Jefe = { Id = "", Volumen = 0.7, Variacion = 0, Intervalo = 1, BajaMusica = true },
	Evolucion = { Id = "", Volumen = 0.7, Variacion = 0, Intervalo = 0.5, BajaMusica = true },
	Reaparicion = { Id = "", Volumen = 0.7, Variacion = 0, Intervalo = 0.5 },
	Victoria = { Id = "", Volumen = 0.7, Variacion = 0, Intervalo = 1, BajaMusica = true },
	Derrota = { Id = "", Volumen = 0.7, Variacion = 0, Intervalo = 1, BajaMusica = true },
	Clic = { Id = "", Volumen = 0.4, Variacion = 0.05, Intervalo = 0.05 },
}

-- Música de fondo (en bucle durante la partida).
-- Al sonar un efecto con BajaMusica = true, la musica baja a VolumenBajado y vuelve en Recupera s.
Assets.Musica = { Id = "", Volumen = 0.25, VolumenBajado = 0.08, Recupera = 1.5 }

return Assets
