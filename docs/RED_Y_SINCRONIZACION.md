# Protocolo de Red y Sincronización

Todos los eventos viven en `ReplicatedStorage.BacteriasRemotos` y son creados una sola vez por `src/server/Servicios/RemotosPvP.luau`.

## 1. Catálogo de RemoteEvents

| Remoto | Dirección | Frecuencia | Uso |
|---|---|---|---|
| `EntradaPvP` | Cliente → Servidor | `20 Hz` (tope `35/s`) | Envío de paquete secuenciado `(seq, dx, dz)` normalizado |
| `SnapshotPvP` | Servidor → Todos | `20.00 Hz` | Estado autoritativo (`st`, `ts = Workspace:GetServerTimeNow()`, jugadores con `vx, vz, seq, rg`, proyectiles y mapa) |
| `EstadoPvP` | Servidor → Cliente(s) | Por evento | Cambios de fase (`Waiting`/`Countdown`/`Running`/`Finished`), ganador y tabla final |
| `ComprarMejora`, `ComprarCepa`, `ElegirCepa` | Cliente → Servidor | Bajo demanda | Compras y selección permanente en `DatosJugador.luau` |
| `RunIniciada`, `RunTerminada` | Cliente → Servidor | Deshabilitados | Stubs legados sin concesión de ADN |

---

## 2. Contrato de `EntradaPvP` (Cliente → Servidor @ 20 Hz)

```lua
entradaRemoto:FireServer(seq: number, dx: number, dz: number)
```

- El cliente (`EntradaPvP.luau`) muestrea la intención de movimiento a paso fijo de `20 Hz` (`1/20 s = 50 ms`) mediante `emitirPaso(dx, dz, enMovimiento)` que devuelve `(seq, dirUsadaX, dirUsadaZ)`. Si el limitador local retiene un envío, `PrediccionLocal` conoce exactamente qué dirección fue enviada y evita desincronizarse.
- El servidor valida que `seq` sea entero positivo y estrictamente mayor que `ultimaSeq`, rechazando paquetes duplicados, desordenados, con saltos absurdos, `NaN`/`Inf`, magnitudes `> 1.5` o ráfagas `> 35/s`.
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

Los valores numéricos flotantes se redondean a 2 decimales (`st` y `ts` a 3 decimales = `1 ms`) en `SimulacionPvP.construirSnapshot` (~`400–430 bytes` en JSON, `~8.0 KB/s` a `20.00 Hz`). `PartidaPvP.avanzarTiempo` usa acumuladores con resto para simular a `20 Hz` y emitir snapshots a `20.00 Hz` reales sin deriva por `dt` variable. **No se transmite geometría estática del mapa.**

```lua
{
	t = number,  -- segundos restantes de la ronda (entero)
	st = number, -- reloj lógico de simulación del servidor (acumulado en PasoFijo)
	ts = number, -- timestamp sincronizado Workspace:GetServerTimeNow()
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
			rg = number,    -- generación de aparición/respawn (incrementa en cada respawn)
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
  2. Ante pausas de frame (`dt > 0.20 s` o `dt > 0.50 s`), contabiliza `stallsAcumulador`, acota los pasos por frame y se resincroniza de forma segura sin desbordar acumuladores ni corromper la cola pendiente.
  3. Al recibir `SnapshotPvP`, descarta las entradas con `cmd.seq <= snap.seq`, parte del estado autoritativo `(x, z, vx, vz)` y **re-simula las entradas pendientes**, calculando la métrica `errorP95` sobre una ventana deslizante de `120` muestras. Si detecta cambio de generación de respawn (`rg`), reinicia la predicción sin interpolar el salto.
  4. Cualquier diferencia residual respecto a la posición visual previa se absorbe en un offset visual acotado y amortiguado exponencialmente (`exp(-18 * dt)`), haciendo un salto limpio únicamente si supera `UmbralSnapReconciliacion = 12` studs.
- **Jugadores remotos (`InterpoladorRemoto.luau`):**
  - Utiliza **`Workspace:GetServerTimeNow()`** tanto en `ts` del snapshot como en el cliente (`t_render = Workspace:GetServerTimeNow() - retrasoActual`), eliminando cualquier resta imprecisa `st - os.clock()`. Además mantiene estricta monotonía en `t_render`.
  - Mantiene un buffer cronológico de hasta `20` muestras por `UserId`, ordena cronológicamente y rechaza paquetes duplicados o antiguos (`<= ultimoTRender` o `< lista[1].ts`). Al morir, reaparecer (`rg` distinto) o detectar salto legítimo (`> 28` studs), limpia el buffer de inmediato.
  - **Retraso adaptativo (`80–250 ms`, inicial `120 ms`):** combina `edadLlegadaMedia`, intervalo medio entre paquetes, `jitter` medio, proporción de extrapolaciones y muestras tardías, con transición exponencial amortiguada.
  - Entre dos muestras consecutivas `(S0, S1)` aplica **interpolación cúbica de Hermite**, con **respaldo lineal automático** si `dt > 0.30 s`, inversión brusca (`dot(v0, v1) < -12`) u *overshoot* excesivo (`> 1.1` studs).
  - Si se agota el buffer futuro, extrapola con velocidad atenuada durante un máximo estricto de `MaxExtrapolacion = 0.125 s` (`125 ms`) respetando el radio de arena y luego pasa a `Hold` fijo sin derivar indefinidamente.
- **Proyectiles (`RenderizadorPvP.luau`):** avance suave por frame basado en `Workspace:GetServerTimeNow() - ultimoSnapshotTs` (acotado a `0.10 s`) empleando `(vx, vz)` autoritativos, estela direccional `Trail` y estallido de impacto.
