# Pruebas, Validación Técnica y Checklist Multijugador — Colonia: Mutación

> **Alcance:** Registro transparente de todas las validaciones estáticas, pruebas automatizadas en Roblox Studio, Playtest en vivo e inspecciones visuales ejecutadas en la rama `feature/pvp-authoritative-core`, junto con el checklist manual de pruebas multijugador con 2 a 5 clientes.

---

## 1. Validación Estática y Compilación (Ejecutada y Aprobada)

Todas las herramientas del flujo Rojo/Luau se ejecutaron contra la rama actual:

| Herramienta | Comando | Resultado |
|---|---|---|
| **StyLua** (formato) | `stylua --check src/shared/PvPConfig.luau src/server src/client` | **Aprobado** (`exit 0`, sin diferencias). *(No se formatea `Config.luau`/`Assets.luau`/`Sonido.luau` heredados para mantener limpio el diff).* |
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

## 3. Playtest en Vivo e Inspección Visual en Studio (Ejecutada)

- **Playtest solo (`start_stop_play`):** Verificado con telemetría en ejecución:
  `HUD=true | Arena=true | PvPParts=4 | CamY=95.0`
  - Confirma que en `Waiting` con 1 jugador aparece la bacteria local de práctica, la cámara desciende suavemente a `95` studs y el jugador puede desplazarse libremente por la arena, probar biopelícula/tóxico/nutrientes y visualizar el HUD completo sin errores en consola.
- **Inspección visual (`screen_capture`):** Se capturaron y revisaron 4 tomas reales del escenario generado (vista general cenital de la placa completa, vista a altura de combate `95` studs, detalle del Núcleo ATP + sectores y HUD con leyenda).
- **Corrección de errores de Studio verificada:**
  - `DataStoreService` protegido cuando `game.GameId == 0` (sin excepciones al probar lugares locales no publicados).
  - `Chat.LoadDefaultChat = false` y `TextChatService` configurados en `default.project.json` (elimina el error heredado `ChatMain:970: GetCore: PlayerBlockedEvent has not been registered by the CoreScripts`).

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
