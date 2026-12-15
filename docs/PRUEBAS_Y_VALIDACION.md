# Pruebas, Validación Técnica y Checklist Multijugador — Colonia: Mutación

> **Alcance:** Registro transparente de todas las validaciones estáticas, pruebas automatizadas en Roblox Studio, Playtest en vivo e inspecciones visuales ejecutadas en la rama `feature/pvp-authoritative-core`, junto con el checklist manual de pruebas multijugador con 2 a 5 clientes.

---

## 1. Validación Estática y Compilación (Ejecutada y Aprobada)

Todas las herramientas del flujo Rojo/Luau se ejecutaron contra la rama actual:

| Herramienta | Comando | Resultado |
|---|---|---|
| **StyLua** (formato) | `stylua --check src/shared/PvPConfig.luau src/shared/CinematicaPvP.luau src/shared/Assets.luau src/server src/client` | **Aprobado** (`exit 0`, sin diferencias). *(No se formatean `Config.luau` ni `Sonido.luau` heredados para mantener limpio el diff).* |
| **Selene** (linter Luau) | `selene src` | **Aprobado** (`0 errors, 0 warnings`). |
| **Rojo Build** | `rojo build default.project.json -o "Colonia Mutacion.rbxl"` | **Aprobado** (`exit 0`, mapeo verificado de `ReplicatedStorage`, `ServerScriptService`, `StarterPlayerScripts`, `TextChatService` y `Chat.LoadDefaultChat = false`). |

---

## 2. Pruebas Automatizadas en Roblox Studio (Ejecutadas y Aprobadas)

Se ejecutaron baterías de pruebas reales dentro del entorno Luau de Roblox Studio (`execute_luau` sobre el place construido):

### 2.1. Núcleo PvP y Seguridad del Servidor
Resultado: **`ALL_UNIT_AND_INTEGRATION_TESTS_PASSED`**
- Ciclo completo de estados `Waiting -> Countdown -> Running -> Finished -> Waiting`.
- Validación de movimiento autoritativo: rechazo de `NaN`, `inf`, vectores de magnitud excesiva, tipos no numéricos, tasa abusiva de eventos (`> 25/s`) y restricción estricta al radio de `190` studs.
- Combate autoritativo: auto-ataque al objetivo más cercano en `85` studs, detección continua de colisión por segmento (sin *tunneling*), protección post-respawn de `2 s`, inmunidad a fuego amigo y expiración de proyectiles a `1.5 s`.
- Muerte y reaparición: detención de ataque al morir, limpieza de proyectiles propios, reaparición a los `3 s` en punto seguro alejado de enemigos.
- Desconexiones: limpieza inmediata de estado, proyectiles y transición a victoria por abandono si queda un único participante.
- Cierre de vulnerabilidad PvE: `RunIniciada` y `RunTerminada` ya no otorgan ADN ni alteran el DataStore.

### 2.2. Módulos de Cliente y Renderizado
Resultado: **`CLIENT_MODULES_AND_RENDERER_VERIFIED`**
- Carga limpia de `ControladorPvP`, `EntradaPvP`, `RenderizadorPvP`, `RenderizadorMapaPvP`, `InterfazPvP`, `PoolPiezas` y `OcultarAvatares`.
- Verificación de inactividad de `LegadoPvE` cuando `MODO_PVP = true`.
- Verificación de que no se crean representaciones duplicadas para un mismo `UserId`.

### 2.3. Mapa Microscópico y Mecánicas Ambientales
Resultado: **`ALL_MAP_MECHANICS_PASSED | TOTAL_PARTS=280`**
- Generación idempotente de `Workspace.ColoniaArena` con 11 subcarpetas y exactamente `280` piezas estáticas (`Anchored = true`, `CanCollide = false`, `CanTouch = false`, `CanQuery = false`).
- `NucleoATP`: captura en `3.0 s` dentro de `16` studs, pausa al estar disputado por 2 jugadores, aplicación de `+20%` cadencia por `8.0 s` y enfriamiento de `20.0 s`.
- Reservorios de Nutrientes: recolección por distancia X-Z (`<= 5.5` studs), curación de `+20 HP` con tope en `100`, ignorado si el jugador ya está al 100% de vida y reaparición exacta a los `18.0 s`.
- Biopelícula: reducción de `-20%` velocidad sin apilamiento entre lóbulos y restauración inmediata al salir.
- Depósitos Tóxicos: retraso de activación de `0.75 s`, daño constante de `4.0 HP/s` sin duplicación por lóbulos y detención inmediata al salir o morir.

---

## 3. Playtest en Vivo, Simulación de Red, Rendimiento y Capturas en Studio (Ejecutada)

