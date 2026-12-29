#!/usr/bin/env python3
"""
KocRunner 2:1 Isometric Pixel-Art Forge (One Shared Ruler: 45° azimuth / 30.0° elevation).
Combines KocValley's warm #23150e palette & top-left sunlight with cayden970207/nb3-pixel-craft
3D-silhouette-locked orthographic pixel rendering, crease outlines, strict 0 semi-alpha QA,
and bent-pixel swimming fish / beak-pinned birds.

Outputs:
  godot/assets/sprites/vehicles/<id>_d<0..7>.png  (10 vehicles x 8 iso directions = 80 sprites)
  godot/assets/sprites/env/*.png                  (pine trees, rocks, log piles, 8 hero buildings, bridges)
  godot/assets/sprites/tiles/*.png                (textured 32x16 2:1 iso ground tiles x 4 variants)
  godot/assets/sprites/fx/fx_mud_*.png, fx_water_*.png, river_fish_*.png, valley_bird_*.png
  design/preview_assets_sheet.png                 (3x visual QA contact sheet)
"""

from __future__ import annotations

import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SPR = ROOT / "godot" / "assets" / "sprites"
VEH_DIR = SPR / "vehicles"
ENV_DIR = SPR / "env"
TILE_DIR = SPR / "tiles"
FX_DIR = SPR / "fx"

for d in [VEH_DIR, ENV_DIR, TILE_DIR, FX_DIR]:
    d.mkdir(parents=True, exist_ok=True)

OUT = (35, 21, 14)       # #23150e (never pure black!)
WARM_HI = np.array([255, 240, 207], dtype=np.float32)  # #fff0cf
COOL_SH = np.array([29, 20, 32], dtype=np.float32)     # #1d1420

# Light vector in screen-aligned world frame (from top-left-front)
LIGHT_DIR = np.array([-0.55, -0.45, 0.70], dtype=np.float32)
LIGHT_DIR /= np.linalg.norm(LIGHT_DIR)


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def shade_rgb(base: tuple[int, int, int], ndl: float) -> tuple[int, int, int]:
    """KocValley 3-4 flat tone warm-up / cool-down quantization (never muddy, never pure black)."""
    b = np.array(base, dtype=np.float32)
    if ndl > 0.62:
        c = b * 0.78 + WARM_HI * 0.22
    elif ndl > 0.25:
        c = b
    elif ndl > -0.15:
        c = b * 0.76 + COOL_SH * 0.24
    else:
        c = b * 0.56 + COOL_SH * 0.44
    c = np.clip(np.round(c), 24, 255).astype(np.int32)
    return (int(c[0]), int(c[1]), int(c[2]))


