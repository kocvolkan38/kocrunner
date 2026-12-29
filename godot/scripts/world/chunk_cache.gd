class_name ChunkCache
extends RefCounted
## 60 FPS Web/Android icin 16x16 karoluk onceden pismis 2:1 izometrik piksel zemin chunk onbellegi.
## Kare basina binlerce poligon yerine tum gorunen haritayi yalnizca 4-9 draw_texture ile cizer!

const CHUNK_TILES: int = 16
const TILE_W: int = 32         ## 1x sanat pikseli (ekranda 2x = 64x32)
const TILE_H: int = 16
const HALF_W: int = 16
const HALF_H: int = 8
const Z_ART_PX: float = 7.0    ## 1 metre yukseklik = 7 sanat pikseli (= 14 dunya pikseli @ 2x)
const PAD_TOP: int = 104       ## yuksek dag tepeleri icin ust bosluk
const PAD_BOT: int = 24
const IMG_W: int = CHUNK_TILES * TILE_W + 4
const IMG_H: int = CHUNK_TILES * TILE_H + PAD_TOP + PAD_BOT
const MAX_CACHED: int = 28

const SURF_NAMES := {
	TerrainMap.Surf.GRASS: "grass",
	TerrainMap.Surf.DIRT: "dirt",
	TerrainMap.Surf.GRAVEL: "gravel",
	TerrainMap.Surf.ASPHALT: "asphalt",
	TerrainMap.Surf.MUD: "mud",
	TerrainMap.Surf.ROCK: "rock",
	TerrainMap.Surf.WATER: "water",
	TerrainMap.Surf.BRIDGE: "bridge",
}

var _tile_imgs: Dictionary = {}   ## surf_enum -> Array[Image] (4 variants, 32x16 RGBA8)
var _chunks: Dictionary = {}      ## Vector2i(cx, cy) -> {tex: ImageTexture, world_origin: Vector2, last_used: int}
var _tick: int = 0
var _baked_this_frame: int = 0

func _init() -> void:
	_load_tile_images()

func _load_tile_images() -> void:
	for surf_id in SURF_NAMES:
		var sname: String = str(SURF_NAMES[surf_id])
		var arr: Array = []
		for v in range(4):
			var path := "res://assets/sprites/tiles/tile_%s_%d.png" % [sname, v]
			if ResourceLoader.exists(path):
				var tex: Texture2D = load(path)
				if tex != null:
					var im := tex.get_image()
					if im.get_format() != Image.FORMAT_RGBA8:
						im.convert(Image.FORMAT_RGBA8)
					arr.append(im)
		_tile_imgs[surf_id] = arr

func begin_frame() -> void:
	_tick += 1
	_baked_this_frame = 0

func invalidate_all() -> void:
	_chunks.clear()

func invalidate_chunk(ck: Vector2i) -> void:
	_chunks.erase(ck)

func get_chunk(terrain: TerrainMap, cx: int, cy: int, max_bake_per_frame: int = 2) -> Dictionary:
	var ck := Vector2i(cx, cy)
	if _chunks.has(ck):
		var entry: Dictionary = _chunks[ck]
		entry["last_used"] = _tick
		return entry
	if _baked_this_frame >= max_bake_per_frame:
		return {}
	_baked_this_frame += 1
	var baked := _bake_chunk(terrain, cx, cy)
	_chunks[ck] = baked
	_evict_if_needed()
	return baked

func _evict_if_needed() -> void:
	if _chunks.size() <= MAX_CACHED:
		return
	var oldest_k := Vector2i(-999, -999)
	var oldest_t: int = 2147483647
	for k in _chunks:
		var lu: int = int(_chunks[k]["last_used"])
		if lu < oldest_t:
			oldest_t = lu
			oldest_k = k
	if oldest_k.x != -999:
		_chunks.erase(oldest_k)

func _bake_chunk(terrain: TerrainMap, cx: int, cy: int) -> Dictionary:
	var img := Image.create(IMG_W, IMG_H, false, Image.FORMAT_RGBA8)
	var base_tx: int = cx * CHUNK_TILES
	var base_ty: int = cy * CHUNK_TILES
	var origin_x: int = CHUNK_TILES * HALF_W + 2
	var origin_y: int = PAD_TOP
	var cliff_l := Color("#5b544c")
	var cliff_r := Color("#3e3a38")
	var cliff_rock_l := Color("#6d7480")
	var cliff_rock_r := Color("#4f545e")
	var out_col := Color("#23150e")

	for ly in range(CHUNK_TILES):
		var ty: int = base_ty + ly
		if ty < 0 or ty >= TerrainMap.H:
			continue
		for lx in range(CHUNK_TILES):
			var tx: int = base_tx + lx
			if tx < 0 or tx >= TerrainMap.W:
				continue
			var surf: int = terrain.tile_surface(tx, ty)
			var h: float = terrain.tile_height(tx, ty)
			if surf == TerrainMap.Surf.WATER:
				h = terrain.water_level

			var px: int = origin_x + (lx - ly) * HALF_W - HALF_W
			var py: int = origin_y + (lx + ly) * HALF_H - int(roundf(h * Z_ART_PX))

			# Yuksek yamac etegi (kademeli kaya/toprak duvari — concept_world_iso hissi!)
			var h_s: float = terrain.tile_height(tx, mini(TerrainMap.H - 1, ty + 1))
			var h_e: float = terrain.tile_height(mini(TerrainMap.W - 1, tx + 1), ty)
			var drop_l: int = maxi(0, int(roundf((h - h_s) * Z_ART_PX)))
			var drop_r: int = maxi(0, int(roundf((h - h_e) * Z_ART_PX)))
			if drop_l > 1 or drop_r > 1:
				var max_d: int = mini(26, maxi(drop_l, drop_r) + 3)
				var is_rock := (surf == TerrainMap.Surf.ROCK or h > 5.5)
				var cl: Color = cliff_rock_l if is_rock else cliff_l
				var cr: Color = cliff_rock_r if is_rock else cliff_r
				for step in range(1, max_d + 1):
					var y_row := py + HALF_H + step
					if y_row < 0 or y_row >= IMG_H:
						continue
					for dx in range(1, HALF_W):
						var xl := px + dx
						var xr := px + TILE_W - 1 - dx
						var y_sl := py + HALF_H + int(dx * 0.5) + step
						if y_sl >= 0 and y_sl < IMG_H:
							if xl >= 0 and xl < IMG_W:
								img.set_pixel(xl, y_sl, out_col if step == max_d else cl)
							if xr >= 0 and xr < IMG_W:
								img.set_pixel(xr, y_sl, out_col if step == max_d else cr)

			var arr: Array = _tile_imgs.get(surf, [])
			if arr.is_empty():
				continue
			var variant: int = (tx * 7 + ty * 13) & 3
			var tile_im: Image = arr[variant]
			img.blit_rect_mask(tile_im, tile_im, Rect2i(0, 0, TILE_W, TILE_H), Vector2i(px, py))

	var tex := ImageTexture.create_from_image(img)
	# Chunk (0,0) dunya izometrik kosesi (ekran 2x olcekte)
	var top_iso := Iso.grid_to_iso(float(base_tx), float(base_ty), 0.0)
	var world_origin := Vector2(top_iso.x - float(origin_x) * 2.0, top_iso.y - float(origin_y) * 2.0)
	return {
		"tex": tex,
		"world_origin": world_origin,
		"draw_size": Vector2(float(IMG_W) * 2.0, float(IMG_H) * 2.0),
		"last_used": _tick
	}
