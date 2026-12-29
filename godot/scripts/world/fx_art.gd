class_name FxArt
extends RefCounted
## KocValley + KocRunner 1x->2x piksel sanat animasyonlu VFX ve canli doga sprite yukleyicisi.

const GROUPS := {
	"fx_smoke": ["res://assets/sprites/fx/fx_smoke_%d.png", 6],
	"fx_dust": ["res://assets/sprites/fx/fx_dust_%d.png", 6],
	"fx_spark": ["res://assets/sprites/fx/fx_spark_%d.png", 5],
	"fx_backfire": ["res://assets/sprites/fx/fx_backfire_%d.png", 5],
	"fx_mud": ["res://assets/sprites/fx/fx_mud_%d.png", 5],
	"fx_water": ["res://assets/sprites/fx/fx_water_%d.png", 5],
	"river_fish": ["res://assets/sprites/fx/river_fish_%d.png", 4],
	"valley_bird": ["res://assets/sprites/fx/valley_bird_%d.png", 4],
}

static var _cache: Dictionary = {}

static func _load_group(id: String) -> Array:
	if _cache.has(id):
		return _cache[id]
	var arr: Array = []
	if GROUPS.has(id):
		var tpl: String = str(GROUPS[id][0])
		var n: int = int(GROUPS[id][1])
		for i in range(n):
			var p := tpl % i
			if ResourceLoader.exists(p):
				arr.append(load(p))
	_cache[id] = arr
	return arr

static func frame(id: String, idx: int) -> Texture2D:
	var arr := _load_group(id)
	if arr.is_empty():
		return null
	var n: int = arr.size()
	return arr[((idx % n) + n) % n]

static func frame_at(id: String, progress: float) -> Texture2D:
	var arr := _load_group(id)
	if arr.is_empty():
		return null
	var i: int = clampi(int(floorf(clampf(progress, 0.0, 0.999) * float(arr.size()))), 0, arr.size() - 1)
	return arr[i]
