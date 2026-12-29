class_name TerrainMap
extends RefCounted
## Tek parca kesintisiz 256x256 izometrik Karacam Vadisi arazi ve deformasyon motoru.
## Sahne gecisi yok: yukseklik, yuzey, camur derinligi, nehir akintisi ve kalici teker izleri tek gridde.

const W: int = 256
const H: int = 256
const TOTAL: int = W * H

enum Surf { GRASS, DIRT, GRAVEL, ASPHALT, MUD, ROCK, WATER, BRIDGE }

var heights: PackedFloat32Array
var surfaces: PackedByteArray
var mud_base: PackedFloat32Array
var ruts: PackedFloat32Array
var water_level: float = 1.65
var props: Array = []          ## {x, y, kind, radius, winchable}
var prop_buckets: Dictionary = {} ## Vector2i(chunk) -> Array[prop]

func _init() -> void:
	heights.resize(TOTAL)
	surfaces.resize(TOTAL)
	mud_base.resize(TOTAL)
	ruts.resize(TOTAL)
	_generate_karacam_vadisi()

func _idx(tx: int, ty: int) -> int:
	return clampi(ty, 0, H - 1) * W + clampi(tx, 0, W - 1)

func _hash2(x: float, y: float) -> float:
	var v: float = sin(x * 127.1 + y * 311.7) * 43758.5453
	return v - floorf(v)

func _noise(x: float, y: float) -> float:
	var ix: float = floorf(x)
	var iy: float = floorf(y)
	var fx: float = x - ix
	var fy: float = y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a: float = _hash2(ix, iy)
	var b: float = _hash2(ix + 1.0, iy)
	var c: float = _hash2(ix, iy + 1.0)
	var d: float = _hash2(ix + 1.0, iy + 1.0)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)

func _fbm(x: float, y: float) -> float:
	return _noise(x, y) * 0.55 + _noise(x * 2.1, y * 2.1) * 0.30 + _noise(x * 4.3, y * 4.3) * 0.15

func _dist_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

func _river_center_x(ty: float) -> float:
	return 128.0 + sin(ty * 0.045) * 9.5 + cos(ty * 0.022) * 5.0

