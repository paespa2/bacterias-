# Cliente, Renderizado, Cámara y HUD — Colonia: Mutación

> **Alcance:** Arquitectura modular de `src/client/`, separación limpia del modo legado PvE, entrada multiplataforma (PC + móvil), renderizado con `BulkMoveTo` y object pooling, cámara cenital dual, animación de objetivos del mapa e interfaz HUD.

---

## 1. Estructura Modular del Cliente (`src/client/`)

`Cliente.client.luau` fue reducido a un **bootstrap de 15 líneas** que selecciona el modo activo mediante `MODO_PVP = true`:

```text
src/client/
├── Cliente.client.luau              # Entrypoint (15 líneas): inicia ControladorPvP (o LegadoPvE si MODO_PVP = false)
├── PvP/
│   ├── ControladorPvP.luau          # Orquestador: red 20 Hz, predicción, Hermite, calidad [G] y diagnóstico [F3]
│   ├── EntradaPvP.luau              # Captura WASD/Flechas y joystick móvil, secuencia y envía (seq, dx, dz) a 20 Hz
│   ├── PrediccionLocal.luau         # Client-side prediction + server reconciliation con suavizado exponencial
│   ├── InterpoladorRemoto.luau      # Buffer de snapshots + interpolación cúbica de Hermite (110 ms)
│   ├── CamaraPvP.luau               # Cámara cenital dual amortiguada con resorte analítico y anticipación
│   ├── EfectosVisualesPvP.luau      # Pool centralizado de VFX (impacto, muerte, respawn, curación, ATP, toxina)
│   ├── RenderizadorPvP.luau         # Anatomía bacteriana multicapa, flagelos Beam, estelas, proyectiles y BulkMoveTo
│   ├── RenderizadorMapaPvP.luau     # Anima NucleoATP, 4 reservorios, biopelícula y depósitos tóxicos
│   ├── PanelDiagnosticoPvP.luau     # Panel activable con [F3] (FPS, Hz, ping, secuencias y error de predicción)
│   └── InterfazPvP.luau             # HUD con iconos PNG publicados, selector de calidad [G], alertas y clasificación
└── Modulos/
    ├── PoolPiezas.luau              # Object pooling genérico de BaseParts locales
    ├── OcultarAvatares.luau         # Oculta avatares humanos de Roblox de todos los jugadores
    └── LegadoPvE.luau               # Prototipo PvE anterior encapsulado e inactivo
```

> **Aislamiento del modo legado:** Cuando `MODO_PVP = true`, `LegadoPvE.luau` ni siquiera se ejecuta; no existen bucles `RenderStepped` duplicados ni eventos de simulación PvE corriendo en paralelo.

---

## 2. Entrada del Jugador (`PvP/EntradaPvP.luau`)

- **PC:** Lee `UserInputService` (`W/A/S/D` y flechas direccionales).
- **Móvil / Touch:** Consulta el vector de movimiento del `ControlModule` de `PlayerModule` para ofrecer joystick virtual nativo sin pantallas duplicadas.
- **Normalización:** Cualquier diagonal se normaliza a magnitud `<= 1` antes de enviarse.
- **Throttling secuenciado:** Muestrea y envía `EntradaPvP:FireServer(seq, dirX, dirZ)` a **20 Hz** (`PvPConfig.FrecuenciaEntradaMax`), registrando simultáneamente el paso en `PrediccionLocal`.
- **Autoridad:** Solo envía número de secuencia e intención direccional `(seq, dirX, dirZ)`, jamás coordenadas, velocidades, daño ni objetivos.

---

## 3. Anatomía Bacteriana, VFX y Cámara (`RenderizadorPvP.luau`, `EfectosVisualesPvP.luau`, `CamaraPvP.luau`)

### 3.1. Anatomía Celular Multicapa y Animación Orgánica
Cada bacteria utiliza sprites PNG publicados en `Assets.PvP.Bacteria` sobre un portador orientado hacia la dirección real de avance, movido en lote con **`workspace:BulkMoveTo`**:
- **Membrana exterior + cilios (`bacteria_membrane.png`) y segunda pared celular:** respiración sutil en reposo e inclinación/estiramiento hidrodinámico al acelerar (`squash & stretch`).
- **Citoplasma oscuro con gradiente + 7 ribosomas/gránulos:** deriva orgánica continua en el interior celular.
- **Nucleoide enrollado (`bacteria_nucleoid.png`):** cromatina violeta con plásmido central que responde con ligera inercia al cambio de velocidad.
- **3 Flagelos dinámicos (`Beam` con `bacteria_flagella.png`) y estela (`Trail`):** oscilación sinusoidal suave en idle que aumenta su frecuencia y amplitud proporcionalmente a la rapidez real.

### 3.2. Estados Especiales y Sistema Centralizado de VFX (`EfectosVisualesPvP.luau`)
- **Daño:** contracción celular breve, flash `bacteria_damage.png` y partículas de impacto.
- **Protección post-respawn (`2 s`):** membrana energética cian (`energy_ring.png`).
- **Buff de Núcleo ATP (`8 s`):** aura dorada y 3 partículas energéticas orbitando la bacteria.
- **Biopelícula (`-20%` vel.):** 5 filamentos viscosos turquesa adheridos a la membrana.
- **Toxicidad (`4 DPS`):** reacción magenta/rojiza pulsante y partículas de advertencia.
- **Muerte y Reaparición:** desintegración celular (`cell_dissolve.png`) al morir y expansión progresiva de génesis al reaparecer, gestionadas desde el pool `Workspace.BacteriasVfxLocal` respetando el presupuesto del perfil de calidad (`Bajo = 12`, `Medio = 28`, `Alto = 48`).

### 3.3. Cámara Cenital Amortiguada (`CamaraPvP.luau`)
Implementa un resorte analítico críticamente amortiguado (independiente de los FPS):
- **Posición (`OmegaPosicion = 7.8`):** seguimiento suave con zona muerta (`0.32` studs) para evitar micro-vibraciones.
- **Anticipación (`OmegaAnticipacion = 5.5`, `FactorAnticipacion = 0.34`, tope `6.5` studs):** desplaza ligeramente el encuadre hacia la dirección de avance.
- **Zoom dual (`OmegaZoom = 4.4`):** transición continua entre **Vista General (`340` studs)** y **Vista de Combate (`95` studs)**, adaptada a relaciones de aspecto estrechas (`AspectoReferencia = 1.45`).

### 3.4. Perfiles de Calidad `[G]` y Diagnóstico `[F3]`
- **Calidad (`[G]` o botón superior derecho del HUD):** alterna entre `Bajo`, `Medio` y `Alto` ajustando `ColoniaBloom`, estelas `Trail`, tasa de partículas y presupuesto de `EfectosVisualesPvP`.
- **Panel `[F3]` (`PanelDiagnosticoPvP.luau`):** muestra en vivo FPS, perfil activo, Hz y edad de snapshots, ping estimado, secuencia local/confirmada, error de predicción (actual y pico), posiciones visual/autoritativa, velocidad en `st/s` y modo del interpolador remoto.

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
