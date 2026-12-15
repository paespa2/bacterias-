# Mapa Microscópico y Mecánicas Ambientales — Colonia: Mutación

> **Alcance:** Arquitectura de generación determinista del escenario `Workspace.ColoniaArena` (11 subcarpetas, 302 piezas estáticas texturizadas con `Assets.PvP.Mapa`), iluminación microscópica de campo oscuro, diseño espacial de los 4 sectores y lógica autoritativa en servidor de `NucleoATP`, Reservorios de Nutrientes, Zonas de Biopelícula y Depósitos Tóxicos.

---

## 1. Arquitectura de Generación del Escenario

La construcción de la placa de Petri es **100% del lado del servidor**, **determinista** (mediante semillas fijas en `Random.new`) e **idempotente** (`MundoArena.iniciar()` reutiliza la carpeta si ya existe; `MundoArena.reconstruir()` limpia y regenera sin dejar piezas huérfanas).

```text
src/server/Servicios/
├── MundoArena.luau             # Orquestador: limpia/crea Workspace.ColoniaArena y llama a los 4 generadores
├── GeneradorSuperficie.luau    # Base de agar, borde de Petri bioluminiscente, anillos, sectores orgánicos y spawns
├── GeneradorObjetivos.luau     # Núcleo ATP central, 4 reservorios recogibles, 2 biopelículas y 2 depósitos tóxicos
├── GeneradorColonias.luau      # Colonias ambientales (cocos, bacilos, espirales y biopelículas)
├── GeneradorDecoracion.luau    # Filamentos extracelulares, microburbujas, nutrientes ambientales y fondo exterior
└── InteraccionMapaPvP.luau     # Simulación autoritativa a 20 Hz de todas las mecánicas ambientales
```

### Reglas Técnicas de Rendimiento, Texturas e Iluminación
Todas las **302 piezas estáticas** generadas en `Workspace.ColoniaArena` cumplen estrictamente:
- `Anchored = true`, `CanCollide = false`, `CanTouch = false`, `CanQuery = false`, `CastShadow = false`.
- **Texturas microscópicas publicadas (`Assets.PvP.Mapa`):** `agar_base.png` y `agar_noise.png` en mosaico sobre `PlacaAgar`, `biofilm_texture.png` + red de filamentos `Beam` en los lóbulos de biopelícula, `toxic_texture.png` + emisores de vapor/burbujas en los depósitos tóxicos y `nutrient_texture.png` en el `NucleoATP` (con 4 nodos orbitando y `PointLight` local) y en los 4 reservorios.
- **Iluminación de campo oscuro (`MundoArena.luau`):** `Lighting.ClockTime = 0`, `Brightness = 1.6`, `EnvironmentSpecularScale = 0`, `EnvironmentDiffuseScale = 0`, `ColoniaColor` (`ColorCorrectionEffect`) y `ColoniaBloom` (`BloomEffect` controlado por perfil de calidad) para eliminar reflejos solares y resaltar bacterias y proyectiles.
- Altura estrictamente por debajo del plano de bacterias y proyectiles para evitar oclusión visual desde la cámara cenital.
- Ningún `Script` o `LocalScript` por pieza: toda la animación visual se centraliza en `src/client/PvP/RenderizadorMapaPvP.luau` y toda la lógica en `InteraccionMapaPvP.luau`.

### Jerarquía en `Workspace`

```text
Workspace
└── ColoniaArena (302 piezas estáticas)
    ├── Base                 # Disco de agar profundo, variaciones orgánicas y fondo oscuro 3000x3000
    ├── Borde                # Anillo exterior oscuro + borde interno translúcido/turquesa (radio visual = 190)
    ├── Superficie           # Capas de textura orgánica y manchas irregulares por sector
    ├── Patrones             # Anillos concéntricos sutiles y marcas celulares
    ├── ColoniasBacterianas  # Morfologías ambientales: cocos, bacilos, espirales y placas de biofilm
    ├── Filamentos           # Redes de fibras extracelulares curvas y translúcidas
    ├── Nutrientes           # Micropartículas, cristales y vesículas decorativas
    ├── Microburbujas        # Burbujas translúcidas de vidrio/neón
    ├── Ambientacion         # Puntos luminosos exteriores y contraste del microscopio
    ├── MarcadoresSpawn      # 4 anillos sutiles en (60,0), (0,60), (-60,0), (0,-60)
    └── Objetivos            # Piezas nombradas que anima el cliente: NucleoATP, Reservorio_1..4, Biopelicula_1..2, ZonaToxica_1..2
```

