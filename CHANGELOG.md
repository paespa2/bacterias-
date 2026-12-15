# CHANGELOG

## 2026-12-15 — Pulido de sincronización temporal, spritesheets animados, cámara, audio y telemetría (`polish/pvp-motion-visual-quality`)

- **Sincronización temporal y cadencia real a 20.00 Hz (`PvPConfig.luau`, `SimulacionPvP.luau`, `PartidaPvP.luau`, `MovimientoPvP.luau`, `CombatePvP.luau`, `InterpoladorRemoto.luau`):**
  - Añadido `ts = Workspace:GetServerTimeNow()` e índice de generación de respawn `rg` en cada `SnapshotPvP`; acumulador de snapshots con resto en `PartidaPvP.avanzarTiempo` que corrige la deriva de `16.4–17.8 Hz` a **`20.00 Hz` reales** (con registro de `pasosTotales`, `snapshotsEnviados` y `tiempoRecortado`).
  - `InterpoladorRemoto.luau` sincronizado con `Workspace:GetServerTimeNow()`, retraso adaptativo suavizado de **`80–250 ms`** (inicial `120 ms`) con `edadLlegadaMedia`, inserción cronológica con rechazo de duplicados/antiguos, **Hermite con respaldo Lineal automático**, extrapolación acotada a **`125 ms` → `Hold`** y reinicio de buffer en `rg`.
- **Predicción local y reconciliación (`EntradaPvP.luau`, `PrediccionLocal.luau`, `ControladorPvP.luau`):**
  - `EntradaPvP.emitirPaso` devuelve `(seq, dirUsadaX, dirUsadaZ)` para acoplar el límite de frecuencia sin desincronizar `PrediccionLocal`. Añadido manejo controlado de *stalls* (`dt > 0.20 s` / `> 0.50 s`), cálculo de `errorP95` sobre 120 muestras y separación del offset visual acotado.
- **Spritesheets animados sin sangrado y 10 estados visuales (`tools/generate_assets.ps1`, `Assets.luau`, `RenderizadorPvP.luau`, `EfectosVisualesPvP.luau`, `CamaraPvP.luau`):**
  - Regenerados `bacteria_player_idle.png` (`129136547590782`) y `bacteria_player_move.png` (`107239859150090`) con `SetClip` por celda (`SeamAlphaSum = 0`) y sombreado acromático neutro para tinte cromático; ajustado `TamanoCuadro = 256` por reescalado CDN (`2048×512 → 1024×256`), `ROTACION_BASE_SPRITE = 0`, reproductor `Idle (6 FPS)` / `Move (12 FPS)` y máquina visual de 10 estados.
  - `CamaraPvP.luau` incorpora desplazamiento `camZ + 0.02` para eliminar la singularidad cenital de `BillboardGui` y transición anticipada amortiguada; `GeneradorSuperficie.luau` y `RenderizadorMapaPvP.luau` añaden gradientes regionales, pulso de proximidad tóxica, animación de gel y escalado por calidad.
- **Telemetría `[F3]` ampliada y audio completo (`PanelDiagnosticoPvP.luau`, `Assets.luau`, `tools/generate_audio.ps1`, `assets/audio/`):**
  - Nuevo panel `[F3]` en 4 bloques (Rendimiento + `Assets 20/20 OK`, Red + `Snap Hz`/`Bytes`, Predicción + `errP95`/`stalls`, Interpolador remoto + `%Hermite/%Lineal/%Extrap/%Hold`). Verificados **12/12 SFX únicos** por `PreloadAsync` y añadidos 11 `.wav` originales en `assets/audio/`.
- **Validación real en Roblox Studio (`Edit` y Playtest enfocado):** `20/20 PNG` y `12/12 SFX` OK, `20.00 Hz` estables, `Prom 56–60 FPS` en `Bajo/Medio/Alto` y pruebas LAN / `180 ms` + jitter + pérdida + corte `350 ms`.

## 2026-12-14 — Modernización visual, paquete de arte publicado, cinemática 20 Hz, predicción/reconciliación e interpolación Hermite (`feature/pvp-authoritative-core`)

