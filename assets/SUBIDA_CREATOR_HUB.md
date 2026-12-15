# Manifiesto de Sprites y Subida — Colonia: Mutación

Todos los 20 recursos PNG RGBA bajo `assets/` fueron generados de forma determinista con `tools/generate_assets.ps1` y **publicados directamente en Roblox Asset Server** para la cuenta/lugar actual (`universeId: 10787618282`, `placeId: 84380889453939`), quedando enlazados en `src/shared/Assets.luau` (`Assets.PvP`).

## Inventario Publicado

| Categoría | Archivo fuente | Resolución | Clave en `Assets.PvP` | Asset ID verificado |
|---|---|---|---|---|
| Bacteria | `assets/bacteria/bacteria_player_idle.png` | `2048×512` (4 cuadros `512×512`) | `Bacteria.PlayerIdle` | `rbxassetid://129136547590782` |
| Bacteria | `assets/bacteria/bacteria_player_move.png` | `2048×512` (4 cuadros `512×512`) | `Bacteria.PlayerMove` | `rbxassetid://107239859150090` |
| Bacteria | `assets/bacteria/bacteria_membrane.png` | `512×512` | `Bacteria.Membrane` | `rbxassetid://94743532135825` |
| Bacteria | `assets/bacteria/bacteria_nucleoid.png` | `512×512` | `Bacteria.Nucleoid` | `rbxassetid://107467151709204` |
| Bacteria | `assets/bacteria/bacteria_flagella.png` | `512×512` | `Bacteria.Flagella` | `rbxassetid://77411612382095` |
| Bacteria | `assets/bacteria/bacteria_damage.png` | `512×512` | `Bacteria.Damage` | `rbxassetid://80353051101775` |
| Mapa | `assets/map/agar_base.png` | `512×512` | `Mapa.AgarBase` | `rbxassetid://121629866382588` |
| Mapa | `assets/map/agar_noise.png` | `512×512` | `Mapa.AgarNoise` | `rbxassetid://125451731908278` |
| Mapa | `assets/map/biofilm_texture.png` | `512×512` | `Mapa.Biofilm` | `rbxassetid://78875933059470` |
| Mapa | `assets/map/toxic_texture.png` | `512×512` | `Mapa.Toxic` | `rbxassetid://119380819533191` |
| Mapa | `assets/map/nutrient_texture.png` | `512×512` | `Mapa.Nutrient` | `rbxassetid://116208305691109` |
| Efectos | `assets/effects/projectile_glow.png` | `512×512` | `Efectos.ProjectileGlow` | `rbxassetid://96589089604898` |
| Efectos | `assets/effects/impact_burst.png` | `512×512` | `Efectos.ImpactBurst` | `rbxassetid://76424026354185` |
| Efectos | `assets/effects/collection_burst.png` | `512×512` | `Efectos.CollectionBurst` | `rbxassetid://98899620103158` |
| Efectos | `assets/effects/energy_ring.png` | `512×512` | `Efectos.EnergyRing` | `rbxassetid://118516357717863` |
| Efectos | `assets/effects/cell_dissolve.png` | `512×512` | `Efectos.CellDissolve` | `rbxassetid://78402275440495` |
| HUD | `assets/ui/icons/icon_atp.png` | `256×256` | `IconosUI.ATP` | `rbxassetid://81453062916558` |
| HUD | `assets/ui/icons/icon_nutrient.png` | `256×256` | `IconosUI.Nutrient` | `rbxassetid://82860753253090` |
| HUD | `assets/ui/icons/icon_biofilm.png` | `256×256` | `IconosUI.Biofilm` | `rbxassetid://128492838383067` |
| HUD | `assets/ui/icons/icon_toxic.png` | `256×256` | `IconosUI.Toxic` | `rbxassetid://85354161318757` |

## Respaldo ante Transferencia de Grupo
Si el juego se republica bajo otra cuenta o Grupo de Roblox y algún ID requiere re-subida para permisos de grupo:
1. Sube el archivo correspondiente de `assets/` desde **Creator Hub → Creations → Assets → Images**.
2. Reemplaza el `rbxassetid://` en `src/shared/Assets.luau` y en `assets/MANIFEST.json`.
3. Todas las capas mantienen respaldo vectorial en código si cualquier campo se deja en `""`.
