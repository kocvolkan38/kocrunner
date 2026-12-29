#!/usr/bin/env python3
"""
KocRunner v0.3.0 — KocValley-Grade Pixel-Art Generator!
Produces:
1) Authoritative 256x256 terrain grid (`godot/data/map1_terrain.png`)
2) Pre-baked organic KocValley-quality 2:1 isometric ground chunks (`godot/assets/sprites/chunks/c_X_Y.png`,
   zero diamond grid seams, feathered mud trails, curved tire ruts, puddles, weathered asphalt with cracks/dashes,
   sandy pebbled riverbanks, shimmering river water, wildflower meadows, mossy rock cliffs — 0.0ms runtime baking!)
3) UV-textured KocValley-quality 2:1 isometric hero buildings (staggered brick courses, terracotta shingles,
   corrugated rusted metal, stone+moss foundations, warm glowing windows with mullions & glint, nazar boncugu!)
4) High-detail beveled/curved KocValley-grade 8-dir isometric vehicles (glossy #25465f/#8fd0e4 windshields,
   slatted grilles, glowing headlights, turn signals, mud splatters, wood planks, bark logs, 5-lug rims)
5) Crisp transparent Nano Banana hero portraits extracted from design/concepts/vehicles_*.jpg for Garage/Shop
6) High-res live composite visual QA preview (`design/preview_kocvalley_qa.png`)
"""

from __future__ import annotations

import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
CONCEPTS = ROOT / "design" / "concepts"
SPR = ROOT / "godot" / "assets" / "sprites"
VEH_DIR = SPR / "vehicles"
ENV_DIR = SPR / "env"
CHUNK_DIR = SPR / "chunks"
DATA_DIR = ROOT / "godot" / "data"

for d in (VEH_DIR, ENV_DIR, CHUNK_DIR, DATA_DIR):
    d.mkdir(parents=True, exist_ok=True)

OUT = np.array([35, 21, 14], dtype=np.uint8)         # #23150e
WARM_HI = np.array([255, 240, 207], dtype=np.float32) # #fff0cf
COOL_SH = np.array([29, 20, 32], dtype=np.float32)    # #1d1420

LIGHT_DIR = np.array([-0.52, -0.44, 0.73], dtype=np.float32)
LIGHT_DIR /= np.linalg.norm(LIGHT_DIR)

# Surface enum matching TerrainMap.Surf
S_GRASS, S_DIRT, S_GRAVEL, S_ASPHALT, S_MUD, S_ROCK, S_WATER, S_BRIDGE = range(8)


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def up(rgb: tuple[int, int, int], a: float) -> tuple[int, int, int]:
    c = np.array(rgb, dtype=np.float32) * (1.0 - a) + WARM_HI * a
    return tuple(int(v) for v in np.clip(np.round(c), 24, 255))


def dn(rgb: tuple[int, int, int], a: float) -> tuple[int, int, int]:
    c = np.array(rgb, dtype=np.float32) * (1.0 - a) + COOL_SH * a
    return tuple(int(v) for v in np.clip(np.round(c), 24, 255))


def vnoise(x: np.ndarray, y: np.ndarray, seed: float = 0.0) -> np.ndarray:
    """Fast vectorized smooth 2D value noise in [0, 1]."""
    ix = np.floor(x)
    iy = np.floor(y)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)

    def h(px, py):
        v = np.sin(px * 127.1 + py * 311.7 + seed * 74.7) * 43758.5453
        return v - np.floor(v)

    a = h(ix, iy)
    b = h(ix + 1.0, iy)
    c = h(ix, iy + 1.0)
    d = h(ix + 1.0, iy + 1.0)
    return (a * (1.0 - ux) + b * ux) * (1.0 - uy) + (c * (1.0 - ux) + d * ux) * uy


def fbm2(x: np.ndarray, y: np.ndarray, seed: float = 0.0) -> np.ndarray:
    return (
        vnoise(x, y, seed) * 0.55
        + vnoise(x * 2.07, y * 2.07, seed + 13.0) * 0.30
        + vnoise(x * 4.21, y * 4.21, seed + 29.0) * 0.15
    )


def dist_seg_grid(gx: np.ndarray, gy: np.ndarray, a: tuple[float, float], b: tuple[float, float]) -> np.ndarray:
    abx, aby = b[0] - a[0], b[1] - a[1]
    l2 = abx * abx + aby * aby
    if l2 < 1e-6:
        return np.hypot(gx - a[0], gy - a[1])
    t = np.clip(((gx - a[0]) * abx + (gy - a[1]) * aby) / l2, 0.0, 1.0)
    return np.hypot(gx - (a[0] + abx * t), gy - (a[1] + aby * t))


# ---------------------------------------------------------------------------
# 1. KARACAM VADISI FIELD + ORGANIC KOCVALLEY GROUND CHUNKS (0ms RUNTIME!)
# ---------------------------------------------------------------------------

ASPHALT_SEGS = [
    ((18, 128), (64, 128)),
    ((64, 128), (82, 118)),
    ((82, 118), (120, 102)),
    ((82, 118), (92, 92)),
    ((92, 92), (68, 74)),
]
GRAVEL_SEGS = [
    ((68, 74), (48, 52)),
    ((48, 52), (62, 34)),
    ((134, 102), (188, 66)),
    ((188, 66), (204, 152)),
    ((204, 152), (218, 224)),
    ((138, 166), (204, 152)),
]
MUD_SEGS = [
    ((78, 118), (74, 165)),
    ((74, 165), (58, 198)),
    ((58, 198), (74, 212)),
    ((74, 212), (124, 166)),
    ((188, 66), (224, 48)),
    ((92, 92), (126, 132)),
    ((126, 132), (188, 66)),
    ((62, 34), (146, 26)),
    ((146, 26), (212, 74)),
]

WATER_LEVEL = 1.65


def eval_valley_fields(gx: np.ndarray, gy: np.ndarray):
    """Evaluates continuous height, river distance, road distances, surface, and mud depth."""
    n = fbm2(gx * 0.032, gy * 0.032, 3.0)
    h = 2.6 + n * 4.2

    # NW Quarry & mountain peak
    qd = np.clip(1.0 - np.hypot(gx - 48.0, gy - 45.0) / 78.0, 0.0, 1.0)
    h = np.where((gx < 105) & (gy < 95), h + qd * 7.8, h)

    # North Smoky Peak
    pd = np.clip(1.0 - np.hypot(gx - 150.0, gy - 26.0) / 65.0, 0.0, 1.0)
    h = np.where((gy < 60) & (gx > 110), h + pd * 8.5, h)

    # SW Swamp basin
    sd = np.clip(1.0 - np.hypot(gx - 68.0, gy - 206.0) / 68.0, 0.0, 1.0)
    h = np.where((gx < 115) & (gy > 155), h * (1.0 - sd * 0.82) + 1.85 * (sd * 0.82), h)

    # Town & Garage flat
    town_d = np.hypot(gx - 78.0, gy - 118.0)
    tw = np.clip(1.0 - town_d / 28.0, 0.0, 1.0) * 0.88
    h = h * (1.0 - tw) + 3.0 * tw

    # River carving
    rx = 128.0 + np.sin(gy * 0.045) * 9.5 + np.cos(gy * 0.022) * 5.0
    rdist = np.abs(gx - rx)
    rwid = 6.2 + np.sin(gy * 0.09) * 1.4
    is_ford = np.abs(gy - 132.0) < 6.0
    rk = np.clip(1.0 - rdist / (rwid + 5.0), 0.0, 1.0)
    bed = np.where(is_ford, 1.28, 0.45)
    h = h * (1.0 - rk * rk) + bed * (rk * rk)

    # Road distance fields
    da = np.full_like(gx, 999.0)
    for a, b in ASPHALT_SEGS:
        da = np.minimum(da, dist_seg_grid(gx, gy, a, b))
    dg = np.full_like(gx, 999.0)
    for a, b in GRAVEL_SEGS:
        dg = np.minimum(dg, dist_seg_grid(gx, gy, a, b))
    dm = np.full_like(gx, 999.0)
    for a, b in MUD_SEGS:
        dm = np.minimum(dm, dist_seg_grid(gx, gy, a, b))

    edge_wob = (vnoise(gx * 0.42, gy * 0.42, 71.0) - 0.5) * 0.95
    mud_n = vnoise(gx * 0.14, gy * 0.14, 19.0)

    surf = np.full(gx.shape, S_GRASS, dtype=np.uint8)
    mud = np.zeros_like(gx)

    # Base biomes
    is_rock = (gx < 100) & (gy < 85) & (h > 6.4)
    surf = np.where(is_rock, S_ROCK, surf)

    is_swamp = (gx < 112) & (gy > 162) & ((h < 3.15) | (np.hypot(gx - 68.0, gy - 206.0) < 42.0))
    surf = np.where(is_swamp, S_MUD, surf)
    mud = np.where(is_swamp, 0.55 + mud_n * 0.45, mud)

    # Roads with organic feathered edges (KocValley zone_ground.gd style!)
    is_mud_road = (dm + edge_wob * 0.85) < 2.45
    is_swamp_road = is_mud_road & (gx < 115) & (gy > 155)
    is_mud_pocket = is_mud_road & (mud_n < 0.45)
    surf = np.where(is_mud_road, np.where(is_swamp_road | is_mud_pocket, S_MUD, S_DIRT), surf)
    mud = np.where(is_mud_road, np.where(is_swamp_road | is_mud_pocket, np.maximum(mud, 0.52), 0.18), mud)

    is_grav_road = (dg + edge_wob * 0.65) < 2.45
    surf = np.where(is_grav_road, S_GRAVEL, surf)
    mud = np.where(is_grav_road, 0.06, mud)

    # Town asphalt yard around Garage + Fuel Station
    is_town_yard = (np.abs(gx - 78.0) < 7.5) & (np.abs(gy - 118.0) < 6.0)
    is_asph_road = ((da + edge_wob * 0.22) < 2.55) | is_town_yard
    surf = np.where(is_asph_road, S_ASPHALT, surf)
    mud = np.where(is_asph_road, 0.0, mud)

    # Water overrides everything except bridges
    is_water = h < WATER_LEVEL
    surf = np.where(is_water, S_WATER, surf)
    mud = np.where(is_water, np.where(is_ford, 0.35, 0.65), mud)

    return h, surf, mud, da, dg, dm, rdist, rwid


