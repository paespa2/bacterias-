--[[
	Config.luau
	Datos de balance de "Colonia: Mutación". Todo lo que se ajusta jugando vive aquí.
]]

local Config = {}

Config.Duracion = 300 -- segundos para ganar la partida
Config.RadioArena = 190 -- radio de la placa de Petri (studs)
Config.AlturaCamara = 60
Config.MaxEnemigos = 260
Config.MaxGemas = 350
Config.TiemposJefe = { 120, 210 }

Config.Jugador = {
	Vida = 100,
	Velocidad = 18,
	Iman = 14,
	Radio = 1.6,
}

Config.Enemigos = {
	Fago = {
		Vida = 6,
		Velocidad = 11,
		Dano = 4,
		Radio = 1.1,
		Xp = 1,
		Color = Color3.fromRGB(255, 90, 120),
	},
	Capsula = {
		Vida = 22,
		Velocidad = 8,
		Dano = 8,
		Radio = 1.7,
		Xp = 3,
		Color = Color3.fromRGB(255, 170, 60),
	},
	Macrofago = {
		Vida = 90,
		Velocidad = 5.5,
		Dano = 16,
		Radio = 3,
		Xp = 10,
		Color = Color3.fromRGB(190, 90, 255),
	},
	Leucocito = {
		Vida = 900,
		Velocidad = 8.5,
		Dano = 27,
		Radio = 6,
		Xp = 8,
		Color = Color3.fromRGB(245, 245, 255),
		Jefe = true,
	},
}

-- Mutaciones: "Arma" ataca sola, "Pasiva" mejora estadísticas.
Config.Mutaciones = {
	{
		Id = "Esporas",
		Nombre = "Esporas",
		Icono = "🧫",
		Tipo = "Arma",
		Max = 5,
		Desc = {
			"Lanza una espora al enemigo más cercano.",
			"Más daño y disparo más rápido.",
			"Lanza 2 esporas a la vez.",
			"Las esporas atraviesan a un enemigo.",
			"Lanza 3 esporas. Daño máximo.",
		},
	},
	{
		Id = "Cilios",
		Nombre = "Cilios",
		Icono = "🌀",
		Tipo = "Arma",
		Max = 5,
		Desc = {
			"2 cilios giran a tu alrededor, empujan y ralentizan a los jefes.",
			"3 cilios, más daño.",
			"4 cilios, órbita más amplia.",
			"5 cilios, más daño.",
			"6 cilios. Una barrera viva.",
		},
	},
	{
		Id = "Toxina",
		Nombre = "Toxina",
		Icono = "☣️",
		Tipo = "Arma",
		Max = 5,
		Desc = {
			"Aura venenosa que daña a los enemigos cercanos.",
			"Aura más grande y más daño.",
			"Aura más grande y más daño.",
			"Aura más grande y más daño.",
			"Aura máxima. Nada se acerca.",
		},
	},
	{
		Id = "Mitosis",
		Nombre = "Mitosis",
		Icono = "🧬",
		Tipo = "Arma",
		Max = 5,
		Desc = {
			"Una bacteria aliada te acompaña y dispara.",
			"2 aliadas. Disparan más rápido y más fuerte.",
			"3 aliadas. Más rápidas y fuertes.",
			"4 aliadas. Más rápidas y fuertes.",
			"5 aliadas. ¡Colonia completa!",
		},
	},
	{
		Id = "Membrana",
		Nombre = "Membrana",
		Icono = "🛡️",
		Tipo = "Pasiva",
		Max = 5,
		Desc = {
			"+20 de vida máxima.",
			"+20 de vida máxima.",
			"+20 de vida máxima.",
			"+20 de vida máxima.",
			"+20 de vida máxima.",
		},
	},
	{
		Id = "Metabolismo",
		Nombre = "Metabolismo",
		Icono = "⚡",
		Tipo = "Pasiva",
		Max = 5,
		Desc = {
			"+8% de velocidad.",
			"+8% de velocidad.",
			"+8% de velocidad.",
			"+8% de velocidad.",
			"+8% de velocidad.",
		},
	},
	{
		Id = "Receptor",
		Nombre = "Receptor",
		Icono = "🧲",
		Tipo = "Pasiva",
		Max = 5,
		Desc = {
			"+30% de alcance para recoger ADN.",
			"+30% de alcance para recoger ADN.",
			"+30% de alcance para recoger ADN.",
			"+30% de alcance para recoger ADN.",
			"+30% de alcance para recoger ADN.",
		},
	},
	{
		Id = "Regeneracion",
		Nombre = "Regeneración",
		Icono = "💚",
		Tipo = "Pasiva",
		Max = 5,
		Desc = {
			"Recuperas 0,6 de vida por segundo.",
			"Recuperas 0,6 de vida por segundo más.",
			"Recuperas 0,6 de vida por segundo más.",
			"Recuperas 0,6 de vida por segundo más.",
			"Recuperas 0,6 de vida por segundo más.",
		},
	},
	{
		Id = "Virulencia",
		Nombre = "Virulencia",
		Icono = "🔥",
		Tipo = "Pasiva",
		Max = 5,
		Desc = {
			"+12% de daño en todas las armas.",
			"+12% de daño en todas las armas.",
			"+12% de daño en todas las armas.",
			"+12% de daño en todas las armas.",
			"+12% de daño en todas las armas.",
		},
	},
}

