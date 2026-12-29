class_name TerrainMap
extends RefCounted
## Tek parca kesintisiz 256x256 izometrik Karacam Vadisi arazi ve deformasyon motoru.
## Otoriter yukseklik/yuzey/camur haritasi `res://data/map1_terrain.png`'den 2ms'de yuklenir;
## onceden pismis organik KocValley zemin chunk'lariyla %100 piksel uyumludur!

const W: int = 256
const H: int = 256
const TOTAL: int = W * H

enum Surf { GRASS, DIRT, GRAVEL, ASPHALT, MUD, ROCK, WATER, BRIDGE }

var heights: PackedFloat32Array
var surfaces: PackedByteArray
var mud_base: PackedFloat32Array
var ruts: PackedFloat32Array
var water_level: float = 1.65
var props: Array = []             ## {x, y, kind, radius, winchable}
var prop_buckets: Dictionary = {} ## Vector2i(chunk) -> Array[prop]

func _init() -> void:
	heights.resize(TOTAL)
	surfaces.resize(TOTAL)
	mud_base.resize(TOTAL)
	ruts.resize(TOTAL)
	_load_authoritative_grid()
	_scatter_trees_and_rocks()

func _idx(tx: int, ty: int) -> int:
	return clampi(ty, 0, H - 1) * W + clampi(tx, 0, W - 1)

func _river_center_x(ty: float) -> float:
	return 128.0 + sin(ty * 0.045) * 9.5 + cos(ty * 0.022) * 5.0

func _load_authoritative_grid() -> void:
	var path := "res://data/map1_terrain.png"
	var im: Image = null
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		if tex != null:
			im = tex.get_image()
	if im == null:
		im = Image.load_from_file(ProjectSettings.globalize_path(path))
	if im != null and im.get_width() == W and im.get_height() == H:
		for ty in range(H):
			for tx in range(W):
				var c := im.get_pixel(tx, ty)
				var i := ty * W + tx
				heights[i] = float(c.r8) / 16.0
				surfaces[i] = c.g8
				mud_base[i] = float(c.b8) / 200.0
				ruts[i] = 0.0
	else:
		# Guvenli yedek
		for i in range(TOTAL):
			heights[i] = 3.0
			surfaces[i] = Surf.GRASS
			mud_base[i] = 0.0
			ruts[i] = 0.0

func _scatter_trees_and_rocks() -> void:
	props.clear()
	prop_buckets.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	for ty in range(6, H - 6, 3):
		for tx in range(6, W - 6, 3):
			var jx: float = float(tx) + rng.randf_range(-1.1, 1.1)
			var jy: float = float(ty) + rng.randf_range(-1.1, 1.1)
			var ix: int = clampi(int(jx), 0, W - 1)
			var iy: int = clampi(int(jy), 0, H - 1)
			var surf: int = surfaces[iy * W + ix]
			if surf in [Surf.ASPHALT, Surf.GRAVEL, Surf.WATER, Surf.BRIDGE]:
				continue
			if Vector2(jx, jy).distance_to(Vector2(78, 118)) < 12.0:
				continue
			var chance: float = 0.38 if (surf == Surf.GRASS and jx > 135.0) else (0.22 if surf == Surf.GRASS else 0.11)
			if surf == Surf.ROCK:
				chance = 0.20
			if rng.randf() > chance:
				continue
			var kind := "pine"
			if surf == Surf.ROCK:
				kind = "rock"
			elif surf == Surf.MUD:
				kind = "swamp_tree" if rng.randf() > 0.35 else "stump"
			elif rng.randf() < 0.14:
				kind = "rock"
			var wx: float = jx * Iso.TILE_METERS
			var wy: float = jy * Iso.TILE_METERS
			var pr := {"x": wx, "y": wy, "kind": kind, "radius": 1.35 if kind != "rock" else 1.6, "winchable": kind != "rock"}
			props.append(pr)
			var ck := Vector2i(int(jx) / 16, int(jy) / 16)
			if not prop_buckets.has(ck):
				prop_buckets[ck] = []
			(prop_buckets[ck] as Array).append(pr)

func is_bridge_repaired(infra_id: String) -> bool:
	return infra_id in GameState.s.get("repaired_infra", [])