- **Cinemática 20 Hz, protocolo secuenciado, predicción local e interpolación Hermite:**
  - `src/shared/CinematicaPvP.luau` y `PvPConfig.Movimiento`: física determinista compartida servidor/cliente (`VelocidadMaxima = 18`, `Aceleracion = 115`, `Desaceleracion = 145`, `AceleracionGiro = 195`, `FriccionLateral = 12`, deslizamiento tangencial en el borde circular y penalización exacta `-20%` en `Biopelicula`).
  - Red a `20 Hz` (`FrecuenciaEntradaMax = 20`, `FrecuenciaSimulacion = 20`, `FrecuenciaSnapshot = 20`, `MaxEntradasPorSegundo = 35`, `TimeoutEntrada = 0.30`): `EntradaPvP` envía `(seq, dx, dz)` y el servidor valida monotonía de secuencia, magnitud, finitud y tasa, devolviendo `st`, `vx`, `vz` y `seq` confirmado en `SnapshotPvP`.
  - `PrediccionLocal.luau`: buffer de comandos no confirmados, reconciliación contra el servidor con re-simulación y amortiguación exponencial de correcciones (`SuavizadoErrorVisual = 18`, snap solo `> 14` studs).
  - `InterpoladorRemoto.luau`: buffer temporal por jugador remoto con interpolación cúbica de **Hermite** (`RetrasoInterpolacion = 0.11 s`), extrapolación lineal acotada (`MaxExtrapolacion = 0.15 s`) y reinicio automático del buffer al detectar reaparición.
- **Paquete de arte real generado y publicado en Roblox (`assets/`, `tools/generate_assets.ps1`, `Assets.PvP`):**
  - Generados 20 sprites y texturas PNG RGBA (`assets/bacteria/*`, `assets/map/*`, `assets/effects/*`, `assets/ui/icons/*`) y publicados directamente en Roblox Asset Server con `rbxassetid://` reales verificados en `assets/MANIFEST.json`, `assets/SUBIDA_CREATOR_HUB.md` y `src/shared/Assets.luau`.
- **Anatomía bacteriana animada, VFX con pooling y cámara Spring (`RenderizadorPvP.luau`, `EfectosVisualesPvP.luau`, `CamaraPvP.luau`):**
  - Bacterias multicapa con doble membrana y cilios, citoplasma oscuro con gradiente, nucleoide violeta enrollado con inercia, 7 ribosomas en deriva, 3 flagelos dinámicos sinusoidales (`Beam`), estela orgánica (`Trail`), deformación hidrodinámica y estados visuales (daño, protección, buff ATP con nodos orbitando, hilos de biopelícula, pulso tóxico, lisis celular al morir y génesis al reaparecer).
  - Proyectiles con núcleo brillante, halo `ProjectileGlow`, `Trail` direccional y estallido de impacto desde el pool `EfectosVisualesPvP` (`BacteriasVfxLocal`).
  - `CamaraPvP.luau`: resorte críticamente amortiguado analítico para posición (`OmegaPosicion = 7.8`), zoom (`OmegaZoom = 4.4`, `340 ↔ 95` studs) y anticipación por velocidad (`FactorAnticipacion = 0.34`, `MaxAnticipacion = 6.5`, `ZonaMuerta = 0.32`).
- **Modernización visual del mapa, perfiles de calidad y panel `[F3]` (`MundoArena.luau`, `Generador*.luau`, `InterfazPvP.luau`, `PanelDiagnosticoPvP.luau`):**
  - Iluminación de campo oscuro microscópico (`ClockTime = 0`, `EnvironmentSpecularScale = 0`, `ColoniaColor` + `ColoniaBloom`), placa de agar texturizada (`agar_base.png` + `agar_noise.png`), biopelícula con textura celular y redes `Beam`, depósitos tóxicos celulares con burbujeo, reservorios y `NucleoATP` multicapa con 4 nodos orbitando (`302` piezas estáticas no colisionables).
  - Selector de calidad `Bajo / Medio / Alto` con tecla `[G]` o botón del HUD, iconos PNG publicados en la leyenda y panel de telemetría `[F3]` (`FPS`, `Hz`, edad de snapshot, ping estimado, secuencias local/confirmada, error de predicción, velocidad y VFX activos).

## 2026-12-14 — Rediseño bioluminiscente del mapa y mecánicas ambientales autoritativas (`feature/pvp-authoritative-core`)

- **Rediseño visual (`GeneradorSuperficie.luau`, `GeneradorObjetivos.luau`, `GeneradorColonias.luau`, `GeneradorDecoracion.luau`):**
  - Eliminados los 4 discos pastel superpuestos; sustituidos por agar oscuro bioluminiscente de alto contraste (`Workspace.ColoniaArena` con 11 subcarpetas y `280` piezas estáticas no colisionables) y 4 sectores diferenciados (Jardín de nutrientes NE, Bosque de biopelícula NW, Depósitos tóxicos SE y Colonia bacteriana SW).