Config.MutacionPorId = {}
for _, m in ipairs(Config.Mutaciones) do
	Config.MutacionPorId[m.Id] = m
end

-- Evoluciones: un arma al nivel máximo + una pasiva (al menos nivel 1) desbloquea
-- una opción especial que aparece siempre en la siguiente elección.
-- Se tratan como mutaciones de un solo nivel (Max = 1).
Config.Evoluciones = {
	{
		Id = "Evo_Esporas",
		Base = "Esporas",
		Requiere = "Virulencia",
		Nombre = "Lluvia de Esporas",
		Icono = "🌧️",
		Tipo = "Evolucion",
		Max = 1,
		Desc = { "EVOLUCIÓN: +2 esporas por salva, atraviesan 3 enemigos, +15% de daño." },
	},
	{
		Id = "Evo_Cilios",
		Base = "Cilios",
		Requiere = "Membrana",
		Nombre = "Sierra Ciliar",
		Icono = "⚙️",
		Tipo = "Evolucion",
		Max = 1,
		Desc = { "EVOLUCIÓN: +3 cilios, órbita 25% más amplia y +50% de daño." },
	},
	{
		Id = "Evo_Toxina",
		Base = "Toxina",
		Requiere = "Regeneracion",
		Nombre = "Plaga",
		Icono = "☠️",
		Tipo = "Evolucion",
		Max = 1,
		Desc = { "EVOLUCIÓN: el aura crece 60% y hace +120% de daño." },
	},
	{
		Id = "Evo_Mitosis",
		Base = "Mitosis",
		Requiere = "Metabolismo",
		Nombre = "Colonia",
		Icono = "🦠",
		Tipo = "Evolucion",
		Max = 1,
		Desc = { "EVOLUCIÓN: +3 células aliadas, el doble de daño y sus esporas atraviesan." },
	},
}

for _, e in ipairs(Config.Evoluciones) do
	Config.MutacionPorId[e.Id] = e
end

-- Sinergias: se activan solas al tener ambas armas al menos a nivel 2.
Config.NivelSinergia = 2
Config.Sinergias = {
	{
		Id = "NubeAbrasiva",
		Armas = { "Cilios", "Toxina" },
		Nombre = "Nube abrasiva",
		Icono = "🌫️",
		Desc = "Cilios +30% daño, aura +20% radio.",
	},
	{
		Id = "Metralla",
		Armas = { "Esporas", "Cilios" },
		Nombre = "Metralla ciliar",
		Icono = "💫",
		Desc = "Esporas disparan 15% más rápido y atraviesan 1 enemigo más.",
	},
	{
		Id = "Artilleras",
		Armas = { "Esporas", "Mitosis" },
		Nombre = "Células artilleras",
		Icono = "🎯",
		Desc = "Las aliadas disparan un 40% más rápido y atraviesan.",
	},
	{
		Id = "Simbiosis",
		Armas = { "Toxina", "Mitosis" },
		Nombre = "Simbiosis",
		Icono = "🤝",
		Desc = "Aura +25% daño, aliadas +25% daño.",
	},
}