- **Prueba A — Movimiento local, aceleración/desaceleración y biopelícula (`start_stop_play` + `user_keyboard_input`):**
  - Verificados >`2.021` comandos secuenciados (`Seq local: 2021 | Conf: 2021 (0 pend)`) recorriendo toda la arena de borde a borde (`R = 188.4`), pasando por el `NucleoATP` y entrando en `Biopelicula`:
    - Velocidad crucero normal: **`18.0 st/s`**; transición exacta al entrar en biopelícula: **`14.4 st/s`** (`-20%`, etiqueta HUD `🌀 LENTO -20%`).
    - Error de predicción en reposo y crucero: **`0.000 st`** (delta sub-tick transitorio máximo `0.900 st = 1 tick` a `18 st/s` y `0.720 st = 1 tick` en biopelícula, amortiguado suavemente sin tirones).
- **Prueba C — Simulador de red de Roblox Studio (`settings().Network` restablecido a `0` al finalizar):**
  - **LAN base:** `Ping: 1–13 ms | Snapshots: 16.4–17.8 Hz | Error pred: 0.000 st`.
  - **Home Wi-Fi (`30/30 ms` latencia, `12/15 ms` jitter, `0.2%/0.3%` pérdida):** `Ping: 73 ms | Snapshots: 16.9 Hz | Error pred: 0.000 (pico 0.000) st | Vis == Auth`.
  - **Bad Connection 3G (`150/180 ms` latencia, `70/90 ms` jitter, `0.5%/0.5%` pérdida):** `Ping: 390 ms | Snapshots: 16.0 Hz | Error pred: 0.000 (pico 0.000) st | Vis == Auth`.
  - **Interpolador Hermite (`InterpoladorRemoto.luau`):** verificado en pruebas unitarias de Studio (`RetrasoInterpolacion = 110 ms`, extrapolación acotada a `150 ms` con paso a `Hold` y reinicio limpio del buffer al reaparecer).
- **Prueba E — Calidad visual (`screen_capture` reales en Playtest con los 20 PNG publicados en Roblox):**
  - Capturadas y verificadas 8 imágenes reales en Studio: vista general de la placa (`345` studs, sin reflejo solar), anatomía detallada de la bacteria (doble membrana, cilios, nucleoide violeta, ribosomas y 3 flagelos `Beam`), bacteria nadando a `18.0 st/s` con `[F3]`, `NucleoATP` multicapa, Jardín de nutrientes, Bosque de biopelícula, Depósitos tóxicos y bacteria ralentizada dentro de biopelícula (`LENTO -20%`).
- **Prueba F — Perfilado de rendimiento (`SceneAnalysisService` en Playtest):**
  - **Piezas totales en `Workspace`:** `322` (`302` estáticas en `ColoniaArena` + portadores/nodos del pool).
  - **Instancias totales:** `1.006` (`3D Objects = 325`, `UI = 171`, `Particles = 14`, `Lights = 5`, `PostProcessing = 4`, `UnparentedOK = true`).
  - **Tamaño del paquete `SnapshotPvP`:** `383 bytes` JSON (~`7.5 KB/s` por cliente a `20 Hz`).
  - **FPS en Studio sin foco de ventana:** `15.0 FPS` (`66.6 ms`, límite automático de ahorro de energía de Roblox Studio en segundo plano; `TotalScriptKB = 1560.2 KB`, cero fugas de instancias).

---

## 4. Checklist Manual Multijugador (2 a 5 Clientes — Pendiente de Validación en Local Server)

> **Transparencia:** El entorno automatizado de Roblox Studio permite ejecutar pruebas de módulos en servidor/cliente y Playtest de 1 jugador, pero **no inicia ventanas múltiples de Local Server (2–5 clientes simultáneos)**. Por ello, las pruebas de la tabla siguiente deben ejecutarse manualmente desde **Roblox Studio → Test → Local Server (2 Players / 4 Players / 5 Players)**:

| Prueba | Qué comprobar en Local Server | Estado |
|---|---|---|
| **A — Dos jugadores** | Ambos entran a la misma partida, cada uno ve su bacteria y la del rival, cero avatares humanos, ambos se mueven. | Pendiente manual |
| **B — Sincronización** | Movimiento fluido e interpolado en ambos clientes, sin piezas duplicadas ni saltos bruscos, misma vida reportada. | Pendiente manual |
| **C — Combate PvP** | Auto-ataque en `85` studs, proyectiles visibles en ambos clientes, daño exacto (`-20 HP`) y suma de eliminaciones autoritativa. | Pendiente manual |
| **D — Muerte y respawn** | Al llegar a `0 HP`, deja de atacar, desaparecen sus proyectiles, reaparece a los `3 s` lejos del rival y es inmune `2 s`. | Pendiente manual |
| **E — Objetivos del mapa** | Disputa real del `NucleoATP` (se congela con 2 rivales), buff visible en el ganador, reservorio desaparece para ambos al recogerlo. | Pendiente manual |
| **F — Cuatro + quinto jugador** | 4 jugadores combaten simultáneamente; un 5.º jugador que entra en `Running` queda en modo espectador hasta la siguiente ronda. | Pendiente manual |
| **G — Desconexiones en vivo** | Cerrar un cliente en `Waiting`, `Countdown`, `Running` y recién muerto: limpieza inmediata y victoria por abandono si queda 1. | Pendiente manual |