def build_authoritative_terrain_and_chunks() -> None:
    # 1) Save authoritative 256x256 physics map1_terrain.png
    yy, xx = np.mgrid[0:256, 0:256].astype(np.float32)
    h, surf, mud, *_ = eval_valley_fields(xx, yy)
    grid_rgba = np.zeros((256, 256, 4), dtype=np.uint8)
    grid_rgba[:, :, 0] = np.clip(np.round(h * 16.0), 0, 255).astype(np.uint8)   # height in 1/16m steps (0..15.9m)
    grid_rgba[:, :, 1] = surf                                                   # TerrainMap.Surf enum
    grid_rgba[:, :, 2] = np.clip(np.round(mud * 200.0), 0, 255).astype(np.uint8) # mud depth [0..1.25]
    grid_rgba[:, :, 3] = 255
    Image.fromarray(grid_rgba, "RGBA").save(DATA_DIR / "map1_terrain.png")
    print("Saved authoritative 256x256 terrain grid: godot/data/map1_terrain.png")

    # 2) Pre-bake organic KocValley-quality 2:1 isometric ground chunks!
    # World iso space in 1x art pixels:
    # ix = (gx - gy) * 16.0  -> range [-4096, +4096] (width 8192)
    # iy = (gx + gy) * 8.0   -> range [0, +4096]    (height 4096)
    # Split into 16 x 8 = 128 crisp 512x512 art-pixel chunks (drawn at 2x = 1024x1024 world px each!).
    # Each pixel is evaluated directly in continuous world space -> ZERO diamond grid look,
    # authentic KocValley VEG spring grass, flowers, organic mud ruts, puddles, asphalt cracks & river!
    CW, CH = 512, 512
    # KocValley exact VEG["spring"] palette!
    veg_pal = np.array([
        hex_rgb("#46813a"),
        hex_rgb("#589b45"),
        hex_rgb("#64a94c"),
        hex_rgb("#70b455"),
        hex_rgb("#8fcb6a"),
    ], dtype=np.uint8)
    flower_pal = np.array([
        hex_rgb("#ff8fb1"),
        hex_rgb("#fff6da"),
        hex_rgb("#ffd84f"),
        hex_rgb("#b48cf0"),
    ], dtype=np.uint8)

    # Clear old chunk PNGs
    for old in CHUNK_DIR.glob("*.png"):
        old.unlink()

    built = 0
    for cy in range(8):
        for cx in range(16):
            # Chunk art-pixel bounds
            ix0 = -4096 + cx * CW
            iy0 = cy * CH

            # Quick skip chunks totally outside the 256x256 diamond
            corners_ix = np.array([ix0, ix0 + CW, ix0, ix0 + CW], dtype=np.float32)
            corners_iy = np.array([iy0, iy0, iy0 + CH, iy0 + CH], dtype=np.float32)
            cgx = (corners_ix / 16.0 + corners_iy / 8.0) * 0.5
            cgy = (corners_iy / 8.0 - corners_ix / 16.0) * 0.5
            if cgx.max() < -2 or cgx.min() > 258 or cgy.max() < -2 or cgy.min() > 258:
                continue

            py, px = np.mgrid[0:CH, 0:CW].astype(np.float32)
            ix = ix0 + px
            iy = iy0 + py
            gx = (ix / 16.0 + iy / 8.0) * 0.5
            gy = (iy / 8.0 - ix / 16.0) * 0.5

            inside = (gx >= 0.0) & (gx < 256.0) & (gy >= 0.0) & (gy < 256.0)
            if not np.any(inside):
                continue

            gx_c = np.clip(gx, 0.0, 255.9)
            gy_c = np.clip(gy, 0.0, 255.9)
            h, surf, mud, da, dg, dm, rdist, rwid = eval_valley_fields(gx_c, gy_c)
            # Slope shading from top-left sunlight (gentle organic relief!)
            h_dx = eval_valley_fields(np.clip(gx_c + 0.6, 0, 255.9), gy_c)[0] - h
            h_dy = eval_valley_fields(gx_c, np.clip(gy_c + 0.6, 0, 255.9))[0] - h
            slope_lit = np.clip(-(h_dx + h_dy) * 0.45, -0.35, 0.35)

            # Organic multi-scale pixel texture noise (exact KocValley zone_ground feel!)
            n_big = fbm2(ix * 0.025, iy * 0.025, 11.0)
            n_med = vnoise(ix * 0.14, iy * 0.14, 23.0)
            hsh = np.sin(ix * 12.9898 + iy * 78.233) * 43758.5453
            hsh = hsh - np.floor(hsh)

            rgb = np.zeros((CH, CW, 3), dtype=np.float32)

            # 1) GRASS (KocValley lush 5-tone meadow + calm organic clusters + sparse cozy wildflowers!)
            g_idx = np.clip(np.floor((n_big * 0.72 + n_med * 0.22 + slope_lit * 0.45 + hsh * 0.06) * 4.6), 0, 4).astype(np.int32)
            grass_rgb = veg_pal[g_idx].astype(np.float32)
            # Subtle grass tuft shadows & sparse cozy wildflowers (never salt confetti!)
            tuft = (hsh > 0.975) & (n_med > 0.52)
            grass_rgb[tuft] = np.array([58, 110, 51], dtype=np.float32)
            flw = (hsh > 0.9982) & (n_big > 0.52)
            if np.any(flw):
                f_idx = (np.floor(hsh * 997.0).astype(np.int32) % 4)[flw]
                grass_rgb[flw] = flower_pal[f_idx]
            rgb = grass_rgb

            # 2) DIRT (KocValley warm earthy ochre + pebbles + wheel tracks)
            m_dirt = surf == S_DIRT
            if np.any(m_dirt):
                dtone = n_big * 0.5 + n_med * 0.35 + hsh * 0.15
                d_col = np.where(dtone[:, :, None] > 0.58, [166, 136, 98], np.where(dtone[:, :, None] > 0.32, [148, 118, 86], [124, 96, 68]))
                # Parallel wheel ruts along dirt trail
                rut_band = np.abs(dm - 0.85) < 0.28
                d_col = np.where(rut_band[:, :, None], d_col * 0.80, d_col)
                rgb = np.where(m_dirt[:, :, None], d_col, rgb)

            # 3) MUD (Deep sculpted wet bog + dark parallel tire ruts + glistening puddle sheen!)
            m_mud = surf == S_MUD
            if np.any(m_mud):
                mtone = n_big * 0.45 + n_med * 0.35 + hsh * 0.20
                m_col = np.where(mtone[:, :, None] > 0.62, [112, 72, 44], np.where(mtone[:, :, None] > 0.34, [86, 52, 31], [62, 36, 21]))
                rut_m = (np.abs(dm - 0.88) < 0.32) | ((n_med < 0.26) & (mud > 0.55))
                m_col = np.where(rut_m[:, :, None], [48, 28, 16], m_col)
                # Glistening standing-water puddles inside deep mud (like KocValley puddles!)
                puddle = (n_big < 0.34) & (mud > 0.58) & (n_med < 0.46)
                m_col = np.where(puddle[:, :, None], [74, 108, 128], m_col)
                puddle_hi = puddle & (n_med < 0.24)
                m_col = np.where(puddle_hi[:, :, None], [128, 166, 186], m_col)
                rgb = np.where(m_mud[:, :, None], m_col, rgb)

            # 4) GRAVEL (Neutral cool stone verge & mountain road, R-B <= 18)
            m_grav = surf == S_GRAVEL
            if np.any(m_grav):
                gt = n_med * 0.55 + hsh * 0.45
                g_col = np.where(gt[:, :, None] > 0.68, [164, 162, 156], np.where(gt[:, :, None] > 0.34, [142, 140, 136], [116, 114, 112]))
                rgb = np.where(m_grav[:, :, None], g_col, rgb)

            # 5) ROCK (Quarry terraced slate + cliff shade)
            m_rock = surf == S_ROCK
            if np.any(m_rock):
                rt = n_big * 0.5 + n_med * 0.35 + hsh * 0.15 + slope_lit * 0.5
                r_col = np.where(rt[:, :, None] > 0.65, [148, 154, 164], np.where(rt[:, :, None] > 0.38, [112, 118, 128], [78, 84, 94]))
                rgb = np.where(m_rock[:, :, None], r_col, rgb)

            # 6) ASPHALT (KocValley weathered speckled asphalt + gravel edge + white border + yellow dashes!)
            m_asph = surf == S_ASPHALT
            if np.any(m_asph):
                at = n_big * 0.4 + n_med * 0.35 + hsh * 0.25
                a_col = np.where(at[:, :, None] > 0.72, [82, 80, 88], np.where(at[:, :, None] > 0.25, [72, 70, 77], [58, 57, 64]))
                # Road cracks
                crack = (np.abs(n_med - 0.5) < 0.012) & (hsh > 0.4)
                a_col = np.where(crack[:, :, None], [44, 42, 48], a_col)
                # Worn white edge line & dashed yellow centerline (exact KocValley valley_ground style!)
                white_edge = (da > 2.02) & (da < 2.24) & (hsh > 0.22)
                a_col = np.where(white_edge[:, :, None], [224, 218, 204], a_col)
                dash = (da < 0.24) & ((np.floor((gx_c + gy_c) * 1.1).astype(np.int32) % 2) == 0) & (hsh > 0.18)
                a_col = np.where(dash[:, :, None], [240, 202, 62], a_col)
                rgb = np.where(m_asph[:, :, None], a_col, rgb)

            # 7) RIVER & ORGANIC PEBBLED SHORELINE (KocValley river + concept_world_iso foam rapids!)
            shore = (surf != S_WATER) & (h < WATER_LEVEL + 0.38) & (surf != S_ASPHALT)
            if np.any(shore):
                sh_col = np.where(hsh[:, :, None] > 0.55, [178, 154, 118], [146, 124, 94])
                rgb = np.where(shore[:, :, None], sh_col, rgb)

            m_wat = surf == S_WATER
            if np.any(m_wat):
                depth = np.clip(WATER_LEVEL - h, 0.0, 1.3)
                w_col = np.where(depth[:, :, None] < 0.32, [104, 174, 218], np.where(depth[:, :, None] < 0.72, [54, 132, 194], [34, 92, 154]))
                # Sparkling white rapids & foam bands
                foam = ((np.sin(gy_c * 3.8 + n_med * 6.0) > 0.78) & (hsh > 0.45)) | ((depth < 0.16) & (hsh > 0.48))
                w_col = np.where(foam[:, :, None], [228, 240, 248], w_col)
                rgb = np.where(m_wat[:, :, None], w_col, rgb)

            # Apply gentle KocValley warm/cool terrain relief shading
            shade_mul = np.clip(1.0 + slope_lit * 0.48, 0.76, 1.18)
            rgb = np.clip(np.round(rgb * shade_mul[:, :, None]), 24, 255).astype(np.uint8)

            out_rgba = np.zeros((CH, CW, 4), dtype=np.uint8)
            out_rgba[inside, :3] = rgb[inside]
            out_rgba[inside, 3] = 255
            Image.fromarray(out_rgba, "RGBA").save(CHUNK_DIR / f"c_{cx}_{cy}.png", optimize=True)
            built += 1

    print(f"Pre-baked {built} organic KocValley-quality 512x512 terrain chunks (0ms runtime bake!).")