---

## 2. Diseño Espacial y Sectores

La arena conserva el radio jugable de **190 studs** sobre el plano `X-Z` y organiza el campo de batalla alrededor de un **núcleo central** despejado (`(0, 0)`) y **cuatro sectores periféricos** sin barreras físicas, manteniendo rutas abiertas desde los 4 spawns cardinales (`radio = 60 studs`):

| Sector | Cuadrante | Identidad Visual | Función Táctica |
|---|---|---|---|
| **Centro** | `(0, 0)` | Membrana multicapa luminosa, anillo de captura (`r = 16`) y barra de progreso | Aloja el objetivo principal **`NucleoATP`** (+20% cadencia por 8 s). |
| **Región A — Jardín de Nutrientes** | Noreste (`+X, -Z`) | Acumulaciones luminosas, vesículas y cristales orgánicos | Aloja los **Reservorios #1 y #2** (`+20 HP` cada uno). |
| **Región B — Bosque de Biopelícula** | Noroeste (`-X, -Z`) y periferia oeste | Redes de filamentos, capas gelatinosas turquesa/verde oscuro | Aloja las **2 Zonas de Biopelícula** (`-20%` velocidad). |
| **Región C — Depósitos Tóxicos** | Sureste (`+X, +Z`) | Acumulaciones morado oscuro/rojizo, burbujas y bordes de advertencia | Aloja los **2 Depósitos Tóxicos** (`4 DPS` tras `0.75 s`). |
| **Región D — Colonia Bacteriana** | Suroeste (`-X, +Z`) | Agrupaciones grandes de cocos, bacilos y formaciones celulares | Aloja los **Reservorios #3 y #4** y ofrece rutas amplias de combate. |

### Simetría de Spawns y Recursos
- **Spawns iniciales (`RadioSpawnInicial = 60`):** `(60, 0)`, `(0, 60)`, `(-60, 0)`, `(0, -60)`. Ninguno cae sobre un recurso ni dentro de un peligro ambiental.
- **Reservorios de nutrientes:** Ubicados en `(102, -52)`, `(52, -102)`, `(-102, 52)` y `(-52, 102)`. Cada uno está a **66.8 studs** de los spawns cardinales adyacentes, garantizando igualdad de distancia y oportunidades.

---

## 3. Mecánicas Ambientales Autoritativas (`InteraccionMapaPvP.luau`)

Todas las mecánicas del mapa se actualizan **dentro del paso fijo de 20 Hz** de `SimulacionPvP.luau` usando el reloj del servidor (`tiempoSim`). El cliente **nunca** reporta recolecciones, capturas ni daño ambiental. Todos los parámetros provienen de `PvPConfig.Mapa`.

### 3.1. Núcleo Central de Nutrientes (`NucleoATP`)

| Parámetro (`PvPConfig.Mapa.NucleoATP`) | Valor |
|---|---|
| Posición | `(0, 0)` |
| `RadioCaptura` | `16` studs |
| `TiempoCaptura` | `3.0` s |
| `VelocidadDecaimiento` | `1.5` (decaimiento progresivo cuando queda vacío) |
| `TiempoReutilizacion` | `20.0` s |
| `DuracionBuff` | `8.0` s |
| `MultiplicadorCadencia` | `1.2` (+20% velocidad de ataque) |

