# Cliente, Renderizado, Cámara y HUD — Colonia: Mutación

> **Alcance:** Arquitectura modular de `src/client/`, separación limpia del modo legado PvE, entrada multiplataforma (PC + móvil), renderizado con `BulkMoveTo` y object pooling, cámara cenital dual, animación de objetivos del mapa e interfaz HUD.

---

## 1. Estructura Modular del Cliente (`src/client/`)

`Cliente.client.luau` fue reducido a un **bootstrap de 15 líneas** que selecciona el modo activo mediante `MODO_PVP = true`:

```text
src/client/
├── Cliente.client.luau          # Entrypoint (15 líneas): inicia ControladorPvP (o LegadoPvE si MODO_PVP = false)
├── PvP/
│   ├── ControladorPvP.luau      # Orquestador del cliente: escucha EstadoPvP/SnapshotPvP y coordina entrada, render y HUD
│   ├── EntradaPvP.luau          # Captura WASD/Flechas y joystick móvil (PlayerModule), normaliza y limita a <= 15 Hz
│   ├── RenderizadorPvP.luau     # Dibuja bacterias, proyectiles, auras de estado y cámara cenital dual
│   ├── RenderizadorMapaPvP.luau # Anima NucleoATP, 4 reservorios y depósitos tóxicos en Workspace.ColoniaArena
│   └── InterfazPvP.luau         # HUD microscópico, tabla de posiciones, leyenda, avisos tácticos y pantallas de estado
└── Modulos/
    ├── PoolPiezas.luau          # Object pooling genérico de BaseParts locales (evita Instance.new/Destroy por frame)
    ├── OcultarAvatares.luau     # Oculta avatares humanos de Roblox de todos los jugadores (incluidos respawns)
    └── LegadoPvE.luau           # Prototipo PvE anterior encapsulado e inactivo por defecto (cero bucles activos en PvP)
```

> **Aislamiento del modo legado:** Cuando `MODO_PVP = true`, `LegadoPvE.luau` ni siquiera se ejecuta; no existen bucles `RenderStepped` duplicados ni eventos de simulación PvE corriendo en paralelo.

---

## 2. Entrada del Jugador (`PvP/EntradaPvP.luau`)

- **PC:** Lee `UserInputService` (`W/A/S/D` y flechas direccionales).
- **Móvil / Touch:** Consulta el vector de movimiento del `ControlModule` de `PlayerModule` para ofrecer joystick virtual nativo sin pantallas duplicadas.
- **Normalización:** Cualquier diagonal se normaliza a magnitud `<= 1` antes de enviarse.
- **Throttling:** Envía `EntradaPvP:FireServer(dirX, dirZ)` a un máximo de **15 Hz** (`PvPConfig.FrecuenciaEntradaMax`), y además envía inmediatamente cuando el jugador cambia de dirección o se detiene (`(0, 0)`), reduciendo tráfico sin perder respuesta.
- **Autoridad:** Solo envía intención direccional `(dirX, dirZ)`, jamás coordenadas, daño ni objetivos.

---

## 3. Renderizado de Bacterias, Proyectiles y Cámara (`PvP/RenderizadorPvP.luau`)

### 3.1. Representación Visual sin Avatares Humanos
- `Modulos/OcultarAvatares.luau` oculta y desactiva colisiones locales de todos los `Character` de Roblox que entren o reaparezcan en el juego.
- Cada `UserId` tiene una **única** representación bacteriana local (membrana + núcleo + indicador de vida + aura de estado), evitando duplicados.
- Las actualizaciones de `CFrame` de bacterias y proyectiles se agrupan mediante **`workspace:BulkMoveTo`** con piezas recicladas desde `Modulos/PoolPiezas.luau`.

### 3.2. Auras y Retroalimentación Visual sobre las Bacterias
El renderizador lee las banderas autoritativas del snapshot para colorear/pulsar efectos directamente alrededor de cada bacteria:
- **Protección post-respawn (`protegido`):** Halo translúcido parpadeante durante los `2 s` de inmunidad.
- **Buff de Núcleo ATP (`buffAtp > 0`):** Aura dorada pulsante indicando `+20%` velocidad de ataque.
- **Biopelícula (`enBiopelicula`):** Halo turquesa/verde viscoso indicando `-20%` velocidad de movimiento.
- **Zona Tóxica (`enToxico` / `toxicoActivo`):** Halo morado/magenta de advertencia que se intensifica cuando el daño de `4 DPS` está activo.