class IsoVoxelCanvas:
    """True 45° azimuth / 30.0° elevation orthographic Z-buffered 3D-to-pixel-art renderer."""

    def __init__(self, w: int, h: int, cx: float, cy: float, scale: float = 16.0):
        self.w = w
        self.h = h
        self.cx = cx
        self.cy = cy
        self.scale = scale  # pixels per meter along iso unit
        self.color = np.zeros((h, w, 3), dtype=np.uint8)
        self.alpha = np.zeros((h, w), dtype=np.uint8)
        self.depth = np.full((h, w), -1e9, dtype=np.float32)
        self.normal_id = np.zeros((h, w), dtype=np.uint8)
        self.part_id = np.zeros((h, w), dtype=np.uint16)
        self._part_counter = 1

    def project(self, x: float, y: float, z: float) -> tuple[float, float, float]:
        # Exact 2:1 isometric (45° azimuth, 30.0° elevation => cos30=0.866, sin30=0.5 -> 2:1 screen ratio)
        sx = self.cx + (x - y) * self.scale
        sy = self.cy + (x + y) * (self.scale * 0.5) - z * (self.scale * 1.18)
        d = x + y + z * 0.65
        return sx, sy, d

    def add_box(
        self,
        center: tuple[float, float, float],
        size: tuple[float, float, float],
        rgb: tuple[int, int, int],
        yaw: float = 0.0,
        pitch: float = 0.0,
        part_group: int | None = None,
        mud_z: float = -99.0,
        stripe: tuple[float, float, tuple[int, int, int]] | None = None,
        hazard: bool = False,
    ) -> None:
        """Voxel-samples a rotated 3D box onto the Z-buffer with crisp flat face shading."""
        pid = part_group if part_group is not None else self._part_counter
        if part_group is None:
            self._part_counter += 1

        cx, cy, cz = center
        lx, ly, lz = size
        ca, sa = math.cos(yaw), math.sin(yaw)
        cp, sp = math.cos(pitch), math.sin(pitch)

        # Sample resolution dense enough so zero holes ever appear
        step = max(0.032, 0.42 / self.scale)
        nx = max(2, int(math.ceil(lx / step)))
        ny = max(2, int(math.ceil(ly / step)))
        nz = max(2, int(math.ceil(lz / step)))

        xs = np.linspace(-lx * 0.5, lx * 0.5, nx, dtype=np.float32)
        ys = np.linspace(-ly * 0.5, ly * 0.5, ny, dtype=np.float32)
        zs = np.linspace(-lz * 0.5, lz * 0.5, nz, dtype=np.float32)

        # 6 faces of the box: (u_arr, v_arr, const_axis, const_val, local_normal, nid)
        faces = [
            (xs, ys, 2, lz * 0.5, (0.0, 0.0, 1.0), 1),
            (xs, ys, 2, -lz * 0.5, (0.0, 0.0, -1.0), 2),
            (xs, zs, 1, ly * 0.5, (0.0, 1.0, 0.0), 3),
            (xs, zs, 1, -ly * 0.5, (0.0, -1.0, 0.0), 4),
            (ys, zs, 0, lx * 0.5, (1.0, 0.0, 0.0), 5),
            (ys, zs, 0, -lx * 0.5, (-1.0, 0.0, 0.0), 6),
        ]

        for u_arr, v_arr, axis, cval, lnorm, nid in faces:
            # Rotate normal by pitch (around local Y) then yaw (around Z)
            nx0, ny0, nz0 = lnorm
            nx1 = nx0 * cp + nz0 * sp
            nz1 = -nx0 * sp + nz0 * cp
            wnx = nx1 * ca - ny0 * sa
            wny = nx1 * sa + ny0 * ca
            wnz = nz1
            # Back-face cull against isometric camera view vector (+1, +1, +0.65)
            if (wnx + wny + wnz * 0.65) < -0.15:
                continue

            ndl = float(wnx * LIGHT_DIR[0] + wny * LIGHT_DIR[1] + wnz * LIGHT_DIR[2])
            face_col = shade_rgb(rgb, ndl)

            ug, vg = np.meshgrid(u_arr, v_arr, indexing="ij")
            ug = ug.ravel()
            vg = vg.ravel()
            if axis == 2:
                px_l, py_l, pz_l = ug, vg, np.full_like(ug, cval)
            elif axis == 1:
                px_l, py_l, pz_l = ug, np.full_like(ug, cval), vg
            else:
                px_l, py_l, pz_l = np.full_like(ug, cval), ug, vg

            # Pitch + yaw transform
            rx = px_l * cp + pz_l * sp
            rz = -px_l * sp + pz_l * cp
            wx = cx + rx * ca - py_l * sa
            wy = cy + rx * sa + py_l * ca
            wz = cz + rz

            sx = np.rint(self.cx + (wx - wy) * self.scale).astype(np.int32)
            sy = np.rint(self.cy + (wx + wy) * (self.scale * 0.5) - wz * (self.scale * 1.18)).astype(np.int32)
            dd = wx + wy + wz * 0.65

            valid = (sx >= 1) & (sx < self.w - 1) & (sy >= 1) & (sy < self.h - 1)
            sx, sy, dd, wz_v, py_v = sx[valid], sy[valid], dd[valid], wz[valid], py_l[valid]

            for k in range(sx.size):
                ix, iy, dk = int(sx[k]), int(sy[k]), float(dd[k])
                if dk > self.depth[iy, ix]:
                    col = face_col
                    if hazard and int(math.floor((py_v[k] + 5.0) * 4.5)) % 2 == 0:
                        col = shade_rgb((242, 184, 58), ndl)
                    elif stripe is not None and stripe[0] <= wz_v[k] <= stripe[1]:
                        col = shade_rgb(stripe[2], ndl)
                    elif wz_v[k] < mud_z and ((ix * 7 + iy * 13) % 5 == 0):
                        col = shade_rgb((94, 56, 34), ndl)
                    self.depth[iy, ix] = dk
                    self.color[iy, ix] = col
                    self.alpha[iy, ix] = 255
                    self.normal_id[iy, ix] = nid
                    self.part_id[iy, ix] = pid

    def add_wheel(
        self,
        center: tuple[float, float, float],
        radius: float,
        width: float,
        yaw: float,
        rim_rgb: tuple[int, int, int] = (141, 149, 161),
    ) -> None:
        """Draws a true 3D chunky offroad wheel cylinder with recessed hubcap & tread."""
        pid = self._part_counter
        self._part_counter += 1
        cx, cy, cz = center
        ca, sa = math.cos(yaw), math.sin(yaw)
        step = max(0.03, 0.38 / self.scale)
        n_ang = max(18, int(2 * math.pi * radius / step))
        n_w = max(4, int(width / step))
        angs = np.linspace(0, 2 * math.pi, n_ang, endpoint=False, dtype=np.float32)
        ws = np.linspace(-width * 0.5, width * 0.5, n_w, dtype=np.float32)

        # Tire tread outer shell
        for a in angs:
            lx = math.cos(a) * radius
            lz = math.sin(a) * radius
            wnx = math.cos(a) * ca
            wny = math.cos(a) * sa
            wnz = math.sin(a)
            ndl = float(wnx * LIGHT_DIR[0] + wny * LIGHT_DIR[1] + wnz * LIGHT_DIR[2])
            tread_col = shade_rgb((44, 42, 46) if (int(a * 6.0) % 2 == 0) else (34, 32, 36), ndl)
            for ly in ws:
                wx = cx + lx * ca - ly * sa
                wy = cy + lx * sa + ly * ca
                wz = cz + lz
                ix = int(round(self.cx + (wx - wy) * self.scale))
                iy = int(round(self.cy + (wx + wy) * (self.scale * 0.5) - wz * (self.scale * 1.18)))
                dk = wx + wy + wz * 0.65
                if 1 <= ix < self.w - 1 and 1 <= iy < self.h - 1 and dk > self.depth[iy, ix]:
                    self.depth[iy, ix] = dk
                    self.color[iy, ix] = tread_col
                    self.alpha[iy, ix] = 255
                    self.normal_id[iy, ix] = 7
                    self.part_id[iy, ix] = pid

        # Sidewalls + metallic rim
        n_r = max(5, int(radius / step))
        for side in (-1.0, 1.0):
            ly = side * width * 0.5
            wnx = -side * sa
            wny = side * ca
            ndl = float(wnx * LIGHT_DIR[0] + wny * LIGHT_DIR[1])
            tire_side = shade_rgb((46, 44, 48), ndl)
            rim_side = shade_rgb(rim_rgb, ndl + 0.15)
            hub_col = shade_rgb((74, 78, 86), ndl)
            for r in np.linspace(0.0, radius * 0.96, n_r):
                for a in angs:
                    lx = math.cos(a) * r
                    lz = math.sin(a) * r
                    wx = cx + lx * ca - ly * sa
                    wy = cy + lx * sa + ly * ca
                    wz = cz + lz
                    ix = int(round(self.cx + (wx - wy) * self.scale))
                    iy = int(round(self.cy + (wx + wy) * (self.scale * 0.5) - wz * (self.scale * 1.18)))
                    dk = wx + wy + wz * 0.65
                    if 1 <= ix < self.w - 1 and 1 <= iy < self.h - 1 and dk > self.depth[iy, ix]:
                        col = hub_col if r < radius * 0.22 else (rim_side if r < radius * 0.54 else tire_side)
                        self.depth[iy, ix] = dk
                        self.color[iy, ix] = col
                        self.alpha[iy, ix] = 255
                        self.normal_id[iy, ix] = 8
                        self.part_id[iy, ix] = pid

    def finalize_image(self, crease_darkness: float = 0.58) -> Image.Image:
        """Applies crisp 1px #23150e silhouette outline + subtle inner crease darkening (0 semi-alpha)."""
        out_rgba = np.zeros((self.h, self.w, 4), dtype=np.uint8)
        fg = self.alpha > 0
        out_rgba[fg, :3] = self.color[fg]
        out_rgba[fg, 3] = 255

        # Inner depth/part crease shading for crisp readability (no blurry anti-aliasing!)
        for y in range(1, self.h - 1):
            for x in range(1, self.w - 1):
                if not fg[y, x]:
                    # 1px outer dark brown #23150e silhouette outline
                    if fg[y - 1, x] or fg[y + 1, x] or fg[y, x - 1] or fg[y, x + 1]:
                        out_rgba[y, x] = (OUT[0], OUT[1], OUT[2], 255)
                else:
                    # Subtle crease between distinct overlapping parts at depth step
                    p0 = self.part_id[y, x]
                    d0 = self.depth[y, x]
                    if (self.part_id[y - 1, x] != p0 and self.depth[y - 1, x] - d0 > 0.22) or \
                       (self.part_id[y, x - 1] != p0 and self.depth[y, x - 1] - d0 > 0.22):
                        c = out_rgba[y, x, :3].astype(np.float32) * crease_darkness + np.array(OUT) * (1.0 - crease_darkness)
                        out_rgba[y, x, :3] = np.clip(np.round(c), 24, 255).astype(np.uint8)

        return Image.fromarray(out_rgba, mode="RGBA")


# ---------------------------------------------------------------------------
# 1. ALL 10 VEHICLES (8 TRUE ISOMETRIC DIRECTIONS EACH!)
# ---------------------------------------------------------------------------

VEHICLE_BLUEPRINTS = [
    ("scout_dagci_4x4", "scout_short", "#c43c30", "#c43c30", 68, 56, 12.2),
    ("scout_bozkurt_suv", "scout_long", "#3f6336", "#efe8d8", 74, 62, 12.0),
    ("pickup_toros_1500", "pickup_light", "#e0a435", "#e0a435", 80, 64, 11.4),
    ("pickup_kaya_3500hd", "pickup_dually", "#2f7bbd", "#2f7bbd", 86, 68, 11.2),
    ("panelvan_yolcu_4x4", "van_bukhanka", "#4f7c78", "#efe8d8", 76, 66, 11.6),
    ("panelvan_firtina_awd", "van_sprinter", "#efe8d8", "#efe8d8", 86, 70, 11.2),
    ("minivan_vadi_aile_4wd", "minivan_delica", "#8c2129", "#8c2129", 76, 66, 11.6),
    ("minivan_poyraz_awd", "minivan_mpv", "#5e829e", "#5e829e", 76, 62, 11.6),
    ("heavy_demir_6x6", "truck_6x6", "#c9743a", "#c9743a", 104, 80, 10.6),
    ("heavy_anadolu_titan_8x8", "truck_8x8", "#4a5542", "#4a5542", 118, 88, 10.2),
]