- **Mecánicas ambientales autoritativas en servidor (`InteraccionMapaPvP.luau`, `PvPConfig.Mapa`, `SimulacionPvP.luau`, `MovimientoPvP.luau`, `CombatePvP.luau`):**
  - **`NucleoATP` central (`R = 16`):** captura en `3 s`, congelación en disputa, mejora temporal de `+20%` velocidad de ataque por `8 s` y enfriamiento de `20 s`.
  - **4 Reservorios de nutrientes (`R = 5.5`):** curan `+20` de vida (sin superar `100` ni consumirse a vida llena) y reaparecen a los `18 s`.
  - **2 Zonas de biopelícula multilóbulo:** reducen un `20%` la velocidad de movimiento sin acumulación.
  - **2 Depósitos tóxicos multilóbulo:** tras `0.75 s` aplican `4` de daño por segundo sin acumulación y detienen el daño al salir o morir; las reapariciones evitan zonas peligrosas.
- **Práctica solitaria en `Waiting` (`PartidaPvP.luau`, `ControladorPvP.luau`, `RenderizadorPvP.luau`):** con `1` solo jugador se genera su bacteria controlable con cámara de combate (`95` studs) para recorrer el mapa sin iniciar la ronda hasta que entre un segundo participante (momento en que la arena se reinicia limpiamente).
- **Retroalimentación visual y HUD (`RenderizadorMapaPvP.luau`, `RenderizadorPvP.luau`, `InterfazPvP.luau`):** animación del Núcleo ATP y reservorios, auras sobre las bacterias (buff dorado, biopelícula turquesa, toxina magenta), leyenda compacta del mapa y alertas breves auto-ocultables.

## 2026-12-14 — Primer mapa microscópico real (`ColoniaArena`) y cámara dual (`feature/pvp-authoritative-core`)

- **Escenario `Workspace.ColoniaArena` (`MundoArena.luau`, `GeneradorSuperficie.luau`, `GeneradorColonias.luau`, `GeneradorDecoracion.luau`):**
  - Construcción idempotente y determinista (semillas fijas `Random.new`) organizada en las 10 subcarpetas (`Base`, `Borde`, `Superficie`, `Patrones`, `ColoniasBacterianas`, `Filamentos`, `Nutrientes`, `Microburbujas`, `Ambientacion`, `MarcadoresSpawn`), `200` piezas estáticas (`Anchored = true`, `CanCollide/CanTouch/CanQuery = false`, `CastShadow = false`).
  - Placa de Petri (`388` studs jugables, borde exterior `410` studs, anillo límite cian en `R = 190`, marcas de calibración, anillos y manchas orgánicas de agar) sobre fondo azul oscuro con halo y partículas exteriores.
  - 4 regiones ambientales diferenciadas en cuadrantes (Bacilos, Biofilm, Nutrientes/Espirales y Cocos) con zonas despejadas alrededor de los marcadores de spawn iniciales (`±60, 0` y `0, ±60`).
- **Cámara cenital dual (`PvPConfig.luau`, `ControladorPvP.luau`, `RenderizadorPvP.luau`):**
  - Vista general a `340` studs durante `Waiting`, `Countdown` y `Finished` para mostrar la placa completa.
  - Vista de combate a `95` studs siguiendo suavemente a la bacteria durante `Running` con transición exponencial continua.
- **Validación visual en Roblox Studio:** verificada con capturas reales (`screen_capture`) a `340` y `95` studs comprobando legibilidad de bacterias, las 4 regiones, borde y ausencia de reflejos/solapamientos.

## 2026-12-14 — Refactorización modular y estabilidad en Studio (`feature/pvp-authoritative-core`)

- **Arquitectura modular en servidor (`src/server/Servicios/`):** extraídos `RemotosPvP.luau`, `MundoArena.luau` y `DatosJugador.luau`; `Servidor.server.luau` queda como punto de entrada limpio de ~19 líneas.
- **Arquitectura modular en cliente (`src/client/PvP/` y `src/client/Modulos/`):** movidos los módulos PvP a `src/client/PvP/`, extraídos `Modulos/PoolPiezas.luau` y `Modulos/OcultarAvatares.luau`, y encapsulado el código legado en `Modulos/LegadoPvE.luau` (inactivo con `MODO_PVP = true`), dejando `Cliente.client.luau` como bootstrap de ~19 líneas.
- **Estabilidad en Studio:** `DatosJugador.luau` omite `GetDataStore` en lugares locales sin publicar (`game.GameId == 0`) y `default.project.json` configura `TextChatService` con `Chat.LoadDefaultChat = false` para eliminar la excepción heredada `ChatMain:970`.
- **Documentación:** añadida guía completa en `docs/ARQUITECTURA.md` y actualizado `README.md`.

## 2026-12-14 — Núcleo multijugador PvP autoritativo (`feature/pvp-authoritative-core`)

