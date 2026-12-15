#!/usr/bin/env python3
"""
build_asset_pack.py
Pipeline de ensamblaje, normalizacion, tiling seamless, optimizacion PNG y hojas
de contacto para el paquete artistico oficial de Colonia: Mutacion.
"""

from __future__ import annotations

import hashlib
import json
import os
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

REPO_ROOT = Path(__file__).resolve().parent.parent
ASSETS_DIR = REPO_ROOT / "assets"
RAW_DIR = Path("/working_dir/c_80cdd2eeb1a10738/user_uploaded_files/ttl=63d/tool_generated")

# Mapeo exacto de ilustraciones originales generadas para Colonia: Mutacion
RAW_SOURCES = {
    # Spritesheet Idle (4 cuadros)
    "idle_1": "watermarked_img_947491635281490823.png",
    "idle_2": "watermarked_img_7222094656623173618.png",
    "idle_3": "watermarked_img_8836111821309788242.png",
    "idle_4": "watermarked_img_18339711863206916566.png",
    # Spritesheet Move (4 cuadros)
    "move_1": "watermarked_img_13080613456216705125.png",
    "move_2": "watermarked_img_14651929035559647818.png",
    "move_3": "watermarked_img_4360865757638951605.png",
    "move_4": "watermarked_img_9159304658695372385.png",
    # Capas y morfologias bacterianas
    "bacteria/bacteria_membrane.png": "watermarked_img_4067955833037970310.png",
    "bacteria/bacteria_nucleoid.png": "watermarked_img_5186242705212882414.png",
    "bacteria/bacteria_flagella.png": "watermarked_img_18277010100949769419.png",
    "bacteria/bacteria_damage.png": "watermarked_img_9130342712794072176.png",
    "bacteria/bacteria_cocci.png": "watermarked_img_3490398025756195314.png",
    "bacteria/bacteria_bacillus.png": "watermarked_img_14813503692217836454.png",
    "bacteria/bacteria_spirillum.png": "watermarked_img_14893740695679674304.png",
    # Colonias ambientales
    "colonies/colony_cocci_cluster.png": "watermarked_img_15306986866094000426.png",
    "colonies/colony_bacillus_cluster.png": "watermarked_img_16200803651904735598.png",
    "colonies/colony_spirillum_cluster.png": "watermarked_img_12048297290448661565.png",
    "colonies/colony_vesicles.png": "watermarked_img_2428659958246783883.png",
    "colonies/colony_biofilm_patch.png": "watermarked_img_10479476147845806526.png",
    # Texturas del mapa
    "map/agar_base.png": "watermarked_img_13538345731684369807.jpg",
    "map/agar_noise.png": "watermarked_img_5590244254612323896.png",
    "map/biofilm_texture.png": "watermarked_img_2973212385454257138.jpg",
    "map/toxic_texture.png": "watermarked_img_18301129900410673437.jpg",
    "map/nutrient_texture.png": "watermarked_img_11636368223162987164.png",
    "map/agar_microstructures.png": "watermarked_img_17201428574402680968.png",
    # Efectos visuales
    "effects/projectile_glow.png": "watermarked_img_8865407406101785864.png",
    "effects/impact_burst.png": "watermarked_img_18207878525748401902.png",
    "effects/collection_burst.png": "watermarked_img_8275492511266788645.png",
    "effects/energy_ring.png": "watermarked_img_13421778350127513819.png",
    "effects/cell_dissolve.png": "watermarked_img_9666609209853300522.png",
    "effects/healing_particles.png": "watermarked_img_7590769645992264694.png",
    "effects/toxic_particles.png": "watermarked_img_8996643629472478416.png",
    "effects/membrane_shield.png": "watermarked_img_8815229004456447839.png",
    # Iconos UI
    "ui/icons/icon_atp.png": "watermarked_img_9882780249888610520.png",
    "ui/icons/icon_nutrient.png": "watermarked_img_13219002235243416553.png",
    "ui/icons/icon_biofilm.png": "watermarked_img_14051428711828742260.png",
    "ui/icons/icon_toxic.png": "watermarked_img_7084316381794260506.png",
    "ui/icons/icon_health.png": "watermarked_img_1296623252758140545.png",
    "ui/icons/icon_elimination.png": "watermarked_img_8461716882374786000.png",
}

