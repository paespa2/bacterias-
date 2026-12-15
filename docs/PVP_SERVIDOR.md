# Núcleo PvP Autoritativo en el Servidor

Toda la lógica competitiva reside en `src/server/Servicios/` y lee sus parámetros exclusivamente de `src/shared/PvPConfig.luau`. El cliente nunca decide posiciones, impactos, daño, curaciones ni eliminaciones.

## 1. Arranque modular (`src/server/Servidor.server.luau`)

`Servidor.server.luau` actúa como bootstrap de 19 líneas en un orden estricto:
1. `RemotosPvP.asegurar()` → crea o recupera `ReplicatedStorage.BacteriasRemotos` sin duplicados.
2. `MundoArena.iniciar()` → construye `Workspace.ColoniaArena`, ajusta `Lighting` e inmoviliza los avatares físicos.
3. `DatosJugador.iniciar(remotos)` → carga/guarda `DataStore("Bacterias_v1")`, maneja compras y bloquea `RunIniciada`/`RunTerminada`.
4. `PartidaPvP.iniciar(remotos.carpeta)` → arranca la máquina de estados, el bucle `Heartbeat` y el receptor de `EntradaPvP`.

---

## 2. Ciclo de partida (`src/server/Servicios/PartidaPvP.luau`)

Estados: `Waiting → Countdown → Running → Finished → Waiting`.

| Estado | Duración | Reglas principales |
|---|---|---|
| `Waiting` | Indefinida | Espera un mínimo de `2` jugadores (`MinJugadores = 2`). Con `1` solo jugador crea su bacteria en modo práctica para recorrer el mapa sin iniciar la ronda. |
| `Countdown` | `5 s` | Selecciona entre `2` y `4` participantes (`MaxJugadores = 4`), reinicia `SimulacionPvP` (spawns a `60` studs, `100` HP, `0` bajas, objetivos frescos) y bloquea movimiento y combate. Si las desconexiones dejan `< 2` jugadores, se cancela y vuelve a `Waiting`. |
| `Running` | `180 s` | Ejecuta el paso fijo de `20 Hz` (`PasoFijo = 0.05 s`, tope `MaxPasosPorFrame = 4`) y emite snapshots a `20 Hz`. |
| `Finished` | `8 s` | Detiene combate y movimiento, calcula `clasificacion` y `ganador`, y tras `8 s` regresa a `Waiting` (o inicia nuevo `Countdown` si hay `≥ 2` jugadores). |

### Espectadores y desconexiones
- **5.º jugador o ingreso tardío:** queda fuera de `esParticipante` hasta el siguiente `Waiting`, pero recibe `EstadoPvP` y `SnapshotPvP` para observar la ronda.
- **Desconexión en `Running`:** elimina inmediatamente al jugador y sus proyectiles activos. Si queda `1` participante activo, finaliza la ronda con victoria por abandono (`porAbandono = true`); si quedan `0`, termina sin ganador (`motivo = "sin_jugadores"`).

---

## 3. Movimiento autoritativo (`src/server/Servicios/MovimientoPvP.luau` + `src/shared/CinematicaPvP.luau`)

- **Validación de entradas (`validarEntrada`):**
  - Protocolo secuenciado `(seq, dx, dz)` con verificación de secuencia entera monótona creciente (rechaza paquetes repetidos o antiguos `seq <= ultimaSeq`).
  - Límite de frecuencia por jugador: máximo `35` entradas/s (`MaxEntradasPorSegundo = 35`, ventana deslizante de `1 s`).
  - Rechaza valores no numéricos, `NaN` (`v ~= v`), infinitos (`±math.huge`) y magnitudes `> 1.5` en componente o norma.
  - Normaliza diagonales (`mag > 1`) para evitar velocidad extra; aplica zona muerta (`< 0.05` → `(0, 0)`).
- **Cinemática determinista (`CinematicaPvP.integrarPaso`):**
  - Velocidad máxima base `18` studs/s; si `estaEnBiopelicula(x, z)` es verdadero se multiplica por `0.8` (`14.4` studs/s).
  - Integra aceleración (`115` studs/s²), desaceleración (`145` studs/s²), respuesta de giro al invertir dirección (`195` studs/s²) y fricción lateral (`12`) sobre `(vx, vz)`.
  - Si no llegan entradas en `0.30 s` (`TimeoutEntrada`), el servidor anula la dirección deseada y desacelera suavemente hasta detenerse.
  - Proyecta cualquier posición fuera de `RadioArena - RadioBacteria` (`190 - 1.6 = 188.4` studs) al borde circular eliminando únicamente la componente radial hacia afuera (deslizamiento tangencial fluido).
- **Reaparición segura (`elegirPosicionReaparicion`):** evalúa `16` candidatos dentro de `RadioArena - MargenSpawn` (`160` studs), descartando puntos inseguros (`InteraccionMapaPvP.esPosicionSeguraSpawn`: zonas tóxicas, reservorios y radio del `NucleoATP`) y eligiendo el más alejado de enemigos vivos.

---

## 4. Combate y reaparición (`src/server/Servicios/CombatePvP.luau`)

| Parámetro | Valor |
|---|---:|
| Vida inicial / máxima | `100` |
| Daño por proyectil | `20` |
| Cadencia base / con buff ATP | `1.0` disp/s / `1.2` disp/s (`+20%`) |
| Alcance de autoataque | `85` studs |
| Velocidad / radio / duración del proyectil | `75` studs/s · `1` stud · `1.5` s |
| Tiempo de reaparición / protección | `3` s · `2` s |

- **Colisión continua:** cada paso calcula la intersección segmento-círculo entre el desplazamiento del proyectil `(ax, az) → (bx, bz)` y cada enemigo vivo (`RadioBacteria + RadioProyectil = 2.6` studs), tomando el primer contacto `t ∈ [0, 1]` para evitar túneles entre frames.
- **Reglas de impacto:** un proyectil nunca daña a su dueño, a jugadores muertos ni aplica doble impacto; si el objetivo está dentro de sus `2 s` de protección (`ahora < protegidoHasta`), consume el proyectil con `0` daño.
- **Muerte:** marca `vivo = false`, suma `muertes`, programa `reapareceEn = ahora + 3`, limpia `buffAtaqueHasta` y estados de terreno, elimina todos los proyectiles activos del jugador muerto y suma `1` a `eliminaciones` del atacante.

---

## 5. Persistencia y cierre de exploit (`src/server/Servicios/DatosJugador.luau`)

- Conserva el esquema intacto de `DataStore("Bacterias_v1")` (`ADN`, `Mejor`, `Mejoras`, `Cepas`, `Activa`) y la lógica de `ComprarMejora`, `ComprarCepa` y `ElegirCepa`.
- Solo inicializa `DataStoreService:GetDataStore("Bacterias_v1")` cuando `game.GameId ~= 0`, evitando pausas del depurador en archivos `.rbxl` locales sin publicar.
- `RunIniciada` y `RunTerminada` quedaron convertidos en stubs sin recompensas que solo registran advertencias (con enfriamiento de `5 s` por jugador) y nunca modifican `ADN` ni `Mejor`.