# ---------------------------------------------------------------------------
# 2. UV-TEXTURED KOCVALLEY-GRADE 3D->PIXEL RENDERER (BRICKS, SHINGLES, GLASS, SHINE!)
# ---------------------------------------------------------------------------

class TexturedIsoCanvas:
    """High-craft 45°/30.0° orthographic 3D-to-pixel renderer with KocValley hand-pixelated materials."""

    def __init__(self, w: int, h: int, cx: float, cy: float, scale: float = 16.0):
        self.w = w
        self.h = h
        self.cx = cx
        self.cy = cy
        self.scale = scale
        self.color = np.zeros((h, w, 3), dtype=np.uint8)
        self.alpha = np.zeros((h, w), dtype=np.uint8)
        self.depth = np.full((h, w), -1e9, dtype=np.float32)
        self.part_id = np.zeros((h, w), dtype=np.uint16)
        self._pid = 1

    def add_box(
        self,
        center: tuple[float, float, float],
        size: tuple[float, float, float],
        rgb: tuple[int, int, int],
        yaw: float = 0.0,
        pitch: float = 0.0,
        mat: str = "paint",
        bevel: float = 0.0,
        mud_z: float = -99.0,
        stripe: tuple[float, float, tuple[int, int, int]] | None = None,
    ) -> None:
        pid = self._pid
        self._pid += 1
        cx, cy, cz = center
        lx, ly, lz = size
        ca, sa = math.cos(yaw), math.sin(yaw)
        cp, sp = math.cos(pitch), math.sin(pitch)

        step = max(0.026, 0.36 / self.scale)
        nx = max(3, int(math.ceil(lx / step)))
        ny = max(3, int(math.ceil(ly / step)))
        nz = max(3, int(math.ceil(lz / step)))
        xs = np.linspace(-lx * 0.5, lx * 0.5, nx, dtype=np.float32)
        ys = np.linspace(-ly * 0.5, ly * 0.5, ny, dtype=np.float32)
        zs = np.linspace(-lz * 0.5, lz * 0.5, nz, dtype=np.float32)

        faces = [
            (xs, ys, 2, lz * 0.5, (0.0, 0.0, 1.0), lx, ly),
            (xs, ys, 2, -lz * 0.5, (0.0, 0.0, -1.0), lx, ly),
            (xs, zs, 1, ly * 0.5, (0.0, 1.0, 0.0), lx, lz),
            (xs, zs, 1, -ly * 0.5, (0.0, -1.0, 0.0), lx, lz),
            (ys, zs, 0, lx * 0.5, (1.0, 0.0, 0.0), ly, lz),
            (ys, zs, 0, -lx * 0.5, (-1.0, 0.0, 0.0), ly, lz),
        ]

        for u_arr, v_arr, axis, cval, lnorm, ulen, vlen in faces:
            nx0, ny0, nz0 = lnorm
            nx1 = nx0 * cp + nz0 * sp
            nz1 = -nx0 * sp + nz0 * cp
            wnx = nx1 * ca - ny0 * sa
            wny = nx1 * sa + ny0 * ca
            wnz = nz1
            if (wnx + wny + wnz * 0.65) < -0.15:
                continue

            ndl = float(wnx * LIGHT_DIR[0] + wny * LIGHT_DIR[1] + wnz * LIGHT_DIR[2])
            if ndl > 0.58:
                base_col = up(rgb, 0.22)
            elif ndl > 0.20:
                base_col = rgb
            elif ndl > -0.18:
                base_col = dn(rgb, 0.22)
            else:
                base_col = dn(rgb, 0.38)

            ug, vg = np.meshgrid(u_arr, v_arr, indexing="ij")
            ug = ug.ravel()
            vg = vg.ravel()

            # Optional smooth corner beveling (eliminates Lego cube edges on vehicles!)
            if bevel > 0.0:
                eu = np.abs(ug) / max(0.01, ulen * 0.5)
                ev = np.abs(vg) / max(0.01, vlen * 0.5)
                keep = (np.maximum(0.0, eu - (1.0 - bevel)) ** 2 + np.maximum(0.0, ev - (1.0 - bevel)) ** 2) <= (bevel * bevel * 1.15)
                ug = ug[keep]
                vg = vg[keep]
                if ug.size == 0:
                    continue

            if axis == 2:
                px_l, py_l, pz_l = ug, vg, np.full_like(ug, cval)
            elif axis == 1:
                px_l, py_l, pz_l = ug, np.full_like(ug, cval), vg
            else:
                px_l, py_l, pz_l = np.full_like(ug, cval), ug, vg

            rx = px_l * cp + pz_l * sp
            rz = -px_l * sp + pz_l * cp
            wx = cx + rx * ca - py_l * sa
            wy = cy + rx * sa + py_l * ca
            wz = cz + rz

            sx = np.rint(self.cx + (wx - wy) * self.scale).astype(np.int32)
            sy = np.rint(self.cy + (wx + wy) * (self.scale * 0.5) - wz * (self.scale * 1.18)).astype(np.int32)
            dd = wx + wy + wz * 0.65

            valid = (sx >= 1) & (sx < self.w - 1) & (sy >= 1) & (sy < self.h - 1)
            sx, sy, dd = sx[valid], sy[valid], dd[valid]
            ug_v, vg_v, wz_v = ug[valid], vg[valid], wz[valid]

            for k in range(sx.size):
                ix, iy, dk = int(sx[k]), int(sy[k]), float(dd[k])
                if dk <= self.depth[iy, ix]:
                    continue
                col = base_col
                u_m = float(ug_v[k]) + ulen * 0.5
                v_m = float(vg_v[k]) + vlen * 0.5
                vn = v_m / max(0.01, vlen)
                un = u_m / max(0.01, ulen)
                hh = ((ix * 73 + iy * 151) & 255) / 255.0

                # KocValley hand-pixelated material shaders!
                if mat == "brick":
                    row = int(v_m * 5.2)
                    col_i = int((u_m + (0.16 if row % 2 else 0.0)) * 2.8)
                    mortar = ((v_m * 5.2) % 1.0 < 0.16) or (((u_m + (0.16 if row % 2 else 0.0)) * 2.8) % 1.0 < 0.12)
                    if mortar:
                        col = dn(base_col, 0.28)
                    else:
                        bv = ((row * 31 + col_i * 17) % 5) - 2
                        col = up(base_col, 0.10) if bv > 0 else (dn(base_col, 0.12) if bv < 0 else base_col)
                elif mat == "shingle":
                    row = int(v_m * 4.5)
                    col_i = int((u_m + (0.18 if row % 2 else 0.0)) * 3.4)
                    seam = ((v_m * 4.5) % 1.0 < 0.18) or (((u_m + (0.18 if row % 2 else 0.0)) * 3.4) % 1.0 < 0.12)
                    col = dn(base_col, 0.30) if seam else (up(base_col, 0.12) if (row + col_i) % 3 == 0 else base_col)
                elif mat == "corrugated":
                    rib = int(u_m * 6.5) % 2
                    col = up(base_col, 0.12) if rib == 0 else dn(base_col, 0.14)
                    if hh > 0.90:
                        col = hex_rgb("#7a4a2b")  # KocValley rust spot!
                elif mat == "stone":
                    row = int(v_m * 4.2)
                    seam = ((v_m * 4.2) % 1.0 < 0.18) or (((u_m + (0.22 if row % 2 else 0.0)) * 2.2) % 1.0 < 0.14)
                    col = dn(base_col, 0.32) if seam else (up(base_col, 0.10) if hh > 0.6 else base_col)
                    if vn < 0.25 and hh > 0.72:
                        col = hex_rgb("#589b45")  # KocValley tiny foundation moss!
                elif mat == "wood_planks":
                    seam = ((v_m * 5.0) % 1.0 < 0.16) if axis != 2 else ((u_m * 4.2) % 1.0 < 0.14)
                    col = dn(base_col, 0.28) if seam else (up(base_col, 0.10) if hh > 0.65 else base_col)
                elif mat == "shutter":
                    col = dn(base_col, 0.25) if int(v_m * 8.0) % 2 == 0 else up(base_col, 0.10)
                elif mat == "window":
                    # Warm KocValley window with crossbars & diagonal shine!
                    frame = (un < 0.10 or un > 0.90 or vn < 0.10 or vn > 0.90 or abs(un - 0.5) < 0.06 or abs(vn - 0.5) < 0.06)
                    if frame:
                        col = (58, 34, 20)
                    elif abs((un - vn) - 0.22) < 0.09:
                        col = hex_rgb("#fff6da")
                    else:
                        col = up(hex_rgb("#f5c262"), vn * 0.32)
                elif mat == "glass":
                    # KocValley car windshield: deep #25465f + crisp diagonal #8fd0e4 shine!
                    if abs((un - vn * 0.85) - 0.18) < 0.11 or abs((un - vn * 0.85) + 0.22) < 0.06:
                        col = hex_rgb("#8fd0e4")
                    elif vn > 0.78:
                        col = up(hex_rgb("#25465f"), 0.22)
                    else:
                        col = hex_rgb("#25465f")
                elif mat == "grille":
                    col = hex_rgb("#aab2be") if int(v_m * 10.0) % 2 == 0 else hex_rgb("#26262f")
                elif mat == "hazard":
                    col = hex_rgb("#f2b83a") if int(math.floor(u_m * 3.8)) % 2 == 0 else hex_rgb("#26262f")
                elif mat == "paint":
                    # KocValley beltline specular highlight + shaded rocker + panel seams + mud!
                    if stripe is not None and stripe[0] <= wz_v[k] <= stripe[1]:
                        col = up(stripe[2], 0.14) if ndl > 0.3 else dn(stripe[2], 0.18)
                    elif axis != 2 and 0.68 <= vn <= 0.82:
                        col = up(base_col, 0.16)  # beltline shine!
                    elif axis != 2 and vn < 0.22:
                        col = dn(base_col, 0.18)  # lower rocker shade
                    elif axis == 2 and hh > 0.86:
                        col = up(base_col, 0.08)
                    if wz_v[k] < mud_z and hh > 0.70:
                        col = hex_rgb("#5e3822") if hh > 0.84 else hex_rgb("#7a4f30")

                self.depth[iy, ix] = dk
                self.color[iy, ix] = col
                self.alpha[iy, ix] = 255
                self.part_id[iy, ix] = pid

    def add_wheel(self, center: tuple[float, float, float], radius: float, width: float, yaw: float, rim_hex: str = "#c9ced8") -> None:
        pid = self._pid
        self._pid += 1
        cx, cy, cz = center
        ca, sa = math.cos(yaw), math.sin(yaw)
        step = max(0.025, 0.34 / self.scale)
        n_ang = max(24, int(2 * math.pi * radius / step))
        n_w = max(5, int(width / step))
        angs = np.linspace(0, 2 * math.pi, n_ang, endpoint=False)
        ws = np.linspace(-width * 0.5, width * 0.5, n_w)
        rim_rgb = hex_rgb(rim_hex)

        for a in angs:
            lx, lz = math.cos(a) * radius, math.sin(a) * radius
            wnx, wny, wnz = math.cos(a) * ca, math.cos(a) * sa, math.sin(a)
            ndl = float(wnx * LIGHT_DIR[0] + wny * LIGHT_DIR[1] + wnz * LIGHT_DIR[2])
            lug = int(a * 7.5) % 2 == 0
            tread = up((38, 36, 42), 0.14) if (lug and ndl > 0.25) else ((30, 28, 34) if lug else (48, 44, 46))
            for ly in ws:
                wx = cx + lx * ca - ly * sa
                wy = cy + lx * sa + ly * ca
                wz = cz + lz
                ix = int(round(self.cx + (wx - wy) * self.scale))
                iy = int(round(self.cy + (wx + wy) * (self.scale * 0.5) - wz * (self.scale * 1.18)))
                dk = wx + wy + wz * 0.65
                if 1 <= ix < self.w - 1 and 1 <= iy < self.h - 1 and dk > self.depth[iy, ix]:
                    self.depth[iy, ix] = dk
                    self.color[iy, ix] = tread
                    self.alpha[iy, ix] = 255
                    self.part_id[iy, ix] = pid

        for side in (-1.0, 1.0):
            ly = side * width * 0.5
            ndl = float((-side * sa) * LIGHT_DIR[0] + (side * ca) * LIGHT_DIR[1])
            tire_s = up((44, 42, 48), 0.10) if ndl > 0.1 else (34, 32, 38)
            rim_s = up(rim_rgb, 0.18) if ndl > 0.1 else dn(rim_rgb, 0.18)
            hub_s = dn(rim_rgb, 0.45)
            for r in np.linspace(0.0, radius * 0.96, max(7, int(radius / step))):
                for a in angs:
                    lx, lz = math.cos(a) * r, math.sin(a) * r
                    wx = cx + lx * ca - ly * sa
                    wy = cy + lx * sa + ly * ca
                    wz = cz + lz
                    ix = int(round(self.cx + (wx - wy) * self.scale))
                    iy = int(round(self.cy + (wx + wy) * (self.scale * 0.5) - wz * (self.scale * 1.18)))
                    dk = wx + wy + wz * 0.65
                    if 1 <= ix < self.w - 1 and 1 <= iy < self.h - 1 and dk > self.depth[iy, ix]:
                        if r < radius * 0.20:
                            col = hub_s
                        elif r < radius * 0.55:
                            # 5-lug holes on steel rim!
                            col = hub_s if (radius * 0.30 < r < radius * 0.46 and (int(a * 5.0 / math.pi) % 2 == 0)) else rim_s
                        else:
                            col = tire_s
                        self.depth[iy, ix] = dk
                        self.color[iy, ix] = col
                        self.alpha[iy, ix] = 255
                        self.part_id[iy, ix] = pid

    def finalize(self) -> Image.Image:
        out = np.zeros((self.h, self.w, 4), dtype=np.uint8)
        fg = self.alpha > 0
        out[fg, :3] = self.color[fg]
        out[fg, 3] = 255
        for y in range(1, self.h - 1):
            for x in range(1, self.w - 1):
                if not fg[y, x]:
                    if fg[y - 1, x] or fg[y + 1, x] or fg[y, x - 1] or fg[y, x + 1]:
                        out[y, x] = (OUT[0], OUT[1], OUT[2], 255)
                else:
                    p0 = self.part_id[y, x]
                    d0 = self.depth[y, x]
                    if (self.part_id[y - 1, x] != p0 and self.depth[y - 1, x] - d0 > 0.24) or \
                       (self.part_id[y, x - 1] != p0 and self.depth[y, x - 1] - d0 > 0.24):
                        c = out[y, x, :3].astype(np.float32) * 0.62 + OUT.astype(np.float32) * 0.38
                        out[y, x, :3] = np.clip(np.round(c), 24, 255).astype(np.uint8)
        return Image.fromarray(out, "RGBA")


