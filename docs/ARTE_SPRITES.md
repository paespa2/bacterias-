# Arte, Spritesheets y Audio — Colonia: Mutación

## 1. Paquete PvP publicado (`assets/`, `Assets.PvP`)

En la rama `polish/pvp-motion-visual-quality` el modo PvP utiliza **20 recursos PNG RGBA** publicados en Roblox (`assets/MANIFEST.json`) y **12 efectos de sonido únicos** precargados desde `ContentProvider:PreloadAsync`:

- **Spritesheets de bacteria (`PlayerIdle` `rbxassetid://129136547590782`, `PlayerMove` `rbxassetid://107239859150090`):**
  - Generados de forma determinista con `tools/generate_assets.ps1` en `2048×512` (4 cuadros de `512×512`) con `Graphics.SetClip` por celda (`SeamAlphaSum = 0`, cero sangrado entre cuadros) y sombreado acromático neutro para que los 4 colores de jugador (`PvPConfig.ColoresJugadores`) tiñan limpiamente membrana, orgánulos y flagelos sin perder contraste.
  - **Nota técnica de Roblox CDN:** al subir una textura de `2048×512`, el CDN de Roblox la sirve en runtime reescalada a `1024×256`, por lo que cada cuadro ocupa `256×256`. Por ello `Assets.PvP.Animacion.TamanoCuadro = 256`.
  - **Integración en `RenderizadorPvP.luau`:** reproductor por acumulador (`Idle` a `6 FPS`, `Move` a `12 FPS` escalado por velocidad), `ImageRectSize = (256, 256)`, `ROTACION_BASE_SPRITE = 0` alineado con `CFrame.lookAt(pos, pos + heading)` (membrana frontal al frente y 3 flagelos detrás), máquina visual de **10 estados** (`Idle`, `Moving`, `Turning`, `Damaged`, `Toxic`, `Biofilm`, `Protected`, `ATPBoost`, `Dying`, `Respawning`) sin duplicar anatomía interna.
- **Precarga y verificación real en Studio:** `ContentProvider:PreloadAsync` confirmó **`20/20 PNG OK` (`0` fallos en `76.7 ms`)** y **`12/12 SFX únicos OK` (`0` fallos en `363.9 ms`)**.
- **Respaldo de audio original (`assets/audio/`, `tools/generate_audio.ps1`):** además de los 12 SFX verificados en `Assets.Sonidos`, el repositorio incluye 11 archivos `.wav` procedimentales originales y su `MANIFEST_AUDIO.json`.

---

## 2. Guía histórica de sprites (modo PvE legado / referencia Higgsfield)

Cómo usar: genera cada sprite con el prompt de su sección (antepuesto el bloque **Estilo común**), sube el PNG a Creator Hub y pega el id en `src/shared/Assets.luau` (`Assets.Sprites`).

## Datos técnicos que condicionan el arte

- Vista **cenital** (desde arriba). La cámara es fija: arriba de la pantalla = -Z. Los sprites **no giran** con el movimiento, así que deben verse bien en cualquier orientación: mejor simetría radial o casi.
- PNG **512x512, fondo transparente**, criatura centrada y ocupando ~90 % del lienzo (el disco es un círculo inscrito; nada de sombras ni brillos fuera del contorno).
- **El fondo del juego es claro**: la placa de Petri es verde menta pálido (RGB 205, 235, 215) con borde verde azulado. Los sprites necesitan **contorno oscuro de 4-6 px** y colores saturados de tono medio: un sprite blanco o muy claro desaparece.
- Se ven pequeños: la pantalla muestra unos 100 studs de ancho. Un Fago (2,2 studs) ocupa ~2 % del ancho. Formas **simples y siluetas legibles**, poco detalle fino.
- Cada tipo de enemigo debe distinguirse **solo por silueta y color**, sin leer detalles.

## Estilo común (pegar al inicio de cada prompt)

> top-down view, flat vector game sprite, thick dark outline, bold saturated colors, simple shapes, cute but slightly menacing microscopic organism, soft cel shading, centered on transparent background, no shadow, no text, square 1:1, 512x512

Negativo (si Higgsfield lo permite): `perspective, side view, background, ground shadow, glow outside outline, text, watermark, realistic photo`.

## Paleta (coincide con los discos actuales para no cambiar la lectura del juego)