### 3.3. Sistema de Cámara Cenital Dual
La cámara mantiene siempre perspectiva cenital 2D (mirando verticalmente hacia `-Y`), con transición suave (`VelocidadTransicionCamara = 4.5`):

| Estado de Partida | Modo de Cámara | Altura (`Y`) | Comportamiento |
|---|---|---|---|
| `Waiting` (sin bacteria local) / `Countdown` / `Finished` | **Vista General** | `340` studs | Muestra la placa de Petri completa (`diámetro ~410`) centrada en `(0, 0)`. |
| `Waiting` (solo con bacteria de práctica local) | **Vista de Combate** | `95` studs | Sigue suavemente a la bacteria local para que el jugador explore el mapa y pruebe las zonas mientras espera rival. |
| `Running` (participante vivo) | **Vista de Combate** | `95` studs | Sigue suavemente a la bacteria local (con predicción visual reconciliada) mostrando entorno inmediato, rivales y proyectiles. |
| `Running` (espectador o muerto) | **Vista General** | `340` studs | Permite observar el combate global hasta reaparecer o iniciar la siguiente ronda. |

---

## 4. Animación del Mapa y Objetivos (`PvP/RenderizadorMapaPvP.luau`)

En lugar de replicar cientos de cambios de propiedades desde el servidor, `RenderizadorMapaPvP` busca las piezas estáticas creadas en `Workspace.ColoniaArena.Objetivos` y las anima localmente en `RenderStepped` a partir de `SnapshotPvP.mapa`:

- **`NucleoATP`:**
  - Pulsa suavemente en estado `Neutral`.
  - Muestra barra/anillo de progreso visual durante `Capturando` y alerta de color en `Disputado`.
  - Atenúa su brillo y muestra cuenta regresiva visual durante `Enfriamiento` (`20 s`).
- **`Reservorio_1..4`:**
  - Pulsa en verde/amarillo brillante mientras `disponible == true`.
  - Dispara una animación breve de recolección (*pop*) y se oculta/atenúa mientras está en `reaparicion` (`18 s`).
- **`ZonaToxica_1..2`:**
  - Pulsa los bordes de advertencia y acentúa el brillo cuando el jugador local tiene `enToxico` o `toxicoActivo`.

---

## 5. Interfaz de Juego (`PvP/InterfazPvP.luau`)

Construida sobre un `ScreenGui` microscópico de lectura rápida, alimentado exclusivamente por datos autoritativos de `EstadoPvP` y `SnapshotPvP`:

| Componente | Descripción |
|---|---|
| **Barra superior de estado** | Muestra fase (`ESPERANDO JUGADORES`, `CUENTA REGRESIVA`, `COMBATE`, `FIN DE PARTIDA`), temporizador de `180 s` y contador de participantes (`1/2`, `2/4`, etc.). |
| **Panel de salud y combate** | Barra de vida (`vida / 100`), contador de eliminaciones y muertes del jugador local, más etiqueta activa cuando posee el buff de ATP. |
| **Tabla de posiciones** | Clasificación en tiempo real ordenada por eliminaciones (y menor número de muertes como desempate) con resaltado del jugador local. |
| **Leyenda táctica (esquina superior izquierda)** | Mini-leyenda compacta con iconos y colores de los 4 elementos del mapa: **Núcleo ATP** (+20% cadencia), **Nutrientes** (+20 HP), **Biopelícula** (-20% vel.) y **Tóxico** (4 DPS). |
| **Avisos breves auto-desvanecibles** | Notificaciones cortas y no intrusivas al capturar/disputar el Núcleo ATP, recoger un reservorio (`+20 HP`), entrar en biopelícula o activar daño tóxico. |
| **Overlays de estado** | Cuenta regresiva (`5..1`), aviso de muerte con temporizador de reaparición (`3 s`), indicador de espectador (5.º+ jugador) y pantalla de ganador con clasificación final (`8 s`). |