# ---------------------------------------------------------------------------
# 3. KOCVALLEY-QUALITY TEXTURED HERO BUILDINGS & BRIDGES
# ---------------------------------------------------------------------------

def build_kocvalley_buildings() -> None:
    brick_tan = hex_rgb("#cbb48c")
    stone = hex_rgb("#7c7a7e")
    terracotta = hex_rgb("#b84230")
    metal_blue = hex_rgb("#3e6b9c")
    timber = hex_rgb("#8c5630")
    wood_lt = hex_rgb("#c48c54")
    dark_bay = hex_rgb("#1e1a1c")
    shutter = hex_rgb("#8c929e")
    red_tool = hex_rgb("#c43c30")
    brass = hex_rgb("#f2b83a")
    plaster = hex_rgb("#e8dec8")

    # 1. Ana Garaj (KocValley b_shop_player + b_garage DNA: brick walls, blue corrugated rusted roof,
    #    stone+moss base, roller shutter, red toolbox, timber annex, brick chimney, nazar boncugu!)
    cv = TexturedIsoCanvas(128, 100, 64, 72, 11.4)
    cv.add_box((0.0, 0.0, 0.26), (4.8, 3.6, 0.52), stone, mat="stone")
    cv.add_box((0.0, 0.0, 1.50), (4.6, 3.4, 2.00), brick_tan, mat="brick")
    # Open garage bay + shutter + red toolbox inside
    cv.add_box((2.28, 0.0, 1.12), (0.20, 2.05, 1.62), dark_bay, mat="paint")
    cv.add_box((2.32, 0.0, 1.58), (0.14, 1.96, 0.72), shutter, mat="shutter")
    cv.add_box((2.26, -0.58, 0.62), (0.22, 0.44, 0.42), red_tool, mat="paint")
    # Signature KocValley Nazar Boncugu above garage bay!
    cv.add_box((2.36, 0.0, 2.15), (0.10, 0.30, 0.26), hex_rgb("#2456d6"), mat="paint")
    cv.add_box((2.39, 0.0, 2.15), (0.08, 0.14, 0.14), hex_rgb("#fff6da"), mat="paint")
    # Glowing side window
    cv.add_box((0.2, 1.72, 1.45), (1.15, 0.14, 0.84), hex_rgb("#f5c262"), mat="window")
    # Corrugated rusted blue roof (b_shop_player style!)
    for k in range(5):
        cv.add_box((0.0, 0.0, 2.58 + k * 0.22), (4.9 - k * 0.32, 3.8 - k * 0.58, 0.24), metal_blue, mat="corrugated")
    # Brick chimney + wooden side shed
    cv.add_box((-1.55, -1.05, 3.55), (0.62, 0.62, 1.05), terracotta, mat="brick")
    cv.add_box((-2.75, 0.35, 0.96), (1.15, 2.25, 1.30), timber, mat="wood_planks")
    cv.finalize().save(ENV_DIR / "b_garage.png")

    # 2. Vadi Petrol (KocValley b_gas_station DNA: cream plaster, red-gold fascia, stone base, twin pumps)
    cv = TexturedIsoCanvas(112, 88, 56, 64, 11.2)
    cv.add_box((0.0, 0.0, 0.14), (4.6, 3.5, 0.28), stone, mat="stone")
    cv.add_box((-1.25, -0.55, 1.08), (1.95, 1.85, 1.68), plaster, mat="brick")
    cv.add_box((-0.26, -0.55, 1.15), (0.14, 1.18, 0.78), hex_rgb("#f5c262"), mat="window")
    for px, py in [(1.45, -1.25), (1.45, 1.25), (-0.45, 1.25)]:
        cv.add_box((px, py, 1.25), (0.24, 0.24, 2.15), hex_rgb("#48464d"), mat="paint")
    cv.add_box((0.55, 0.15, 2.42), (3.95, 3.30, 0.38), terracotta, mat="paint", stripe=(2.24, 2.34, brass))
    cv.add_box((1.22, -0.22, 0.80), (0.44, 0.48, 1.08), red_tool, mat="paint", stripe=(0.95, 1.22, plaster))
    cv.add_box((1.22, 0.68, 0.80), (0.44, 0.48, 1.08), red_tool, mat="paint", stripe=(0.95, 1.22, plaster))
    cv.finalize().save(ENV_DIR / "b_fuel.png")

    # 3. Kereste Fabrikasi (Sawmill: stone+timber walls, terracotta shingle roof, side porch & sawdust!)
    cv = TexturedIsoCanvas(128, 98, 62, 70, 11.0)
    cv.add_box((0.0, 0.0, 0.36), (5.0, 3.5, 0.72), stone, mat="stone")
    cv.add_box((-0.3, 0.0, 1.56), (4.2, 3.2, 1.78), brick_tan, mat="brick")
    cv.add_box((1.78, 0.0, 1.20), (0.20, 1.70, 1.42), dark_bay, mat="paint")
    for k in range(5):
        cv.add_box((-0.3, 0.0, 2.52 + k * 0.22), (4.55 - k * 0.28, 3.6 - k * 0.56, 0.24), terracotta, mat="shingle")
    # Timber porch + cut lumber stacks
    cv.add_box((0.25, 2.25, 1.52), (2.7, 1.45, 0.20), timber, mat="wood_planks")
    cv.add_box((1.35, 2.75, 0.82), (0.22, 0.22, 1.32), timber, mat="wood_planks")
    cv.add_box((-0.85, 2.75, 0.82), (0.22, 0.22, 1.32), timber, mat="wood_planks")
    cv.add_box((0.25, 2.12, 0.66), (1.95, 0.90, 0.58), wood_lt, mat="wood_planks")
    cv.finalize().save(ENV_DIR / "b_sawmill.png")

    # 4. Kasaba Deposu (Brick warehouse + corrugated roof + crates)
    cv = TexturedIsoCanvas(116, 90, 58, 64, 11.0)
    cv.add_box((0.0, 0.0, 0.26), (4.7, 3.4, 0.52), stone, mat="stone")
    cv.add_box((0.0, 0.0, 1.48), (4.5, 3.2, 1.98), plaster, mat="brick")
    cv.add_box((2.24, 0.0, 1.20), (0.16, 1.88, 1.48), shutter, mat="shutter")
    for k in range(4):
        cv.add_box((0.0, 0.0, 2.54 + k * 0.22), (4.7 - k * 0.26, 3.55 - k * 0.64, 0.24), metal_blue, mat="corrugated")
    cv.add_box((2.72, 1.0, 0.62), (0.76, 0.76, 0.68), wood_lt, mat="wood_planks")
    cv.finalize().save(ENV_DIR / "b_warehouse.png")

    # 5. Kaya Ocagi, Ciftlik, Baraj, Gozetleme Kulesi
    cv = TexturedIsoCanvas(108, 86, 54, 62, 11.0)
    cv.add_box((0.0, 0.0, 0.45), (4.3, 3.3, 0.90), stone, mat="stone")
    cv.add_box((-0.6, -0.4, 1.68), (2.4, 2.2, 1.68), hex_rgb("#5a6270"), mat="corrugated")
    cv.add_box((1.1, 0.4, 1.48), (1.45, 1.45, 1.12), hex_rgb("#c9743a"), mat="paint")
    cv.add_box((-0.6, -0.4, 2.68), (2.6, 2.4, 0.26), brass, mat="hazard")
    cv.finalize().save(ENV_DIR / "b_quarry.png")

    cv = TexturedIsoCanvas(114, 92, 57, 66, 11.0)
    cv.add_box((-0.5, 0.0, 1.18), (3.5, 2.85, 1.98), hex_rgb("#a8382c"), mat="wood_planks")
    for k in range(5):
        cv.add_box((-0.5, 0.0, 2.22 + k * 0.22), (3.7 - k * 0.18, 3.15 - k * 0.56, 0.24), hex_rgb("#6b4727"), mat="shingle")
    cv.add_box((1.82, -0.6, 1.68), (1.18, 1.18, 3.05), hex_rgb("#c0c6ce"), mat="corrugated", bevel=0.35)
    cv.add_box((1.82, -0.6, 3.28), (1.24, 1.24, 0.34), metal_blue, mat="shingle", bevel=0.35)
    cv.finalize().save(ENV_DIR / "b_farm.png")

    cv = TexturedIsoCanvas(122, 94, 61, 68, 10.6)
    cv.add_box((0.0, 0.0, 1.28), (5.3, 2.65, 2.40), stone, mat="stone")
    cv.add_box((0.0, 1.38, 0.88), (3.85, 0.24, 1.58), hex_rgb("#2f7bbd"), mat="glass")
    cv.add_box((-1.2, -0.3, 2.78), (2.15, 1.85, 0.92), hex_rgb("#c9743a"), mat="corrugated")
    cv.add_box((1.2, -0.2, 2.74), (1.65, 1.65, 0.76), metal_blue, mat="corrugated")
    cv.finalize().save(ENV_DIR / "b_dam.png")

    cv = TexturedIsoCanvas(68, 102, 34, 84, 11.4)
    for lx in (-0.85, 0.85):
        for ly in (-0.85, 0.85):
            cv.add_box((lx, ly, 1.85), (0.24, 0.24, 3.72), timber, mat="wood_planks")
    cv.add_box((0.0, 0.0, 1.65), (1.88, 1.88, 0.18), wood_lt, mat="wood_planks")
    cv.add_box((0.0, 0.0, 3.65), (2.28, 2.28, 0.22), wood_lt, mat="wood_planks")
    cv.add_box((0.0, 0.0, 4.34), (1.76, 1.76, 1.14), timber, mat="wood_planks")
    cv.add_box((0.0, 0.0, 4.46), (1.84, 1.84, 0.50), hex_rgb("#f5c262"), mat="window")
    for k in range(4):
        cv.add_box((0.0, 0.0, 5.02 + k * 0.22), (2.40 - k * 0.52, 2.40 - k * 0.52, 0.24), terracotta, mat="shingle")
    cv.finalize().save(ENV_DIR / "b_watchtower.png")

    # Bridges
    for rep in (False, True):
        cv = TexturedIsoCanvas(98, 64, 49, 43, 11.2)
        cv.add_box((-2.5, 0.0, 0.36), (1.15, 2.15, 0.74), stone, mat="stone")
        cv.add_box((2.5, 0.0, 0.36), (1.15, 2.15, 0.74), stone, mat="stone")
        if rep:
            cv.add_box((0.0, 0.0, 0.66), (5.2, 1.95, 0.22), wood_lt, mat="wood_planks")
            cv.add_box((0.0, -0.94, 1.08), (5.0, 0.14, 0.44), timber, mat="wood_planks")
            cv.add_box((0.0, 0.94, 1.08), (5.0, 0.14, 0.44), timber, mat="wood_planks")
        else:
            cv.add_box((-1.55, 0.0, 0.66), (1.92, 1.95, 0.22), wood_lt, mat="wood_planks")
            cv.add_box((1.55, 0.0, 0.66), (1.92, 1.95, 0.22), wood_lt, mat="wood_planks")
            cv.add_box((-1.55, -0.94, 1.06), (1.82, 0.14, 0.42), timber, mat="wood_planks")
            cv.add_box((1.55, 0.94, 1.06), (1.82, 0.14, 0.42), timber, mat="wood_planks")
            cv.add_box((-0.65, 0.0, 1.04), (0.18, 1.68, 0.30), red_tool, mat="hazard")
        cv.finalize().save(ENV_DIR / ("bridge_repaired.png" if rep else "bridge_broken.png"))
    print("Built all KocValley-textured hero buildings & bridges.")


