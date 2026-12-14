# Colonia: Mutación

Juego 2D cenital para Roblox, estilo *Vampire Survivors*. Eres una bacteria: atacas sola, recoges ADN, subes de nivel y eliges mutaciones durante partidas de 5 minutos. El ADN que ganas es permanente y se gasta entre partidas.

Este repositorio contiene **solo** este juego. Está en Luau y se sincroniza con Roblox Studio mediante [Rojo](https://rojo.space).

> **Estado:** prototipo completo y jugable sobre el papel, **sin probar todavía en Studio**. Todo el equilibrio sale de un simulador (`tools/`), no de partidas reales. Lo primero que hay que hacer es jugarlo (ver "Por dónde empezar").

## Cómo ejecutarlo

Requisitos: [Rokit](https://github.com/rojo-rbx/rokit) y Roblox Studio con el plugin de Rojo.

```
rokit install                                           # instala rojo, selene y stylua
rojo build default.project.json -o "Colonia Mutacion.rbxl"   # genera el lugar
rojo serve default.project.json                         # o sincroniza en vivo con Studio
```

Abre el `.rbxl` en Studio y pulsa Play.

| Control | Acción |
|---|---|
| WASD / joystick | Mover |
| Clic / toque o teclas 1, 2, 3 | Elegir mutación al subir de nivel |
| M | Silenciar o activar el sonido |
| F3 | Contador de depuración (enemigos, gemas, FPS) |

Comprobaciones de código antes de subir cambios:

```
stylua src
selene src
```

## Cómo funciona

- **Partida:** 300 s. Aparecen enemigos cada vez más rápido y dos jefes (Leucocito) a los 120 s y 210 s. Se gana sobreviviendo hasta el final.
- **Simulación en el cliente.** Todo (enemigos, armas, gemas, colisiones) son tablas de Luau que se dibujan con discos planos (`Part` cilíndricos movidos con `BulkMoveTo`). El servidor no simula nada: solo valida el resultado final.
- **Cámara fija** cenital: arriba de la pantalla es -Z, derecha es +X. El personaje real de Roblox se oculta en el cliente.
- **Progresión dentro de la partida:** 4 armas (Esporas, Cilios, Toxina, Mitosis) y 5 pasivas, hasta nivel 5. Un arma al máximo más su pasiva desbloquea una **evolución**; dos armas al nivel 2 activan una **sinergia**.
- **Progresión permanente (ADN):** 6 mejoras (Vitalidad, Agilidad, Atracción, Potencia, Aprendizaje, Reaparición) y 4 **cepas** (el arma con la que empiezas). Todo se guarda en un DataStore.

## Estructura

```
src/
  shared/Config.luau       Todo el balance: enemigos, mutaciones, evoluciones, sinergias,
                           mejoras, cepas, curva de XP, fórmula de ADN, techos para el servidor
  shared/Assets.luau       Ids de sprites y sonidos (vacíos), escala visual, límites de rendimiento
  shared/Sonido.luau       Reproductor de sonidos con límites de frecuencia (solo cliente)
  client/Cliente.client.luau   Simulación, dibujo, cámara, interfaz, entrada
  server/Servidor.server.luau  Placa de Petri, DataStore, validación de resultados y compras
tools/sim_balance.py       Simulador sin interfaz para medir el equilibrio
docs/
  BALANCE.md               Qué se midió, objetivos y lecciones
  ARTE_SPRITES.md          Guía y prompts para generar los 10 sprites
CHANGELOG.md               Historial de cambios con las cifras que justificaron cada uno
```

Los remotos viven en `ReplicatedStorage.BacteriasRemotos` y los crea el servidor: `RunIniciada`, `RunTerminada`, `ComprarMejora`, `ComprarCepa`, `ElegirCepa`. Los datos del jugador se publican como atributos (`ADN`, `MejorTiempo`, `Mej_*`, `Cepa_*`, `CepaActiva`).

## Por dónde empezar

1. **Jugarlo en Studio** y apuntar qué falla o se siente mal. Es lo más valioso ahora: ningún número se ha contrastado con partidas reales.
   - Velocidad del jugador (ahora 18), dificultad del jefe, utilidad de cada cepa.
   - La interfaz en móvil.
2. **Sprites.** Hoy todo son discos de color. Sigue `docs/ARTE_SPRITES.md`, sube las imágenes a Creator Hub y pega los ids en `Assets.Sprites`. Comprueba primero con tres (Jugador, Fago, Gema) que el `SurfaceGui` se ve bien sobre el cilindro, y calibra `Assets.RotacionSprite` y `Assets.Escala`.
3. **Sonido.** Rellena los ids de `Assets.Sonidos` y `Assets.Musica`. Los límites de frecuencia ya están medidos, pero sin audio real hay que revisarlos de oído.
4. **Servidor.** El resultado de cada partida lo reporta el cliente. El servidor pone techos (kills y nivel según el tiempo, rechazo de valores absurdos, tres avisos y la sesión deja de ganar ADN), pero no simula. Para un ranking competitivo hará falta más.

## Cosas que conviene saber

- **Los nombres están en español** (variables, funciones, textos). Mantén esa convención.
- **Todo número de balance vive en `Config.luau`**, salvo los multiplicadores de evoluciones y sinergias, que están en `calcularStats` del cliente y se duplican en `tools/sim_balance.py`. Si cambias uno, cambia el otro.
- **Techos del servidor:** `Config.MaxKills` y `Config.MaxNivel` siguen el ritmo de aparición de enemigos del cliente. Si cambias ese ritmo, actualízalos o el servidor rechazará partidas honestas.
- **DataStore:** en Studio solo guarda si activas "Enable Studio Access to API Services". Si falla la carga, el servidor no guarda para no pisar progreso real.
- **Sin pruebas automáticas.** Selene y StyLua pasan sin avisos, y el lugar compila con Rojo, pero nada de esto se ha ejecutado en Roblox.
