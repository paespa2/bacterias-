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
- **`PvPConfig.luau`**: única fuente de verdad para todo el modo PvP (ciclo de partida, `2–4` jugadores, `20 Hz` simulación, `12 Hz` snapshots, `15 Hz` entrada, `190` studs de arena, `18` velocidad, `100` vida, `3 s` reaparición, `2 s` protección, cámara dual `AlturaCamaraGeneral = 340` / `AlturaCamaraCombate = 95`, `RadioSpawnInicial = 60`, combate `20` daño / `1` disp/s / `85` alcance / proyectil `75` studs/s, paleta, nombres de remotos y `PvPConfig.Mapa` con las posiciones, radios y parámetros de `NucleoATP`, `Reservorios`, `Biopelicula` y `ZonasToxicas`).
- **`Config.luau`**: definiciones de mejoras permanentes, cepas y parámetros del prototipo PvE legado.
- **`Assets.luau`**: tabla de IDs de sprites, escalas visuales y configuración de efectos de sonido/música.
- **`Sonido.luau`**: reproductor de audio cliente con 3 voces por efecto, control de frecuencia, atenuación de música y tecla `M` de silencio.

### Capa Servidor (`src/server/`)
- **`Servidor.server.luau`**: punto de entrada minimalista (~19 líneas). Solo inicializa en orden `RemotosPvP → MundoArena → DatosJugador → PartidaPvP`.
- **`Servicios/RemotosPvP.luau`**: crea o reutiliza sin duplicados `ReplicatedStorage.BacteriasRemotos` (`EntradaPvP`, `SnapshotPvP`, `EstadoPvP`, `ComprarMejora`, `ComprarCepa`, `ElegirCepa`, `RunIniciada`, `RunTerminada`).
- **`Servicios/MundoArena.luau`**: orquesta de forma idempotente y determinista `Workspace.ColoniaArena` (`Base`, `Borde`, `Superficie`, `Patrones`, `ColoniasBacterianas`, `Filamentos`, `Nutrientes`, `Microburbujas`, `Ambientacion`, `MarcadoresSpawn`, `Objetivos`, `280` piezas decorativas `Anchored = true` sin colisiones ni sombras) y neutraliza la física de los avatares humanos de Roblox.
- **`Servicios/GeneradorSuperficie.luau`**: construye la placa de Petri bioluminiscente oscura (`388` / `410` studs), borde multicapa con anillo límite cian en `R = 190`, rutas hacia el centro, marcadores de spawn (`±60`) y ambientación microscópica exterior.
- **`Servicios/GeneradorObjetivos.luau`**: construye la geometría vinculada 1:1 a `PvPConfig.Mapa`: `NucleoATP` central (`R = 16`), `4` `Reservorios` de nutrientes (`R = 5.5`), `2` zonas irregulares multilóbulo de `Biopelicula` y `2` depósitos irregulares en `ZonasToxicas`.
- **`Servicios/GeneradorColonias.luau`**: da identidad orgánica propia a cada uno de los 4 sectores (Jardín de nutrientes NE, Bosque de biopelícula NW, Depósitos tóxicos SE y Colonia bacteriana SW) manteniendo despejados los spawns y el centro.
- **`Servicios/GeneradorDecoracion.luau`**: genera redes de filamentos curvos, partículas luminosas del jardín de nutrientes y microburbujas celulares.
- **`Servicios/InteraccionMapaPvP.luau`**: lógica autoritativa en servidor del `NucleoATP` (captura en `3 s`, disputa, enfriamiento `20 s`, buff `+20%` cadencia por `8 s`), consumo y reaparición de `Reservorios` (`+20` vida hasta `100`, `18 s` de recarga, sin consumo si la vida está llena), ralentización en `Biopelicula` (`-20%` velocidad sin acumulación) y daño en `ZonasToxicas` (`0.75 s` de gracia, `4` de daño/s sin acumulación y limpieza al salir o morir).
- **`Servicios/DatosJugador.luau`**: administra `DataStore("Bacterias_v1")` (solo si `game.GameId ~= 0` para no disparar excepciones en `.rbxl` locales), publica atributos de jugador, procesa compras de mejoras/cepas y bloquea cualquier concesión de ADN por los remotos legados `RunIniciada`/`RunTerminada`.
- **`Servicios/PartidaPvP.luau`**: máquina de estados `Waiting → Countdown (5 s) → Running (180 s) → Finished (8 s) → Waiting`, control de cupos (`2–4` participantes + espectadores), práctica libre en `Waiting` con `1` solo jugador (reiniciando limpiamente al entrar el 2.º), bucle fijo de `20 Hz`, difusión de snapshots a `12 Hz` y manejo de desconexiones en todas las fases.
- **`Servicios/SimulacionPvP.luau`**: estado autoritativo en tablas Luau (`participantes`, `proyectiles`, `mapa`), integración con `InteraccionMapaPvP`, construcción de snapshots compactos (`t`, `j` con estados ambientales/buffs, `p`, `m`) y cálculo de clasificación final.
- **`Servicios/MovimientoPvP.luau`**: validación estricta de direcciones `(dx, dz)` (rechaza `NaN`, `Inf`, no numéricos, magnitudes excesivas y spam `>25 Hz`), normalización diagonal, detención por inactividad (`0.35 s`), clamping circular en la arena y selección segura de punto de reaparición.
- **`Servicios/CombatePvP.luau`**: disparo automático al enemigo vivo más cercano dentro de `85` studs, colisión segmento-círculo para proyectiles, aplicación de daño respetando protección de `2 s`, bajas, limpieza de proyectiles del jugador muerto y reaparición tras `3 s`.