- **Configuración centralizada (`src/shared/PvPConfig.luau`):** única fuente de verdad para ciclo de partida (`2–4` jugadores, `5 s` cuenta regresiva, `180 s` ronda, `8 s` resultados), simulación (`20 Hz`), snapshots (`12 Hz`), entrada (`15 Hz`), arena (`190`), movimiento (`18`), vida (`100`), reaparición (`3 s`), protección (`2 s`) y combate (`20` daño, `1` disp/s, `85` studs, proyectil `75` studs/s).
- **Servidor autoritativo (`src/server/Servicios/`):**
  - `PartidaPvP.luau`: ciclo `Waiting → Countdown → Running → Finished → Waiting`, soporte para espectadores (5.º+ jugador o ingreso tardío), desconexiones limpias y victoria por abandono.
  - `SimulacionPvP.luau`: estado autoritativo en tablas Luau, snapshots compactos a `12 Hz` y clasificación ordenada.
  - `MovimientoPvP.luau`: validación estricta de direcciones (rechaza `NaN`, `Inf`, no numéricos, magnitudes excesivas y abuso de frecuencia; normaliza diagonales y detiene por inactividad).
  - `CombatePvP.luau`: disparo automático al enemigo cercano, colisión segmento-círculo para proyectiles, daño, muertes, limpieza de proyectiles al morir y reaparición con protección de `2 s`.
- **Cliente modular (`src/client/`):** `ControladorPvP.luau`, `EntradaPvP.luau` (WASD + joystick a máx. 15 Hz), `RenderizadorPvP.luau` (discos con `BulkMoveTo`, object pooling, interpolación remota, predicción visual corregida y ocultación de avatares para todos los jugadores) e `InterfazPvP.luau` (temporizador, vida, kills/muertes, cuenta regresiva, clasificación en vivo, aviso de reaparición y pantalla de ganador). `Cliente.client.luau` inicia en `MODO_PVP = true` sin ejecutar los bucles PvE legados.
- **Seguridad:** deshabilitada la concesión de ADN y actualización de récords mediante `RunIniciada`/`RunTerminada` reportados por el cliente, conservando intacto el `DataStore` (`Bacterias_v1`) y las compras permanentes.
- **Documentación:** actualizados `README.md`, `CHANGELOG.md` y corregido el daño del Leucocito en `docs/BALANCE.md` (`24` → `27` acorde a `Config.luau`).

## 2026-12-13 — Colonia: Mutación, mejoras permanentes con ADN

- Nuevo panel "🧬 MEJORAS" en el menú: Vitalidad, Agilidad, Atracción, Potencia, Aprendizaje (5 niveles cada una) y Reaparición (1 nivel, revive una vez por partida).
- Coste del nivel n+1 = Base × 1,5^n (`Config.CostoMejora`). Compra validada en el servidor (coste, nivel máximo, antirrebote) y guardada en DataStore.
- Pantalla final con botón MENÚ.
- Sin probar en Studio.

## 2026-12-13 — Colonia: Mutación, primera pasada de "sensación de juego"

- Arranque con acción inmediata: 6 fagos cerca al empezar; los enemigos aparecen a 55–70 studs (antes 78–92, tardaban ~8 s en llegar).
- Separación suave entre enemigos con rejilla espacial (ya no se apilan en una sola mancha).
- Invulnerabilidad de 0,35 s tras recibir daño (un enjambre ya no mata de golpe).
- Temblor de cámara al recibir daño y al aparecer un jefe; aviso "¡LEUCOCITO!"; destello al subir de nivel; empuje al impactar esporas.
- Balance: Fago 10→11 de velocidad; Toxina 5+3·n → 4+2,5·n de dps (era la mejor primera elección).
- Contador de depuración con F3 (enemigos, gemas, FPS).
- Sin probar en Studio: todas las cifras siguen siendo estimaciones.

## 2026-12-13 — Prototipo "Colonia: Mutación" (modo bacteria 2D)

- Nuevo lugar independiente en `bacterias/` con su proyecto `bacterias.project.json`.
  El modo zombi (`src/`, `default.project.json`) **no se modificó**.
- Bucle completo: menú → partida de 5 min → subida de nivel con 3 mutaciones → jefes → victoria/derrota → reintento.
- 9 mutaciones (4 armas, 5 pasivas), 4 enemigos (incluye jefe), ADN permanente y mejor tiempo guardados en DataStore.
- Estado: prototipo sin probar en Studio. Pendiente de balance y arte.

## 2026-12-13 — Colonia: Mutación, cepas iniciales

