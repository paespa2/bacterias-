# Guía de Subida a Roblox Creator Hub — Colonia: Mutación

Todos los recursos PNG del paquete artístico se encuentran generados y validados localmente en `assets/` con estado `generated_not_uploaded` en `assets/MANIFEST.json`.  
**No se han inventado ni reemplazado asset IDs** en `src/shared/Assets.luau` para preservar los respaldos y recursos publicados actuales.

## 1. Requisitos previos
- Cuenta autorizada del propietario/grupo del proyecto en **Roblox Creator Hub** (`https://create.roblox.com/dashboard/creations?activeTab=Image`).
- Verificar que todos los PNG pasan la validación local:
  ```bash
  python3 tools/validate_assets.py
  ```
- **No subir** los archivos dentro de `assets/previews/` (son únicamente hojas de contacto y revisión visual).

## 2. Orden recomendado de subida (34 PNG)

### A. Bacteria principal y morfologías (`assets/bacteria/`)
| Archivo local | Resolución | Campo en `Assets.PvP` | Notas |
|---|---|---|---|
| `assets/bacteria/bacteria_player_idle.png` | 2048 × 512 | `Bacteria.PlayerIdle` | Spritesheet 4 cuadros (512×512), 6 FPS |
| `assets/bacteria/bacteria_player_move.png` | 2048 × 512 | `Bacteria.PlayerMove` | Spritesheet 4 cuadros (512×512), 12 FPS |
| `assets/bacteria/bacteria_membrane.png` | 1024 × 1024 | `Bacteria.Membrane` | Capa de respaldo tintable |
| `assets/bacteria/bacteria_nucleoid.png` | 1024 × 1024 | `Bacteria.Nucleoid` | Capa independiente ADN |
| `assets/bacteria/bacteria_flagella.png` | 1024 × 1024 | `Bacteria.Flagella` | 3 flagelos recortables |
| `assets/bacteria/bacteria_damage.png` | 1024 × 1024 | `Bacteria.Damage` | Overlay de daño temporal |
| `assets/bacteria/bacteria_cocci.png` | 1024 × 1024 | `Bacteria.Cocci` | Morfología ambiental |
| `assets/bacteria/bacteria_bacillus.png` | 1024 × 1024 | `Bacteria.Bacillus` | Morfología ambiental |
| `assets/bacteria/bacteria_spirillum.png` | 1024 × 1024 | `Bacteria.Spirillum` | Morfología ambiental |

### B. Colonias ambientales (`assets/colonies/`)
| Archivo local | Resolución | Campo en `Assets.PvP` |
|---|---|---|
| `assets/colonies/colony_cocci_cluster.png` | 1024 × 1024 | `Colonias.CocciCluster` |
| `assets/colonies/colony_bacillus_cluster.png` | 1024 × 1024 | `Colonias.BacillusCluster` |
| `assets/colonies/colony_spirillum_cluster.png` | 1024 × 1024 | `Colonias.SpirillumCluster` |
| `assets/colonies/colony_vesicles.png` | 1024 × 1024 | `Colonias.Vesicles` |
| `assets/colonies/colony_biofilm_patch.png` | 1024 × 1024 | `Colonias.BiofilmPatch` |

### C. Texturas del mapa (`assets/map/`)
| Archivo local | Resolución | Campo en `Assets.PvP` | Seamless |
|---|---|---|---|
| `assets/map/agar_base.png` | 1024 × 1024 | `Mapa.AgarBase` | Sí |
| `assets/map/agar_noise.png` | 1024 × 1024 | `Mapa.AgarNoise` | Sí (overlay alfa) |
| `assets/map/biofilm_texture.png` | 1024 × 1024 | `Mapa.Biofilm` | Sí |
| `assets/map/toxic_texture.png` | 1024 × 1024 | `Mapa.Toxic` | Sí |
| `assets/map/nutrient_texture.png` | 1024 × 1024 | `Mapa.Nutrient` | Patch radial alfa |
| `assets/map/agar_microstructures.png` | 1024 × 1024 | `Mapa.AgarMicrostructures` | Overlay alfa |

### D. Efectos visuales (`assets/effects/`)
| Archivo local | Resolución | Campo en `Assets.PvP` |
|---|---|---|
| `assets/effects/projectile_glow.png` | 1024 × 1024 | `Efectos.ProjectileGlow` |
| `assets/effects/impact_burst.png` | 1024 × 1024 | `Efectos.ImpactBurst` |
| `assets/effects/collection_burst.png` | 1024 × 1024 | `Efectos.CollectionBurst` |
| `assets/effects/energy_ring.png` | 1024 × 1024 | `Efectos.EnergyRing` |
| `assets/effects/cell_dissolve.png` | 1024 × 1024 | `Efectos.CellDissolve` |
| `assets/effects/healing_particles.png` | 1024 × 1024 | `Efectos.HealingParticles` |
| `assets/effects/toxic_particles.png` | 1024 × 1024 | `Efectos.ToxicParticles` |
| `assets/effects/membrane_shield.png` | 1024 × 1024 | `Efectos.MembraneShield` |

### E. Iconos de interfaz (`assets/ui/icons/`)
| Archivo local | Resolución | Campo en `Assets.PvP` |
|---|---|---|
| `assets/ui/icons/icon_atp.png` | 512 × 512 | `IconosUI.ATP` |
| `assets/ui/icons/icon_nutrient.png` | 512 × 512 | `IconosUI.Nutrient` |
| `assets/ui/icons/icon_biofilm.png` | 512 × 512 | `IconosUI.Biofilm` |
| `assets/ui/icons/icon_toxic.png` | 512 × 512 | `IconosUI.Toxic` |
| `assets/ui/icons/icon_health.png` | 512 × 512 | `IconosUI.Health` |
| `assets/ui/icons/icon_elimination.png` | 512 × 512 | `IconosUI.Elimination` |

## 3. Verificación en Roblox Studio
1. Sube cada PNG como **Image** (o mediante Asset Manager en Roblox Studio).
2. Copia el **Image Asset ID** (`rbxassetid://...`) — no uses el Decal ID si difiere del Image ID.
3. Actualiza `src/shared/Assets.luau` y registra cada ID real en `assets/MANIFEST.json` cambiando `"status"` a `"uploaded_and_verified"`.
4. Ejecuta **Play Solo** / **Local Server (2 jugadores)** en Roblox Studio y confirma:
   - Animación de spritesheet Idle (6 FPS) y Move (12 FPS) en jugador local y rivales sin duplicación de flagelos ni círculos superpuestos.
   - Texturas de agar, biopelícula y toxina visibles desde la cámara cenital sin costuras.
   - Tintado correcto de proyectiles y bacterias para los 4 colores de jugador.
   - Toma capturas en Studio para documentar el resultado final en el PR.