def render_vehicle(kind: str, body_hex: str, roof_hex: str, w: int, h: int, scale: float, yaw: float) -> Image.Image:
    cv = IsoVoxelCanvas(w, h, w * 0.5, h * 0.64, scale)
    body = hex_rgb(body_hex)
    roof = hex_rgb(roof_hex)
    glass = hex_rgb("#4f6f8f")
    dark_steel = hex_rgb("#35363e")
    chrome = hex_rgb("#b8c2cc")
    wood = hex_rgb("#9a6035")
    wood_lt = hex_rgb("#c18a52")
    lamp = hex_rgb("#ffd98a")
    tail = hex_rgb("#d7332b")
    sand = hex_rgb("#d9bf8d")

    ca, sa = math.cos(yaw), math.sin(yaw)

    def loc(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
        return (lx * ca - ly * sa, lx * sa + ly * ca, lz)

    if kind == "scout_short":  # Dagci 4x4
        for ax in (-0.95, 0.95):
            for sy in (-0.78, 0.78):
                cv.add_wheel(loc(ax, sy, 0.42), 0.42, 0.30, yaw)
        cv.add_box(loc(0.0, 0.0, 0.78), (2.75, 1.48, 0.62), body, yaw, mud_z=0.68)
        cv.add_box(loc(-0.32, 0.0, 1.32), (1.72, 1.38, 0.54), roof, yaw)
        cv.add_box(loc(0.56, 0.0, 1.28), (0.14, 1.24, 0.40), glass, yaw, pitch=-0.25)
        cv.add_box(loc(-0.32, 0.0, 1.30), (1.42, 1.42, 0.36), glass, yaw)
        # Bullbar + winch + roof rack + spare + red jerrycan
        cv.add_box(loc(1.46, 0.0, 0.66), (0.24, 1.50, 0.24), dark_steel, yaw)
        cv.add_box(loc(1.42, 0.0, 0.94), (0.14, 1.10, 0.22), dark_steel, yaw)
        cv.add_box(loc(1.40, -0.48, 0.86), (0.10, 0.22, 0.18), lamp, yaw)
        cv.add_box(loc(1.40, 0.48, 0.86), (0.10, 0.22, 0.18), lamp, yaw)
        cv.add_box(loc(-1.40, -0.52, 0.82), (0.10, 0.20, 0.20), tail, yaw)
        cv.add_box(loc(-1.40, 0.52, 0.82), (0.10, 0.20, 0.20), tail, yaw)
        cv.add_box(loc(-0.35, 0.0, 1.66), (1.28, 1.16, 0.12), dark_steel, yaw)
        cv.add_box(loc(-0.62, -0.22, 1.78), (0.48, 0.48, 0.18), dark_steel, yaw)
        cv.add_box(loc(0.02, 0.22, 1.80), (0.34, 0.24, 0.24), hex_rgb("#c43c30"), yaw)

    elif kind == "scout_long":  # Bozkurt SUV
        for ax in (-1.22, 1.18):
            for sy in (-0.82, 0.82):
                cv.add_wheel(loc(ax, sy, 0.46), 0.46, 0.34, yaw)
        cv.add_box(loc(0.0, 0.0, 0.82), (3.40, 1.58, 0.66), body, yaw, mud_z=0.72)
        cv.add_box(loc(-0.35, 0.0, 1.40), (2.28, 1.48, 0.58), body, yaw)
        cv.add_box(loc(-0.35, 0.0, 1.68), (2.30, 1.50, 0.14), roof, yaw)
        cv.add_box(loc(0.82, 0.0, 1.36), (0.14, 1.34, 0.42), glass, yaw, pitch=-0.2)
        cv.add_box(loc(-0.35, 0.0, 1.38), (1.92, 1.52, 0.38), glass, yaw)
        # Snorkel + heavy bumper + roof rack + rear spare
        cv.add_box(loc(0.95, 0.78, 1.25), (0.14, 0.14, 0.88), dark_steel, yaw)
        cv.add_box(loc(1.78, 0.0, 0.66), (0.28, 1.62, 0.28), dark_steel, yaw)
        cv.add_box(loc(1.72, -0.52, 0.90), (0.10, 0.24, 0.18), lamp, yaw)
        cv.add_box(loc(1.72, 0.52, 0.90), (0.10, 0.24, 0.18), lamp, yaw)
        cv.add_box(loc(-0.38, 0.0, 1.82), (1.85, 1.28, 0.12), dark_steel, yaw)
        cv.add_box(loc(-0.75, 0.0, 1.94), (0.75, 0.82, 0.22), wood, yaw)
        cv.add_wheel(loc(-1.76, 0.0, 1.05), 0.38, 0.22, yaw + math.pi * 0.5)

    elif kind == "pickup_light":  # Toros Pikap 1500
        for ax in (-1.38, 1.30):
            for sy in (-0.82, 0.82):
                cv.add_wheel(loc(ax, sy, 0.44), 0.44, 0.32, yaw)
        cv.add_box(loc(0.0, 0.0, 0.78), (3.85, 1.56, 0.56), body, yaw, mud_z=0.68)
        # Extended cab
        cv.add_box(loc(0.35, 0.0, 1.32), (1.32, 1.46, 0.56), roof, yaw)
        cv.add_box(loc(1.04, 0.0, 1.28), (0.14, 1.32, 0.40), glass, yaw, pitch=-0.22)
        cv.add_box(loc(0.32, 0.0, 1.30), (1.04, 1.50, 0.36), glass, yaw)
        # Wooden bed rails + crate + rollbar + twin floodlights
        cv.add_box(loc(-1.12, -0.72, 1.18), (1.56, 0.12, 0.32), wood, yaw)
        cv.add_box(loc(-1.12, 0.72, 1.18), (1.56, 0.12, 0.32), wood, yaw)
        cv.add_box(loc(-1.86, 0.0, 1.18), (0.12, 1.48, 0.32), wood, yaw)
        cv.add_box(loc(-1.05, 0.0, 1.14), (0.78, 0.84, 0.44), wood_lt, yaw)
        cv.add_box(loc(-0.36, 0.0, 1.66), (0.16, 1.32, 0.14), dark_steel, yaw)
        cv.add_box(loc(-0.36, -0.35, 1.80), (0.16, 0.20, 0.18), lamp, yaw)
        cv.add_box(loc(-0.36, 0.35, 1.80), (0.16, 0.20, 0.18), lamp, yaw)
        cv.add_box(loc(1.98, 0.0, 0.64), (0.22, 1.58, 0.24), chrome, yaw)
        cv.add_box(loc(1.94, -0.52, 0.86), (0.10, 0.26, 0.18), lamp, yaw)
        cv.add_box(loc(1.94, 0.52, 0.86), (0.10, 0.26, 0.18), lamp, yaw)

    elif kind == "pickup_dually":  # Kaya 3500 HD
        for sy in (-0.86, 0.86):
            cv.add_wheel(loc(1.48, sy, 0.48), 0.48, 0.36, yaw)
        for sy in (-0.98, -0.68, 0.68, 0.98):  # Dually rear wheels!
            cv.add_wheel(loc(-1.42, sy, 0.48), 0.48, 0.28, yaw)
        # Front hood + Crew Cab
        cv.add_box(loc(1.05, 0.0, 0.90), (2.20, 1.68, 0.68), body, yaw, mud_z=0.76)
        cv.add_box(loc(0.45, 0.0, 1.52), (1.76, 1.60, 0.62), roof, yaw)
        cv.add_box(loc(1.36, 0.0, 1.48), (0.14, 1.44, 0.44), glass, yaw, pitch=-0.2)
        cv.add_box(loc(0.42, 0.0, 1.50), (1.46, 1.64, 0.40), glass, yaw)
        # Heavy steel flatbed + side toolboxes + tall chrome stack + winch bumper
        cv.add_box(loc(-1.25, 0.0, 0.92), (2.15, 1.88, 0.26), dark_steel, yaw)
        cv.add_box(loc(-1.25, -0.88, 1.24), (2.05, 0.14, 0.38), dark_steel, yaw)
        cv.add_box(loc(-1.25, 0.88, 1.24), (2.05, 0.14, 0.38), dark_steel, yaw)
        cv.add_box(loc(-0.52, -0.78, 1.50), (0.16, 0.16, 1.20), chrome, yaw)
        cv.add_box(loc(2.22, 0.0, 0.72), (0.32, 1.72, 0.32), dark_steel, yaw)
        cv.add_box(loc(2.16, -0.58, 1.00), (0.10, 0.28, 0.20), lamp, yaw)
        cv.add_box(loc(2.16, 0.58, 1.00), (0.10, 0.28, 0.20), lamp, yaw)

    elif kind == "van_bukhanka":  # Yolcu Kargo 4x4
        for ax in (-1.15, 1.15):
            for sy in (-0.82, 0.82):
                cv.add_wheel(loc(ax, sy, 0.45), 0.45, 0.32, yaw)
        cv.add_box(loc(0.0, 0.0, 1.08), (3.45, 1.62, 1.10), body, yaw, mud_z=0.76)
        cv.add_box(loc(0.0, 0.0, 1.68), (3.32, 1.54, 0.22), roof, yaw)
        cv.add_box(loc(1.74, 0.0, 1.38), (0.12, 1.42, 0.42), glass, yaw)
        cv.add_box(loc(1.22, 0.0, 1.38), (0.68, 1.66, 0.38), glass, yaw)
        cv.add_box(loc(1.78, -0.50, 0.88), (0.12, 0.24, 0.22), lamp, yaw)
        cv.add_box(loc(1.78, 0.50, 0.88), (0.12, 0.24, 0.22), lamp, yaw)
        cv.add_box(loc(1.84, 0.0, 0.62), (0.24, 1.64, 0.20), dark_steel, yaw)
        # Roof rack + toolbox + spare wheel
        cv.add_box(loc(-0.15, 0.0, 1.88), (2.40, 1.34, 0.14), dark_steel, yaw)
        cv.add_box(loc(-0.85, 0.0, 2.06), (0.72, 0.82, 0.28), hex_rgb("#6d7480"), yaw)
        cv.add_box(loc(0.35, 0.0, 2.02), (0.68, 0.68, 0.22), dark_steel, yaw)

    elif kind == "van_sprinter":  # Firtina Sprinter AWD
        for ax in (-1.45, 1.35):
            for sy in (-0.84, 0.84):
                cv.add_wheel(loc(ax, sy, 0.44), 0.44, 0.32, yaw)
        cv.add_box(loc(-0.22, 0.0, 1.24), (3.80, 1.68, 1.42), body, yaw, mud_z=0.72, stripe=(0.94, 1.12, hex_rgb("#c9743a")))
        cv.add_box(loc(1.75, 0.0, 0.86), (0.85, 1.62, 0.62), body, yaw, mud_z=0.70)
        cv.add_box(loc(1.62, 0.0, 1.44), (0.22, 1.48, 0.52), glass, yaw, pitch=-0.32)
        cv.add_box(loc(1.22, 0.0, 1.44), (0.68, 1.72, 0.42), glass, yaw)
        # Brush guard + roof rack + amber beacon + 2 fuel drums
        cv.add_box(loc(2.22, 0.0, 0.72), (0.24, 1.62, 0.46), dark_steel, yaw)
        cv.add_box(loc(2.16, -0.56, 0.90), (0.12, 0.28, 0.20), lamp, yaw)
        cv.add_box(loc(2.16, 0.56, 0.90), (0.12, 0.28, 0.20), lamp, yaw)
        cv.add_box(loc(-0.25, 0.0, 2.02), (2.75, 1.40, 0.14), dark_steel, yaw)
        cv.add_box(loc(0.95, 0.0, 2.12), (0.26, 0.96, 0.16), hex_rgb("#ff9a3c"), yaw)
        cv.add_box(loc(-0.85, -0.34, 2.22), (0.95, 0.48, 0.36), hex_rgb("#525761"), yaw)
        cv.add_box(loc(-0.85, 0.34, 2.22), (0.95, 0.48, 0.36), hex_rgb("#525761"), yaw)

    elif kind == "minivan_delica":  # Vadi Aile 4WD
        for ax in (-1.12, 1.12):
            for sy in (-0.80, 0.80):
                cv.add_wheel(loc(ax, sy, 0.44), 0.44, 0.32, yaw)
        cv.add_box(loc(0.0, 0.0, 0.74), (3.45, 1.56, 0.48), sand, yaw, mud_z=0.68)
        cv.add_box(loc(-0.08, 0.0, 1.32), (3.30, 1.54, 0.76), body, yaw)
        # Panoramic passenger windows all along side!
        cv.add_box(loc(1.58, 0.0, 1.34), (0.16, 1.42, 0.44), glass, yaw, pitch=-0.22)
        cv.add_box(loc(-0.12, 0.0, 1.36), (2.76, 1.58, 0.40), glass, yaw)
        # Bullbar + twin yellow fog lamps + roof rack + jerrycans
        cv.add_box(loc(1.78, 0.0, 0.74), (0.24, 1.50, 0.40), dark_steel, yaw)
        cv.add_box(loc(1.86, -0.26, 0.84), (0.12, 0.22, 0.18), lamp, yaw)
        cv.add_box(loc(1.86, 0.26, 0.84), (0.12, 0.22, 0.18), lamp, yaw)
        cv.add_box(loc(-0.20, 0.0, 1.80), (2.25, 1.30, 0.14), dark_steel, yaw)
        cv.add_box(loc(0.35, -0.26, 1.98), (0.34, 0.26, 0.32), hex_rgb("#c43c30"), yaw)
        cv.add_box(loc(0.35, 0.26, 1.98), (0.34, 0.26, 0.32), hex_rgb("#3f6336"), yaw)

    elif kind == "minivan_mpv":  # Poyraz MultiVan AWD
        for ax in (-1.18, 1.12):
            for sy in (-0.78, 0.78):
                cv.add_wheel(loc(ax, sy, 0.39), 0.39, 0.28, yaw)
        cv.add_box(loc(0.0, 0.0, 0.78), (3.55, 1.56, 0.56), body, yaw, mud_z=0.62)
        cv.add_box(loc(-0.32, 0.0, 1.28), (2.48, 1.48, 0.52), roof, yaw)
        cv.add_box(loc(0.96, 0.0, 1.26), (0.24, 1.38, 0.42), glass, yaw, pitch=-0.38)
        cv.add_box(loc(-0.34, 0.0, 1.30), (2.15, 1.52, 0.36), glass, yaw)
        # Skid plate + roof cargo box + roof spare
        cv.add_box(loc(1.78, 0.0, 0.52), (0.22, 1.36, 0.22), chrome, yaw)
        cv.add_box(loc(1.74, -0.52, 0.84), (0.12, 0.26, 0.18), lamp, yaw)
        cv.add_box(loc(1.74, 0.52, 0.84), (0.12, 0.26, 0.18), lamp, yaw)
        cv.add_box(loc(-0.55, -0.32, 1.66), (1.32, 0.54, 0.26), hex_rgb("#6d7480"), yaw)
        cv.add_box(loc(-0.15, 0.34, 1.62), (0.58, 0.58, 0.18), dark_steel, yaw)

    elif kind == "truck_6x6":  # Demir 6x6
        for ax in (-2.05, -0.82, 1.62):
            for sy in (-1.02, 1.02):
                cv.add_wheel(loc(ax, sy, 0.62), 0.62, 0.42, yaw)
        # Heavy chassis frame + fuel tank
        cv.add_box(loc(-0.25, 0.0, 0.82), (5.20, 1.72, 0.34), dark_steel, yaw)
        cv.add_box(loc(0.32, 0.92, 0.72), (1.15, 0.38, 0.42), hex_rgb("#525761"), yaw)
        # Cab-over heavy cab
        cv.add_box(loc(1.65, 0.0, 1.62), (1.68, 2.02, 1.36), body, yaw, mud_z=1.10)
        cv.add_box(loc(2.50, 0.0, 1.88), (0.14, 1.78, 0.52), glass, yaw)
        cv.add_box(loc(1.65, 0.0, 1.88), (1.28, 2.06, 0.48), glass, yaw)
        cv.add_box(loc(2.56, 0.0, 0.92), (0.28, 2.08, 0.34), dark_steel, yaw)
        cv.add_box(loc(2.52, -0.72, 1.18), (0.12, 0.28, 0.22), lamp, yaw)
        cv.add_box(loc(2.52, 0.72, 1.18), (0.12, 0.28, 0.22), lamp, yaw)
        cv.add_box(loc(0.72, -0.88, 1.78), (0.18, 0.18, 1.48), chrome, yaw)
        # Strapped pine log cargo bed!
        cv.add_box(loc(-1.18, 0.0, 1.12), (3.45, 2.04, 0.22), dark_steel, yaw)
        for lx_s in (-2.55, -1.35, -0.15):
            cv.add_box(loc(lx_s, -0.96, 1.68), (0.14, 0.14, 1.05), dark_steel, yaw)
            cv.add_box(loc(lx_s, 0.96, 1.68), (0.14, 0.14, 1.05), dark_steel, yaw)
        for ly_l in (-0.58, 0.0, 0.58):
            cv.add_box(loc(-1.22, ly_l, 1.42), (3.30, 0.46, 0.42), wood, yaw)
        for ly_l in (-0.32, 0.32):
            cv.add_box(loc(-1.22, ly_l, 1.84), (3.26, 0.46, 0.42), wood_lt, yaw)

    elif kind == "truck_8x8":  # Anadolu Titan 8x8
        for ax in (-2.55, -1.20, 0.75, 2.10):
            for sy in (-1.12, 1.12):
                cv.add_wheel(loc(ax, sy, 0.70), 0.70, 0.48, yaw, rim_rgb=hex_rgb("#5a6b52"))
        # Colossal 8x8 chassis + rear fifth-wheel saddle deck
        cv.add_box(loc(-0.20, 0.0, 0.92), (6.20, 2.05, 0.38), dark_steel, yaw)
        cv.add_box(loc(-1.75, 0.0, 1.24), (2.75, 2.18, 0.28), hex_rgb("#4a5542"), yaw)
        cv.add_box(loc(-1.85, 0.0, 1.46), (0.92, 1.05, 0.18), dark_steel, yaw)  # fifth-wheel saddle
        # Giant spare wheel behind cab
        cv.add_wheel(loc(-0.18, 0.0, 1.85), 0.62, 0.36, yaw + math.pi * 0.5)
        # Armored heavy cab + hazard yellow bumper + twin chrome stacks + amber beacons
        cv.add_box(loc(1.65, 0.0, 1.82), (2.35, 2.22, 1.52), body, yaw, mud_z=1.22)
        cv.add_box(loc(2.84, 0.0, 2.08), (0.14, 1.94, 0.54), glass, yaw)
        cv.add_box(loc(1.65, 0.0, 2.08), (1.75, 2.26, 0.48), glass, yaw)
        cv.add_box(loc(2.94, 0.0, 1.02), (0.34, 2.34, 0.42), dark_steel, yaw, hazard=True)
        cv.add_box(loc(2.86, -0.82, 1.38), (0.14, 0.34, 0.24), lamp, yaw)
        cv.add_box(loc(2.86, 0.82, 1.38), (0.14, 0.34, 0.24), lamp, yaw)
        # Twin vertical stacks & amber roof beacons
        cv.add_box(loc(0.42, -1.04, 2.15), (0.20, 0.20, 1.75), chrome, yaw)
        cv.add_box(loc(0.42, 1.04, 2.15), (0.20, 0.20, 1.75), chrome, yaw)
        cv.add_box(loc(2.15, -0.68, 2.66), (0.24, 0.24, 0.20), hex_rgb("#ff9a3c"), yaw)
        cv.add_box(loc(2.15, 0.68, 2.66), (0.24, 0.24, 0.20), hex_rgb("#ff9a3c"), yaw)

    return cv.finalize_image()


def build_all_vehicles() -> None:
    # 8 directions matching atan2(dy, dx) in world space: 0=E(0°), 1=SE(45°), ..., 7=NE(-45°)
    for vid, kind, bhex, rhex, w, h, sc in VEHICLE_BLUEPRINTS:
        for d_idx in range(8):
            yaw = d_idx * (math.pi / 4.0)
            im = render_vehicle(kind, bhex, rhex, w, h, sc, yaw)
            im.save(VEH_DIR / f"{vid}_d{d_idx}.png")
    print(f"Built {len(VEHICLE_BLUEPRINTS) * 8} vehicle sprites (10 vehicles x 8 iso dirs).")


# ---------------------------------------------------------------------------
# 2. TEXTURED 2:1 ISOMETRIC GROUND TILES (32x16 art px, 4 variants each)
# ---------------------------------------------------------------------------

def make_diamond_mask(w: int = 32, h: int = 16) -> np.ndarray:
    yy, xx = np.mgrid[0:h, 0:w]
    dx = np.abs((xx + 0.5) - w * 0.5) / (w * 0.5)
    dy = np.abs((yy + 0.5) - h * 0.5) / (h * 0.5)
    return (dx + dy) <= 1.02


def build_tiles() -> None:
    w, h = 32, 16
    mask = make_diamond_mask(w, h)
    specs = {
        "grass": [(85, 122, 66), (98, 138, 72), (72, 110, 59), (118, 152, 78)],
        "dirt": [(148, 121, 90), (133, 98, 66), (165, 134, 99), (110, 78, 52)],
        "mud": [(84, 50, 30), (68, 39, 22), (102, 64, 39), (54, 32, 18)],
        "gravel": [(138, 140, 145), (153, 156, 162), (118, 121, 128), (168, 170, 174)],  # neutral R-B<=18!
        "asphalt": [(72, 70, 77), (64, 63, 70), (80, 78, 86), (58, 58, 66)],            # neutral R-B<=18!
        "rock": [(109, 116, 128), (82, 87, 97), (136, 142, 152), (96, 102, 112)],
        "water": [(47, 123, 189), (66, 145, 206), (36, 98, 158), (95, 164, 212)],
        "bridge": [(165, 106, 60), (142, 88, 48), (122, 74, 43), (186, 126, 76)],
    }

    for name, pals in specs.items():
        for v in range(4):
            rng = np.random.default_rng(1000 + hash(name) % 9999 + v * 37)
            arr = np.zeros((h, w, 4), dtype=np.uint8)
            for y in range(h):
                for x in range(w):
                    if not mask[y, x]:
                        continue
                    c = pals[0]
                    r = rng.random()
                    if r < 0.22:
                        c = pals[1]
                    elif r < 0.36:
                        c = pals[2]
                    elif r < 0.44:
                        c = pals[3]

                    # Surface-specific rich pixel art texture!
                    if name == "grass" and r > 0.965:
                        c = (245, 224, 132) if v % 2 == 0 else (244, 240, 230)  # tiny wildflowers
                    elif name == "mud":
                        # Sculpted wet rut bands + standing water specular
                        if (x + y * 2) % 10 in (2, 3, 7):
                            c = (54, 31, 18)
                        elif r > 0.94:
                            c = (95, 136, 168)  # wet puddle glint
                    elif name == "water":
                        # Animated foam & river pebbles
                        if (x + v * 4 + y * 3) % 11 == 0 and y % 2 == 0:
                            c = (218, 234, 246)
                        elif (x * 3 + y * 5 + v) % 19 == 0:
                            c = (31, 79, 122)
                    elif name == "asphalt":
                        if abs(y - h // 2) <= 0 and (x + v * 3) % 8 < 4:
                            c = (232, 198, 66)  # dashed road stripe
                    elif name == "bridge":
                        if (x + y * 2) % 6 == 0:
                            c = (59, 34, 20)  # timber plank seam
                    arr[y, x] = (c[0], c[1], c[2], 255)
            Image.fromarray(arr, "RGBA").save(TILE_DIR / f"tile_{name}_{v}.png")
    print("Built 32 textured 2:1 isometric ground tiles.")


# ---------------------------------------------------------------------------
# 3. HAND-CRAFTED 2D TREES, ROCKS, LOG PILES + 3D "BREAK THE BOX" BUILDINGS
# ---------------------------------------------------------------------------

def outline_sprite(im: Image.Image) -> Image.Image:
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape
    fg = arr[:, :, 3] > 128
    out = np.zeros_like(arr)
    out[fg, :3] = arr[fg, :3]
    out[fg, 3] = 255
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if not fg[y, x] and (fg[y - 1, x] or fg[y + 1, x] or fg[y, x - 1] or fg[y, x + 1]):
                out[y, x] = (OUT[0], OUT[1], OUT[2], 255)
    return Image.fromarray(out, "RGBA")


def build_trees_and_props() -> None:
    # 4 layered Karacam pine trees (2D painted clusters, matching concept_world_iso!)
    for idx in range(4):
        w, h = 44, 66
        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        dr = ImageDraw.Draw(im)
        cx = w // 2
        # Textured trunk
        dr.rectangle([cx - 3, h - 16, cx + 3, h - 3], fill=(92, 54, 30, 255))
        dr.rectangle([cx - 3, h - 16, cx - 1, h - 3], fill=(122, 74, 43, 255))
        # 5 jagged branching tiers (bottom dark -> top-left warm highlight)
        tiers = [
            (h - 14, 17, 13),
            (h - 23, 15, 12),
            (h - 33, 12, 11),
            (h - 43, 9, 10),
            (h - 52, 6, 9),
        ]
        rng = np.random.default_rng(700 + idx * 41)
        for base_y, half_w, th in tiers:
            pts = [(cx, base_y - th)]
            for sx in range(half_w, -half_w - 1, -3):
                jag = int(rng.integers(-2, 3))
                pts.append((cx + sx, base_y + jag))
            dr.polygon(pts, fill=(36, 59, 36, 255))
            # Mid pine cluster shifted slightly up-left
            pts_m = [(cx - 1, base_y - th + 1), (cx + half_w - 3, base_y - 2), (cx - half_w + 1, base_y - 1)]
            dr.polygon(pts_m, fill=(58, 92, 48, 255))
            # Top-left warm sunlit needle tips
            pts_h = [(cx - 1, base_y - th + 1), (cx + 1, base_y - 4), (cx - half_w + 2, base_y - 2)]
            dr.polygon(pts_h, fill=(88, 132, 66, 255))
            # Occasional warm highlight dots
            for _ in range(4):
                px = int(cx - rng.integers(1, max(2, half_w - 1)))
                py = int(base_y - rng.integers(3, max(4, th - 1)))
                if 2 <= px < w - 2 and 2 <= py < h - 2:
                    im.putpixel((px, py), (118, 162, 82, 255))
        outline_sprite(im).save(ENV_DIR / f"pine_{idx}.png")

    # 2 gnarled swamp cypress / willow trees
    for idx in range(2):
        w, h = 44, 58
        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        dr = ImageDraw.Draw(im)
        cx = w // 2
        dr.polygon([(cx - 5, h - 3), (cx - 2, h - 24), (cx + 3, h - 24), (cx + 5, h - 3)], fill=(86, 62, 44, 255))
        for ox, oy, rx, ry, col in [
            (-8, -32, 11, 9, (52, 74, 42, 255)),
            (8, -30, 11, 9, (44, 64, 36, 255)),
            (0, -39, 13, 10, (74, 100, 52, 255)),
            (-4, -42, 8, 6, (104, 130, 68, 255)),
        ]:
            dr.ellipse([cx + ox - rx, h + oy - ry, cx + ox + rx, h + oy + ry], fill=col)
        # Hanging swamp moss strands
        for mx in range(cx - 12, cx + 13, 5):
            dr.line([(mx, h - 28), (mx, h - 16 - (mx % 5))], fill=(96, 122, 66, 255), width=2)
        outline_sprite(im).save(ENV_DIR / f"swamp_tree_{idx}.png")

    # 3 mossy mountain boulders
    for idx in range(3):
        w, h = 30, 22
        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        dr = ImageDraw.Draw(im)
        dr.polygon([(4, 17), (7, 7), (16, 4), (24, 9), (26, 17), (15, 20)], fill=(109, 116, 128, 255))
        dr.polygon([(7, 7), (16, 4), (18, 12), (8, 14)], fill=(148, 154, 166, 255))
        dr.polygon([(16, 12), (24, 9), (26, 17), (15, 20)], fill=(78, 84, 94, 255))
        if idx % 2 == 0:
            dr.rectangle([9, 6, 16, 9], fill=(78, 118, 62, 255))
        outline_sprite(im).save(ENV_DIR / f"rock_{idx}.png")

    # Strapped pine log pile (straight from concept_world_iso!)
    cv = IsoVoxelCanvas(44, 30, 22, 22, 12.0)
    for row_z, cnt in [(0.22, 3), (0.60, 2)]:
        for i in range(cnt):
            ly = (i - (cnt - 1) * 0.5) * 0.42
            cv.add_box((0.0, ly, row_z), (2.2, 0.38, 0.36), hex_rgb("#8c562e"), yaw=0.0)
            cv.add_box((1.12, ly, row_z), (0.08, 0.30, 0.28), hex_rgb("#e0c492"), yaw=0.0)
    cv.finalize_image().save(ENV_DIR / "log_pile.png")

    # Stump & upgrade crate
    im_st = Image.new("RGBA", (18, 16), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im_st)
    dr.rectangle([4, 6, 13, 13], fill=(112, 68, 38, 255))
    dr.ellipse([4, 4, 13, 9], fill=(217, 191, 141, 255))
    outline_sprite(im_st).save(ENV_DIR / "stump.png")

    cv_u = IsoVoxelCanvas(28, 24, 14, 17, 12.0)
    cv_u.add_box((0.0, 0.0, 0.42), (0.95, 0.95, 0.78), hex_rgb("#c9743a"), yaw=0.0)
    cv_u.add_box((0.0, 0.0, 0.84), (1.02, 1.02, 0.14), hex_rgb("#f2b83a"), yaw=0.0)
    cv_u.finalize_image().save(ENV_DIR / "upgrade_crate.png")


def build_buildings_and_bridges() -> None:
    """Multi-height 'Break the Box' 3D-orthographic hero architecture matching KocValley + concept_world_iso."""
    stone = hex_rgb("#7e848f")
    timber = hex_rgb("#8f5932")
    plaster = hex_rgb("#e6d5b4")
    terracotta = hex_rgb("#c43c30")
    steel_roof = hex_rgb("#4c617e")
    warm_win = hex_rgb("#ffd98a")
    dark_bay = hex_rgb("#262226")
    brass = hex_rgb("#f2b83a")
    wood_lt = hex_rgb("#c18a52")

    # 1. Ana Garaj (terracotta gable roof + stone base + wide open bay + side workshop annex)
    cv = IsoVoxelCanvas(116, 92, 58, 66, 11.0)
    cv.add_box((0.0, 0.0, 0.25), (4.6, 3.6, 0.50), stone)
    cv.add_box((0.0, 0.0, 1.45), (4.4, 3.4, 1.95), plaster)
    cv.add_box((2.18, 0.0, 1.15), (0.18, 1.90, 1.55), dark_bay)  # garage bay door
    cv.add_box((2.18, 0.0, 1.88), (0.24, 1.96, 0.20), timber)    # roller shutter header
    cv.add_box((0.2, 1.72, 1.42), (0.95, 0.12, 0.72), warm_win)  # glowing window
    # Stepped terracotta pitched roof
    for k in range(4):
        cv.add_box((0.0, 0.0, 2.52 + k * 0.26), (4.7 - k * 0.4, 3.7 - k * 0.65, 0.28), terracotta)
    # Side awning + stacked tires + chimney
    cv.add_box((-2.65, 0.2, 0.95), (1.1, 2.2, 1.2), timber)
    cv.add_box((-1.5, -1.1, 3.45), (0.52, 0.52, 0.95), stone)
    cv.finalize_image().save(ENV_DIR / "b_garage.png")

    # 2. Vadi Petrol (canopy overhang + dual pumps + glowing kiosk)
    cv = IsoVoxelCanvas(104, 82, 52, 60, 11.0)
    cv.add_box((0.0, 0.0, 0.12), (4.4, 3.4, 0.24), hex_rgb("#9a9284"))
    cv.add_box((-1.2, -0.6, 1.05), (1.9, 1.8, 1.65), plaster)
    cv.add_box((-0.24, -0.6, 1.12), (0.12, 1.1, 0.72), warm_win)
    # Canopy pillars + red/gold canopy roof
    for px, py in [(1.4, -1.2), (1.4, 1.2), (-0.4, 1.2)]:
        cv.add_box((px, py, 1.25), (0.24, 0.24, 2.1), hex_rgb("#48464d"))
    cv.add_box((0.55, 0.15, 2.38), (3.8, 3.2, 0.36), terracotta, stripe=(2.20, 2.32, brass))
    # 2 fuel pumps
    cv.add_box((1.2, -0.2, 0.78), (0.42, 0.46, 1.05), hex_rgb("#c43c30"))
    cv.add_box((1.2, 0.65, 0.78), (0.42, 0.46, 1.05), hex_rgb("#c43c30"))
    cv.finalize_image().save(ENV_DIR / "b_fuel.png")

    # 3. Kereste Fabrikasi (Sawmill — straight from concept_world_iso!)
    cv = IsoVoxelCanvas(118, 92, 58, 66, 10.8)
    cv.add_box((0.0, 0.0, 0.35), (4.8, 3.4, 0.70), stone)
    cv.add_box((-0.3, 0.0, 1.52), (4.1, 3.2, 1.75), hex_rgb("#a09a90"))
    cv.add_box((1.72, 0.0, 1.18), (0.20, 1.65, 1.38), dark_bay)
    for k in range(4):
        cv.add_box((-0.3, 0.0, 2.48 + k * 0.26), (4.4 - k * 0.35, 3.5 - k * 0.62, 0.28), terracotta)
    # Side timber porch + stacked logs
    cv.add_box((0.2, 2.2, 1.48), (2.6, 1.4, 0.20), timber)
    cv.add_box((1.3, 2.7, 0.80), (0.20, 0.20, 1.25), timber)
    cv.add_box((-0.9, 2.7, 0.80), (0.20, 0.20, 1.25), timber)
    cv.add_box((0.2, 2.1, 0.62), (1.8, 0.85, 0.55), wood_lt)
    cv.finalize_image().save(ENV_DIR / "b_sawmill.png")

    # 4. Kasaba Deposu (Warehouse)
    cv = IsoVoxelCanvas(108, 84, 54, 60, 10.8)
    cv.add_box((0.0, 0.0, 0.24), (4.6, 3.4, 0.48), stone)
    cv.add_box((0.0, 0.0, 1.45), (4.4, 3.2, 1.95), hex_rgb("#c9c2b2"))
    cv.add_box((2.20, 0.0, 1.18), (0.16, 1.85, 1.45), steel_roof)
    for k in range(3):
        cv.add_box((0.0, 0.0, 2.50 + k * 0.24), (4.6 - k * 0.3, 3.5 - k * 0.72, 0.26), steel_roof)
    cv.add_box((2.65, 1.0, 0.58), (0.72, 0.72, 0.65), wood_lt)
    cv.finalize_image().save(ENV_DIR / "b_warehouse.png")

    # 5. Kaya Ocagi (Quarry Crusher)
    cv = IsoVoxelCanvas(102, 82, 51, 60, 10.8)
    cv.add_box((0.0, 0.0, 0.45), (4.2, 3.2, 0.90), stone)
    cv.add_box((-0.6, -0.4, 1.65), (2.4, 2.2, 1.65), hex_rgb("#525761"))
    cv.add_box((1.1, 0.4, 1.45), (1.4, 1.4, 1.10), hex_rgb("#c9743a"))
    cv.add_box((-0.6, -0.4, 2.65), (2.6, 2.4, 0.28), brass)
    cv.finalize_image().save(ENV_DIR / "b_quarry.png")

    # 6. Eski Ciftlik (Barn + Silo)
    cv = IsoVoxelCanvas(108, 86, 54, 62, 10.8)
    cv.add_box((-0.5, 0.0, 1.15), (3.4, 2.8, 1.95), hex_rgb("#a53528"))
    for k in range(4):
        cv.add_box((-0.5, 0.0, 2.18 + k * 0.26), (3.6 - k * 0.2, 3.1 - k * 0.62, 0.28), hex_rgb("#6b4727"))
    cv.add_box((1.8, -0.6, 1.65), (1.15, 1.15, 3.0), hex_rgb("#b8c0c8"))  # tall farm silo
    cv.add_box((1.8, -0.6, 3.22), (1.22, 1.22, 0.32), steel_roof)
    cv.finalize_image().save(ENV_DIR / "b_farm.png")

    # 7. Baraj Turbini (Hydro Dam)
    cv = IsoVoxelCanvas(118, 88, 59, 64, 10.5)
    cv.add_box((0.0, 0.0, 1.25), (5.2, 2.6, 2.35), hex_rgb("#949aa4"))
    cv.add_box((0.0, 1.35, 0.85), (3.8, 0.24, 1.55), hex_rgb("#2f7bbd"))  # spillway water
    cv.add_box((-1.2, -0.3, 2.75), (2.1, 1.8, 0.88), hex_rgb("#c9743a"))
    cv.add_box((1.2, -0.2, 2.72), (1.6, 1.6, 0.72), hex_rgb("#4c617e"))
    cv.finalize_image().save(ENV_DIR / "b_dam.png")

    # 8. Gozetleme Kulesi (Wooden Watchtower — straight from concept_world_iso!)
    cv = IsoVoxelCanvas(64, 98, 32, 82, 11.2)
    for lx in (-0.85, 0.85):
        for ly in (-0.85, 0.85):
            cv.add_box((lx, ly, 1.85), (0.22, 0.22, 3.70), timber)
    # Mid platform + top lookout cabin
    cv.add_box((0.0, 0.0, 1.65), (1.85, 1.85, 0.18), wood_lt)
    cv.add_box((0.0, 0.0, 3.65), (2.25, 2.25, 0.22), wood_lt)
    cv.add_box((0.0, 0.0, 4.32), (1.72, 1.72, 1.12), timber)
    cv.add_box((0.0, 0.0, 4.46), (1.80, 1.80, 0.46), warm_win)
    for k in range(4):
        cv.add_box((0.0, 0.0, 4.98 + k * 0.22), (2.35 - k * 0.52, 2.35 - k * 0.52, 0.24), hex_rgb("#7a4a2b"))
    cv.finalize_image().save(ENV_DIR / "b_watchtower.png")

    # 9. Bridges (Broken vs Repaired)
    for repaired in (False, True):
        cv = IsoVoxelCanvas(96, 62, 48, 42, 11.0)
        cv.add_box((-2.5, 0.0, 0.35), (1.1, 2.1, 0.72), stone)
        cv.add_box((2.5, 0.0, 0.35), (1.1, 2.1, 0.72), stone)
        if repaired:
            cv.add_box((0.0, 0.0, 0.65), (5.2, 1.9, 0.22), wood_lt)
            cv.add_box((0.0, -0.92, 1.05), (5.0, 0.14, 0.42), timber)
            cv.add_box((0.0, 0.92, 1.05), (5.0, 0.14, 0.42), timber)
        else:
            cv.add_box((-1.55, 0.0, 0.65), (1.9, 1.9, 0.22), wood_lt)
            cv.add_box((1.55, 0.0, 0.65), (1.9, 1.9, 0.22), wood_lt)
            cv.add_box((-1.55, -0.92, 1.05), (1.8, 0.14, 0.40), timber)
            cv.add_box((1.55, 0.92, 1.05), (1.8, 0.14, 0.40), timber)
            # Warning barricade
            cv.add_box((-0.65, 0.0, 1.02), (0.18, 1.65, 0.28), hex_rgb("#c43c30"), hazard=True)
        cv.finalize_image().save(ENV_DIR / ("bridge_repaired.png" if repaired else "bridge_broken.png"))
    print("Built all hero buildings, trees, rocks, log piles, and bridges.")


# ---------------------------------------------------------------------------
# 4. OFFROAD VFX (MUD/WATER) + LIVING NATURE (BENT FISH & BEAK-PINNED BIRD)
# ---------------------------------------------------------------------------

def build_fx_and_nature() -> None:
    # Mud & Water 5-frame pixel splash VFX
    for name, c1, c2, c3 in [
        ("fx_mud", (59, 34, 20), (94, 56, 34), (133, 90, 60)),
        ("fx_water", (47, 123, 189), (128, 188, 228), (240, 246, 252)),
    ]:
        for f in range(5):
            im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
            dr = ImageDraw.Draw(im)
            spread = 3 + f * 2
            rise = 16 - f * 2
            for k, (dx, dy, rad, col) in enumerate([
                (-spread, rise, 3 if f < 3 else 2, c1),
                (0, rise - 4 + f, 4 if f < 3 else 2, c2),
                (spread, rise - 1, 3 if f < 4 else 1, c3),
                (-spread // 2, rise + 3, 2, c2),
                (spread // 2, rise - 3, 2, c1),
            ]):
                cx, cy = 12 + dx, max(3, min(20, dy))
                dr.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=col + (255,))
            outline_sprite(im).save(FX_DIR / f"{name}_{f}.png")

    # River trout: 1 crisp side sprite bent by whole pixels (6% amplitude, outline intact!)
    base = Image.new("RGBA", (18, 12), (0, 0, 0, 0))
    dr = ImageDraw.Draw(base)
    dr.ellipse([3, 4, 14, 8], fill=(208, 118, 62, 255))
    dr.polygon([(1, 3), (5, 6), (1, 9)], fill=(182, 82, 48, 255))
    dr.point((12, 5), fill=(255, 243, 214, 255))
    base = outline_sprite(base)
    b_arr = np.array(base)
    for f, amp in enumerate([0.0, 1.0, 0.0, -1.0]):
        bent = np.zeros_like(b_arr)
        for x in range(18):
            shift = int(round(amp * math.sin((x / 17.0) * math.pi * 1.4)))
            for y in range(12):
                ny = y + shift
                if 0 <= ny < 12:
                    bent[ny, x] = b_arr[y, x]
        Image.fromarray(bent, "RGBA").save(FX_DIR / f"river_fish_{f}.png")

    # Valley bird: 4 beak-pinned frames (no mid-air shivering!)
    for f, wing_y in enumerate([-3, 0, 3, 0]):
        im = Image.new("RGBA", (20, 16), (0, 0, 0, 0))
        dr = ImageDraw.Draw(im)
        # Beak pinned at (15, 8)
        dr.rectangle([7, 7, 14, 9], fill=(92, 62, 42, 255))
        dr.point((15, 8), fill=(242, 184, 58, 255))
        dr.polygon([(9, 7), (4, 8 + wing_y), (11, 8 + wing_y)], fill=(122, 86, 56, 255))
        dr.polygon([(10, 9), (6, 8 - wing_y // 2), (12, 9)], fill=(74, 48, 32, 255))
        outline_sprite(im).save(FX_DIR / f"valley_bird_{f}.png")
    print("Built mud/water VFX + bent river trout + beak-pinned valley hawk.")


# ---------------------------------------------------------------------------
# 5. AUTOMATIC PIXEL QA + 3X VISUAL CONTACT SHEET
# ---------------------------------------------------------------------------

def run_qa_and_contact_sheet() -> None:
    bad_alpha = 0
    pure_black = 0
    checked = 0
    for folder in (VEH_DIR, ENV_DIR, TILE_DIR, FX_DIR):
        for p in folder.glob("*.png"):
            arr = np.array(Image.open(p).convert("RGBA"))
            a = arr[:, :, 3]
            bad_alpha += int(np.sum((a > 0) & (a < 255)))
            opaque = a == 255
            if np.any(opaque):
                rgb = arr[opaque, :3]
                pure_black += int(np.sum((rgb[:, 0] == 0) & (rgb[:, 1] == 0) & (rgb[:, 2] == 0)))
            checked += 1
    assert bad_alpha == 0, f"QA FAIL: {bad_alpha} semi-transparent pixels!"
    assert pure_black == 0, f"QA FAIL: {pure_black} pure-black (#000000) pixels!"
    print(f"PIXEL_QA_PASS: {checked} sprites verified -> 0 semi-transparent px, 0 pure-black px.")

    # Build a crisp contact sheet showing all 10 vehicles (SE dir) + buildings + trees + tiles
    sheet = Image.new("RGBA", (900, 620), (243, 226, 189, 255))
    dr = ImageDraw.Draw(sheet)
    dr.rectangle([4, 4, 895, 615], outline=OUT + (255,), width=3)

    # Row 1-2: All 10 vehicles at 2x (dir 0 = 3/4 down-right isometric hero angle!)
    for idx, (vid, *_rest) in enumerate(VEHICLE_BLUEPRINTS):
        im = Image.open(VEH_DIR / f"{vid}_d0.png")
        sc = 2 if im.width <= 86 else 1
        im2 = im.resize((im.width * sc, im.height * sc), Image.Resampling.NEAREST)
        gx = 20 + (idx % 5) * 174
        gy = 18 + (idx // 5) * 150
        sheet.alpha_composite(im2, (gx, gy))

    # Row 3: Buildings & Watchtower & Trees
    env_show = ["b_garage.png", "b_sawmill.png", "b_fuel.png", "b_watchtower.png", "bridge_repaired.png", "pine_0.png", "swamp_tree_0.png", "log_pile.png"]
    ex = 24
    for fn in env_show:
        im = Image.open(ENV_DIR / fn)
        sc = 1 if im.width > 80 else 2
        im2 = im.resize((im.width * sc, im.height * sc), Image.Resampling.NEAREST)
        sheet.alpha_composite(im2, (ex, 345))
        ex += im2.width + 14

    # Row 4: Ground tiles at 2x
    tx = 24
    for tname in ["grass", "dirt", "mud", "gravel", "asphalt", "rock", "water", "bridge"]:
        im = Image.open(TILE_DIR / f"tile_{tname}_0.png")
        im2 = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST)
        sheet.alpha_composite(im2, (tx, 520))
        tx += 78

    sheet.save(ROOT / "design" / "preview_assets_sheet.png")
    print("Saved QA contact sheet: design/preview_assets_sheet.png")


def main() -> None:
    build_all_vehicles()
    build_tiles()
    build_trees_and_props()
    build_buildings_and_bridges()
    build_fx_and_nature()
    run_qa_and_contact_sheet()


if __name__ == "__main__":
    main()
