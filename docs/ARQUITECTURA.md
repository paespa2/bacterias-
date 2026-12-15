# Arquitectura Modular — Colonia: Mutación

Este documento describe la organización real del proyecto en Luau, el mapeo de Rojo hacia el DataModel de Roblox y el flujo de red autoritativo del modo PvP.

## 1. Mapeo de Rojo (`default.project.json`)

| Ruta en el repositorio | Destino en Roblox DataModel | Tipo |
|---|---|---|
| `src/shared/` | `ReplicatedStorage.Bacterias` | Folder de `ModuleScript` |
| `src/server/` | `ServerScriptService.Servidor` | Folder (`Servidor` Script + `Servicios/`) |
| `src/client/` | `StarterPlayer.StarterPlayerScripts.Cliente` | Folder (`Cliente` LocalScript + `PvP/` + `Modulos/`) |
| `TextChatService` | `TextChatService` | `ChatVersion = "TextChatService"` |
| `Chat` | `Chat` | `LoadDefaultChat = false` (evita `ChatMain` legado) |

## 2. Capas y responsabilidades

### Capa Compartida (`src/shared/`)
- **`PvPConfig.luau`**: única fuente de verdad para todo el modo PvP (ciclo de partida, `2–4` jugadores, `20 Hz` simulación, `20 Hz` snapshots, `20 Hz` entrada con tope `35/s`, `190` studs de arena, `PvPConfig.Movimiento` con velocidad `18`, aceleración `115`, desaceleración `145`, giro `195`, fricción `12`, retraso Hermite `0.11 s` y extrapolación máx. `0.15 s`, `100` vida, `3 s` reaparición, `2 s` protección, `PvPConfig.Camara` Spring `340 / 95` studs, `PvPConfig.Calidad` `Bajo/Medio/Alto`, combate `20` daño / `1` disp/s / `85` alcance / proyectil `75` studs/s y `PvPConfig.Mapa`).
- **`CinematicaPvP.luau`**: integrador cinemático X-Z determinista compartido entre `MovimientoPvP` (servidor) y `PrediccionLocal` (cliente), incluyendo detección de `Biopelicula` (`-20%`) y deslizamiento tangencial en el límite circular de la arena.
- **`Config.luau`**: definiciones de mejoras permanentes, cepas y parámetros del prototipo PvE legado.
- **`Assets.luau`**: tabla `Assets.PvP` con los 20 `rbxassetid://` publicados en Roblox (`Bacteria`, `Mapa`, `Efectos`, `IconosUI`), escalas visuales y configuración de audio.
- **`Sonido.luau`**: reproductor de audio cliente con 3 voces por efecto, control de frecuencia, atenuación de música y tecla `M` de silencio.

### Capa Servidor (`src/server/`)
- **`Servidor.server.luau`**: punto de entrada minimalista (~19 líneas). Solo inicializa en orden `RemotosPvP → MundoArena → DatosJugador → PartidaPvP`.
- **`Servicios/RemotosPvP.luau`**: crea o reutiliza sin duplicados `ReplicatedStorage.BacteriasRemotos` (`EntradaPvP`, `SnapshotPvP`, `EstadoPvP`, `ComprarMejora`, `ComprarCepa`, `ElegirCepa`, `RunIniciada`, `RunTerminada`).
- **`Servicios/MundoArena.luau`**: orquesta de forma idempotente y determinista `Workspace.ColoniaArena` (`11` subcarpetas, `302` piezas decorativas `Anchored = true` sin colisiones ni sombras), configura iluminación microscópica de campo oscuro (`ClockTime = 0`, `EnvironmentSpecularScale = 0`, `ColoniaColor` + `ColoniaBloom`) y neutraliza los avatares humanos.
- **`Servicios/GeneradorSuperficie.luau`**: construye la placa de Petri bioluminiscente oscura (`388` / `410` studs), borde multicapa con anillo límite cian en `R = 190`, rutas hacia el centro, marcadores de spawn (`±60`) y ambientación microscópica exterior.
- **`Servicios/GeneradorObjetivos.luau`**: construye la geometría vinculada 1:1 a `PvPConfig.Mapa`: `NucleoATP` central (`R = 16`), `4` `Reservorios` de nutrientes (`R = 5.5`), `2` zonas irregulares multilóbulo de `Biopelicula` y `2` depósitos irregulares en `ZonasToxicas`.
- **`Servicios/GeneradorColonias.luau`**: da identidad orgánica propia a cada uno de los 4 sectores (Jardín de nutrientes NE, Bosque de biopelícula NW, Depósitos tóxicos SE y Colonia bacteriana SW) manteniendo despejados los spawns y el centro.
- **`Servicios/GeneradorDecoracion.luau`**: genera redes de filamentos curvos, partículas luminosas del jardín de nutrientes y microburbujas celulares.
- **`Servicios/InteraccionMapaPvP.luau`**: lógica autoritativa en servidor del `NucleoATP` (captura en `3 s`, disputa, enfriamiento `20 s`, buff `+20%` cadencia por `8 s`), consumo y reaparición de `Reservorios` (`+20` vida hasta `100`, `18 s` de recarga, sin consumo si la vida está llena), ralentización en `Biopelicula` (`-20%` velocidad sin acumulación) y daño en `ZonasToxicas` (`0.75 s` de gracia, `4` de daño/s sin acumulación y limpieza al salir o morir).
- **`Servicios/DatosJugador.luau`**: administra `DataStore("Bacterias_v1")` (solo si `game.GameId ~= 0` para no disparar excepciones en `.rbxl` locales), publica atributos de jugador, procesa compras de mejoras/cepas y bloquea cualquier concesión de ADN por los remotos legados `RunIniciada`/`RunTerminada`.
- **`Servicios/PartidaPvP.luau`**: máquina de estados `Waiting → Countdown (5 s) → Running (180 s) → Finished (8 s) → Waiting`, control de cupos (`2–4` participantes + espectadores), práctica libre en `Waiting` con `1` solo jugador, bucle fijo de `20 Hz`, difusión de snapshots a `20 Hz` y manejo de desconexiones.
- **`Servicios/SimulacionPvP.luau`**: estado autoritativo en tablas Luau (`participantes` con `vx, vz, ultimaSeq`, `proyectiles`, `mapa`), integración con `InteraccionMapaPvP`, construcción de snapshots compactos (`t`, `st`, `j`, `p`, `m`) y cálculo de clasificación final.
- **`Servicios/MovimientoPvP.luau`**: validación estricta de paquetes `(seq, dx, dz)` (rechaza secuencias repetidas o antiguas, `NaN`, `Inf`, no numéricos, magnitudes excesivas y spam `>35 Hz`), integración cinemática mediante `CinematicaPvP.integrarPaso`, frenado suave tras `0.30 s` de inactividad y selección segura de punto de reaparición.
- **`Servicios/CombatePvP.luau`**: disparo automático al enemigo vivo más cercano dentro de `85` studs, colisión segmento-círculo para proyectiles, aplicación de daño respetando protección de `2 s`, bajas, limpieza de proyectiles del jugador muerto y reaparición tras `3 s`.