**Reglas de estado:**
1. **`Neutral`:** Disponible para captura.
2. **`Capturando`:** Un único jugador vivo permanece a `<= 16` studs de `(0, 0)`. Su progreso avanza hasta `3.0 s`. Si otro jugador distinto toma el control en solitario, el progreso se reinicia para el nuevo capturador.
3. **`Disputado`:** Dos o más jugadores vivos están simultáneamente dentro del radio de `16` studs. El progreso se congela hasta que quede uno solo.
4. **`Enfriamiento`:** Al completar la captura, el jugador recibe el buff temporal (`8.0 s`, `+20%` cadencia en `CombatePvP.luau`, no acumulable indefinidamente) y el núcleo entra en enfriamiento durante `20.0 s`.
5. **Seguridad y alcance:** Solo aplica ventaja táctica dentro de la ronda; no otorga ADN permanente ni altera el criterio de victoria (eliminaciones). Si el poseedor del buff muere o se desconecta, el estado se limpia correctamente.

### 3.2. Reservorios de Nutrientes (Recursos Recogibles)

| Parámetro (`PvPConfig.Mapa.Reservorios`) | Valor |
|---|---|
| Cantidad | `4` nodos (`#1`..`#4`) |
| Coordenadas `(X, Z)` | `(102, -52)`, `(52, -102)`, `(-102, 52)`, `(-52, 102)` |
| `RadioRecoleccion` | `5.5` studs (distancia X-Z en servidor, sin `Touched`) |
| `Curacion` | `+20` HP (tope en `VidaInicial = 100`) |
| `TiempoReaparicion` | `18.0` s |

**Reglas:**
- Solo un participante **vivo** y con **`vida < vidaMax`** puede consumir un reservorio disponible. Si tiene la vida llena (`100/100`), el nodo permanece intacto.
- Al consumirse, el servidor suma `math.min(vida + 20, vidaMax)`, marca el nodo como agotado por `18.0 s` y propaga su estado en `SnapshotPvP.mapa.reservorios`.

### 3.3. Zonas de Biopelícula (Ralentización)

| Parámetro (`PvPConfig.Mapa.Biopelicula`) | Valor |
|---|---|
| `MultiplicadorVelocidad` | `0.8` (`-20%` velocidad en `MovimientoPvP.luau`) |
| Zona 1 (`BosqueBiopelicula`, NW) | Lóbulos: `(-94, -94, r=27)`, `(-118, -74, r=20)`, `(-74, -118, r=20)` |
| Zona 2 (`PeriferiaOeste`, W) | Lóbulos: `(-136, -12, r=22)`, `(-128, 16, r=18)` |

**Reglas:**
- Las áreas se evalúan como **unión booleana de lóbulos circulares** en el plano `X-Z`: estar en el solapamiento de dos lóbulos **nunca acumula** la penalización.
- El efecto `enBiopelicula = true` aplica el factor `0.8` inmediatamente al entrar y desaparece en el mismo tick al salir.

### 3.4. Depósitos Tóxicos (Daño Ambiental)

| Parámetro (`PvPConfig.Mapa.ZonasToxicas`) | Valor |
|---|---|
| `RetrasoActivacion` | `0.75` s dentro del depósito antes de recibir daño |
| `DanoPorSegundo` | `4.0` HP/s |
| Depósito 1 (SE superior) | Lóbulos: `(106, 58, r=21)`, `(122, 44, r=15)` |
| Depósito 2 (SE inferior) | Lóbulos: `(58, 106, r=21)`, `(44, 122, r=15)` |

**Reglas:**
- Unión booleana de lóbulos: no duplica daño si se pisan varios lóbulos.
- Al entrar, se incrementa un acumulador de permanencia (`tiempoEnToxico`). Al superar `0.75 s`, se aplica `4.0 * dt` de daño autoritativo en cada paso fijo (sin saltos ni daño múltiple por frame).
- Al salir del área o al morir la bacteria, el acumulador se reinicia a `0` y el daño se detiene de inmediato.
- Si una bacteria muere por daño tóxico, se registra la muerte ambiental sin otorgar eliminación falsa a ningún jugador.

---

## 4. Ciclo de Reinicio entre Rondas

Al iniciar cada ronda (`PartidaPvP` → `Countdown` / `Running`) o al finalizarla (`Finished`), `InteraccionMapaPvP.reiniciar()` restablece:
- `NucleoATP` a estado `Neutral` (`progreso = 0`, `enfriamiento = 0`).
- Los 4 reservorios a `disponible = true`.
- Todos los buffs de ATP, banderas de biopelícula y temporizadores tóxicos de los participantes.
