class_name ChunkCache
extends RefCounted
## 0.0ms calisma zamani pisirmeli, onceden uretilmis organik KocValley 2:1 izometrik zemin chunk akisi!
## Tum 256x256 harita 16x8 adet 512x512 sanat-pikseli PNG chunk olarak paketlidir (ekranda 2x = 1024x1024).
## Kamera cevresi yalnizca 4-6 draw_texture_rect ile 60 FPS cizilir!

const GRID_X: int = 16
const GRID_Y: int = 8
const CHUNK_ART_PX: int = 512
const CHUNK_WORLD_PX: float = 1024.0   ## 2x nearest scale
const ORIGIN_X: float = -8192.0        ## -4096 art px * 2
const ORIGIN_Y: float = 0.0
const MAX_CACHED: int = 24

var _cache: Dictionary = {}   ## Vector2i(cx, cy) -> {tex: Texture2D, last_used: int}
var _tick: int = 0

func begin_frame() -> void:
	_tick += 1

func chunk_rect(cx: int, cy: int) -> Rect2:
	return Rect2(ORIGIN_X + float(cx) * CHUNK_WORLD_PX, ORIGIN_Y + float(cy) * CHUNK_WORLD_PX, CHUNK_WORLD_PX, CHUNK_WORLD_PX)

func get_chunk_tex(cx: int, cy: int) -> Texture2D:
	if cx < 0 or cx >= GRID_X or cy < 0 or cy >= GRID_Y:
		return null
	var ck := Vector2i(cx, cy)
	if _cache.has(ck):
		_cache[ck]["last_used"] = _tick
		return _cache[ck]["tex"]
	var path := "res://assets/sprites/chunks/c_%d_%d.png" % [cx, cy]
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	_cache[ck] = {"tex": tex, "last_used": _tick}
	_evict()
	return tex

func _evict() -> void:
	if _cache.size() <= MAX_CACHED:
		return
	var oldest_k := Vector2i(-1, -1)
	var oldest_t: int = 2147483647
	for k in _cache:
		var lu: int = int(_cache[k]["last_used"])
		if lu < oldest_t:
			oldest_t = lu
			oldest_k = k
	if oldest_k.x >= 0:
		_cache.erase(oldest_k)