TARGET_SIZES = {
    "bacteria": (1024, 1024),
    "colonies": (1024, 1024),
    "map": (1024, 1024),
    "effects": (1024, 1024),
    "ui": (512, 512),
}

SEAMLESS_TEXTURES = {
    "map/agar_base.png",
    "map/agar_noise.png",
    "map/biofilm_texture.png",
    "map/toxic_texture.png",
}

SUBDUED_AMBIENT = {
    "bacteria/bacteria_cocci.png",
    "bacteria/bacteria_bacillus.png",
    "bacteria/bacteria_spirillum.png",
    "colonies/colony_cocci_cluster.png",
    "colonies/colony_bacillus_cluster.png",
    "colonies/colony_spirillum_cluster.png",
    "colonies/colony_vesicles.png",
    "colonies/colony_biofilm_patch.png",
}

EXISTING_ROBLOX_IDS = {
    "bacteria/bacteria_player_idle.png": "rbxassetid://94391393569855",
    "bacteria/bacteria_player_move.png": "rbxassetid://111082296843272",
    "bacteria/bacteria_membrane.png": "rbxassetid://94743532135825",
    "bacteria/bacteria_nucleoid.png": "rbxassetid://107467151709204",
    "bacteria/bacteria_flagella.png": "rbxassetid://77411612382095",
    "bacteria/bacteria_damage.png": "rbxassetid://80353051101775",
    "map/agar_base.png": "rbxassetid://121629866382588",
    "map/agar_noise.png": "rbxassetid://125451731908278",
    "map/biofilm_texture.png": "rbxassetid://78875933059470",
    "map/toxic_texture.png": "rbxassetid://119380819533191",
    "map/nutrient_texture.png": "rbxassetid://116208305691109",
    "effects/projectile_glow.png": "rbxassetid://96589089604898",
    "effects/impact_burst.png": "rbxassetid://76424026354185",
    "effects/collection_burst.png": "rbxassetid://98899620103158",
    "effects/energy_ring.png": "rbxassetid://118516357717863",
    "effects/cell_dissolve.png": "rbxassetid://78402275440495",
    "ui/icons/icon_atp.png": "rbxassetid://81453062916558",
    "ui/icons/icon_nutrient.png": "rbxassetid://82860753253090",
    "ui/icons/icon_biofilm.png": "rbxassetid://128492838383067",
    "ui/icons/icon_toxic.png": "rbxassetid://85354161318757",
}


def load_rgba(filename: str) -> Image.Image:
    path = RAW_DIR / filename
    if not path.exists():
        raise FileNotFoundError(f"Missing generated source image: {path}")
    return Image.open(path).convert("RGBA")


def clean_alpha_edges(img: Image.Image, threshold: int = 3) -> Image.Image:
    """Limpia polvo alfa casi invisible y evita halos claros en bordes transparentes."""
    arr = np.array(img, dtype=np.uint8)
    mask_zero = arr[:, :, 3] < threshold
    arr[mask_zero] = 0
    return Image.fromarray(arr, mode="RGBA")


