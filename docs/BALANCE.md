# Balance

El equilibrio actual sale de `tools/sim_balance.py`, un simulador sin interfaz que replica las fórmulas del juego. **Es una aproximación**: sirve para comparar variantes entre sí, no para predecir cómo se siente jugar. Cada decisión con sus cifras está en `CHANGELOG.md`.

## Cómo usar el simulador

```
python -I tools/sim_balance.py <partidas por cepa> <política> '<parámetros JSON>'
```

Ejemplo del perfil de referencia (jugador competente), unos 10 minutos con 30 partidas por cepa:

```
python -I tools/sim_balance.py 30 focus '{"fr":9,"flee":15,"vel":18}'
```

| Parámetro | Significado |
|---|---|
| política `random` / `focus` | Cómo elige mutaciones el bot: al azar, o yendo a por una evolución |
| `fr`, `flee` | Distancia a la que el bot se aparta de los enemigos y con cuánta fuerza. `fr` 9 = jugador competente, 6 = flojo |
| `vel` | Velocidad del jugador |
| `solo` | Limita a una cepa (`"Cilios"`, `"Toxina"`, `"Esporas"`, `"Mitosis"`) |
| `dano` / `eventos` | Imprime el daño recibido por tipo de enemigo / los eventos de sonido por segundo |
| `noevo` | Desactiva las evoluciones (para medir cuánto aportan) |
| `cil_slow`, `mit_*`, `tox_*` | Sobrescriben valores de armas para probar variantes sin editar el código |

## Objetivos

| Perfil | Victorias objetivo |
|---|---|
| Competente (`fr` 9) | 65–75 % de media |
| Flojo (`fr` 6) | 20 % o menos |

Las cepas deben quedar parejas entre sí (hoy van de ~57 % a ~85 % en el perfil competente; la Ciliada es la más baja).

## Estado de los números clave

- Jugador: velocidad 18, vida 100.
- Jefe (Leucocito): daño 24, velocidad 8,5. Causa en torno al 65 % del daño total y casi todas las derrotas; **es la palanca principal de dificultad**.
- Mitosis: daño por aliada 4 + 2,5·nivel y cadencia que baja 0,1 s por nivel, para que su evolución llegue a más partidas.
- Toxina: daño del aura 4 + 3·nivel por segundo.
- Cilios: ralentizan a los jefes a la mitad mientras los golpean.
- Sonido: los eventos frecuentes (disparo, impacto, muerte, gema) tienen límite de unos 6-8 sonidos por segundo.

## Lecciones (para no repetir errores)

1. **El ruido es grande.** Con 30 partidas por cepa, cada cepa tiene ±8 puntos y la media de las cuatro ±4. Retoques pequeños no se distinguen. Usa 60-80 partidas y las mismas semillas para comparar variantes; mira la métrica más directa (por ejemplo, el daño recibido del jefe) antes que las victorias.
2. **Un cambio "para facilitar" puede facilitar de más.** Bajar el daño del jefe a 18 subió las victorias del competente por encima del objetivo.
3. **El bot huye de lo cercano**, así que penaliza a Cilios y Toxina, que necesitan estar encima de los enemigos. Un jugador real las usa mejor.
4. **El jugador (18) es más rápido que cualquier enemigo (5-11)**, por eso correr en círculos es casi siempre seguro. La dificultad depende de que te acorralen, no de la potencia de las armas.
5. Mide antes de tocar. Ejemplos: el aura de Toxina disparaba el sonido de impacto una vez por enemigo y tick; la evolución de Mitosis llegaba al 42 % de las partidas por culpa del escalado del arma, no de la evolución.

## Qué no cubre el simulador

No simula la interfaz, el sonido ni la separación fina entre enemigos, y el bot no juega como una persona. **Cualquier decisión de equilibrio debe contrastarse jugando en Studio.**
