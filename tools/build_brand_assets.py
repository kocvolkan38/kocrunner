#!/usr/bin/env python3
"""
Builds KocRunner's pixel-art brand assets matching KocValley's art_style.md:
1) godot/assets/sprites/icon_512.png        (512x512 crisp emblem from Nano Banana logo)
2) godot/assets/sprites/logo_kocrunner.png  (256x256 menu emblem)
3) godot/assets/sprites/map1_preview.png    (740x416 pixel-snapped Map 1 relief preview)
4) godot/assets/sprites/boot_splash.png     (640x360 pixel-art offroad loading screen, ZERO Godot branding)
5) docs/assets/play_web_button.png          (620x124 crisp wood-and-brass emerald README Web button)
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
CONCEPTS = ROOT / "design" / "concepts"
SPRITES = ROOT / "godot" / "assets" / "sprites"
DOCS_ASSETS = ROOT / "docs" / "assets"

SPRITES.mkdir(parents=True, exist_ok=True)
DOCS_ASSETS.mkdir(parents=True, exist_ok=True)

# KocValley / KocRunner locked palette
BG_DARK = (22, 15, 11, 255)
OUT = (35, 21, 14, 255)
WOOD_DK = (74, 43, 26, 255)
WOOD_MD = (122, 74, 43, 255)
WOOD_LT = (165, 106, 60, 255)
BRASS_DK = (158, 108, 34, 255)
BRASS = (242, 184, 58, 255)
BRASS_HI = (255, 240, 207, 255)
CREAM = (255, 243, 214, 255)
MUD_DK = (59, 34, 20, 255)
MUD_MD = (84, 50, 30, 255)
MUD_LT = (110, 68, 41, 255)
PINE_DK = (36, 59, 36, 255)
PINE_MD = (51, 82, 47, 255)
PINE_LT = (72, 110, 59, 255)
GREEN_DK = (22, 86, 40, 255)
GREEN_MD = (36, 134, 62, 255)
GREEN_LT = (68, 184, 86, 255)
GREEN_HI = (146, 232, 138, 255)
TIRE_DK = (23, 24, 29, 255)
TIRE_LT = (72, 70, 77, 255)
ORANGE = (201, 116, 58, 255)
RED_CAR = (196, 60, 48, 255)

SKY_BANDS = [
    (22, 24, 44, 255),
    (36, 34, 60, 255),
    (66, 42, 62, 255),
    (112, 54, 58, 255),
    (160, 76, 54, 255),
    (204, 114, 56, 255),
    (238, 162, 72, 255),
    (252, 214, 132, 255),
]

GLYPHS: dict[str, list[str]] = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["1111", "1000", "1000", "1110", "1000", "1000", "1111"],
    "F": ["1111", "1000", "1000", "1110", "1000", "1000", "1000"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["111", "010", "010", "010", "010", "010", "111"],
    "J": ["0001", "0001", "0001", "0001", "0001", "1001", "0110"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["1000", "1000", "1000", "1000", "1000", "1000", "1111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "11001", "10101", "10011", "10011", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    " ": ["000", "000", "000", "000", "000", "000", "000"],
    "(": ["01", "10", "10", "10", "10", "10", "01"],
    ")": ["10", "01", "01", "01", "01", "01", "10"],
    ".": ["0", "0", "0", "0", "0", "0", "1"],
    "•": ["00", "00", "11", "11", "00", "00", "00"],
}

DIACRITICS: dict[str, tuple[str, list[str] | None, list[str] | None]] = {
    "Ç": ("C", None, ["00100", "01100"]),
    "Ş": ("S", None, ["00100", "01100"]),
    "İ": ("I", ["010"], None),
    "Ü": ("U", ["01010"], None),
    "Ö": ("O", ["01010"], None),
    "Ğ": ("G", ["01110"], None),
}


def glyph_bitmap(ch: str) -> tuple[list[tuple[int, int]], int]:
    top = bot = None
    base_ch = ch
    if ch in DIACRITICS:
        base_ch, top, bot = DIACRITICS[ch]
    rows = GLYPHS.get(base_ch, GLYPHS[" "])
    w = len(rows[0])
    pts: list[tuple[int, int]] = []
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c == "1":
                pts.append((x, y))
    if top:
        for ty, row in enumerate(top):
            for x, c in enumerate(row):
                if c == "1":
                    pts.append((x, -2 + ty))
    if bot:
        for by, row in enumerate(bot):
            for x, c in enumerate(row):
                if c == "1":
                    pts.append((x, 8 + by))
    return pts, w


def draw_pixel_text(img: Image.Image, cx_or_x: int, cy: int, text: str, scale: int, fill, hi_fill=None, centered=True, tracking=1, bold=False) -> None:
    glyphs = [glyph_bitmap(ch) for ch in text]
    extra = 1 if bold else 0
    total_w = sum(gw + extra + tracking for _, gw in glyphs) - tracking
    x0 = cx_or_x - (total_w * scale) // 2 if centered else cx_or_x
    y0 = cy - (7 * scale) // 2
    W, H = img.size
    fg: set[tuple[int, int]] = set()
    hi: set[tuple[int, int]] = set()
    cx = 0
    for pts, gw in glyphs:
        for gx, gy in pts:
            for bx in range(1 + extra):
                px_x = x0 + (cx + gx + bx) * scale
                px_y = y0 + gy * scale
                for sy in range(scale):
                    for sx in range(scale):
                        fg.add((px_x + sx, px_y + sy))
                        if hi_fill is not None and gy <= 1 and sy == 0:
                            hi.add((px_x + sx, px_y + sy))
        cx += gw + extra + tracking
    px = img.load()
    for x, y in fg:
        for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1), (0, 2)]:
            tx, ty = x + dx, y + dy
            if 0 <= tx < W and 0 <= ty < H and (tx, ty) not in fg:
                px[tx, ty] = OUT
    for x, y in fg:
        if 0 <= x < W and 0 <= y < H:
            px[x, y] = hi_fill if (x, y) in hi and hi_fill is not None else fill


def extract_clean_logo() -> Image.Image:
    logos = sorted(CONCEPTS.glob("logo_kocrunner*.jpg"))
    src = Image.open(logos[0]).convert("RGBA")
    # Crop white border cleanly so brass frame fills square
    px = src.load()
    w, h = src.size
    x0, y0, x1, y1 = w, h, 0, 0
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            if r < 240 or g < 240 or b < 240:
                if x < x0: x0 = x
                if y < y0: y0 = y
                if x > x1: x1 = x
                if y > y1: y1 = y
    cropped = src.crop((max(0, x0 - 4), max(0, y0 - 4), min(w, x1 + 5), min(h, y1 + 5)))
    # Make outer pure-white corners transparent
    cp = cropped.load()
    cw, ch = cropped.size
    for y in range(ch):
        for x in range(cw):
            r, g, b, a = cp[x, y]
            if r > 242 and g > 242 and b > 242:
                # only near outer corners
                if min(x, cw - 1 - x) + min(y, ch - 1 - y) < int(cw * 0.22):
                    cp[x, y] = (0, 0, 0, 0)
    # Save 512x512 icon and 256x256 menu emblem (nearest pixel crispness)
    low = cropped.resize((128, 128), Image.Resampling.BILINEAR)
    icon_512 = low.resize((512, 512), Image.Resampling.NEAREST)
    icon_512.save(SPRITES / "icon_512.png")
    logo_256 = low.resize((256, 256), Image.Resampling.NEAREST)
    logo_256.save(SPRITES / "logo_kocrunner.png")
    return low


def build_map_preview() -> None:
    maps = sorted(CONCEPTS.glob("map1_karacam_vadisi*.jpg"))
    if not maps:
        return
    src = Image.open(maps[0]).convert("RGB")
    low = src.resize((370, 208), Image.Resampling.BILINEAR)
    snapped = low.resize((740, 416), Image.Resampling.NEAREST)
    snapped.save(SPRITES / "map1_preview.png")


def build_boot_splash(emblem_128: Image.Image) -> None:
    W, H = 640, 360
    img = Image.new("RGBA", (W, H), BG_DARK)
    draw = ImageDraw.Draw(img)

    # Outer wood & brass frame
    fx0, fy0, fx1, fy1 = 22, 14, W - 23, H - 56
    draw.rectangle([fx0 - 4, fy0 - 4, fx1 + 4, fy1 + 4], fill=WOOD_DK, outline=OUT, width=2)
    draw.rectangle([fx0 - 2, fy0 - 2, fx1 + 2, fy1 + 2], fill=WOOD_MD)

    # Stepped sunset sky inside frame
    sky_h = 198
    band_h = sky_h // len(SKY_BANDS)
    for i, col in enumerate(SKY_BANDS):
        by0 = fy0 + i * band_h
        by1 = fy0 + (i + 1) * band_h if i < len(SKY_BANDS) - 1 else fy0 + sky_h
        draw.rectangle([fx0, by0, fx1, by1], fill=col)

    # Stars in upper dusk sky
    for sx, sy in [(60, 30), (112, 46), (178, 28), (470, 34), (534, 52), (582, 26), (410, 44), (240, 36)]:
        draw.point((sx, sy), fill=BRASS_HI)
        draw.point((sx + 1, sy), fill=CREAM)

    # Warm sun on horizon
    draw.ellipse([W // 2 - 46, fy0 + 132, W // 2 + 46, fy0 + 224], fill=BRASS_HI)

    # Layered pine mountain silhouettes
    mtn_back = [(fx0, fy0 + 196), (90, fy0 + 138), (165, fy0 + 168), (245, fy0 + 128), (330, fy0 + 164), (430, fy0 + 122), (520, fy0 + 152), (fx1, fy0 + 134), (fx1, fy0 + 206), (fx0, fy0 + 206)]
    draw.polygon(mtn_back, fill=(46, 36, 48, 255))
    mtn_mid = [(fx0, fy0 + 204), (110, fy0 + 162), (210, fy0 + 188), (310, fy0 + 170), (450, fy0 + 154), (565, fy0 + 180), (fx1, fy0 + 168), (fx1, fy0 + 214), (fx0, fy0 + 214)]
    draw.polygon(mtn_mid, fill=PINE_DK)

    # Pine tree line
    for tx in range(fx0 + 12, fx1 - 12, 22):
        th = 20 + (tx * 7) % 16
        base_y = fy0 + 208
        draw.polygon([(tx, base_y - th), (tx + 9, base_y), (tx - 9, base_y)], fill=PINE_MD, outline=OUT)

    # Muddy offroad forest trail foreground
    draw.rectangle([fx0, fy0 + 208, fx1, fy1], fill=MUD_LT)
    draw.rectangle([fx0, fy0 + 224, fx1, fy1 - 8], fill=MUD_MD)
    # Deep tire ruts
    for ry in [fy0 + 236, fy0 + 258]:
        draw.rectangle([fx0, ry, fx1, ry + 8], fill=MUD_DK)
    # Bottom tire-tread trim bar
    for tx in range(fx0, fx1 - 6, 12):
        draw.rectangle([tx, fy1 - 7, tx + 6, fy1 - 2], fill=TIRE_DK)
        draw.rectangle([tx + 6, fy1 - 7, tx + 11, fy1 - 2], fill=WOOD_LT)

    # Stylized side-view 6x6 Orange Truck (left) + Terracotta Scout 4x4 (right)
    # Left 6x6 Truck
    tx, ty = 92, fy0 + 214
    draw.rectangle([tx, ty + 10, tx + 76, ty + 28], fill=WOOD_MD, outline=OUT) # log rack
    for ly in [ty + 4, ty + 11]:
        draw.rectangle([tx + 2, ly, tx + 72, ly + 6], fill=WOOD_LT, outline=OUT)
    draw.rectangle([tx + 76, ty + 4, tx + 114, ty + 32], fill=ORANGE, outline=OUT) # cab
    draw.rectangle([tx + 94, ty + 8, tx + 110, ty + 18], fill=(76, 97, 126, 255), outline=OUT) # window
    draw.rectangle([tx + 112, ty + 22, tx + 118, ty + 28], fill=BRASS_HI) # headlight
    for wx in [tx + 16, tx + 44, tx + 96]:
        draw.ellipse([wx - 11, ty + 24, wx + 11, ty + 46], fill=TIRE_DK, outline=OUT)
        draw.ellipse([wx - 5, ty + 30, wx + 5, ty + 40], fill=(141, 149, 161, 255))

    # Right Scout 4x4
    sx, sy = 446, fy0 + 222
    draw.rectangle([sx, sy + 4, sx + 74, sy + 24], fill=RED_CAR, outline=OUT)
    draw.rectangle([sx + 10, sy - 6, sx + 56, sy + 6], fill=RED_CAR, outline=OUT)
    draw.rectangle([sx + 16, sy - 3, sx + 34, sy + 5], fill=(76, 97, 126, 255), outline=OUT)
    draw.rectangle([sx + 38, sy - 3, sx + 52, sy + 5], fill=(76, 97, 126, 255), outline=OUT)
    draw.rectangle([sx - 4, sy + 14, sx + 2, sy + 20], fill=BRASS_HI) # headlight facing left
    for wx in [sx + 16, sx + 58]:
        draw.ellipse([wx - 9, sy + 18, wx + 9, sy + 36], fill=TIRE_DK, outline=OUT)
        draw.ellipse([wx - 4, sy + 23, wx + 4, sy + 31], fill=(141, 149, 161, 255))

    # Brass corner bolts on main frame
    for bx, by in [(fx0 - 1, fy0 - 1), (fx1 + 1, fy0 - 1), (fx0 - 1, fy1 + 1), (fx1 + 1, fy1 + 1)]:
        draw.rectangle([bx - 3, by - 3, bx + 3, by + 3], fill=BRASS, outline=OUT)

    # Centered Nano Banana emblem (80x80)
    emb = emblem_128.resize((80, 80), Image.Resampling.NEAREST)
    img.alpha_composite(emb, (W // 2 - 40, fy0 + 12))

    # Title & subtitle banner
    draw_pixel_text(img, W // 2, fy0 + 112, "KOÇRUNNER", 3, BRASS, BRASS_HI, centered=True, tracking=2, bold=True)
    bx0, by0, bx1, by1 = W // 2 - 148, fy0 + 132, W // 2 + 148, fy0 + 154
    draw.rectangle([bx0, by0, bx1, by1], fill=WOOD_DK, outline=OUT, width=2)
    draw.line([(bx0 + 2, by0 + 2), (bx1 - 2, by0 + 2)], fill=WOOD_LT)
    draw_pixel_text(img, W // 2, (by0 + by1) // 2 + 1, "KEŞİF • LOJİSTİK • OFFROAD", 1, CREAM, centered=True, tracking=1)

    # Bottom loading bar panel (matches shell.html overlay position cleanly!)
    lx0, ly0, lx1, ly1 = 156, H - 46, W - 156, H - 10
    draw.rectangle([lx0, ly0, lx1, ly1], fill=WOOD_DK, outline=OUT, width=2)
    draw.line([(lx0 + 2, ly0 + 2), (lx1 - 2, ly0 + 2)], fill=WOOD_LT)
    for rx, ry in [(lx0 + 5, ly0 + 5), (lx1 - 5, ly0 + 5)]:
        draw.rectangle([rx - 1, ry - 1, rx + 1, ry + 1], fill=BRASS)
    draw_pixel_text(img, W // 2, ly0 + 12, "DİZEL MOTOR ISINIYOR • YÜKLENİYOR...", 1, CREAM, centered=True, tracking=1)
    # Segmented brass progress bar
    tx0, ty0, tx1, ty1 = lx0 + 14, ly0 + 22, lx1 - 14, ly1 - 6
    draw.rectangle([tx0, ty0, tx1, ty1], fill=(28, 18, 12, 255), outline=OUT)
    seg_w = 12
    for i in range(14):
        sx0 = tx0 + 3 + i * (seg_w + 3)
        if sx0 + seg_w < tx1 - 2:
            draw.rectangle([sx0, ty0 + 2, sx0 + seg_w, ty1 - 2], fill=BRASS if i < 10 else ORANGE)
            draw.line([(sx0, ty0 + 2), (sx0 + seg_w, ty0 + 2)], fill=BRASS_HI)

    img.save(SPRITES / "boot_splash.png")


def build_readme_button() -> None:
    W, H = 310, 62
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Drop shadow
    draw.rectangle([4, 6, W - 2, H - 1], fill=(20, 12, 8, 160))

    # Wood & brass outer body
    x0, y0, x1, y1 = 2, 2, W - 5, H - 5
    draw.rectangle([x0, y0, x1, y1], fill=WOOD_DK, outline=OUT, width=2)
    draw.rectangle([x0 + 2, y0 + 2, x1 - 2, y1 - 2], fill=WOOD_MD)
    draw.line([(x0 + 2, y0 + 2), (x1 - 2, y0 + 2)], fill=WOOD_LT)
    draw.line([(x0 + 2, y0 + 3), (x1 - 2, y0 + 3)], fill=WOOD_LT)
    draw.line([(x0 + 2, y0 + 2), (x0 + 2, y1 - 2)], fill=WOOD_LT)

    # Inner emerald action plate
    px0, py0, px1, py1 = x0 + 6, y0 + 6, x1 - 6, y1 - 6
    draw.rectangle([px0, py0, px1, py1], fill=GREEN_MD, outline=OUT, width=2)
    draw.rectangle([px0 + 2, py0 + 2, px1 - 2, py0 + 4], fill=GREEN_LT)
    draw.line([(px0 + 2, py0 + 2), (px1 - 2, py0 + 2)], fill=GREEN_HI)
    draw.rectangle([px0 + 2, py1 - 4, px1 - 2, py1 - 2], fill=GREEN_DK)

    # Tire-tread offroad accent on right edge
    for r in range(8):
        cy0 = py0 + 4 + r * 5
        if cy0 + 3 <= py1 - 3:
            draw.rectangle([px1 - 12, cy0, px1 - 7, cy0 + 2], fill=TIRE_DK)
            draw.rectangle([px1 - 6, cy0 + 2, px1 - 3, cy0 + 4], fill=TIRE_DK)
    draw.line([(px1 - 14, py0 + 2), (px1 - 14, py1 - 2)], fill=OUT)

    # Brass corner rivets
    for rvx, rvy in [(x0 + 4, y0 + 4), (x1 - 4, y0 + 4), (x0 + 4, y1 - 4), (x1 - 4, y1 - 4)]:
        draw.rectangle([rvx - 2, rvy - 2, rvx + 2, rvy + 2], fill=BRASS_DK, outline=OUT)
        draw.rectangle([rvx - 1, rvy - 1, rvx + 1, rvy + 1], fill=BRASS)
        draw.point((rvx - 1, rvy - 1), fill=BRASS_HI)

    # Golden play badge on left
    bx0, by0, bx1, by1 = px0 + 8, py0 + 8, px0 + 38, py1 - 8
    draw.rectangle([bx0, by0, bx1, by1], fill=BRASS, outline=OUT, width=2)
    draw.line([(bx0 + 2, by0 + 2), (bx1 - 2, by0 + 2)], fill=BRASS_HI)
    draw.line([(bx0 + 2, by1 - 2), (bx1 - 2, by1 - 2)], fill=BRASS_DK)
    tri_x = bx0 + 10
    tri_cy = (by0 + by1) // 2
    for step in range(11):
        half = (10 - step) // 2
        draw.line([(tri_x + step, tri_cy - half), (tri_x + step, tri_cy + half)], fill=OUT)

    # Text
    draw_pixel_text(img, px0 + 50, py0 + 15, "TARAYICIDA OYNA", 2, CREAM, BRASS_HI, centered=False, tracking=1, bold=False)
    draw_pixel_text(img, px0 + 50, py0 + 33, "KOÇRUNNER • WEB", 1, BRASS_HI, None, centered=False, tracking=1, bold=False)

    out = img.resize((W * 2, H * 2), Image.Resampling.NEAREST)
    out.save(DOCS_ASSETS / "play_web_button.png")


def main() -> None:
    emb = extract_clean_logo()
    build_map_preview()
    build_boot_splash(emb)
    build_readme_button()
    print("BRAND_ASSETS_OK")


if __name__ == "__main__":
    main()