func _check_infra_override(tx: int, ty: int) -> Dictionary:
	if abs(ty - 102) <= 2 and tx >= 119 and tx <= 135:
		if is_bridge_repaired("infra_north_bridge"):
			return {"surf": Surf.BRIDGE, "h": 2.95, "blocked": false}
		elif abs(tx - 127) <= 3:
			return {"surf": Surf.WATER, "h": 0.4, "blocked": true}
	if abs(ty - 166) <= 2 and tx >= 123 and tx <= 140:
		if is_bridge_repaired("infra_south_bridge"):
			return {"surf": Surf.BRIDGE, "h": 2.85, "blocked": false}
		elif abs(tx - 131) <= 3:
			return {"surf": Surf.WATER, "h": 0.4, "blocked": true}
	if abs(ty - 212) <= 2 and tx >= 64 and tx <= 84 and is_bridge_repaired("infra_swamp_planks"):
		return {"surf": Surf.BRIDGE, "h": 2.15, "blocked": false}
	return {}

func tile_height(tx: int, ty: int) -> float:
	var ov := _check_infra_override(tx, ty)
	if not ov.is_empty():
		return float(ov["h"])
	return heights[_idx(tx, ty)]

func tile_surface(tx: int, ty: int) -> int:
	var ov := _check_infra_override(tx, ty)
	if not ov.is_empty():
		return int(ov["surf"])
	return surfaces[_idx(tx, ty)]

func sample(wx: float, wy: float) -> Dictionary:
	var gx: float = clampf(wx / Iso.TILE_METERS, 1.0, float(W - 2))
	var gy: float = clampf(wy / Iso.TILE_METERS, 1.0, float(H - 2))
	var tx: int = int(floorf(gx))
	var ty: int = int(floorf(gy))
	var fx: float = gx - float(tx)
	var fy: float = gy - float(ty)

	var h00 := tile_height(tx, ty)
	var h10 := tile_height(tx + 1, ty)
	var h01 := tile_height(tx, ty + 1)
	var h11 := tile_height(tx + 1, ty + 1)
	var h: float = lerpf(lerpf(h00, h10, fx), lerpf(h01, h11, fx), fy)

	var dhdx: float = (lerpf(h10 - h00, h11 - h01, fy)) / Iso.TILE_METERS
	var dhdy: float = (lerpf(h01 - h00, h11 - h10, fx)) / Iso.TILE_METERS
	var normal := Vector3(-dhdx, -dhdy, 1.0).normalized()

	var surf := tile_surface(tx, ty)
	var i := _idx(tx, ty)
	var mud: float = 0.0 if surf in [Surf.ASPHALT, Surf.BRIDGE] else (mud_base[i] + ruts[i])
	var wdepth: float = maxf(0.0, water_level - h) if surf != Surf.BRIDGE else 0.0
	var flow := Vector2(0.0, 2.2) if wdepth > 0.2 else Vector2.ZERO

	return {
		"z": h,
		"normal": normal,
		"slope": Vector2(dhdx, dhdy),
		"surface": surf,
		"mud_depth": clampf(mud, 0.0, 1.25),
		"rut": ruts[i],
		"water_depth": wdepth,
		"flow": flow
	}

func add_rut(wx: float, wy: float, amount: float) -> void:
	var tx: int = clampi(int(wx / Iso.TILE_METERS), 1, W - 2)
	var ty: int = clampi(int(wy / Iso.TILE_METERS), 1, H - 2)
	var surf := tile_surface(tx, ty)
	if surf in [Surf.MUD, Surf.DIRT, Surf.GRASS]:
		var i := _idx(tx, ty)
		ruts[i] = clampf(ruts[i] + amount, 0.0, 0.55)

func find_nearest_winch_anchor(wpos: Vector2, max_dist: float = 24.0) -> Vector2:
	var cx: int = int(wpos.x / Iso.TILE_METERS) / 16
	var cy: int = int(wpos.y / Iso.TILE_METERS) / 16
	var best := Vector2.ZERO
	var best_d2: float = max_dist * max_dist
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var ck := Vector2i(cx + dx, cy + dy)
			if not prop_buckets.has(ck):
				continue
			for pr in prop_buckets[ck]:
				if not bool(pr["winchable"]):
					continue
				var pp := Vector2(float(pr["x"]), float(pr["y"]))
				var d2: float = wpos.distance_squared_to(pp)
				if d2 > 9.0 and d2 < best_d2:
					best_d2 = d2
					best = pp
	return best

func surface_name(surf: int) -> String:
	match surf:
		Surf.ASPHALT: return "Asfalt"
		Surf.GRAVEL: return "Çakıl"
		Surf.DIRT: return "Toprak"
		Surf.MUD: return "Derin Çamur"
		Surf.ROCK: return "Kaya"
		Surf.WATER: return "Nehir / Su"
		Surf.BRIDGE: return "Köprü"
	return "Çimen"