| Elemento | Color base | RGB |
|---|---|---|
| Jugador | verde turquesa | 80, 230, 200 |
| Núcleo del jugador | blanco verdoso | 235, 255, 250 |
| Fago | rosa rojizo | 255, 90, 120 |
| Cápsula | naranja | 255, 170, 60 |
| Macrófago | violeta | 190, 90, 255 |
| Leucocito (jefe) | blanco azulado + contorno oscuro marcado | 245, 245, 255 |
| Gema de ADN | verde claro | 110, 255, 150 |
| Gema de vida | rosa | 255, 110, 140 |
| Espora | verde lima | 190, 255, 120 |
| Cilio | cian claro | 170, 240, 255 |
| Aliada | verde menta | 140, 255, 210 |

## Tamaños en juego (diámetro en studs) y qué ocupa el sprite

| Sprite | Diámetro | Notas |
|---|---|---|
| Jugador | 3,2 | Con sprite el núcleo se oculta: dibuja el núcleo dentro del sprite |
| Fago | 2,2 | El más numeroso: máxima simplicidad |
| Cápsula | 3,4 | |
| Macrófago | 6 | Más detalle permitido, se ve grande |
| Leucocito | 12 | Jefe: el más detallado y llamativo |
| Gema / Gema de vida | 0,9 a 2,1 | Muy pequeña: un solo símbolo claro (gota o cristal) |
| Espora | 1,1 | Punto brillante con un anillo |
| Cilio | 1,8 | |
| Aliada | 1,6 | Parecida al jugador pero más pequeña y más clara |

## Prompts por sprite

**1. Jugador** (`Jugador`)
> [Estilo común] friendly round bacterium seen from above, turquoise body (#50E6C8), small bright white-green nucleus in the center, tiny short cilia around the edge, radial symmetry, heroic and cute

**2. Fago** (`Fago`)
> [Estilo común] tiny bacteriophage virus seen from above, round pink-red head (#FF5A78) with small angular facets, six thin legs radiating outward like a star, aggressive look, very simple silhouette

**3. Cápsula** (`Capsula`)
> [Estilo común] capsule-shaped spore pod seen from above, round orange body (#FFAA3C) with a thick armored rim and a few spots, radial symmetry, tougher than a virus

**4. Macrófago** (`Macrofago`)
> [Estilo común] big lumpy macrophage cell seen from above, violet (#BE5AFF), irregular blobby body with short pseudopods all around, two or three dark vacuoles inside, heavy and slow looking, more detail allowed

**5. Leucocito, jefe** (`Leucocito`)
> [Estilo común] giant white blood cell boss seen from above, pale blue-white body (#F5F5FF) with a very thick dark navy outline, a large multi-lobed purple nucleus in the center, spiky membrane edges, intimidating, strong contrast so it reads on a light background, highly detailed

**6. Gema de ADN** (`Gema`)
> [Estilo común] small glowing DNA crystal pickup seen from above, bright green (#6EFF96) diamond shape with a tiny white double-helix mark, simple, reads at very small size

**7. Gema de vida** (`GemaVida`)
> [Estilo común] small healing pickup seen from above, pink (#FF6E8C) rounded cross or heart shape with a white highlight, simple, reads at very small size

**8. Espora** (`Espora`)
> [Estilo común] tiny projectile spore seen from above, lime green (#BEFF78) glowing dot with a lighter ring, perfectly round

**9. Cilio** (`Cilio`)
> [Estilo común] small orbiting cilium orb seen from above, light cyan (#AAF0FF) round bead with a bright core and a few short whip lashes, radial symmetry

**10. Aliada** (`Aliada`)
> [Estilo común] small friendly bacterium ally seen from above, mint green (#8CFFD2), clearly smaller and lighter than the main turquoise bacterium, tiny nucleus, cute

## Evoluciones (opcional, más adelante)

Las armas evolucionadas cambian de color en los discos pero **no con sprites** (con sprite no se tiñen). Si quieres que se distingan, genera variantes y añádelas como sprites nuevos:

- `Cilio` dorado (#FFD764) para Sierra Ciliar.
- `Aliada` amarilla (#FFEB8C) para Colonia.

Hoy no hay hueco en `Assets.Sprites` para ellas; se añadirían con un cambio pequeño en el código.

## Orden recomendado para probar rápido

1. Jugador, Fago y Gema (se ve el efecto de inmediato y se comprueba el SurfaceGui).
2. Capsula, Macrofago, Leucocito.
3. Espora, Cilio, Aliada, GemaVida.

Tras subir el primero, revisa en Studio: orientación (`Assets.RotacionSprite`), tamaño y contraste sobre la placa clara.
