# Protocolo de Red y Sincronización

Todos los eventos viven en `ReplicatedStorage.BacteriasRemotos` y son creados una sola vez por `src/server/Servicios/RemotosPvP.luau`.

## 1. Catálogo de RemoteEvents

| Remoto | Dirección | Frecuencia | Uso |
|---|---|---|---|
| `EntradaPvP` | Cliente → Servidor | ≤ `15 Hz` | Envío de vector de dirección `(dx, dz)` normalizado |
| `SnapshotPvP` | Servidor → Todos | `12 Hz` | Estado autoritativo de jugadores, proyectiles y objetivos del mapa |
| `EstadoPvP` | Servidor → Cliente(s) | Por evento | Cambios de fase (`Waiting`/`Countdown`/`Running`/`Finished`), ganador y tabla final |
| `ComprarMejora`, `ComprarCepa`, `ElegirCepa` | Cliente → Servidor | Bajo demanda | Compras y selección permanente en `DatosJugador.luau` |
| `RunIniciada`, `RunTerminada` | Cliente → Servidor | Deshabilitados | Stubs legados sin concesión de ADN |

---

## 2. Contrato de `EntradaPvP` (Cliente → Servidor)

```lua
entradaRemoto:FireServer(dx: number, dz: number)
```

- El cliente (`EntradaPvP.luau`) restringe el envío a un intervalo mínimo de `1/15 s` (`PvPConfig.IntervaloEntradaMin`) y omite envíos repetidos de `(0, 0)` cuando la bacteria ya está quieta.
- Nunca se envían coordenadas `(x, z)`, velocidades, objetivos ni daño.

---

## 3. Contrato de `EstadoPvP` (Servidor → Clientes)

```lua
{
	estado = "Waiting" | "Countdown" | "Running" | "Finished",
	restante = number,              -- segundos restantes de la fase actual
	conectados = number,            -- jugadores conectados en el servidor
	minJugadores = 2,
	maxJugadores = 4,
	participantes = { number },     -- UserIds ordenados de los participantes activos
	ganador = {
		userId: number,
		nombre: string,
		eliminaciones: number,
		porAbandono: boolean,
	}?,
	clasificacion = {
		{ userId: number, nombre: string, colorIdx: number, eliminaciones: number, muertes: number }
	},
	motivo = "tiempo" | "abandono" | "sin_jugadores" | nil,
}
```

---

## 4. Contrato de `SnapshotPvP` (Servidor → Clientes @ 12 Hz)

Los valores numéricos flotantes se redondean a 2 decimales en `SimulacionPvP.construirSnapshot` y las claves son cortas para minimizar el ancho de banda. **No se transmite geometría estática del mapa.**

```lua
{
	t = number, -- segundos restantes de la ronda (entero)
	j = {
		{
			id = number,    -- UserId
			n = string,     -- DisplayName
			c = number,     -- índice de color (1..4)
			x = number,     -- posición autoritativa X
			z = number,     -- posición autoritativa Z
			v = number,     -- vida actual (ceil)
			vm = number,    -- vida máxima (100)
			k = number,     -- eliminaciones
			d = number,     -- muertes
			a = boolean,    -- vivo (true/false)
			p = boolean,    -- protección post-reaparición activa
			r = number,     -- segundos restantes para reaparecer
			ba = boolean,   -- buff de ataque NucleoATP (+20%) activo
			br = number,    -- segundos restantes del buff de ataque
			bp = boolean,   -- dentro de zona de biopelícula (-20% vel)
			tx = boolean,   -- dentro de zona tóxica
			ta = boolean,   -- recibiendo daño tóxico (>0.75 s en toxina)
			cur = boolean,  -- curado recientemente por reservorio (≤0.4 s)
		}
	},
	p = {
		{ id = number, o = number, x = number, z = number, vx = number, vz = number }
	},
	m = {
		n = {
			e = "Disponible" | "Capturando" | "Disputado" | "Enfriamiento",
			p = number,     -- progreso de captura normalizado (0..1)
			c = number?,    -- UserId que está capturando
			u = string?,    -- nombre del último capturador
			cd = number,    -- segundos restantes de enfriamiento
		},
		r = {
			{ id = number, d = boolean, cd = number } -- 4 reservorios de nutrientes
		},
	},
}
```

---

## 5. Suavizado en el cliente

- **Jugadores remotos (`RenderizadorPvP.luau`):** interpolación exponencial `1 - math.exp(-16 * dt)` hacia `(objX, objZ)`, con salto directo si el desplazamiento supera `18` studs (reaparición).
- **Jugador local:** predicción visual ligera (`velMov * dt`, respetando `-20%` si `enBiopelicula`) corregida suavemente hacia la posición autoritativa (`math.min(1, dt * 12)`), con salto directo si el error supera `12` studs. La predicción es puramente visual y nunca altera el combate.
- **Proyectiles:** extrapolación lineal acotada a `0.12 s` usando `(vx, vz)` entre snapshots consecutivos.