- 4 cepas (arma de partida): Esporulada (gratis), Ciliada 150, Tóxica 200, Mitótica 250 ADN.
- Botón "🧪 CEPAS" en el menú; comprar equipa la cepa; compra y selección validadas en servidor y guardadas en DataStore (`Cepas`, `Activa`).
- El menú muestra la cepa equipada; la partida empieza con esa arma a nivel 1 (las demás siguen saliendo en las elecciones).
- Sin probar en Studio: equilibrio entre cepas sin medir.
## 2026-12-13 — Colonia: Mutación, evoluciones y sinergias

- 4 evoluciones (arma al nivel máx. + pasiva nivel ≥1): Lluvia de Esporas (Virulencia), Sierra Ciliar (Membrana), Plaga (Regeneración), Colonia (Metabolismo). Aparecen siempre primero en la siguiente elección, con aviso, destello y color distinto.
- 4 sinergias automáticas con ambas armas a nivel ≥2: Nube abrasiva (Cilios+Toxina), Metralla ciliar (Esporas+Cilios), Células artilleras (Esporas+Mitosis), Simbiosis (Toxina+Mitosis). Aviso al activarse e icono en el HUD.
- Las aliadas de Mitosis usan ahora cadencia y perforación propias (`st.mitosis.cd/pierce`).
- Sin probar en Studio: los multiplicadores son estimaciones.
## 2026-12-13 — Colonia: Mutación, sprites y sonido (infraestructura)

- `shared/Assets.luau`: ids de sprites y sonidos, todos vacíos por ahora (sin ids = discos de colores y silencio, sin errores).
- `shared/Sonido.luau`: 12 efectos + música en bucle, 3 voces por efecto, variación de tono, límite de frecuencia, tecla M para silenciar.
- Sprites sobre los discos mediante SurfaceGui (jugador, 4 enemigos, gemas, espora, cilios, aliadas); el destello de golpe tiñe el sprite.
- Clic en todos los botones. Música solo durante la partida.
- Sin probar en Studio y sin assets reales: no se inventaron ids de audio.
## 2026-12-13 — Colonia: Mutación, validación del servidor contra trampas

- `Config.MaxKills(t)` y `Config.MaxNivel(kills, aprendizaje)`: techos físicos según el ritmo de aparición y la XP disponible (a 300 s: ~1741 kills y nivel ~53; antes 7500 kills y nivel 80).
- Un resultado que supera el techo en más de un 25% se rechaza (sin ADN ni récord) y suma una sospecha; con 3 sospechas la sesión deja de ganar ADN. Dentro del margen se recorta al techo.
- Se rechazan NaN, infinitos y valores enormes.
- El nivel máximo usa el Aprendizaje real guardado en el servidor, no lo que diga el cliente.
- Límite conocido: el servidor no simula la partida; un tramposo que juegue el tiempo real y reporte cifras dentro del techo sigue ganando. Si cambias el ritmo de aparición en el cliente, hay que actualizar `MaxKills`.
- Sin probar en Studio.
## 2026-12-13 — Colonia: Mutación, balance de cepas (simulador)

- Nuevo `bacterias/tools/sim_balance.py`: simulador sin interfaz que replica las fórmulas del juego y juega con un bot recolector que se aparta de lo que tiene encima. Uso: `python -I bacterias/tools/sim_balance.py 40 random "{\"fr\":9,\"flee\":15}"` (partidas por cepa, política, parámetros). Tarda unos minutos.
- Resultados (40 partidas por cepa, bot que esquiva a 9 studs): victorias Mitótica 85 %, Esporulada 82 %, Tóxica 65 %, Ciliada 60 %. Con esquiva corta (6 studs) las cuatro quedan en ~135-145 s de mediana. El bot huye de la cercanía, así que penaliza a Cilios y Toxina más de lo real.
- Cambio: costes Ciliada 150→120 y Tóxica 200→150 (las más débiles en el simulador cuestan menos). Potencia sin tocar.
- Hallazgo de diseño: el jugador (24) es más rápido que cualquier enemigo (5–11), así que correr en círculos es casi siempre seguro; la dificultad depende de ser rodeado.
- Sin probar en Studio: el simulador no sustituye a jugar.
## 2026-12-13 — Colonia: Mutación, velocidad del jugador 24 → 18

- Simulador (30 partidas por cepa, esquiva a 9 studs): victorias a 18 → Mitótica 87 %, Esporulada 73 %, Tóxica 57 %, Ciliada 53 % (a 24: 85 / 82 / 65 / 60 %).
- Efecto modesto: -7 a -9 puntos en tres cepas; Mitótica sin cambio apreciable (dentro del ruido). Las cepas siguen igual de cerca entre sí.
- Sin probar en Studio: 18 se siente más pesado; si resulta torpe, 20 es el siguiente valor a probar.
## 2026-12-13 — Colonia: Mutación, balance de evoluciones

