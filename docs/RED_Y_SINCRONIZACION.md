# Protocolo de Red y Sincronización

Todos los eventos viven en `ReplicatedStorage.BacteriasRemotos` y son creados una sola vez por `src/server/Servicios/RemotosPvP.luau`.

## 1. Catálogo de RemoteEvents

| Remoto | Dirección | Frecuencia | Uso |
|---|---|---|---|
| `EntradaPvP` | Cliente → Servidor | `20 Hz` (tope `35/s`) | Envío de paquete secuenciado `(seq, dx, dz)` normalizado |
| `SnapshotPvP` | Servidor → Todos | `20 Hz` | Estado autoritativo (`st`, jugadores con `vx, vz, seq`, proyectiles y mapa) |
| `EstadoPvP` | Servidor → Cliente(s) | Por evento | Cambios de fase (`Waiting`/`Countdown`/`Running`/`Finished`), ganador y tabla final |
| `ComprarMejora`, `ComprarCepa`, `ElegirCepa` | Cliente → Servidor | Bajo demanda | Compras y selección permanente en `DatosJugador.luau` |
| `RunIniciada`, `RunTerminada` | Cliente → Servidor | Deshabilitados | Stubs legados sin concesión de ADN |

---

## 2. Contrato de `EntradaPvP` (Cliente → Servidor @ 20 Hz)

```lua
entradaRemoto:FireServer(seq: number, dx: number, dz: number)
```

- El cliente (`EntradaPvP.luau`) muestrea la intención de movimiento a paso fijo de `20 Hz` (`1/20 s = 50 ms`), incrementa `seq` (`1, 2, 3...`), registra el comando en `PrediccionLocal` y lo envía al servidor (omitiendo reposos repetidos una vez que la bacteria ya frenó por completo).
- El servidor valida que `seq` sea entero positivo y estrictamente mayor que `ultimaSeq`, rechazando paquetes duplicados, desordenados, con `NaN`/`Inf`, magnitudes `> 1.5` o ráfagas `> 35/s`.
- Nunca se envían coordenadas `(x, z)`, velocidades calculadas, objetivos ni daño.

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

## 4. Contrato de `SnapshotPvP` (Servidor → Clientes @ 20 Hz)

Los valores numéricos flotantes se redondean a 2 decimales (`st` a 3 decimales = `1 ms`) en `SimulacionPvP.construirSnapshot` (~`383 bytes` en JSON, `~7.5 KB/s` a `20 Hz`). **No se transmite geometría estática del mapa.**

```lua
{
	t = number,  -- segundos restantes de la ronda (entero)
	st = number, -- reloj de simulación del servidor en segundos (precisión 1 ms)
	j = {
		{
			id = number,    -- UserId
			n = string,     -- DisplayName
			c = number,     -- índice de color (1..4)
			x = number,     -- posición autoritativa X
			z = number,     -- posición autoritativa Z
			vx = number,    -- velocidad autoritativa X
			vz = number,    -- velocidad autoritativa Z
			seq = number,   -- última secuencia de EntradaPvP procesada por el servidor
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

## 5. Predicción local, reconciliación e interpolación Hermite

- **Jugador local (`PrediccionLocal.luau` + `CinematicaPvP.luau`):**
  1. Al generar cada entrada `seq` a `20 Hz`, el cliente integra localmente `CinematicaPvP.integrarPaso` (incluyendo biopelícula `-20%` y deslizamiento tangencial en `R = 188.4`) y guarda `{ seq, dx, dz, dt }` en una cola pendiente.
  2. Al recibir `SnapshotPvP`, descarta las entradas con `cmd.seq <= snap.seq`, parte del estado autoritativo `(x, z, vx, vz)` y **re-simula las entradas pendientes**.
  3. Cualquier diferencia residual respecto a la posición visual previa se absorbe en un offset visual amortiguado exponencialmente (`exp(-18 * dt)`), haciendo un salto limpio únicamente si el error supera `UmbralSnapReconciliacion = 14` studs (reapariciones).
- **Jugadores remotos (`InterpoladorRemoto.luau`):**
  - Almacena un buffer cronológico de snapshots `(st, x, z, vx, vz, vivo)` por `UserId` y renderiza en `t_render = relojServidorEstimado - 0.11 s` (`RetrasoInterpolacion = 110 ms`).
  - Entre dos muestras consecutivas `(S0, S1)` aplica **interpolación cúbica de Hermite** empleando las velocidades autoritativas `(vx, vz)` escaladas por `h = S1.st - S0.st`.
  - Si un paquete se retrasa, extrapola linealmente durante un máximo de `MaxExtrapolacion = 0.15 s` (`150 ms`) y luego mantiene posición (`Hold`) sin derivar indefinidamente. Al detectar reaparición (`!vivo → vivo` o salto `> 22` studs), limpia el buffer para no cruzar el mapa.
- **Proyectiles (`RenderizadorPvP.luau`):** avance suave por frame empleando `(vx, vz)` autoritativos acotado entre snapshots de `20 Hz`, con estela direccional `Trail` y efecto de impacto al desaparecer sobre un objetivo.