# ---------------------------------------------------------------------------
# 4. KOCVALLEY-GRADE BEVELED/DETAILED 10 VEHICLES (8 DIRS) + NANO BANANA HERO PORTRAITS
# ---------------------------------------------------------------------------

VEHICLE_SPECS = [
    ("scout_dagci_4x4", "scout_short", "#c43c30", "#c43c30", 72, 60, 12.6),
    ("scout_bozkurt_suv", "scout_long", "#3f6336", "#efe8d8", 78, 66, 12.4),
    ("pickup_toros_1500", "pickup_light", "#e0a435", "#e0a435", 84, 68, 11.8),
    ("pickup_kaya_3500hd", "pickup_dually", "#2f7bbd", "#2f7bbd", 90, 72, 11.6),
    ("panelvan_yolcu_4x4", "van_bukhanka", "#4f7c78", "#efe8d8", 80, 68, 12.0),
    ("panelvan_firtina_awd", "van_sprinter", "#efe8d8", "#efe8d8", 90, 74, 11.6),
    ("minivan_vadi_aile_4wd", "minivan_delica", "#8c2129", "#8c2129", 80, 68, 12.0),
    ("minivan_poyraz_awd", "minivan_mpv", "#5e829e", "#5e829e", 80, 66, 12.0),
    ("heavy_demir_6x6", "truck_6x6", "#c9743a", "#c9743a", 108, 84, 11.0),
    ("heavy_anadolu_titan_8x8", "truck_8x8", "#4a5542", "#4a5542", 122, 92, 10.6),
]