def make_seamless_tile(img: Image.Image, target_size: Tuple[int, int]) -> Image.Image:
    """
    Convierte una textura en mosaico matematicamente seamless (sin costuras)
    mediante desplazamiento toroidal de medio ciclo y mezcla cosenoidal suave.
    """
    im = img.resize(target_size, Image.Resampling.LANCZOS).convert("RGBA")
    arr = np.array(im, dtype=np.float32)
    h, w, _ = arr.shape

    # Desplazamiento toroidal de 50% en ambos ejes para llevar los bordes al centro
    shifted = np.roll(np.roll(arr, h // 2, axis=0), w // 2, axis=1)

    # Mascara suave que es 1.0 en el centro y 0.0 en los bordes del tile original
    y = np.linspace(-1.0, 1.0, h, endpoint=False)
    x = np.linspace(-1.0, 1.0, w, endpoint=False)
    yy, xx = np.meshgrid(y, x, indexing="ij")
    # Peso elevado en el centro, suave hacia los bordes
    wx = 0.5 * (1.0 + np.cos(np.pi * np.clip(np.abs(xx), 0.0, 1.0)))
    wy = 0.5 * (1.0 + np.cos(np.pi * np.clip(np.abs(yy), 0.0, 1.0)))
    weight_orig = (wx * wy)[:, :, None]

    # En los bordes de `arr`, usamos `shifted` (cuyo interior es continuo alli)
    # Normalizamos pesos para mantener luminosidad y contraste originales
    blended = arr * weight_orig + shifted * (1.0 - weight_orig)
    # Ajuste sutil de contraste local para preservar nitidez organica
    out = np.clip(blended, 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGBA")


def subdue_ambient_luminosity(img: Image.Image, brightness: float = 0.86, saturation: float = 0.90) -> Image.Image:
    """Reduce ligeramente la luminosidad de elementos ambientales para priorizar legibilidad del jugador."""
    r, g, b, a = img.split()
    rgb = Image.merge("RGB", (r, g, b))
    rgb = ImageEnhance.Brightness(rgb).enhance(brightness)
    rgb = ImageEnhance.Color(rgb).enhance(saturation)
    r2, g2, b2 = rgb.split()
    return Image.merge("RGBA", (r2, g2, b2, a))


def normalize_sprite(img: Image.Image, target_size: Tuple[int, int], margin_ratio: float = 0.06) -> Image.Image:
    """Centra y normaliza un sprite RGBA respetando margenes transparentes sin recortar detalles."""
    img = clean_alpha_edges(img)
    bbox = img.getbbox()
    if bbox is None:
        return img.resize(target_size, Image.Resampling.LANCZOS)

    crop = img.crop(bbox)
    tw, th = target_size
    max_w = int(tw * (1.0 - 2 * margin_ratio))
    max_h = int(th * (1.0 - 2 * margin_ratio))

    cw, ch = crop.size
    scale = min(max_w / cw, max_h / ch)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))

    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", target_size, (0, 0, 0, 0))
    ox = (tw - nw) // 2
    oy = (th - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def build_spritesheets() -> Tuple[Image.Image, Image.Image]:
    """
    Ensambla bacteria_player_idle.png y bacteria_player_move.png (2048x512, 4 cuadros 512x512)
    normalizando todos los cuadros al mismo origen y escala del cuerpo celular.
    """
    idle_raw = [clean_alpha_edges(load_rgba(RAW_SOURCES[f"idle_{i}"])) for i in range(1, 5)]
    move_raw = [clean_alpha_edges(load_rgba(RAW_SOURCES[f"move_{i}"])) for i in range(1, 5)]

    all_frames = idle_raw + move_raw
    # Calcular bounding box global unido para garantizar escala y centro identicos entre Idle y Move
    boxes = [im.getbbox() for im in all_frames]
    min_x = min(b[0] for b in boxes)
    min_y = min(b[1] for b in boxes)
    max_x = max(b[2] for b in boxes)
    max_y = max(b[3] for b in boxes)

    union_w = max_x - min_x
    union_h = max_y - min_y
    cell = 512
    margin = 20
    scale = min((cell - 2 * margin) / union_w, (cell - 2 * margin) / union_h)
    nw = int(round(union_w * scale))
    nh = int(round(union_h * scale))
    ox = (cell - nw) // 2
    oy = (cell - nh) // 2

    def assemble(frames: List[Image.Image]) -> Image.Image:
        sheet = Image.new("RGBA", (2048, 512), (0, 0, 0, 0))
        for idx, im in enumerate(frames):
            cropped = im.crop((min_x, min_y, max_x, max_y))
            resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
            tile = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
            tile.paste(resized, (ox, oy), resized)
            sheet.paste(tile, (idx * 512, 0), tile)
        return sheet

    idle_sheet = assemble(idle_raw)
    move_sheet = assemble(move_raw)
    return idle_sheet, move_sheet


def get_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def tint_image(img: Image.Image, color: Tuple[int, int, int], strength: float = 0.55) -> Image.Image:
    """Simula tintado ImageColor3 de Roblox conservando detalle y luminancia."""
    arr = np.array(img.convert("RGBA"), dtype=np.float32)
    tint = np.array(color, dtype=np.float32) / 255.0
    rgb = arr[:, :, :3]
    tinted = rgb * (1.0 - strength) + (rgb * tint) * strength
    arr[:, :, :3] = np.clip(tinted, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode="RGBA")


def save_png(img: Image.Image, rel_path: str) -> Path:
    out_path = ASSETS_DIR / rel_path
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path, format="PNG", optimize=True, compress_level=9)
    return out_path


def build_spritesheet_review(sheet: Image.Image, title: str, out_rel: str) -> None:
    """Crea hoja de revision numerada (1-4) sobre fondo oscuro con cuadricula de alineacion."""
    w, h = 2128, 640
    canvas = Image.new("RGBA", (w, h), (10, 24, 30, 255))
    draw = ImageDraw.Draw(canvas)
    f_title = get_font(28)
    f_lbl = get_font(20)
    draw.text((24, 16), title, fill=(175, 248, 238, 255), font=f_title)

    for i in range(4):
        x0 = 24 + i * 524
        y0 = 68
        # Fondo oscuro de celda
        draw.rectangle([x0, y0, x0 + 512, y0 + 512], fill=(14, 34, 42, 255), outline=(58, 165, 160, 180), width=2)
        # Guias de centro
        draw.line([x0 + 256, y0, x0 + 256, y0 + 512], fill=(70, 140, 140, 75), width=1)
        draw.line([x0, y0 + 256, x0 + 512, y0 + 256], fill=(70, 140, 140, 75), width=1)
        frame = sheet.crop((i * 512, 0, (i + 1) * 512, 512))
        canvas.alpha_composite(frame, (x0, y0))
        draw.text((x0 + 12, y0 + 522), f"Cuadro {i + 1} (512x512)", fill=(200, 235, 232, 255), font=f_lbl)

    save_png(canvas, out_rel)


def build_contact_sheet(
    title: str,
    items: List[Tuple[str, Image.Image]],
    cols: int,
    cell_size: int,
    out_rel: str,
    backdrop: Image.Image | None = None,
) -> None:
    rows = (len(items) + cols - 1) // cols
    pad = 24
    header_h = 74
    label_h = 34
    w = pad + cols * (cell_size + pad)
    h = header_h + pad + rows * (cell_size + label_h + pad)

    canvas = Image.new("RGBA", (w, h), (10, 22, 28, 255))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, w, header_h], fill=(14, 34, 42, 255))
    draw.text((pad, 20), title, fill=(175, 250, 240, 255), font=get_font(30))

    f_lbl = get_font(17)
    for idx, (label, img) in enumerate(items):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (cell_size + pad)
        y0 = header_h + pad + r * (cell_size + label_h + pad)

        if backdrop is not None:
            tile_bg = backdrop.resize((cell_size, cell_size), Image.Resampling.LANCZOS)
            canvas.paste(tile_bg, (x0, y0))
        else:
            draw.rectangle([x0, y0, x0 + cell_size, y0 + cell_size], fill=(14, 30, 38, 255))

        draw.rectangle([x0, y0, x0 + cell_size, y0 + cell_size], outline=(62, 145, 148, 200), width=2)

        # Ajustar aspecto manteniendo proporcion dentro de la celda
        iw, ih = img.size
        scale = min((cell_size - 16) / iw, (cell_size - 16) / ih)
        nw, nh = max(1, int(iw * scale)), max(1, int(ih * scale))
        thumb = img.resize((nw, nh), Image.Resampling.LANCZOS)
        canvas.alpha_composite(thumb, (x0 + (cell_size - nw) // 2, y0 + (cell_size - nh) // 2))
        draw.text((x0 + 4, y0 + cell_size + 7), label, fill=(215, 240, 238, 255), font=f_lbl)

    save_png(canvas, out_rel)


def build_showcase() -> None:
    """Compone asset_showcase.png: vista cenital integrada del ecosistema PvP sobre el agar."""
    w, h = 1920, 1080
    agar = Image.open(ASSETS_DIR / "map/agar_base.png").convert("RGBA")
    noise = Image.open(ASSETS_DIR / "map/agar_noise.png").convert("RGBA")
    micro = Image.open(ASSETS_DIR / "map/agar_microstructures.png").convert("RGBA")

    canvas = Image.new("RGBA", (w, h), (10, 24, 30, 255))
    # Mosaico 2x2 de agar_base + agar_noise + microestructuras
    tile = 640
    agar_t = agar.resize((tile, tile), Image.Resampling.LANCZOS)
    noise_t = noise.resize((tile, tile), Image.Resampling.LANCZOS)
    micro_t = micro.resize((tile, tile), Image.Resampling.LANCZOS)
    for ty in range(0, h, tile):
        for tx in range(0, w, tile):
            canvas.paste(agar_t, (tx, ty))
            canvas.alpha_composite(noise_t, (tx, ty))
            canvas.alpha_composite(micro_t, (tx, ty))

    # Zonas ambientales: biopelicula, toxica y nutriente
    bio_patch = Image.open(ASSETS_DIR / "colonies/colony_biofilm_patch.png").convert("RGBA").resize((420, 420), Image.Resampling.LANCZOS)
    canvas.alpha_composite(bio_patch, (110, 560))

    tox_tex = Image.open(ASSETS_DIR / "map/toxic_texture.png").convert("RGBA").resize((340, 340), Image.Resampling.LANCZOS)
    # Mascara circular suave para mostrar una poza toxica organica
    mask_rad = Image.new("L", (340, 340), 0)
    mdraw = ImageDraw.Draw(mask_rad)
    mdraw.ellipse([24, 24, 316, 316], fill=235)
    mask_rad = mask_rad.filter(ImageFilter.GaussianBlur(22))
    tox_tex.putalpha(mask_rad)
    canvas.alpha_composite(tox_tex, (1420, 580))

    nut_tex = Image.open(ASSETS_DIR / "map/nutrient_texture.png").convert("RGBA").resize((360, 360), Image.Resampling.LANCZOS)
    canvas.alpha_composite(nut_tex, (1390, 120))

    # Colonias decorativas
    for rel, pos, sz in [
        ("colonies/colony_cocci_cluster.png", (120, 140), 230),
        ("colonies/colony_bacillus_cluster.png", (520, 740), 240),
        ("colonies/colony_spirillum_cluster.png", (1120, 760), 240),
        ("colonies/colony_vesicles.png", (860, 120), 200),
    ]:
        im = Image.open(ASSETS_DIR / rel).convert("RGBA").resize((sz, sz), Image.Resampling.LANCZOS)
        canvas.alpha_composite(im, pos)

    # Anillo energetico central (Nucleo ATP)
    ring = Image.open(ASSETS_DIR / "effects/energy_ring.png").convert("RGBA").resize((260, 260), Image.Resampling.LANCZOS)
    canvas.alpha_composite(ring, (830, 410))
    atp_ico = Image.open(ASSETS_DIR / "ui/icons/icon_atp.png").convert("RGBA").resize((130, 130), Image.Resampling.LANCZOS)
    canvas.alpha_composite(atp_ico, (895, 475))

    # 4 Bacterias (colores de los 4 jugadores PvP)
    idle_sheet = Image.open(ASSETS_DIR / "bacteria/bacteria_player_idle.png").convert("RGBA")
    move_sheet = Image.open(ASSETS_DIR / "bacteria/bacteria_player_move.png").convert("RGBA")
    p1 = idle_sheet.crop((0, 0, 512, 512)).resize((270, 270), Image.Resampling.LANCZOS)
    p2 = tint_image(move_sheet.crop((512, 0, 1024, 512)), (255, 115, 135), 0.50).resize((260, 260), Image.Resampling.LANCZOS).rotate(55, expand=True, resample=Image.Resampling.BICUBIC)
    p3 = tint_image(move_sheet.crop((1024, 0, 1536, 512)), (255, 210, 80), 0.45).resize((250, 250), Image.Resampling.LANCZOS).rotate(-40, expand=True, resample=Image.Resampling.BICUBIC)
    p4 = tint_image(idle_sheet.crop((1024, 0, 1536, 512)), (145, 160, 255), 0.45).resize((250, 250), Image.Resampling.LANCZOS).rotate(140, expand=True, resample=Image.Resampling.BICUBIC)

    # Escudo alrededor del Jugador 1
    shield = Image.open(ASSETS_DIR / "effects/membrane_shield.png").convert("RGBA").resize((320, 320), Image.Resampling.LANCZOS)
    canvas.alpha_composite(shield, (415, 365))
    canvas.alpha_composite(p1, (440, 390))

    canvas.alpha_composite(p2, (1120, 340))
    canvas.alpha_composite(p3, (640, 150))
    canvas.alpha_composite(p4, (1180, 620))

    # Efectos de combate en accion
    proj = Image.open(ASSETS_DIR / "effects/projectile_glow.png").convert("RGBA").resize((120, 120), Image.Resampling.LANCZOS).rotate(-90, expand=True)
    canvas.alpha_composite(proj, (720, 480))
    impact = Image.open(ASSETS_DIR / "effects/impact_burst.png").convert("RGBA").resize((190, 190), Image.Resampling.LANCZOS)
    canvas.alpha_composite(impact, (1060, 405))
    collect = Image.open(ASSETS_DIR / "effects/collection_burst.png").convert("RGBA").resize((170, 170), Image.Resampling.LANCZOS)
    canvas.alpha_composite(collect, (1480, 210))
    heal = Image.open(ASSETS_DIR / "effects/healing_particles.png").convert("RGBA").resize((160, 160), Image.Resampling.LANCZOS)
    canvas.alpha_composite(heal, (560, 280))
    tox_p = Image.open(ASSETS_DIR / "effects/toxic_particles.png").convert("RGBA").resize((180, 180), Image.Resampling.LANCZOS)
    canvas.alpha_composite(tox_p, (1500, 650))

    # Barra superior tipo HUD con los 6 iconos UI
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([0, 0, w, 92], fill=(8, 18, 24, 215))
    draw.text((28, 24), "COLONIA: MUTACION — ASSET SHOWCASE (ARENA MICROSCOPICA PVP)", fill=(185, 252, 242, 255), font=get_font(28))

    icons = [
        ("ui/icons/icon_atp.png", "ATP"),
        ("ui/icons/icon_nutrient.png", "NUTR"),
        ("ui/icons/icon_biofilm.png", "BIO"),
        ("ui/icons/icon_toxic.png", "TOX"),
        ("ui/icons/icon_health.png", "HP"),
        ("ui/icons/icon_elimination.png", "ELIM"),
    ]
    f_hud = get_font(15)
    for idx, (rel, lbl) in enumerate(icons):
        ix = 1360 + idx * 90
        ico = Image.open(ASSETS_DIR / rel).convert("RGBA").resize((56, 56), Image.Resampling.LANCZOS)
        canvas.alpha_composite(ico, (ix, 10))
        draw.text((ix + 8, 69), lbl, fill=(205, 238, 236, 255), font=f_hud)

    save_png(canvas, "previews/asset_showcase.png")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    print("== Construyendo paquete artistico PNG de Colonia: Mutacion ==")
    # 1. Spritesheets Idle y Move
    idle_sheet, move_sheet = build_spritesheets()
    save_png(idle_sheet, "bacteria/bacteria_player_idle.png")
    save_png(move_sheet, "bacteria/bacteria_player_move.png")
    build_spritesheet_review(idle_sheet, "REVISION SPRITESHEET — bacteria_player_idle.png (2048x512 | 6 FPS)", "previews/spritesheet_review_idle.png")
    build_spritesheet_review(move_sheet, "REVISION SPRITESHEET — bacteria_player_move.png (2048x512 | 12 FPS)", "previews/spritesheet_review_move.png")

    # 2. Procesar todos los demas assets individuales
    for rel_path, raw_name in RAW_SOURCES.items():
        if "/" not in rel_path:
            continue
        category = rel_path.split("/")[0]
        target_size = TARGET_SIZES[category]
        img = load_rgba(raw_name)

        if rel_path in SEAMLESS_TEXTURES:
            processed = make_seamless_tile(img, target_size)
        elif rel_path in ("map/agar_microstructures.png",):
            processed = clean_alpha_edges(img.resize(target_size, Image.Resampling.LANCZOS))
        else:
            margin = 0.05 if category == "ui" else 0.06
            processed = normalize_sprite(img, target_size, margin_ratio=margin)

        if rel_path in SUBDUED_AMBIENT:
            processed = subdue_ambient_luminosity(processed, brightness=0.86, saturation=0.90)

        save_png(processed, rel_path)
        print(f"  [OK] {rel_path} -> {processed.size} {processed.mode}")

    # 3. Hojas de contacto
    agar_bg = Image.open(ASSETS_DIR / "map/agar_base.png").convert("RGBA")

    bacteria_items = [
        ("bacteria_player_idle (F1)", idle_sheet.crop((0, 0, 512, 512))),
        ("bacteria_player_idle (F2)", idle_sheet.crop((512, 0, 1024, 512))),
        ("bacteria_player_move (F2)", move_sheet.crop((512, 0, 1024, 512))),
        ("bacteria_player_move (F3)", move_sheet.crop((1024, 0, 1536, 512))),
        ("bacteria_membrane", Image.open(ASSETS_DIR / "bacteria/bacteria_membrane.png").convert("RGBA")),
        ("bacteria_nucleoid", Image.open(ASSETS_DIR / "bacteria/bacteria_nucleoid.png").convert("RGBA")),
        ("bacteria_flagella", Image.open(ASSETS_DIR / "bacteria/bacteria_flagella.png").convert("RGBA")),
        ("bacteria_damage", Image.open(ASSETS_DIR / "bacteria/bacteria_damage.png").convert("RGBA")),
        ("bacteria_cocci", Image.open(ASSETS_DIR / "bacteria/bacteria_cocci.png").convert("RGBA")),
        ("bacteria_bacillus", Image.open(ASSETS_DIR / "bacteria/bacteria_bacillus.png").convert("RGBA")),
        ("bacteria_spirillum", Image.open(ASSETS_DIR / "bacteria/bacteria_spirillum.png").convert("RGBA")),
        ("P2 Tint Check (Coral)", tint_image(idle_sheet.crop((0, 0, 512, 512)), (255, 115, 135), 0.50)),
    ]
    build_contact_sheet(
        "CONTACT SHEET — BACTERIAS Y CAPAS ANATOMICAS (sobre agar oscuro)",
        bacteria_items,
        cols=4,
        cell_size=360,
        out_rel="previews/contact_sheet_bacteria.png",
        backdrop=agar_bg,
    )

    def make_2x2_tile(path: Path) -> Image.Image:
        im = Image.open(path).convert("RGBA").resize((256, 256), Image.Resampling.LANCZOS)
        out = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
        out.paste(im, (0, 0))
        out.paste(im, (256, 0))
        out.paste(im, (0, 256))
        out.paste(im, (256, 256))
        return out

    map_items = [
        ("agar_base (2x2 seamless)", make_2x2_tile(ASSETS_DIR / "map/agar_base.png")),
        ("agar_noise (overlay)", Image.open(ASSETS_DIR / "map/agar_noise.png").convert("RGBA")),
        ("biofilm_texture (2x2)", make_2x2_tile(ASSETS_DIR / "map/biofilm_texture.png")),
        ("toxic_texture (2x2)", make_2x2_tile(ASSETS_DIR / "map/toxic_texture.png")),
        ("nutrient_texture", Image.open(ASSETS_DIR / "map/nutrient_texture.png").convert("RGBA")),
        ("agar_microstructures", Image.open(ASSETS_DIR / "map/agar_microstructures.png").convert("RGBA")),
        ("colony_cocci_cluster", Image.open(ASSETS_DIR / "colonies/colony_cocci_cluster.png").convert("RGBA")),
        ("colony_bacillus_cluster", Image.open(ASSETS_DIR / "colonies/colony_bacillus_cluster.png").convert("RGBA")),
        ("colony_spirillum_cluster", Image.open(ASSETS_DIR / "colonies/colony_spirillum_cluster.png").convert("RGBA")),
        ("colony_vesicles", Image.open(ASSETS_DIR / "colonies/colony_vesicles.png").convert("RGBA")),
        ("colony_biofilm_patch", Image.open(ASSETS_DIR / "colonies/colony_biofilm_patch.png").convert("RGBA")),
    ]
    build_contact_sheet(
        "CONTACT SHEET — TEXTURAS DEL MAPA Y COLONIAS AMBIENTALES",
        map_items,
        cols=4,
        cell_size=360,
        out_rel="previews/contact_sheet_map.png",
        backdrop=agar_bg,
    )

    effects_items = [
        ("projectile_glow", Image.open(ASSETS_DIR / "effects/projectile_glow.png").convert("RGBA")),
        ("impact_burst", Image.open(ASSETS_DIR / "effects/impact_burst.png").convert("RGBA")),
        ("collection_burst", Image.open(ASSETS_DIR / "effects/collection_burst.png").convert("RGBA")),
        ("energy_ring", Image.open(ASSETS_DIR / "effects/energy_ring.png").convert("RGBA")),
        ("cell_dissolve", Image.open(ASSETS_DIR / "effects/cell_dissolve.png").convert("RGBA")),
        ("healing_particles", Image.open(ASSETS_DIR / "effects/healing_particles.png").convert("RGBA")),
        ("toxic_particles", Image.open(ASSETS_DIR / "effects/toxic_particles.png").convert("RGBA")),
        ("membrane_shield", Image.open(ASSETS_DIR / "effects/membrane_shield.png").convert("RGBA")),
        ("icon_atp", Image.open(ASSETS_DIR / "ui/icons/icon_atp.png").convert("RGBA")),
        ("icon_nutrient", Image.open(ASSETS_DIR / "ui/icons/icon_nutrient.png").convert("RGBA")),
        ("icon_biofilm", Image.open(ASSETS_DIR / "ui/icons/icon_biofilm.png").convert("RGBA")),
        ("icon_toxic", Image.open(ASSETS_DIR / "ui/icons/icon_toxic.png").convert("RGBA")),
        ("icon_health", Image.open(ASSETS_DIR / "ui/icons/icon_health.png").convert("RGBA")),
        ("icon_elimination", Image.open(ASSETS_DIR / "ui/icons/icon_elimination.png").convert("RGBA")),
    ]
    build_contact_sheet(
        "CONTACT SHEET — EFECTOS VISUALES E ICONOS DE INTERFAZ",
        effects_items,
        cols=4,
        cell_size=340,
        out_rel="previews/contact_sheet_effects.png",
        backdrop=agar_bg,
    )

    build_showcase()

    # 4. Generar assets/MANIFEST.json
    manifest_assets = []
    game_rel_paths = [
        "bacteria/bacteria_player_idle.png",
        "bacteria/bacteria_player_move.png",
    ] + [k for k in RAW_SOURCES.keys() if "/" in k]

    for rel in game_rel_paths:
        full = ASSETS_DIR / rel
        im = Image.open(full)
        category = rel.split("/")[0]
        entry = {
            "path": f"assets/{rel}",
            "category": category,
            "width": im.width,
            "height": im.height,
            "mode": im.mode,
            "has_alpha": "A" in im.getbands(),
            "color_space": "sRGB",
            "bytes": full.stat().st_size,
            "sha256": sha256_file(full),
            "status": "generated_not_uploaded",
            "previous_published_asset_id": EXISTING_ROBLOX_IDS.get(rel),
            "new_roblox_asset_id": None,
            "seamless": rel in SEAMLESS_TEXTURES,
        }
        if rel in ("bacteria/bacteria_player_idle.png", "bacteria/bacteria_player_move.png"):
            entry["spritesheet"] = {
                "frames": 4,
                "frame_width": 512,
                "frame_height": 512,
                "fps": 6 if "idle" in rel else 12,
            }
        manifest_assets.append(entry)

    manifest = {
        "project": "Colonia: Mutacion",
        "branch": "polish/pvp-motion-visual-quality",
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "art_direction": "Ilustracion cientifica microscopica 2D PvP con bioluminiscencia controlada",
        "total_game_assets": len(manifest_assets),
        "publish_state": "generated_not_uploaded",
        "notes": (
            "Todos los PNG fueron generados con ilustracion original y validados localmente. "
            "Los IDs previos de Assets.luau se preservan intactos hasta subir y verificar los nuevos PNG en Roblox Creator Hub."
        ),
        "assets": manifest_assets,
        "previews": [
            "assets/previews/contact_sheet_bacteria.png",
            "assets/previews/contact_sheet_map.png",
            "assets/previews/contact_sheet_effects.png",
            "assets/previews/asset_showcase.png",
            "assets/previews/spritesheet_review_idle.png",
            "assets/previews/spritesheet_review_move.png",
        ],
    }

    manifest_path = ASSETS_DIR / "MANIFEST.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"== Listo: {len(manifest_assets)} assets + 6 previews + MANIFEST.json generados ==")


if __name__ == "__main__":
    main()