### Capa Cliente (`src/client/`)
- **`Cliente.client.luau`**: punto de entrada minimalista (~15 líneas). Con `MODO_PVP = true` arranca exclusivamente `PvP/ControladorPvP`; el legado PvE no se carga ni ejecuta.
- **`PvP/ControladorPvP.luau`**: orquestador de red (`EstadoPvP`, `SnapshotPvP`, `EntradaPvP`), predicción local, interpolación remota, perfiles de calidad `[G]`, diagnóstico `[F3]` y bucle único `RunService.RenderStepped`.
- **`PvP/EntradaPvP.luau`**: lee WASD/Flechas y joystick virtual móvil (`PlayerModule`), asigna secuencia monótona y envía `(seq, dx, dz)` a `20 Hz`.
- **`PvP/PrediccionLocal.luau`**: predicción inmediata del cliente y reconciliación contra el servidor re-ejecutando entradas pendientes y amortiguando exponencialmente micro-errores visuales.
- **`PvP/InterpoladorRemoto.luau`**: buffer de snapshots por jugador remoto con interpolación cúbica de Hermite (`110 ms`), extrapolación acotada (`150 ms`) y limpieza en reaparición.
- **`PvP/CamaraPvP.luau`**: cámara cenital dual (`340` general / `95` combate) mediante resorte críticamente amortiguado con zona muerta y anticipación direccional.
- **`PvP/EfectosVisualesPvP.luau`**: pool centralizado de efectos (`BacteriasVfxLocal`) para impactos, muerte por lisis, reaparición, curación, captura de ATP y toxinas, escalado por perfil de calidad.
- **`PvP/RenderizadorPvP.luau`**: anatomía bacteriana multicapa animada (doble membrana, cilios, citoplasma, nucleoide, ribosomas, 3 flagelos `Beam`, estela `Trail`, deformación por velocidad y estados de combate/terreno) y proyectiles con brillo/estela mediante `Workspace:BulkMoveTo`.
- **`PvP/RenderizadorMapaPvP.luau`**: anima en vivo `NucleoATP` (anillos giratorios, nodos orbitando, pulsación y barra de estado), `4` reservorios, filamentos de biopelícula y zonas tóxicas.
- **`PvP/PanelDiagnosticoPvP.luau`**: panel activable con `F3` que muestra FPS, Hz/edad de snapshots, ping estimado, secuencia local/confirmada, error de predicción, velocidades y VFX activos.
- **`PvP/InterfazPvP.luau`**: HUD microscópico con iconos PNG publicados, botón de calidad `[G]`, temporizador, vida, kills/muertes, leyenda, alertas tácticas y clasificación.
- **`Modulos/PoolPiezas.luau`**: pool reutilizable de `Part` cilíndricos y gestión de sprites `SurfaceGui`.
- **`Modulos/OcultarAvatares.luau`**: oculta visual y físicamente los avatares de Roblox para todos los jugadores.
- **`Modulos/LegadoPvE.luau`**: código archivado del prototipo PvE anterior, inactivo en modo PvP.

## 3. Flujo de datos autoritativo

```text
[Cliente: EntradaPvP + PrediccionLocal] ──(seq, dx, dz @ 20 Hz)──▶ [Servidor: PartidaPvP]
                                                                          │
                                                    [MovimientoPvP (CinematicaPvP) + CombatePvP @ 20 Hz]
                                                                          │
                                                                  [SimulacionPvP]
                                                                 /               \
                                     (EstadoPvP: fase/ganador) ◀─                 ─▶ (SnapshotPvP: st, vx, vz, seq @ 20 Hz)
                                                                 \               /
                                                            [Cliente: ControladorPvP]
                                                              ├── PrediccionLocal + InterpoladorRemoto (Hermite)
                                                              ├── RenderizadorPvP + EfectosVisualesPvP + CamaraPvP
                                                              └── InterfazPvP + PanelDiagnosticoPvP [F3]
```
