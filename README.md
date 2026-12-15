# Colonia: Mutación

Juego 2D cenital multijugador PvP para Roblox. Cada jugador controla una bacteria en la misma placa de Petri: todos se ven, se desplazan, atacan automáticamente, reciben daño, mueren, reaparecen y compiten por el mayor número de eliminaciones en rondas autoritativas de 180 segundos.

Este repositorio está en Luau y se sincroniza con Roblox Studio mediante [Rojo](https://rojo.space).

## Cómo ejecutarlo

Requisitos: [Rokit](https://github.com/rojo-rbx/rokit) y Roblox Studio con el plugin de Rojo.

```
rokit install                                              # instala rojo, selene y stylua
rojo build default.project.json -o "Colonia Mutacion.rbxl" # genera el lugar
rojo serve default.project.json                            # o sincroniza en vivo con Studio
```

Para probar el multijugador PvP en Studio: abre el `.rbxl`, ve a la pestaña **Test**, selecciona **2 jugadores** (o hasta **4–5 jugadores** para probar el modo espectador) y pulsa **Start** (Local Server).

| Control | Acción |
|---|---|
| WASD / Flechas / Joystick virtual | Enviar dirección de movimiento secuenciada (20 Hz) |
| G (o botón del HUD) | Alternar perfil de calidad visual (`Bajo` / `Medio` / `Alto`) |
| F3 | Mostrar u ocultar el panel de diagnóstico de movimiento y red |
| M | Silenciar o activar el sonido |

Comprobaciones de código antes de subir cambios:

```
stylua --check src/shared/PvPConfig.luau src/shared/CinematicaPvP.luau src/shared/Assets.luau src/server src/client
selene src
```

## Arquitectura PvP autoritativa

- **Ciclo de partida (`PartidaPvP.luau`):** máquina de estados en el servidor `Waiting → Countdown (5 s) → Running (180 s) → Finished (8 s) → Waiting`. Admite de 2 a 4 participantes; los jugadores adicionales o que ingresan en mitad de una ronda permanecen como espectadores hasta la siguiente ronda. Con 1 solo jugador en `Waiting`, la bacteria local ya aparece en modo práctica para recorrer el mapa sin iniciar la ronda hasta que llegue un 2.º jugador.
- **Cinemática 20.00 Hz, predicción y reconciliación (`CinematicaPvP.luau`, `MovimientoPvP.luau`, `PrediccionLocal.luau`, `InterpoladorRemoto.luau`):** el cliente envía paquetes secuenciados `(seq, dx, dz)` a `20 Hz` devolviendo la dirección exacta aceptada por el limitador local. Servidor y cliente comparten el integrador determinista con aceleración (`115 st/s²`), desaceleración (`145 st/s²`), giro (`195 st/s²`), fricción lateral (`12`) y deslizamiento tangencial en el límite circular (`190` studs). El servidor emite `st` lógico y `ts = Workspace:GetServerTimeNow()` a `20.00 Hz` reales; los jugadores remotos se renderizan con buffer cronológico, retraso adaptativo (`80–250 ms`), **Hermite** con respaldo **Lineal**, extrapolación acotada (`125 ms`) → `Hold` y reinicio automático al reaparecer (`rg`).
- **Spritesheets animados, 10 estados visuales y audio (`Assets.luau`, `RenderizadorPvP.luau`):** reproductor de spritesheets sin duplicar anatomía (`PlayerIdle` a `6 FPS` y `PlayerMove` a `12 FPS`, cuadros `256×256` en CDN Roblox sobre fuente `2048×512` sin sangrado, tinte cromático para 4 jugadores), máquina visual de 10 estados y 12 SFX únicos verificados con `PreloadAsync` (junto a 11 `.wav` originales en `assets/audio/`).
- **Combate autoritativo (`CombatePvP.luau`):** cada segundo (o `1.20/s` con mejora de Núcleo ATP), cada bacteria viva dispara al enemigo vivo más cercano dentro de `85` studs (`20` de daño, proyectil a `75` studs/s). La detección de impacto usa intersección segmento-círculo para evitar atravesar objetivos entre pasos.
- **Objetivos y terreno ambiental (`InteraccionMapaPvP.luau`):**
  - **Núcleo ATP central (`R = 16`):** captura en `3 s` (se congela si hay disputa), otorga `+20%` de velocidad de ataque durante `8 s` y entra en enfriamiento de `20 s`.
  - **4 Reservorios de nutrientes (`R = 5.5`):** curan `+20` de vida (sin superar `100` ni consumirse con vida llena) y reaparecen en `18 s`.
  - **2 Zonas de biopelícula:** áreas orgánicas multilóbulo que reducen la velocidad en `20%` sin acumulación.
  - **2 Zonas tóxicas:** depósitos irregulares que tras `0.75 s` infligen `4` de daño/s sin acumulación.
- **Muerte y reaparición:** al llegar a `0` de vida se limpian los proyectiles activos del jugador muerto, se registra la eliminación al atacante y reaparece tras `3 s` en una posición separada de los enemigos con `2 s` de protección contra daño.
- **Cierre de vulnerabilidad PvE:** los remotos legados `RunIniciada` y `RunTerminada` ya no otorgan ADN ni actualizan récords desde el cliente; el `DataStore` existente (`Bacterias_v1`) y las compras de mejoras/cepas se conservan intactos.

## Flujo de red (`ReplicatedStorage.BacteriasRemotos`)

| Remoto | Dirección | Contenido |
|---|---|---|
| `EntradaPvP` | Cliente → Servidor | Paquete secuenciado `(seq, dx, dz)` normalizado (`20 Hz`, tope servidor `35/s`) |
| `SnapshotPvP` | Servidor → Clientes | Snapshots compactos a `20 Hz` (`t`, `st`, jugadores `j` con `vx, vz, seq`, proyectiles `p`, mapa `m`) |
| `EstadoPvP` | Servidor → Clientes | Estado de ronda, temporizador, participantes, ganador y clasificación |
| `ComprarMejora`, `ComprarCepa`, `ElegirCepa` | Cliente → Servidor | Compras y selección permanente en `DataStore` |
| `RunIniciada`, `RunTerminada` | Cliente → Servidor | Deshabilitados (solo registran advertencia; no otorgan recompensas) |

## Estructura modular

Consulta [docs/README.md](docs/README.md) para el índice maestro de documentación modular o [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md) para el mapa de dependencias.

```
src/
  shared/
    Config.luau                Configuración de mejoras/cepas y balance PvE legado
    PvPConfig.luau             Única fuente de parámetros del modo PvP (20 Hz, movimiento, cámara, calidad y mapa)
    CinematicaPvP.luau         Integrador determinista X-Z compartido entre servidor y predicción local
    Assets.luau                Ids publicados en Roblox (20 sprites/texturas PvP) y sonidos
    Sonido.luau                Reproductor de audio con límites de frecuencia (solo cliente)
  server/
    Servidor.server.luau       Bootstrap del servidor (orquesta Servicios/)
    Servicios/
      RemotosPvP.luau          Creación controlada de BacteriasRemotos sin duplicados
      MundoArena.luau          Orquestador idempotente de Workspace.ColoniaArena, iluminación y avatares
      GeneradorSuperficie.luau  Placa de Petri con texturas de agar, borde, patrones, spawns y fondo
      GeneradorObjetivos.luau   Núcleo ATP, 4 reservorios, 2 zonas de biopelícula y 2 depósitos tóxicos
      GeneradorColonias.luau    Identidad orgánica de los 4 sectores (Nutrientes, Biofilm, Toxina, Colonia)
      GeneradorDecoracion.luau  Filamentos orgánicos curvos, partículas del jardín y microburbujas
      InteraccionMapaPvP.luau   Mecánicas autoritativas de Núcleo ATP, reservorios, biopelícula y toxina
      DatosJugador.luau        DataStore Bacterias_v1, compras y bloqueo de remotos PvE
      PartidaPvP.luau          Ciclo de partida, reloj fijo 20 Hz y broadcast de snapshots 20 Hz
      SimulacionPvP.luau       Tablas de estado autoritativo, snapshots con st/vx/vz/seq y clasificación
      MovimientoPvP.luau       Validación anti-trampa de (seq, dx, dz), cinemática X-Z y reaparición segura
      CombatePvP.luau          Ataque automático, proyectiles segmento-círculo y daño
  client/
    Cliente.client.luau        Bootstrap del cliente (`MODO_PVP = true` → PvP/ControladorPvP)
    PvP/
      ControladorPvP.luau      Orquestador de red, calidad [G], diagnóstico [F3] y bucle RenderStepped
      EntradaPvP.luau          Lectura WASD/joystick y envío secuenciado (seq, dx, dz) a 20 Hz
      PrediccionLocal.luau     Client-side prediction y server reconciliation con suavizado exponencial
      InterpoladorRemoto.luau  Buffer temporal e interpolación cúbica Hermite para jugadores remotos
      CamaraPvP.luau           Cámara cenital dual con resorte críticamente amortiguado y anticipación
      EfectosVisualesPvP.luau  Sistema centralizado de VFX con object pooling y presupuesto por calidad
      RenderizadorPvP.luau     Anatomía bacteriana animada, flagelos Beam, estelas, proyectiles y BulkMoveTo
      RenderizadorMapaPvP.luau Animación en vivo de Núcleo ATP, reservorios, biopelícula y zonas tóxicas
      PanelDiagnosticoPvP.luau Overlay activable con [F3] para FPS, red, secuencia y error de predicción
      InterfazPvP.luau         HUD PvP con iconos PNG, selector de calidad [G], alertas y clasificación
    Modulos/
      PoolPiezas.luau          Pool reutilizable de discos Part + sprites SurfaceGui
      OcultarAvatares.luau     Ocultación de avatares de Roblox para todos los jugadores
      LegadoPvE.luau           Prototipo PvE archivado (inactivo en modo PvP)
assets/                        Paquete de 20 recursos PNG RGBA + MANIFEST.json y SUBIDA_CREATOR_HUB.md
tools/
  generate_assets.ps1          Generador determinista del paquete de sprites y texturas PNG
  sim_balance.py               Simulador legado PvE
docs/
  README.md                    Índice maestro de documentación modular y resumen cronológico de cambios
  PVP_SERVIDOR.md              Servidor autoritativo, ciclo de partida, cinemática 20 Hz, combate y seguridad
  RED_Y_SINCRONIZACION.md      Protocolo 20 Hz (seq, dx, dz), snapshots, reconciliación e interpolación Hermite
  MAPA_Y_MECANICAS.md          Mapa microscópico texturizado (302 piezas), sectores y mecánicas ambientales
  CLIENTE_Y_HUD.md             Anatomía bacteriana, VFX, cámara Spring, calidad [G], panel [F3] y HUD
  PRUEBAS_Y_VALIDACION.md      Resultados reales en Studio (LAN/Wi-Fi/3G, FPS, capturas) y checklist multicliente
  ARQUITECTURA.md              Guía detallada de la arquitectura modular y flujo de red
  BALANCE.md                   Notas de balance del prototipo PvE
  ARTE_SPRITES.md              Guía de sprites
CHANGELOG.md                   Historial de cambios
```
