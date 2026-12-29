class_name CornerMinimap
extends Control
## KocValley tarzi pusulali, gercek zemin pisirmeli, sisli kose mini haritasi.
## Tiklayinca Tam Bolge Haritasini acar.

signal clicked

const MAP_PX: int = 160
const BORDER: int = 8

var terrain: TerrainMap
var phys: OffroadPhysics
var _tex: ImageTexture

func _ready() -> void:
	custom_minimum_size = Vector2(MAP_PX + BORDER * 2, MAP_PX + BORDER * 2)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func bind(t: TerrainMap, p: OffroadPhysics) -> void:
	terrain = t
	phys = p
	_bake_terrain()

func _bake_terrain() -> void:
	if terrain == null:
		return
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for py in range(128):
		for px in range(128):
			var tx: int = px * 2
			var ty: int = py * 2
			var surf := terrain.tile_surface(tx, ty)
			var col: Color = WorldStage.TILE_COLORS.get(surf, Color("#557a42"))
			if surf == TerrainMap.Surf.WATER:
				col = Color("#2f7bbd")
			im.set_pixel(px, py, col)
	_tex = ImageTexture.create_from_image(im)
	queue_redraw()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		RetroAudio.click()
		clicked.emit()

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _to_mini(wx: float, wy: float) -> Vector2:
	var nx: float = clampf(wx / (float(TerrainMap.W) * Iso.TILE_METERS), 0.0, 1.0)
	var ny: float = clampf(wy / (float(TerrainMap.H) * Iso.TILE_METERS), 0.0, 1.0)
	return Vector2(BORDER + nx * MAP_PX, BORDER + ny * MAP_PX)

func _is_revealed(tx: float, ty: float) -> bool:
	# Garaj & kasaba cevresi her zaman acik
	if Vector2(tx, ty).distance_to(Vector2(78.0, 118.0)) < 48.0:
		return true
	var opened: Array = GameState.s.get("revealed_watchtowers", [])
	for wt in Catalog.map1.get("watchtowers", []):
		if str(wt["id"]) in opened:
			var t: Array = wt["tile"]
			if Vector2(tx, ty).distance_to(Vector2(float(t[0]), float(t[1]))) < float(wt.get("reveal_radius", 50)):
				return true
	return false

func _draw() -> void:
	# Ahsap cerceve (KocValley UiKit)
	draw_style_box(UiKit.box("hud"), Rect2(Vector2.ZERO, size))
	var r := Rect2(BORDER, BORDER, MAP_PX, MAP_PX)
	if _tex != null:
		draw_texture_rect(_tex, r, false)
	else:
		draw_rect(r, Color("#486e3b"))

	# Sis (kesfedilmemis kareler)
	var step := 16
	for gy in range(0, MAP_PX, step):
		for gx in range(0, MAP_PX, step):
			var tx: float = (float(gx + step * 0.5) / MAP_PX) * float(TerrainMap.W)
			var ty: float = (float(gy + step * 0.5) / MAP_PX) * float(TerrainMap.H)
			if not _is_revealed(tx, ty):
				draw_rect(Rect2(BORDER + gx, BORDER + gy, step, step), Color("#2b231b", 0.62))

	# POI & Kule pinleri
	for poi in Catalog.map1.get("pois", []):
		var t: Array = poi["tile"]
		var pt := _to_mini(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)
		var c := Color("#f2b83a") if str(poi.get("type", "")) == "garage" else (Color("#58c46a") if str(poi.get("type", "")) == "fuel" else Color("#efe8d8"))
		draw_rect(Rect2(pt - Vector2(3, 3), Vector2(6, 6)), Color("#23150e"))
		draw_rect(Rect2(pt - Vector2(2, 2), Vector2(4, 4)), c)

	for wt in Catalog.map1.get("watchtowers", []):
		var t: Array = wt["tile"]
		var pt := _to_mini(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)
		var opened: bool = str(wt["id"]) in GameState.s.get("revealed_watchtowers", [])
		draw_circle(pt, 3.0, Color("#58c46a") if opened else Color("#ff9a3c"))

	# Oyuncu araci yonlu oku
	if phys != null:
		var pp := _to_mini(phys.pos.x, phys.pos.y)
		var d := Vector2(cos(phys.heading), sin(phys.heading))
		var perp := Vector2(-d.y, d.x)
		var tri := PackedVector2Array([pp + d * 6.5, pp - d * 4.5 + perp * 4.5, pp - d * 4.5 - perp * 4.5])
		draw_colored_polygon(tri, Color("#e0463a"))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("#fff3d6"), 1.2)

	# Sag ustte pusula harfi (K)
	var cp := Vector2(size.x - 18, 18)
	draw_circle(cp, 9.0, Color("#23150e", 0.78))
	UiKit.draw_text(self, cp + Vector2(-4, 4), "K", 12, Color("#f2b83a"))
	draw_rect(r, Color("#23150e"), false, 2.0)