- Medición (simulador, política `focus`, 30 partidas por cepa, velocidad 18): la evolución sube las victorias +33 (Esporas, 57→90 %), +23 (Cilios), +27 (Tóxica) y solo +7 (Mitosis, 70→77 %). Llega entre los 130 y 190 s; solo el 43 % de las partidas Mitóticas la alcanza.
- Ajustes: Lluvia de Esporas daño +25 %→+15 %; Plaga aura +50 %→+60 % y daño +80 %→+120 %; Colonia +2→+3 aliadas y daño +60 %→×2. Sierra Ciliar igual.
- El simulador (`tools/sim_balance.py`) lleva los mismos números. Verificación de los nuevos valores pendiente en el momento del commit.
- Posible siguiente paso: Mitosis llega poco a su evolución porque su arma sube despacio; habría que tocar su escalado, no la evolución.
## 2026-12-13 — Colonia: Mutación, escalado de Mitosis

- Problema: solo el 42 % de las partidas Mitóticas llegaba a su evolución (Mitosis al máx. + Metabolismo): el arma mata poco, recoge menos XP y sube de nivel más despacio (nivel medio 14 frente a 24 de otras cepas).
- Simulador (40 partidas, política `focus`, velocidad 18): base 42 % con evolución; A (daño 4+2·n, cadencia -0,06 s por nivel) 35 %; B (daño 4+2,5·n, cadencia -0,10 s por nivel) 62 % con evolución, 1045 kills (antes 598), 90 % de victorias.
- Aplicado B: daño por aliada 4+2,5·nivel y cadencia 1,3 s bajando 0,1 s por nivel (0,9 s a nivel 5). La sinergia Células artilleras pasa a ser un ×0,72 de la cadencia en vez de un valor fijo de 0,93 s, para no empeorar a nivel alto.
- Aviso: las victorias de la Mitótica (90 %) quedan por encima de las de las otras cepas en el simulador (con ruido de unos ±5 puntos). Conviene comparar las cuatro cepas juntas y vigilar en Studio que no domine.
## 2026-12-13 — Colonia: Mutación, daño del aura de Toxina

- Con las cuatro cepas juntas (30 partidas, política `focus`, velocidad 18) la Tóxica quedaba en 60 % de victorias frente a 77–90 % del resto: su arma base era la floja, no su evolución.
- Cambio: daño del aura 4 + 2,5·nivel → 4 + 3·nivel por segundo (+15 % a nivel 5).
- Verificación (40 partidas, solo Tóxica): 75 % de victorias, 1300 eliminaciones, evolución en el 82 % de las partidas. Queda a 2 puntos de la Ciliada y por debajo de Esporas y Mitótica.
- Vigilar en Studio: sus eliminaciones (1300) son las más altas de las cuatro.
## 2026-12-13 — Colonia: Mutación, balance de enemigos

- Medición (simulador, política `focus`, velocidad 18, 30 partidas por cepa): el Leucocito causa ~65 % del daño recibido y da el golpe final en 21 de 27 derrotas (jugador competente, esquiva a 9 studs) y en 95 de 102 (jugador flojo, esquiva a 6 studs). La mediana de muerte del jugador flojo es el segundo 135, 15 s después del primer jefe: es un muro, no una curva.
- Victorias antes del ajuste: competente 77 % (Esporulada 83, Mitótica 83, Tóxica 77, Ciliada 67), flojo 15 % (27, 17, 7, 10).
- Cambios: Leucocito daño 22→18; Cápsula velocidad 7→8; Macrófago daño 14→16. Mismos valores en `tools/sim_balance.py`.
- Verificación de los valores nuevos pendiente en el momento del commit. Riesgo: bajar el daño del jefe puede subir las victorias de ambos perfiles; el competente ya está en el borde alto (objetivo 65–75 %).
## 2026-12-13 — Colonia: Mutación, reajuste de enemigos

- Con el primer ajuste (Leucocito daño 18, Cápsula vel. 8, Macrófago daño 16) el simulador dio: competente (esquiva 9 studs) 81 % de victorias de media (Esporulada 87, Ciliada 67, Tóxica 77, Mitótica 93) y flojo (esquiva 6 studs) 20 % (23, 7, 10, 40). El competente pasaba del 75 % objetivo.
- Reajuste: Leucocito daño 18→20; Macrófago velocidad 5→5,5. Mismos valores en `tools/sim_balance.py`.
- Verificación de los valores nuevos pendiente en el momento del commit. Si el competente sigue por encima del 75 %, el siguiente paso es subir vida o velocidad del jefe.
## 2026-12-13 — Colonia: Mutación, daño del jefe 20 → 24

