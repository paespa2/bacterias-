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
| WASD / Flechas / Joystick virtual | Enviar dirección de movimiento |
| M | Silenciar o activar el sonido |

Comprobaciones de código antes de subir cambios:

```
stylua --check src
selene src
```

## Arquitectura PvP autoritativa

- **Ciclo de partida (`PartidaPvP.luau`):** máquina de estados en el servidor `Waiting → Countdown (5 s) → Running (180 s) → Finished (8 s) → Waiting`. Admite de 2 a 4 participantes; los jugadores adicionales o que ingresan en mitad de una ronda permanecen como espectadores hasta la siguiente ronda.
- **Movimiento autoritativo (`MovimientoPvP.luau`):** el cliente solo envía vectores de dirección `(dx, dz)` a un máximo de 15 Hz. El servidor valida tipo, finitud (`NaN`/`Inf`), magnitud, límite de frecuencia y normaliza diagonales; avanza a paso fijo de 20 Hz dentro del radio de la arena (`190` studs) y detiene el movimiento tras inactividad.
- **Combate autoritativo (`CombatePvP.luau`):** cada segundo, cada bacteria viva dispara al enemigo vivo más cercano dentro de `85` studs (`20` de daño, proyectil a `75` studs/s). La detección de impacto usa intersección segmento-círculo para evitar atravesar objetivos entre pasos.
- **Muerte y reaparición:** al llegar a `0` de vida se limpian los proyectiles activos del jugador muerto, se registra la eliminación al atacante y reaparece tras `3 s` en una posición separada de los enemigos con `2 s` de protección contra daño.
- **Cierre de vulnerabilidad PvE:** los remotos legados `RunIniciada` y `RunTerminada` ya no otorgan ADN ni actualizan récords desde el cliente; el `DataStore` existente (`Bacterias_v1`) y las compras de mejoras/cepas se conservan intactos.

## Flujo de red (`ReplicatedStorage.BacteriasRemotos`)

| Remoto | Dirección | Contenido |
|---|---|---|
| `EntradaPvP` | Cliente → Servidor | Vector de dirección `(dx, dz)` normalizado (máx. 15 Hz) |
| `SnapshotPvP` | Servidor → Clientes | Snapshots compactos a 12 Hz (`t`, jugadores `j`, proyectiles `p`) |
| `EstadoPvP` | Servidor → Clientes | Estado de ronda, temporizador, participantes, ganador y clasificación |
| `ComprarMejora`, `ComprarCepa`, `ElegirCepa` | Cliente → Servidor | Compras y selección permanente en `DataStore` |
| `RunIniciada`, `RunTerminada` | Cliente → Servidor | Deshabilitados (solo registran advertencia; no otorgan recompensas) |

## Estructura modular

Consulta [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md) para el detalle completo de dependencias y flujo de red.

```
src/
  shared/
    Config.luau                Configuración de mejoras/cepas y balance PvE legado
    PvPConfig.luau             Única fuente de parámetros del modo PvP
    Assets.luau                Ids de sprites y sonidos
    Sonido.luau                Reproductor de audio con límites de frecuencia (solo cliente)
  server/
    Servidor.server.luau       Bootstrap del servidor (orquesta Servicios/)
    Servicios/
      RemotosPvP.luau          Creación controlada de BacteriasRemotos sin duplicados
      MundoArena.luau          Orquestador idempotente de Workspace.ColoniaArena y bloqueo de avatares
      GeneradorSuperficie.luau  Placa de Petri, borde multicapa, 4 regiones, patrones, spawns y fondo
      GeneradorColonias.luau    Colonias ambientales deterministas (bacilos, biofilm, espirales, cocos)
      GeneradorDecoracion.luau  Filamentos orgánicos curvos, nutrientes, microcristales y microburbujas
      DatosJugador.luau        DataStore Bacterias_v1, compras y bloqueo de remotos PvE
      PartidaPvP.luau          Ciclo de partida, reloj fijo 20 Hz y broadcast 12 Hz
      SimulacionPvP.luau       Tablas de estado autoritativo, snapshots y clasificación
      MovimientoPvP.luau       Validación anti-trampa, movimiento X-Z y reaparición segura
      CombatePvP.luau          Ataque automático, proyectiles segmento-círculo y daño
  client/
    Cliente.client.luau        Bootstrap del cliente (`MODO_PVP = true` → PvP/ControladorPvP)
    PvP/
      ControladorPvP.luau      Orquestador de red, audio y bucle RenderStepped
      EntradaPvP.luau          Lectura WASD/joystick y envío limitado a 15 Hz
      RenderizadorPvP.luau     Renderizado con BulkMoveTo, interpolación y cámara cenital dual (340/95 studs)
      InterfazPvP.luau         HUD PvP autoritativo y tabla de posiciones
    Modulos/
      PoolPiezas.luau          Pool reutilizable de discos Part + sprites SurfaceGui
      OcultarAvatares.luau     Ocultación de avatares de Roblox para todos los jugadores
      LegadoPvE.luau           Prototipo PvE archivado (inactivo en modo PvP)
tools/sim_balance.py           Simulador legado PvE
docs/
  ARQUITECTURA.md              Guía detallada de la arquitectura modular y flujo de red
  BALANCE.md                   Notas de balance del prototipo PvE
  ARTE_SPRITES.md              Guía de sprites
CHANGELOG.md                   Historial de cambios
```
