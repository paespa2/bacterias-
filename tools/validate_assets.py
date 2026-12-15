#!/usr/bin/env python3
"""
validate_assets.py
Validador automatico de calidad para el paquete PNG de Colonia: Mutacion.
Verifica existencia, formato PNG, dimensiones exactas, canal alfa, celdas uniformes
y distintas en spritesheets, continuidad seamless, hashes unicos y sincronizacion con MANIFEST.json.
"""

from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent
ASSETS_DIR = REPO_ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "MANIFEST.json"

EXPECTED_SPECS = {
    "assets/bacteria/bacteria_player_idle.png": (2048, 512, True),
    "assets/bacteria/bacteria_player_move.png": (2048, 512, True),
    "assets/bacteria/bacteria_membrane.png": (1024, 1024, True),
    "assets/bacteria/bacteria_nucleoid.png": (1024, 1024, True),
    "assets/bacteria/bacteria_flagella.png": (1024, 1024, True),
    "assets/bacteria/bacteria_damage.png": (1024, 1024, True),
    "assets/bacteria/bacteria_cocci.png": (1024, 1024, True),
    "assets/bacteria/bacteria_bacillus.png": (1024, 1024, True),
    "assets/bacteria/bacteria_spirillum.png": (1024, 1024, True),
    "assets/colonies/colony_cocci_cluster.png": (1024, 1024, True),
    "assets/colonies/colony_bacillus_cluster.png": (1024, 1024, True),
    "assets/colonies/colony_spirillum_cluster.png": (1024, 1024, True),
    "assets/colonies/colony_vesicles.png": (1024, 1024, True),
    "assets/colonies/colony_biofilm_patch.png": (1024, 1024, True),
    "assets/map/agar_base.png": (1024, 1024, True),
    "assets/map/agar_noise.png": (1024, 1024, True),
    "assets/map/biofilm_texture.png": (1024, 1024, True),
    "assets/map/toxic_texture.png": (1024, 1024, True),
    "assets/map/nutrient_texture.png": (1024, 1024, True),
    "assets/map/agar_microstructures.png": (1024, 1024, True),
    "assets/effects/projectile_glow.png": (1024, 1024, True),
    "assets/effects/impact_burst.png": (1024, 1024, True),
    "assets/effects/collection_burst.png": (1024, 1024, True),
    "assets/effects/energy_ring.png": (1024, 1024, True),
    "assets/effects/cell_dissolve.png": (1024, 1024, True),
    "assets/effects/healing_particles.png": (1024, 1024, True),
    "assets/effects/toxic_particles.png": (1024, 1024, True),
    "assets/effects/membrane_shield.png": (1024, 1024, True),
    "assets/ui/icons/icon_atp.png": (512, 512, True),
    "assets/ui/icons/icon_nutrient.png": (512, 512, True),
    "assets/ui/icons/icon_biofilm.png": (512, 512, True),
    "assets/ui/icons/icon_toxic.png": (512, 512, True),
    "assets/ui/icons/icon_health.png": (512, 512, True),
    "assets/ui/icons/icon_elimination.png": (512, 512, True),
}

EXPECTED_PREVIEWS = [
    "assets/previews/contact_sheet_bacteria.png",
    "assets/previews/contact_sheet_map.png",
    "assets/previews/contact_sheet_effects.png",
    "assets/previews/asset_showcase.png",
    "assets/previews/spritesheet_review_idle.png",
    "assets/previews/spritesheet_review_move.png",
]


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    errors = []
    warnings = []
    seen_hashes = {}

    if not MANIFEST_PATH.exists():
        print("ERROR: Falta assets/MANIFEST.json")
        return 1

    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    manifest_map = {item["path"]: item for item in manifest.get("assets", [])}

    for rel, (ew, eh, need_alpha) in EXPECTED_SPECS.items():
        path = REPO_ROOT / rel
        if not path.exists():
            errors.append(f"Falta archivo: {rel}")
            continue
        size_bytes = path.stat().st_size
        if size_bytes < 512:
            errors.append(f"Archivo vacio o sospechosamente pequeno: {rel} ({size_bytes} bytes)")
            continue

        try:
            with Image.open(path) as im:
                im.verify()
            with Image.open(path) as im:
                if im.format != "PNG":
                    errors.append(f"Formato invalido en {rel}: {im.format}")
                if (im.width, im.height) != (ew, eh):
                    errors.append(f"Dimensiones incorrectas en {rel}: {im.size} != {(ew, eh)}")
                if need_alpha and "A" not in im.getbands():
                    errors.append(f"Falta canal alfa en {rel}: {im.mode}")

                arr = np.array(im.convert("RGBA"))
                # Verificar que no este vacio
                if arr[:, :, 3].max() == 0:
                    errors.append(f"Imagen completamente transparente: {rel}")

                # Spritesheets: verificar 4 cuadros distintos y margen sin cortes
                if (ew, eh) == (2048, 512):
                    frames = [arr[:, i * 512 : (i + 1) * 512, :] for i in range(4)]
                    for i in range(4):
                        if frames[i][:, :, 3].max() == 0:
                            errors.append(f"Spritesheet {rel} tiene cuadro {i+1} vacio")
                    for i in range(4):
                        for j in range(i + 1, 4):
                            diff = np.abs(frames[i].astype(np.int16) - frames[j].astype(np.int16)).mean()
                            if diff < 0.05:
                                errors.append(f"Spritesheet {rel}: cuadros {i+1} y {j+1} son identicos (diff={diff:.4f})")

                # Verificar continuidad seamless en texturas repetibles
                if manifest_map.get(rel, {}).get("seamless"):
                    seam_h = np.abs(arr[0, :, :3].astype(np.float32) - arr[-1, :, :3].astype(np.float32)).mean()
                    seam_v = np.abs(arr[:, 0, :3].astype(np.float32) - arr[:, -1, :3].astype(np.float32)).mean()
                    if seam_h > 18.0 or seam_v > 18.0:
                        warnings.append(f"Costura visible posible en {rel}: seam_h={seam_h:.2f}, seam_v={seam_v:.2f}")

        except Exception as exc:
            errors.append(f"Archivo corrupto {rel}: {exc}")
            continue

        digest = sha256_file(path)
        if digest in seen_hashes:
            errors.append(f"Duplicado exacto detectado: {rel} == {seen_hashes[digest]}")
        seen_hashes[digest] = rel

        m_entry = manifest_map.get(rel)
        if not m_entry:
            errors.append(f"Falta entrada en MANIFEST.json para {rel}")
        else:
            if m_entry.get("sha256") != digest:
                errors.append(f"Hash desincronizado en MANIFEST.json para {rel}")
            if m_entry.get("bytes") != size_bytes:
                errors.append(f"Tamano desincronizado en MANIFEST.json para {rel}")

    for prev in EXPECTED_PREVIEWS:
        p = REPO_ROOT / prev
        if not p.exists() or p.stat().st_size < 1024:
            errors.append(f"Falta o esta vacio preview: {prev}")

    print(f"Validados {len(EXPECTED_SPECS)} assets de juego + {len(EXPECTED_PREVIEWS)} hojas de contacto.")
    if warnings:
        print("ADVERTENCIAS:")
        for w in warnings:
            print(f"  - {w}")
    if errors:
        print("ERRORES:")
        for e in errors:
            print(f"  - {e}")
        return 1

    print("ESTADO: VALIDACION COMPLETADA SIN ERRORES (100% OK)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