- Con Leucocito a 20 (y Macrófago a 5,5) el competente subió al 87 % de victorias de media (Esporulada 100, Mitótica 97, Tóxica 87, Ciliada 63), por encima del 75 % objetivo. Las medias del competente en las tres configuraciones recientes (77, 81, 87 %) caen dentro del ruido de 30 partidas por cepa (±4 puntos de media): los retoques pequeños no se distinguían.
- La única palanca con efecto consistente es el daño del Leucocito (da el golpe final en 13 de 16 derrotas). Con el primer valor (22) el competente estaba en 77 % y el flojo en 15 %; bajarlo a 18 fue un error: lo facilitó.
- Cambio: Leucocito daño 20→24. Cápsula (vel. 8) y Macrófago (daño 16, vel. 5,5) sin cambios. Mismo valor en `tools/sim_balance.py`.
- Verificación pendiente en el momento del commit (60 partidas por cepa, competente).
## 2026-12-13 — Colonia: Mutación, velocidad del jefe 7,5 → 8,5

- Con Leucocito a daño 24 (60 partidas por cepa, competente): 77 % de victorias de media (Esporulada 90, Mitótica 87, Tóxica 75, Ciliada 57), 55 derrotas de 240, 49 con golpe final del jefe. Algo por encima del 75 % objetivo.
- Cambio: Leucocito velocidad 7,5→8,5. Se eligió velocidad y no vida porque más vida alarga el combate y perjudica sobre todo a la Ciliada (ya la más débil), mientras que la velocidad afecta a todas por igual.
- Mismo valor en `tools/sim_balance.py`. Verificación pendiente en el momento del commit (60 partidas por cepa, competente).
## 2026-12-13 — Colonia: Mutación, cilios ralentizan a los jefes

- Diagnóstico (simulador, 30 partidas por cepa, política `focus`, competente): la Ciliada mata al jefe tan rápido como las demás (38 s frente a 45 de Esporas y 46 de Tóxica) pero recibe el doble de daño de él (183 frente a 92 de Esporas, 159 de Tóxica, 65 de Mitótica), porque sus cilios exigen estar cerca. Victorias 50 % (57 % en la tanda anterior de 60 partidas).
- Cambio: cada golpe de un cilio a un jefe lo ralentiza un 35 % durante 0,4 s (los cilios golpean cada 0,3 s: ralentización continua mientras hay contacto). Se evita subir el daño de los cilios porque el problema no era el daño. Descripción del nivel 1 de Cilios actualizada.
- Simulador: `elento` por enemigo y parámetro `cil_slow` (0,65 por defecto; 1 = sin ralentización).
- Verificación pendiente en el momento del commit (60 partidas por cepa). Objetivo: daño recibido del jefe de 183 a ~110 y victorias de la Ciliada cerca del 65 %.
## 2026-12-13 — Colonia: Mutación, ralentización de los cilios 35 % → 50 %

- Comparación directa (Ciliada, 80 partidas por variante, mismas semillas, competente): sin ralentización 61 % de victorias y 179 de daño recibido del jefe; al 35 % 69 % y 178; al 50 % 70 % y 154. El 35 % no reducía el daño del jefe; el 50 % lo baja un 14 %. Eliminaciones 1081 / 1199 / 1226; llegan a la evolución 68 / 78 / 82 %.
- Cambio: velocidad del jefe ×0,5 (antes ×0,65) mientras los cilios lo golpean. Valor por defecto del simulador `cil_slow` 0,65 → 0,5.
- Aviso: la diferencia de victorias entre 35 % y 50 % (1 punto) es ruido; solo el daño del jefe justifica el cambio. Entre tandas de 60 partidas el promedio de las cuatro cepas se movió ±5 puntos sin cambios de balance.
## 2026-12-13 — Colonia: Mutación, balance de sprites (escala y rendimiento)

- `Assets.Escala`: tamaño visual de cada sprite respecto a su hitbox (Fago, Gema, GemaVida, Espora y Cilio ×1,3; Jugador, Cápsula y Aliada ×1,25; Macrófago ×1,1; Leucocito ×1). Solo cambia lo dibujado: las colisiones siguen usando el radio de `Config`. Solo se aplica a partes con sprite.
- `Assets.MaxSpritesGema` (150): pasado ese número de gemas en pantalla, las nuevas se dibujan como disco de color para limitar el número de SurfaceGui.
- Valores iniciales sin probar: no hay sprites ni medición de rendimiento. Revisar en Studio con los primeros sprites (escala legible sin engañar sobre el hitbox; coste con 200+ enemigos).
## 2026-12-13 — Colonia: Mutación, balance de sonidos

