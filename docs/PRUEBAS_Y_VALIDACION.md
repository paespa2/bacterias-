# Pruebas, Validación Técnica y Checklist Multijugador — Colonia: Mutación

> **Alcance:** Registro transparente de todas las validaciones estáticas, pruebas automatizadas en Roblox Studio, Playtest en vivo e inspecciones visuales ejecutadas en las ramas `feature/pvp-authoritative-core` y `polish/pvp-motion-visual-quality`, junto con el checklist manual de pruebas multijugador en `Local Server` con 2 a 5 clientes.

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
  - Verificados `929`+ pasos secuenciados (`Err: 0.000 st | p95: 0.000 st`) recorriendo la arena hasta `R = 188.4`, pasando por `NucleoATP`, `Biopelicula` y `ZonaToxica` (`Anim: Toxic`, indicador HUD `☣️ DAÑO TÓXICO`).
  - Velocidad crucero normal: **`18.0 st/s`**; transición exacta en biopelícula: **`14.4 st/s`** (`-20%`).
- **Prueba B — Cadencia real de servidor y pruebas de sincronización en Studio (`Edit`):**
  - **Cadencia real `PartidaPvP.avanzarTiempo` (10.000 s en `Running` con jitter de `dt`):** **`200` pasos / `200` snapshots = `20.00 Hz` exactos** (`recortado = 0.000 s`). Con tirones severos inducidos (`0.14 s` y `0.32 s` a lo largo de `15.310 s`): `302` snapshots = `19.73 Hz`, `avgInt = 50.80 ms`, `recortado = 0.070 s`.
  - **`InterpoladorRemoto` con reloj `Workspace:GetServerTimeNow()`:**
    - `LAN` (`22 ms` unidireccional, `±5 ms` jitter): `buf=3`, `retraso=101.0 ms`, `Hermite=98.3%`, `Extrap=0.0%`, `rechazadas=0`.
    - `JITTER_LOSS_OOO` (`90 ms` unidireccional / ~180 ms RTT, `±35 ms` jitter, pérdida `1/8`, duplicado, paquete antiguo, inversión brusca, respawn `rg 1→2`): `buf=3`, `retraso=250.0 ms`, `Hermite=93.9%`, `Lineal=1.5%`, `Extrap=0.5%` (`maxExtrap=30.0 ms`), `rechazadas=3`, `reinicios=3`.
    - `CORTE_EXTRAP_HOLD` (pausa de paquetes de `350 ms`): `retraso=128.3 ms`, `Hermite=88.9%`, `Lineal=2.7%`, `Extrap=2.4%` (`maxExtrap=125.0 ms` exacto), `Hold=4.1%`.
  - **`PrediccionLocal` (biopelícula, cambios de dirección, stalls `0.25 s` / `0.60 s` y respawn `rg 1→2`):** `seq=63/conf=63 (0 pend)`, `errP95=0.000 st`, `errPico=0.000 st`, `stalls=2`.
- **Prueba C — Simulador de red en Playtest (`settings().Network.IncomingReplicationLag`, restablecido a `0` al finalizar):**
  - **LAN (`0 ms` lag añadido):** `Ping RTT: 1–13 ms | Snap: 20.0 Hz (400–412 B) | Int: 49.9–50.2 ms | Jitter: 0.4–0.9 ms | Err p95: 0.000 st`.
  - **Latencia media (`0.025 s`, ~50 ms RTT):** `Snap: 19.9 Hz (423 B) | Int: 49.7 ms | Jitter: 1.6 ms | Edad: 96 ms | Err p95: 0.005 st (Pico: 0.900 st transitorio)`.
  - **Latencia alta (`0.090 s`, ~180 ms RTT):** `Snap: 20.0 Hz (430 B) | Int: 49.8 ms | Jitter: 1.8 ms | Edad: 148 ms | Err p95: 0.000 st (Pico: 0.008 st)`.
- **Prueba D — Precarga real de assets y audio (`ContentProvider:PreloadAsync`):**
  - **20/20 PNG PvP cargados sin fallos** (`76.7 ms` en `Edit`; `Assets: 20/20 OK` confirmado en vivo en `[F3]`), incluyendo los spritesheets regenerados `129136547590782` y `107239859150090` (`256×256` por cuadro en Roblox CDN).
  - **12/12 SFX únicos cargados sin fallos** (`363.9 ms` en `Edit`).
- **Prueba E — Calidad visual (`screen_capture` reales en Playtest) y Benchmarks con ventana enfocada (`RobloxStudioBeta` en primer plano):**
  - Verificadas visualmente 5 capturas definitivas: reposo `[F3]` (`Idle`), desplazamiento con estela y 3 flagelos detrás (`Moving`), captura/proximidad a `NucleoATP`, zona tóxica (`☣️ DAÑO TÓXICO`) y muestra visual controlada de los 4 tintes cromáticos + proyectiles modernos (limpiada tras capturar).
  - **FPS en primer plano por perfil de calidad (1660×586):**
    - **`Alto`:** `Prom 58–60 FPS` (actual `51–62 FPS`, mín `32–56 FPS`, `16.4–17.6 ms`), `Snap: 20.0–20.4 Hz`.
    - **`Medio`:** `Prom 57 FPS` (mín `36 FPS`, `17.6±2.7 ms`), `Snap: 19.9 Hz`.
    - **`Bajo`:** `Prom 56 FPS` (mín `38 FPS`, `17.8±2.1 ms`), `Snap: 20.0 Hz`.
- **Prueba F — Consola (`get_console_output`):** `[Colonia: Mutación] Servidor PvP autoritativo listo.`, cero errores de scripts del juego (únicamente el fallback esperado de `DataStoreService 502` en Studio sin API habilitada).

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