def render_detailed_vehicle(kind: str, body_hex: str, roof_hex: str, w: int, h: int, scale: float, yaw: float) -> Image.Image:
    cv = TexturedIsoCanvas(w, h, w * 0.5, h * 0.65, scale)
    body = hex_rgb(body_hex)
    roof = hex_rgb(roof_hex)
    steel = hex_rgb("#32343d")
    chrome = hex_rgb("#cfd6de")
    wood = hex_rgb("#9a6035")
    wood_lt = hex_rgb("#c89258")
    lamp = hex_rgb("#fff2b8")
    amber = hex_rgb("#f09a2c")
    tail = hex_rgb("#d8302a")
    sand = hex_rgb("#d9bf8d")
    ca, sa = math.cos(yaw), math.sin(yaw)

    def loc(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
        return (lx * ca - ly * sa, lx * sa + ly * ca, lz)

    if kind == "scout_short":
        for ax in (-0.95, 0.95):
            for sy in (-0.78, 0.78):
                cv.add_wheel(loc(ax, sy, 0.43), 0.43, 0.31, yaw)
        cv.add_box(loc(0.0, 0.0, 0.80), (2.78, 1.50, 0.64), body, yaw, bevel=0.18, mud_z=0.70)
        cv.add_box(loc(-0.32, 0.0, 1.35), (1.72, 1.36, 0.54), roof, yaw, bevel=0.16)
        cv.add_box(loc(0.56, 0.0, 1.32), (0.14, 1.22, 0.42), (37, 70, 95), yaw, pitch=-0.26, mat="glass")
        cv.add_box(loc(-0.32, 0.0, 1.34), (1.42, 1.40, 0.36), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(1.40, 0.0, 0.84), (0.10, 0.72, 0.24), steel, yaw, mat="grille")
        cv.add_box(loc(1.48, 0.0, 0.64), (0.24, 1.54, 0.24), steel, yaw)
        cv.add_box(loc(1.42, -0.50, 0.86), (0.10, 0.22, 0.18), lamp, yaw)
        cv.add_box(loc(1.42, 0.50, 0.86), (0.10, 0.22, 0.18), lamp, yaw)
        cv.add_box(loc(-1.42, -0.52, 0.82), (0.10, 0.20, 0.20), tail, yaw)
        cv.add_box(loc(-1.42, 0.52, 0.82), (0.10, 0.20, 0.20), tail, yaw)
        cv.add_box(loc(-0.35, 0.0, 1.68), (1.28, 1.16, 0.12), steel, yaw)
        cv.add_box(loc(-0.62, -0.22, 1.80), (0.50, 0.50, 0.18), steel, yaw, bevel=0.35)
        cv.add_box(loc(0.04, 0.22, 1.82), (0.34, 0.24, 0.26), hex_rgb("#d8302a"), yaw)

    elif kind == "scout_long":
        for ax in (-1.22, 1.18):
            for sy in (-0.82, 0.82):
                cv.add_wheel(loc(ax, sy, 0.46), 0.46, 0.34, yaw)
        cv.add_box(loc(0.0, 0.0, 0.84), (3.42, 1.58, 0.66), body, yaw, bevel=0.16, mud_z=0.74)
        cv.add_box(loc(-0.35, 0.0, 1.42), (2.28, 1.46, 0.58), body, yaw, bevel=0.14)
        cv.add_box(loc(-0.35, 0.0, 1.70), (2.32, 1.48, 0.15), roof, yaw, bevel=0.16)
        cv.add_box(loc(0.82, 0.0, 1.38), (0.14, 1.32, 0.44), (37, 70, 95), yaw, pitch=-0.22, mat="glass")
        cv.add_box(loc(-0.35, 0.0, 1.40), (1.92, 1.50, 0.38), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(1.72, 0.0, 0.88), (0.10, 0.78, 0.26), steel, yaw, mat="grille")
        cv.add_box(loc(0.95, 0.78, 1.28), (0.14, 0.14, 0.90), steel, yaw)
        cv.add_box(loc(1.80, 0.0, 0.66), (0.28, 1.64, 0.28), steel, yaw)
        cv.add_box(loc(1.74, -0.54, 0.90), (0.10, 0.24, 0.18), lamp, yaw)
        cv.add_box(loc(1.74, 0.54, 0.90), (0.10, 0.24, 0.18), lamp, yaw)
        cv.add_box(loc(-0.38, 0.0, 1.84), (1.85, 1.28, 0.12), steel, yaw)
        cv.add_box(loc(-0.75, 0.0, 1.96), (0.78, 0.84, 0.24), wood, yaw, mat="wood_planks")
        cv.add_wheel(loc(-1.76, 0.0, 1.06), 0.38, 0.22, yaw + math.pi * 0.5)

    elif kind == "pickup_light":
        for ax in (-1.38, 1.30):
            for sy in (-0.82, 0.82):
                cv.add_wheel(loc(ax, sy, 0.45), 0.45, 0.32, yaw)
        cv.add_box(loc(0.0, 0.0, 0.80), (3.88, 1.58, 0.58), body, yaw, bevel=0.14, mud_z=0.70)
        cv.add_box(loc(0.36, 0.0, 1.34), (1.34, 1.44, 0.56), roof, yaw, bevel=0.16)
        cv.add_box(loc(1.06, 0.0, 1.30), (0.14, 1.30, 0.42), (37, 70, 95), yaw, pitch=-0.24, mat="glass")
        cv.add_box(loc(0.34, 0.0, 1.32), (1.06, 1.48, 0.36), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(-1.12, -0.72, 1.20), (1.58, 0.12, 0.34), wood, yaw, mat="wood_planks")
        cv.add_box(loc(-1.12, 0.72, 1.20), (1.58, 0.12, 0.34), wood, yaw, mat="wood_planks")
        cv.add_box(loc(-1.88, 0.0, 1.20), (0.12, 1.50, 0.34), wood, yaw, mat="wood_planks")
        cv.add_box(loc(-1.05, 0.0, 1.16), (0.80, 0.86, 0.46), wood_lt, yaw, mat="wood_planks")
        cv.add_box(loc(-0.36, 0.0, 1.68), (0.16, 1.34, 0.14), steel, yaw)
        cv.add_box(loc(-0.36, -0.35, 1.82), (0.16, 0.22, 0.20), lamp, yaw)
        cv.add_box(loc(-0.36, 0.35, 1.82), (0.16, 0.22, 0.20), lamp, yaw)
        cv.add_box(loc(1.96, 0.0, 0.86), (0.10, 0.78, 0.24), steel, yaw, mat="grille")
        cv.add_box(loc(2.00, 0.0, 0.64), (0.22, 1.60, 0.24), chrome, yaw)
        cv.add_box(loc(1.96, -0.54, 0.86), (0.10, 0.26, 0.18), lamp, yaw)
        cv.add_box(loc(1.96, 0.54, 0.86), (0.10, 0.26, 0.18), lamp, yaw)

    elif kind == "pickup_dually":
        for sy in (-0.86, 0.86):
            cv.add_wheel(loc(1.48, sy, 0.49), 0.49, 0.36, yaw)
        for sy in (-1.00, -0.68, 0.68, 1.00):
            cv.add_wheel(loc(-1.42, sy, 0.49), 0.49, 0.28, yaw)
        cv.add_box(loc(1.05, 0.0, 0.92), (2.22, 1.68, 0.68), body, yaw, bevel=0.14, mud_z=0.78)
        cv.add_box(loc(0.45, 0.0, 1.54), (1.76, 1.58, 0.62), roof, yaw, bevel=0.16)
        cv.add_box(loc(1.36, 0.0, 1.50), (0.14, 1.42, 0.44), (37, 70, 95), yaw, pitch=-0.22, mat="glass")
        cv.add_box(loc(0.42, 0.0, 1.52), (1.46, 1.62, 0.40), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(-1.25, 0.0, 0.94), (2.18, 1.90, 0.26), steel, yaw, mat="wood_planks")
        cv.add_box(loc(-1.25, -0.88, 1.26), (2.08, 0.14, 0.40), steel, yaw)
        cv.add_box(loc(-1.25, 0.88, 1.26), (2.08, 0.14, 0.40), steel, yaw)
        cv.add_box(loc(-0.52, -0.78, 1.54), (0.16, 0.16, 1.22), chrome, yaw)
        cv.add_box(loc(2.18, 0.0, 1.00), (0.10, 0.84, 0.30), steel, yaw, mat="grille")
        cv.add_box(loc(2.24, 0.0, 0.72), (0.32, 1.74, 0.32), steel, yaw)
        cv.add_box(loc(2.18, -0.60, 1.00), (0.10, 0.28, 0.20), lamp, yaw)
        cv.add_box(loc(2.18, 0.60, 1.00), (0.10, 0.28, 0.20), lamp, yaw)

    elif kind == "van_bukhanka":
        for ax in (-1.15, 1.15):
            for sy in (-0.82, 0.82):
                cv.add_wheel(loc(ax, sy, 0.46), 0.46, 0.32, yaw)
        cv.add_box(loc(0.0, 0.0, 1.10), (3.48, 1.62, 1.12), body, yaw, bevel=0.20, mud_z=0.78)
        cv.add_box(loc(0.0, 0.0, 1.70), (3.34, 1.54, 0.24), roof, yaw, bevel=0.24)
        cv.add_box(loc(1.74, 0.0, 1.40), (0.12, 1.40, 0.44), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(1.22, 0.0, 1.40), (0.68, 1.66, 0.38), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(1.76, 0.0, 0.88), (0.10, 0.66, 0.28), steel, yaw, mat="grille")
        cv.add_box(loc(1.80, -0.52, 0.90), (0.12, 0.24, 0.22), lamp, yaw)
        cv.add_box(loc(1.80, 0.52, 0.90), (0.12, 0.24, 0.22), lamp, yaw)
        cv.add_box(loc(1.86, 0.0, 0.62), (0.24, 1.66, 0.20), steel, yaw)
        cv.add_box(loc(-0.15, 0.0, 1.90), (2.42, 1.34, 0.14), steel, yaw)
        cv.add_box(loc(-0.85, 0.0, 2.08), (0.74, 0.84, 0.30), hex_rgb("#78808c"), yaw)
        cv.add_box(loc(0.35, 0.0, 2.04), (0.68, 0.68, 0.22), steel, yaw, bevel=0.35)

    elif kind == "van_sprinter":
        for ax in (-1.45, 1.35):
            for sy in (-0.84, 0.84):
                cv.add_wheel(loc(ax, sy, 0.45), 0.45, 0.32, yaw)
        cv.add_box(loc(-0.22, 0.0, 1.26), (3.82, 1.68, 1.44), body, yaw, bevel=0.14, mud_z=0.74, stripe=(0.94, 1.12, hex_rgb("#c9743a")))
        cv.add_box(loc(1.75, 0.0, 0.88), (0.86, 1.62, 0.62), body, yaw, bevel=0.18, mud_z=0.72)
        cv.add_box(loc(1.62, 0.0, 1.46), (0.22, 1.48, 0.54), (37, 70, 95), yaw, pitch=-0.32, mat="glass")
        cv.add_box(loc(1.22, 0.0, 1.46), (0.68, 1.72, 0.42), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(2.20, 0.0, 0.88), (0.10, 0.80, 0.28), steel, yaw, mat="grille")
        cv.add_box(loc(2.24, 0.0, 0.72), (0.24, 1.62, 0.46), steel, yaw)
        cv.add_box(loc(2.18, -0.56, 0.90), (0.12, 0.28, 0.20), lamp, yaw)
        cv.add_box(loc(2.18, 0.56, 0.90), (0.12, 0.28, 0.20), lamp, yaw)
        cv.add_box(loc(-0.25, 0.0, 2.04), (2.78, 1.40, 0.14), steel, yaw)
        cv.add_box(loc(0.95, 0.0, 2.14), (0.26, 0.98, 0.16), amber, yaw)
        cv.add_box(loc(-0.85, -0.34, 2.24), (0.96, 0.48, 0.36), hex_rgb("#5a606c"), yaw, bevel=0.25)
        cv.add_box(loc(-0.85, 0.34, 2.24), (0.96, 0.48, 0.36), hex_rgb("#5a606c"), yaw, bevel=0.25)

    elif kind == "minivan_delica":
        for ax in (-1.12, 1.12):
            for sy in (-0.80, 0.80):
                cv.add_wheel(loc(ax, sy, 0.45), 0.45, 0.32, yaw)
        cv.add_box(loc(0.0, 0.0, 0.75), (3.48, 1.56, 0.48), sand, yaw, bevel=0.14, mud_z=0.68)
        cv.add_box(loc(-0.08, 0.0, 1.34), (3.32, 1.54, 0.78), body, yaw, bevel=0.16)
        cv.add_box(loc(1.58, 0.0, 1.36), (0.16, 1.42, 0.46), (37, 70, 95), yaw, pitch=-0.22, mat="glass")
        cv.add_box(loc(-0.12, 0.0, 1.38), (2.78, 1.58, 0.42), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(1.80, 0.0, 0.74), (0.24, 1.52, 0.40), steel, yaw)
        cv.add_box(loc(1.88, -0.26, 0.84), (0.12, 0.22, 0.18), lamp, yaw)
        cv.add_box(loc(1.88, 0.26, 0.84), (0.12, 0.22, 0.18), lamp, yaw)
        cv.add_box(loc(-0.20, 0.0, 1.82), (2.28, 1.32, 0.14), steel, yaw)
        cv.add_box(loc(0.35, -0.26, 2.00), (0.34, 0.26, 0.34), hex_rgb("#d8302a"), yaw)
        cv.add_box(loc(0.35, 0.26, 2.00), (0.34, 0.26, 0.34), hex_rgb("#3f6336"), yaw)

    elif kind == "minivan_mpv":
        for ax in (-1.18, 1.12):
            for sy in (-0.78, 0.78):
                cv.add_wheel(loc(ax, sy, 0.40), 0.40, 0.28, yaw)
        cv.add_box(loc(0.0, 0.0, 0.78), (3.58, 1.56, 0.56), body, yaw, bevel=0.20, mud_z=0.64)
        cv.add_box(loc(-0.32, 0.0, 1.30), (2.48, 1.46, 0.52), roof, yaw, bevel=0.18)
        cv.add_box(loc(0.96, 0.0, 1.28), (0.24, 1.36, 0.44), (37, 70, 95), yaw, pitch=-0.38, mat="glass")
        cv.add_box(loc(-0.34, 0.0, 1.32), (2.16, 1.50, 0.36), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(1.80, 0.0, 0.52), (0.22, 1.36, 0.22), chrome, yaw)
        cv.add_box(loc(1.76, -0.52, 0.84), (0.12, 0.26, 0.18), lamp, yaw)
        cv.add_box(loc(1.76, 0.52, 0.84), (0.12, 0.26, 0.18), lamp, yaw)
        cv.add_box(loc(-0.55, -0.32, 1.68), (1.34, 0.56, 0.26), hex_rgb("#78808c"), yaw, bevel=0.25)
        cv.add_box(loc(-0.15, 0.34, 1.64), (0.58, 0.58, 0.18), steel, yaw, bevel=0.35)

    elif kind == "truck_6x6":
        for ax in (-2.05, -0.82, 1.62):
            for sy in (-1.02, 1.02):
                cv.add_wheel(loc(ax, sy, 0.63), 0.63, 0.42, yaw)
        cv.add_box(loc(-0.25, 0.0, 0.82), (5.24, 1.72, 0.34), steel, yaw)
        cv.add_box(loc(0.32, 0.94, 0.72), (1.18, 0.38, 0.44), hex_rgb("#5a606c"), yaw, bevel=0.22)
        cv.add_box(loc(1.65, 0.0, 1.64), (1.70, 2.02, 1.38), body, yaw, bevel=0.14, mud_z=1.12)
        cv.add_box(loc(2.52, 0.0, 1.90), (0.14, 1.78, 0.54), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(1.65, 0.0, 1.90), (1.28, 2.06, 0.48), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(2.54, 0.0, 1.24), (0.12, 1.06, 0.44), steel, yaw, mat="grille")
        cv.add_box(loc(2.58, 0.0, 0.92), (0.28, 2.10, 0.34), steel, yaw)
        cv.add_box(loc(2.54, -0.74, 1.18), (0.12, 0.28, 0.22), lamp, yaw)
        cv.add_box(loc(2.54, 0.74, 1.18), (0.12, 0.28, 0.22), lamp, yaw)
        cv.add_box(loc(0.72, -0.88, 1.80), (0.18, 0.18, 1.50), chrome, yaw)
        cv.add_box(loc(-1.18, 0.0, 1.14), (3.48, 2.06, 0.22), steel, yaw)
        for lx_s in (-2.55, -1.35, -0.15):
            cv.add_box(loc(lx_s, -0.96, 1.70), (0.14, 0.14, 1.08), steel, yaw)
            cv.add_box(loc(lx_s, 0.96, 1.70), (0.14, 0.14, 1.08), steel, yaw)
        for ly_l in (-0.58, 0.0, 0.58):
            cv.add_box(loc(-1.22, ly_l, 1.44), (3.34, 0.46, 0.42), wood, yaw, mat="wood_planks", bevel=0.22)
        for ly_l in (-0.32, 0.32):
            cv.add_box(loc(-1.22, ly_l, 1.86), (3.30, 0.46, 0.42), wood_lt, yaw, mat="wood_planks", bevel=0.22)

    elif kind == "truck_8x8":
        for ax in (-2.55, -1.20, 0.75, 2.10):
            for sy in (-1.12, 1.12):
                cv.add_wheel(loc(ax, sy, 0.70), 0.70, 0.48, yaw, rim_hex="#6e7f64")
        cv.add_box(loc(-0.20, 0.0, 0.92), (6.24, 2.06, 0.38), steel, yaw)
        cv.add_box(loc(-1.75, 0.0, 1.26), (2.78, 2.18, 0.28), hex_rgb("#4a5542"), yaw, mat="corrugated")
        cv.add_box(loc(-1.85, 0.0, 1.48), (0.94, 1.06, 0.18), steel, yaw)
        cv.add_wheel(loc(-0.18, 0.0, 1.86), 0.62, 0.36, yaw + math.pi * 0.5)
        cv.add_box(loc(1.65, 0.0, 1.84), (2.36, 2.22, 1.54), body, yaw, bevel=0.14, mud_z=1.24)
        cv.add_box(loc(2.86, 0.0, 2.10), (0.14, 1.96, 0.54), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(1.65, 0.0, 2.10), (1.76, 2.26, 0.48), (37, 70, 95), yaw, mat="glass")
        cv.add_box(loc(2.88, 0.0, 1.44), (0.12, 1.14, 0.48), steel, yaw, mat="grille")
        cv.add_box(loc(2.96, 0.0, 1.02), (0.34, 2.36, 0.42), steel, yaw, mat="hazard")
        cv.add_box(loc(2.88, -0.84, 1.38), (0.14, 0.34, 0.24), lamp, yaw)
        cv.add_box(loc(2.88, 0.84, 1.38), (0.14, 0.34, 0.24), lamp, yaw)
        cv.add_box(loc(0.42, -1.04, 2.16), (0.20, 0.20, 1.78), chrome, yaw)
        cv.add_box(loc(0.42, 1.04, 2.16), (0.20, 0.20, 1.78), chrome, yaw)
        cv.add_box(loc(2.15, -0.68, 2.68), (0.24, 0.24, 0.20), amber, yaw)
        cv.add_box(loc(2.15, 0.68, 2.68), (0.24, 0.24, 0.20), amber, yaw)

    return cv.finalize()


def build_vehicles_and_hero_portraits() -> None:
    for vid, kind, bhex, rhex, w, h, sc in VEHICLE_SPECS:
        for d in range(8):
            im = render_detailed_vehicle(kind, bhex, rhex, w, h, sc, d * (math.pi / 4.0))
            im.save(VEH_DIR / f"{vid}_d{d}.png")
            if d == 0:
                # Default fallback hero portrait
                im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST).save(VEH_DIR / f"hero_{vid}.png")

    # Extract ACTUAL approved Nano Banana pixel-art vehicles for Garage/Shop hero cards!
    sheet_map = [
        ("vehicles_pickups*.jpg", "pickup_toros_1500", "pickup_kaya_3500hd"),
        ("vehicles_panelvans*.jpg", "panelvan_yolcu_4x4", "panelvan_firtina_awd"),
        ("vehicles_minivans*.jpg", "minivan_vadi_aile_4wd", "minivan_poyraz_awd"),
        ("vehicles_heavy_trucks*.jpg", "heavy_demir_6x6", "heavy_anadolu_titan_8x8"),
    ]
    for pat, left_id, right_id in sheet_map:
        matches = sorted(CONCEPTS.glob(pat))
        if not matches:
            continue
        im = Image.open(matches[0]).convert("RGBA")
        W, H = im.size
        # Inner card crop (avoiding wood border)
        halves = [
            (left_id, im.crop((int(W * 0.04), int(H * 0.12), int(W * 0.49), int(H * 0.88)))),
            (right_id, im.crop((int(W * 0.50), int(H * 0.12), int(W * 0.96), int(H * 0.88)))),
        ]
        for vid, crop in halves:
            # Crisp 160x108 nearest-snapped card portrait with clean parchment removal on outer corners
            small = crop.resize((160, 108), Image.Resampling.BILINEAR)
            arr = np.array(small)
            # Parchment background removal via corner color distance
            bg = arr[4, 4, :3].astype(np.float32)
            dist = np.linalg.norm(arr[:, :, :3].astype(np.float32) - bg, axis=2)
            # Flood-fill from borders so interior cream paint (Sprinter!) is NEVER erased!
            vis = np.zeros((108, 160), dtype=bool)
            stack = [(0, x) for x in range(160)] + [(107, x) for x in range(160)] + [(y, 0) for y in range(108)] + [(y, 159) for y in range(108)]
            while stack:
                yy, xx = stack.pop()
                if vis[yy, xx] or dist[yy, xx] > 28.0:
                    continue
                vis[yy, xx] = True
                if yy > 0: stack.append((yy - 1, xx))
                if yy < 107: stack.append((yy + 1, xx))
                if xx > 0: stack.append((yy, xx - 1))
                if xx < 159: stack.append((yy, xx + 1))
            arr[vis, 3] = 0
            arr[~vis, 3] = 255
            # Trim bounding box cleanly
            ys, xs = np.where(~vis)
            if ys.size > 0:
                trimmed = Image.fromarray(arr[ys.min():ys.max()+1, xs.min():xs.max()+1], "RGBA")
                trimmed.save(VEH_DIR / f"hero_{vid}.png")
    print("Built 80 KocValley-detailed vehicle sprites + extracted Nano Banana hero portraits.")