### Capa Cliente (`src/client/`)
- **`Cliente.client.luau`**: punto de entrada minimalista (~19 líneas). Con `MODO_PVP = true` arranca exclusivamente `PvP/ControladorPvP`; el legado PvE no se carga ni ejecuta.
- **`PvP/ControladorPvP.luau`**: orquestador de red (`EstadoPvP`, `SnapshotPvP`, `EntradaPvP`), audio (`Sonido`) y bucle único `RunService.RenderStepped`.
- **`PvP/EntradaPvP.luau`**: lee WASD/Flechas y joystick virtual móvil (`PlayerModule`), normaliza y envía direcciones al servidor a máximo `15 Hz`.
- **`PvP/RenderizadorPvP.luau`**: dibuja bacterias (propias y remotas), etiquetas de nombre/vida, escudo de protección, auras de estado (buff ATP dorado, biopelícula turquesa, toxina magenta), proyectiles y efectos pop usando `Workspace:BulkMoveTo`, interpolación remota, predicción visual local corregida y cámara cenital dual con transición suave (`95` studs en combate o práctica solitaria de `Waiting`; `340` studs en vista general).
- **`PvP/RenderizadorMapaPvP.luau`**: anima los elementos dinámicos de `ColoniaArena.Objetivos` según el snapshot del servidor (`NucleoATP` con pulsación, estado y barra de captura/recarga; `4` reservorios de nutrientes con efecto pop de recolección; pulso de advertencia en zonas tóxicas).
- **`PvP/InterfazPvP.luau`**: HUD microscópico en `PlayerGui.ColoniaPvPHud` (temporizador, estado, cuenta regresiva, barra de vida, kills/muertes, etiquetas de buffs/terreno, leyenda de iconos del mapa, alertas breves auto-ocultables, modo espectador, tabla de posiciones en vivo, aviso de reaparición y pantalla de ganador).
- **`Modulos/PoolPiezas.luau`**: pool reutilizable de `Part` cilíndricos y gestión de sprites `SurfaceGui`.
- **`Modulos/OcultarAvatares.luau`**: oculta visual y físicamente los avatares de Roblox para todos los jugadores (incluyendo reapariciones y reconexiones).
- **`Modulos/LegadoPvE.luau`**: código archivado del prototipo PvE anterior, encapsulado en `LegadoPvE.iniciar()` e inactivo en modo PvP.

## 3. Flujo de datos autoritativo

```text
[Cliente: EntradaPvP] ──(dx, dz @ ≤15 Hz)──▶ [Servidor: PartidaPvP]
                                                    │
                                      [MovimientoPvP + CombatePvP @ 20 Hz]
                                                    │
                                            [SimulacionPvP]
                                           /               \
               (EstadoPvP: fase/ganador) ◀─                 ─▶ (SnapshotPvP @ 12 Hz)
                                           \               /
                                      [Cliente: ControladorPvP]
                                        ├── RenderizadorPvP (PoolPiezas + OcultarAvatares)
                                        └── InterfazPvP (HUD + Tabla de posiciones)
```