- Medición (simulador, 30 partidas por cepa, competente): eventos por segundo (mediana / p95 / máx.): muerte 4 / 11 / 43, gema 4 / 12 / 64, disparo 2 / 11 / 18, impacto 6 / 38 / 89. Con los intervalos anteriores (0,04–0,06 s) casi todo habría sonado.
- Fallo corregido: el aura de Toxina llamaba a `danar` por cada enemigo y tick, y cada llamada sonaba como un impacto. `danar` tiene ahora un parámetro `silencioso` y el aura lo usa.
- Ajustes en `Assets.Sonidos` (volumen / intervalo mínimo): Disparo 0,25→0,22 / 0,06→0,12 s; Impacto 0,20→0,15 / 0,05→0,16 s; Muerte 0,30→0,25 / 0,04→0,12 s; Gema 0,25→0,20 / 0,05→0,12 s. Los sonidos raros no cambian.
- Simulador: cuenta eventos por segundo (parámetro `eventos`).
- Sin probar con audio real: no hay sonidos cargados.
## 2026-12-13 - Presupuesto global de sprites
- Assets.MaxSpritesTotal = 320 y Assets.SpritesBajaPrioridad: con 320 sprites activos, Fago/Gema/GemaVida/Espora/Cilio nuevos se dibujan como disco de color. Jugador, Capsula, Macrofago, Leucocito y Aliada nunca se recortan.
- Motivo: cada sprite es un SurfaceGui; en el peor caso (260 enemigos + 350 gemas + proyectiles) habria 600+. Sin probar en Studio: ajustar el 320 midiendo FPS con sprites reales.
- Cliente: contador spritesActivos; soltarParte limpia el sprite al devolver la parte al pool.

## 2026-12-13 - Balance de sonidos: musica baja con los efectos grandes
- Assets.Sonidos: SubirNivel, Jefe, Evolucion, Victoria y Derrota llevan BajaMusica = true. Al sonar, la musica baja a Assets.Musica.VolumenBajado (0.08) y vuelve a Volumen (0.25) en Recupera (1.5 s) con un tween.
- Motivo: los efectos importantes (volumen 0.6-0.7) competian con la musica y con el ruido continuo de combate. Valores sin probar con audio real.

## 2026-12-13 - Balance de enemigos: dano del Leucocito 24 -> 27
- Medicion previa (40 partidas/cepa, vel 18): competente (fr 9) 87.5/67.5/80/77.5 % (Esporas/Cilios/Toxina/Mitosis), media 78 %, sobre el objetivo 65-75 %. Flojo (fr 6) 30/0/0/20 %, media 12.5 %, dentro de lo esperado (<= 20 %).
- Con dano del jefe 27 (60 partidas/cepa): competente 80/63/63/82 %, media 72 %. Dentro del objetivo; el jefe sigue siendo la palanca de dificultad. Diferencia entre cepas (~18 puntos) dentro del ruido (+-6).
- Cambios: Config.Enemigos.Leucocito.Dano 24 -> 27 y el mismo valor en tools/sim_balance.py. Flojo no re-medido tras el cambio.

## 2026-12-13 - Balance de cilios: dano 4 + 1.5/nivel -> 4 + 1.8/nivel
- Con jefe 27 y vel 18, Cilios competente (fr 9, 80 partidas) 61 % frente a 63-82 % de las otras cepas (objetivo medio ~72 %). Es la cepa mas baja.
- Pruebas (solo Cilios, pendiente/nivel): 1.5 -> 61 %; 1.7 -> 66 % (120 p.); 1.8 -> 82 %; 2.0 -> 76 %; 2.5 -> 84 %; base 5 + 2.2 -> 86 %. Radio base 6 -> 7.5: 55 % (sin mejora; el bot huye de lo cercano). Ruido +-5-8 puntos.
- Elegido 1.8 (media de las pruebas 1.7-2.0 ~ 74 %). Cambios: Cliente (st.cilios.dano) y tools/sim_balance.py; nuevos parametros de prueba cil_r, cil_b, cil_k.

## 2026-12-13 - Balance de toxina: dps del aura 4 + 3/nivel -> 4 + 3.6/nivel
- Con jefe 27 y vel 18, Toxina competente (fr 9, 100 partidas) 60 % frente a ~72 % de media de las cepas.
- Pendiente/nivel (solo Toxina, 100 partidas): 3.0 -> 60 %; 3.5 -> 70 %; 4.0 -> 80 %. Efecto casi lineal; elegido 3.6 (~72 %).
- Cambios: Cliente (st.toxina.dps) y tools/sim_balance.py (tox_b por defecto 3.6).