-- Mejoras permanentes que se compran con ADN en el menú.
-- Coste del nivel n+1 = Base * 1.5^n (ver CostoMejora).
Config.Mejoras = {
	{
		Id = "Vitalidad",
		Nombre = "Vitalidad",
		Icono = "❤️",
		Max = 5,
		Base = 60,
		Desc = "+10 de vida máxima por nivel.",
	},
	{
		Id = "Agilidad",
		Nombre = "Agilidad",
		Icono = "💨",
		Max = 5,
		Base = 60,
		Desc = "+3% de velocidad por nivel.",
	},
	{
		Id = "Atraccion",
		Nombre = "Atracción",
		Icono = "🧲",
		Max = 5,
		Base = 50,
		Desc = "+10% de alcance para recoger ADN por nivel.",
	},
	{
		Id = "Potencia",
		Nombre = "Potencia",
		Icono = "💥",
		Max = 5,
		Base = 80,
		Desc = "+5% de daño en todas las armas por nivel.",
	},
	{
		Id = "Aprendizaje",
		Nombre = "Aprendizaje",
		Icono = "📈",
		Max = 5,
		Base = 70,
		Desc = "+6% de experiencia por nivel: subes antes.",
	},
	{
		Id = "Reaparicion",
		Nombre = "Reaparición",
		Icono = "🔁",
		Max = 1,
		Base = 400,
		Desc = "Una vez por partida revives con la mitad de vida y revientas lo que te rodea.",
	},
}

Config.MejoraPorId = {}
for _, m in ipairs(Config.Mejoras) do
	Config.MejoraPorId[m.Id] = m
end

-- Coste de comprar el siguiente nivel de una mejora; nil si ya está al máximo.
function Config.CostoMejora(id: string, nivelActual: number): number?
	local def = Config.MejoraPorId[id]
	if not def or nivelActual >= def.Max then
		return nil
	end
	return math.floor(def.Base * 1.5 ^ nivelActual + 0.5)
end

-- Cepas: el arma con la que empiezas cada partida. La primera es gratis.
Config.CepaInicial = "Esporas"
Config.Cepas = {
	{
		Id = "Esporas",
		Nombre = "Cepa Esporulada",
		Icono = "🧫",
		Costo = 0,
		Desc = "Dispara esporas al enemigo más cercano. Fácil y fiable.",
	},
	{
		Id = "Cilios",
		Nombre = "Cepa Ciliada",
		Icono = "🌀",
		Costo = 120,
		Desc = "Cilios giran a tu alrededor. Ideal para aguantar en medio del enjambre.",
	},
	{
		Id = "Toxina",
		Nombre = "Cepa Tóxica",
		Icono = "☣️",
		Costo = 150,
		Desc = "Un aura venenosa daña todo lo que se acerca. Sin apuntar.",
	},
	{
		Id = "Mitosis",
		Nombre = "Cepa Mitótica",
		Icono = "🧬",
		Costo = 250,
		Desc = "Empiezas con una célula aliada que pelea por ti.",
	},
}

Config.CepaPorId = {}
for _, c in ipairs(Config.Cepas) do
	Config.CepaPorId[c.Id] = c
end

-- XP necesaria para pasar del nivel `nivel` al siguiente.
function Config.XpNecesaria(nivel: number): number
	local n = nivel - 1
	return math.floor(6 + 6 * n + 0.3 * n * n)
end

-- ----------------------------------------------------------------------------
-- Límites físicos de una partida (los usa el servidor para detectar trampas).
-- Deben seguir a la simulación del cliente: si cambias el ritmo de aparición
-- (tasa = 1 + 0.03·t por segundo, 6 enemigos iniciales, 2 jefes), actualízalos.
-- ----------------------------------------------------------------------------

-- Máximo de enemigos que pueden haber aparecido (y por tanto morir) en `t` segundos.
function Config.MaxKills(t: number): number
	return math.floor((t + 0.015 * t * t + 8) * 1.05)
end

-- Nivel máximo alcanzable con `kills` eliminaciones: se supone el caso más
-- favorable (todas valen la XP del enemigo más generoso) y el bonus de Aprendizaje.
function Config.MaxNivel(kills: number, aprendizaje: number): number
	local xpPorKill = 0
	for _, e in pairs(Config.Enemigos) do
		xpPorKill = math.max(xpPorKill, e.Xp)
	end
	-- Cada jefe suelta 8 gemas de su XP (ver `matar` en el cliente)
	local xpJefes = #Config.TiemposJefe * 8 * Config.Enemigos.Leucocito.Xp
	local xp = (kills * xpPorKill + xpJefes) * (1 + 0.06 * aprendizaje)
	local nivel = 1
	while xp >= Config.XpNecesaria(nivel) do
		xp -= Config.XpNecesaria(nivel)
		nivel += 1
	end
	return nivel
end

-- ADN permanente ganado en una partida. Lo usan cliente (mostrar) y servidor (otorgar).
function Config.CalcularAdn(segundos: number, kills: number, nivel: number, gano: boolean): number
	return math.floor(segundos / 6) + math.floor(kills / 4) + nivel * 3 + (if gano then 50 else 0)
end

return Config
