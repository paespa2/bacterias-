# Documentación Modular — Colonia: Mutación

Índice central de la documentación técnica del juego en la rama `feature/pvp-authoritative-core`. Cada documento cubre un subsistema específico con parámetros exactos centralizados en `src/shared/PvPConfig.luau`.

## Índice de módulos documentales

| Documento | Contenido |
|---|---|
| [ARQUITECTURA.md](ARQUITECTURA.md) | Mapeo de Rojo (`default.project.json`), árbol de carpetas (`shared/`, `server/`, `client/`) y flujo general de datos |
| [PVP_SERVIDOR.md](PVP_SERVIDOR.md) | Ciclo de partida (`Waiting`/`Countdown`/`Running`/`Finished`), práctica solitaria, movimiento a `20 Hz`, combate, seguridad y `DataStore` |
| [RED_Y_SINCRONIZACION.md](RED_Y_SINCRONIZACION.md) | Contratos exactos de `EntradaPvP`, `EstadoPvP` y `SnapshotPvP`, frecuencias, interpolación y predicción visual |
| [MAPA_Y_MECANICAS.md](MAPA_Y_MECANICAS.md) | Escenario bioluminiscente `Workspace.ColoniaArena`, 4 sectores, `NucleoATP`, 4 reservorios, 2 biopelículas y 2 zonas tóxicas |
| [CLIENTE_Y_HUD.md](CLIENTE_Y_HUD.md) | Bootstrap cliente, entrada PC/móvil, pooling, ocultación de avatares, cámara dual `340/95`, auras y HUD |
| [PRUEBAS_Y_VALIDACION.md](PRUEBAS_Y_VALIDACION.md) | Resultados de `StyLua`, `Selene`, `Rojo`, pruebas automatizadas en Studio, capturas visuales y checklist manual multicliente |
| [BALANCE.md](BALANCE.md) | Notas históricas de balance del prototipo PvE legado (incluye corrección Leucocito `24 → 27`) |
| [ARTE_SPRITES.md](ARTE_SPRITES.md) | Guía de arte y sprites para `src/shared/Assets.luau` |

---

## Resumen cronológico de cambios en `feature/pvp-authoritative-core`

1. **Núcleo PvP autoritativo (`374cd6a`, `ce93462`, `af827d7`, `080625b`, `dc8462e`):**
   - Creación de `PvPConfig.luau`, `PartidaPvP`, `SimulacionPvP`, `MovimientoPvP`, `CombatePvP` y cliente PvP.
   - Cierre de la vulnerabilidad de recompensas PvE reportadas por el cliente (`RunIniciada`/`RunTerminada`) preservando `DataStore("Bacterias_v1")`.
2. **Estabilidad en Roblox Studio (`a91ad5e`, `630c039`):**
   - Protección `game.GameId ~= 0` en `GetDataStore` para evitar excepciones al probar `.rbxl` locales sin publicar.
   - Configuración de `TextChatService` y `Chat.LoadDefaultChat = false` en `default.project.json` para eliminar `ChatMain:970`.
3. **Arquitectura modular (`49fe483`, `afd5610`, `0c18559`):**
   - `Servidor.server.luau` reducido a `19` líneas delegando en `Servicios/RemotosPvP`, `MundoArena`, `DatosJugador` y `PartidaPvP`.
   - `Cliente.client.luau` reducido a `15` líneas delegando en `PvP/*` y `Modulos/*` (`PoolPiezas`, `OcultarAvatares`, `LegadoPvE`).
4. **Escenario microscópico y cámara dual (`1fcc978`, `33b211c`, `30ec9c2`):**
   - Construcción idempotente y determinista de `Workspace.ColoniaArena` con cámara cenital dual (`340` vista general / `95` combate).
5. **Rediseño bioluminiscente y mecánicas ambientales (`93a8a7d`, `823d669`, `0b6a03a`, `2f3bedb`):**
   - Sustitución de los 4 círculos pastel por agar oscuro bioluminiscente y 4 sectores diferenciados (`280` piezas estáticas).
   - `InteraccionMapaPvP.luau` + `GeneradorObjetivos.luau` + `RenderizadorMapaPvP.luau`: `NucleoATP`, 4 reservorios de nutrientes, 2 zonas de biopelícula, 2 depósitos tóxicos y práctica solitaria en `Waiting`.
6. **Modernización visual, arte publicado, cinemática 20 Hz y predicción/Hermite:**
   - `CinematicaPvP.luau` compartida con aceleración/desaceleración, protocolo `(seq, dx, dz)` a `20 Hz`, snapshots a `20 Hz` con `st, vx, vz, seq`, `PrediccionLocal.luau` (reconciliación suave) e `InterpoladorRemoto.luau` (Hermite cúbico a `110 ms` + extrapolación `150 ms`).
   - Paquete de 20 PNG RGBA (`assets/` + `tools/generate_assets.ps1`) publicados en Roblox y enlazados en `Assets.PvP` (`assets/MANIFEST.json`, `assets/SUBIDA_CREATOR_HUB.md`).
   - Anatomía bacteriana viva con doble membrana, nucleoide, ribosomas, 3 flagelos `Beam` y estela `Trail`, proyectiles modernos, `EfectosVisualesPvP.luau` con pooling, `CamaraPvP.luau` con resorte críticamente amortiguado, iluminación de campo oscuro (`ColoniaColor` + `ColoniaBloom`), perfiles `Bajo/Medio/Alto` (`[G]`) y panel de diagnóstico `[F3]` (`PanelDiagnosticoPvP.luau`).