func _generate_karacam_vadisi() -> void:
	# Ana yol segmentleri (karo koordinatlarinda)
	var asphalt_segs := [
		[Vector2(18, 128), Vector2(64, 128)],
		[Vector2(64, 128), Vector2(82, 118)],
		[Vector2(82, 118), Vector2(120, 102)],
		[Vector2(82, 118), Vector2(92, 92)],
		[Vector2(92, 92), Vector2(68, 74)]
	]
	var gravel_segs := [
		[Vector2(68, 74), Vector2(48, 52)],
		[Vector2(48, 52), Vector2(62, 34)],
		[Vector2(134, 102), Vector2(188, 66)],
		[Vector2(188, 66), Vector2(204, 152)],
		[Vector2(204, 152), Vector2(218, 224)],
		[Vector2(138, 166), Vector2(204, 152)]
	]
	var mud_segs := [
		[Vector2(78, 118), Vector2(74, 165)],
		[Vector2(74, 165), Vector2(58, 198)],
		[Vector2(58, 198), Vector2(74, 212)],
		[Vector2(74, 212), Vector2(124, 166)],
		[Vector2(188, 66), Vector2(224, 48)],
		[Vector2(92, 92), Vector2(126, 132)],
		[Vector2(126, 132), Vector2(188, 66)],
		[Vector2(62, 34), Vector2(146, 26)],
		[Vector2(146, 26), Vector2(212, 74)]
	]

	for ty in range(H):
		var rx: float = _river_center_x(float(ty))
		for tx in range(W):
			var p := Vector2(float(tx), float(ty))
			var i := ty * W + tx
			var n: float = _fbm(tx * 0.032, ty * 0.032)

			# Bolgesel rakim (KB tas ocagi ve kuzey tepeler yuksek, GB bataklik alcak)
			var h: float = 2.6 + n * 4.2
			if tx < 105 and ty < 95:
				var qd: float = clampf(1.0 - p.distance_to(Vector2(48, 45)) / 78.0, 0.0, 1.0)
				h += qd * 7.8
			if ty < 60 and tx > 110:
				var pd: float = clampf(1.0 - p.distance_to(Vector2(150, 26)) / 65.0, 0.0, 1.0)
				h += pd * 8.5
			if tx < 115 and ty > 155:
				var sd: float = clampf(1.0 - p.distance_to(Vector2(68, 206)) / 68.0, 0.0, 1.0)
				h = lerpf(h, 1.85, sd * 0.82)
			# Kasaba & Garaj duzlugu
			var town_d: float = p.distance_to(Vector2(78, 118))
			if town_d < 28.0:
				h = lerpf(h, 3.0, clampf(1.0 - town_d / 28.0, 0.0, 1.0) * 0.88)

			# Nehir yatagi oymasi
			var rdist: float = absf(float(tx) - rx)
			var rwid: float = 6.2 + sin(ty * 0.09) * 1.4
			var is_ford: bool = absf(float(ty) - 132.0) < 6.0
			if rdist < rwid + 5.0:
				var k: float = clampf(1.0 - rdist / (rwid + 5.0), 0.0, 1.0)
				var bed: float = 1.28 if is_ford else 0.45
				h = lerpf(h, bed, k * k)

			heights[i] = h
			mud_base[i] = 0.0
			ruts[i] = 0.0

			# Yuzey tipi
			var surf: int = Surf.GRASS
			if h < water_level:
				surf = Surf.WATER
				mud_base[i] = 0.35 if is_ford else 0.65
			elif tx < 100 and ty < 85 and h > 6.5:
				surf = Surf.ROCK
			elif tx < 112 and ty > 162 and (h < 3.15 or p.distance_to(Vector2(68, 206)) < 42.0):
				surf = Surf.MUD
				mud_base[i] = 0.55 + _noise(tx * 0.14, ty * 0.14) * 0.45

			# Yollar
			var min_a: float = 999.0
			for seg in asphalt_segs:
				min_a = minf(min_a, _dist_seg(p, seg[0], seg[1]))
			var min_g: float = 999.0
			for seg in gravel_segs:
				min_g = minf(min_g, _dist_seg(p, seg[0], seg[1]))
			var min_m: float = 999.0
			for seg in mud_segs:
				min_m = minf(min_m, _dist_seg(p, seg[0], seg[1]))

			if min_a < 2.6 and surf != Surf.WATER:
				surf = Surf.ASPHALT
				mud_base[i] = 0.0
			elif min_g < 2.4 and surf != Surf.WATER:
				surf = Surf.GRAVEL
				mud_base[i] = 0.06
			elif min_m < 2.5 and surf != Surf.WATER:
				if tx < 115 and ty > 155:
					surf = Surf.MUD
					mud_base[i] = maxf(mud_base[i], 0.55)
				else:
					surf = Surf.DIRT if _noise(tx * 0.18, ty * 0.18) > 0.38 else Surf.MUD
					mud_base[i] = 0.18 if surf == Surf.DIRT else 0.44

			# Sazlikta derin camur cepleri
			if surf == Surf.DIRT and _noise(tx * 0.11 + 19.0, ty * 0.11) > 0.72:
				surf = Surf.MUD
				mud_base[i] = 0.48

			surfaces[i] = surf

	_scatter_trees_and_rocks()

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
			# Garaj & POI cevresini acik birak
			if Vector2(jx, jy).distance_to(Vector2(78, 118)) < 11.0:
				continue
			var chance: float = 0.42 if (surf == Surf.GRASS and jx > 135.0) else (0.24 if surf == Surf.GRASS else 0.12)
			if surf == Surf.ROCK:
				chance = 0.22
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
	# Kuzey Ahsap Koprusu (126, 102)
	if abs(ty - 102) <= 2 and tx >= 119 and tx <= 135:
		if is_bridge_repaired("infra_north_bridge"):
			return {"surf": Surf.BRIDGE, "h": 2.95, "blocked": false}
		elif abs(tx - 127) <= 3:
			return {"surf": Surf.WATER, "h": 0.4, "blocked": true}
	# Guney Celik Koprusu (132, 166)
	if abs(ty - 166) <= 2 and tx >= 123 and tx <= 140:
		if is_bridge_repaired("infra_south_bridge"):
			return {"surf": Surf.BRIDGE, "h": 2.85, "blocked": false}
		elif abs(tx - 131) <= 3:
			return {"surf": Surf.WATER, "h": 0.4, "blocked": true}
	# Sazlik Kalas Gecidi (74, 212)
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