def build_live_composite_qa() -> None:
    """Renders a true in-game screenshot preview of town/garage + river + sawmill + trees + trucks for visual QA!"""
    # Take the town/garage chunk (around gx=78, gy=118 -> ix=(78-118)*16=-640, iy=(78+118)*8=1568 -> cx=6, cy=3)
    c6 = Image.open(CHUNK_DIR / "c_6_3.png").convert("RGBA")
    c7 = Image.open(CHUNK_DIR / "c_7_3.png").convert("RGBA")
    comp = Image.new("RGBA", (640, 360), (42, 72, 38, 255))
    comp.alpha_composite(c6, (-180, -80))
    comp.alpha_composite(c7, (332, -80))

    # Drop KocValley trees, Ana Garaj, Sawmill, Watchtower, and 3 detailed vehicles!
    for fn, pos in [
        ("b_garage.png", (70, 50)),
        ("b_sawmill.png", (380, 40)),
        ("b_watchtower.png", (535, 18)),
        ("pine_0.png", (18, 95)),
        ("pine_1.png", (210, 45)),
        ("pine_2.png", (330, 82)),
        ("swamp_tree_0.png", (560, 140)),
        ("log_pile.png", (475, 118)),
    ]:
        p = ENV_DIR / fn
        if p.exists():
            comp.alpha_composite(Image.open(p).convert("RGBA"), pos)

    for fn, pos in [
        ("scout_dagci_4x4_d0.png", (165, 185)),
        ("pickup_toros_1500_d0.png", (275, 220)),
        ("heavy_demir_6x6_d0.png", (395, 195)),
    ]:
        comp.alpha_composite(Image.open(VEH_DIR / fn).convert("RGBA"), pos)

    # Upscale 2x nearest (exact in-game 1280x720 look!)
    out = comp.resize((1280, 720), Image.Resampling.NEAREST)
    out.save(ROOT / "design" / "preview_kocvalley_qa.png")
    print("Saved live in-game QA composite: design/preview_kocvalley_qa.png")


def main() -> None:
    build_authoritative_terrain_and_chunks()
    build_kocvalley_buildings()
    build_vehicles_and_hero_portraits()
    build_live_composite_qa()


if __name__ == "__main__":
    main()
