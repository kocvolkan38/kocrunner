class_name WorldStage
extends Node2D
## Tek parca 2:1 izometrik Karacam Vadisi sahnesi.
## Kamera cevresi canli cizilir; tum arac siniflari, yukseltmeler, camur izleri,
## gozetleme kuleleri, yikik/onarilmis kopruler, 24 saat gunisigi ve yagmur tek sahnede.

signal interaction_changed(prompt: Dictionary)

const OUTLINE := Color("#23150e")
const TILE_COLORS := {
	TerrainMap.Surf.GRASS: Color("#557a42"),
	TerrainMap.Surf.DIRT: Color("#8c6d4d"),
	TerrainMap.Surf.GRAVEL: Color("#9a9284"),
	TerrainMap.Surf.ASPHALT: Color("#48464d"),
	TerrainMap.Surf.MUD: Color("#5a3721"),
	TerrainMap.Surf.ROCK: Color("#6d7480"),
	TerrainMap.Surf.WATER: Color("#2f7bbd"),
	TerrainMap.Surf.BRIDGE: Color("#a56a3c")
}

var terrain: TerrainMap
var phys: OffroadPhysics
var cam: Camera2D
var touch_throttle: float = 0.0
var touch_steer: float = 0.0
var touch_handbrake: bool = false
var current_prompt: Dictionary = {}
var _particles: Array = []        ## {x, y, z, vx, vy, vz, life, max_life, col, size}
var _rain: Array = []
var _time: float = 0.0
var _water_warn_cd: float = 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	terrain = TerrainMap.new()
	phys = OffroadPhysics.new()
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.5
	add_child(cam)
	cam.make_current()
	phys.sync_from_state(terrain)
	cam.position = Iso.vec3_to_iso(phys.pos)
	for _i in range(60):
		_rain.append(Vector2(randf() * 1400.0 - 700.0, randf() * 820.0 - 410.0))

func reset_to_active_vehicle() -> void:
	phys.sync_from_state(terrain)
	cam.position = Iso.vec3_to_iso(phys.pos)

func toggle_winch() -> void:
	if phys.winch_active:
		phys.winch_active = false
		phys.winch_pulling = false
		GameState.notify("Vinç bırakıldı.", "info")
		return
	var anchor := terrain.find_nearest_winch_anchor(Vector2(phys.pos.x, phys.pos.y), 25.0)
	if anchor == Vector2.ZERO:
		GameState.notify("Menzilde bağlanacak ağaç veya direk yok.", "warn")
		RetroAudio.warn()
		return
	phys.winch_active = true
	phys.winch_pulling = true
	GameState.notify("Vinç ağaca bağlandı! Çekiliyor...", "good")
	RetroAudio.winch_tick()

func _physics_process(dt: float) -> void:
	_time += dt
	var target_zoom: float = UiPrefs.cam_zoom
	cam.zoom = cam.zoom.lerp(Vector2(target_zoom, target_zoom), dt * 6.0)

	if not GameState.in_game:
		# Ana menu arkasinda canli izometrik kamera gezisi
		var gpos := GameState.garage_spawn_pos()
		var orbit := Vector2(cos(_time * 0.14) * 35.0, sin(_time * 0.11) * 26.0)
		var iso_p := Iso.world_to_iso(gpos.x + orbit.x, gpos.y + orbit.y, 3.0)
		cam.position = cam.position.lerp(iso_p, dt * 2.0)
		queue_redraw()
		return

	if GameState.paused:
		return

	GameState.tick_world(dt, UiPrefs.day_night_cycle)

	var thr: float = clampf(Input.get_axis("move_down", "move_up") + touch_throttle, -1.0, 1.0)
	var st: float = clampf(Input.get_axis("move_left", "move_right") + touch_steer, -1.0, 1.0)
	var hb: bool = Input.is_action_pressed("handbrake") or touch_handbrake
	if phys.winch_active:
		phys.winch_pulling = Input.is_action_pressed("winch") or thr > 0.1 or phys.winch_pulling

	phys.step(dt, terrain, thr, st, hb, UiPrefs.steer_sens, UiPrefs.realistic_damage)

	if phys.water_warning:
		_water_warn_cd -= dt
		if _water_warn_cd <= 0.0:
			_water_warn_cd = 2.8
			GameState.notify("DİKKAT: Derin su! Motor su alabilir (Şnorkel önerilir).", "warn")
			RetroAudio.warn()

	# Parcaciklar (camur sicramasi & dizel egzoz)
	if phys.wheel_slip > 0.18 and phys.surface_type in [TerrainMap.Surf.MUD, TerrainMap.Surf.DIRT, TerrainMap.Surf.WATER]:
		var col := Color("#5fa4d4") if phys.surface_type == TerrainMap.Surf.WATER else Color("#4a2b1a")
		var back := Vector2(-cos(phys.heading), -sin(phys.heading))
		_particles.append({
			"x": phys.pos.x + back.x * 1.8 + randf_range(-0.7, 0.7),
			"y": phys.pos.y + back.y * 1.8 + randf_range(-0.7, 0.7),
			"z": phys.pos.z + 0.3,
			"vx": back.x * randf_range(2.0, 5.5), "vy": back.y * randf_range(2.0, 5.5), "vz": randf_range(1.6, 3.2),
			"life": 0.45, "max_life": 0.45, "col": col, "size": 3.5
		})
	if randf() < (0.14 + (phys.rpm / 5000.0) * 0.28) and float(GameState.active_vehicle().get("fuel", 0.0)) > 0.1:
		_particles.append({
			"x": phys.pos.x - cos(phys.heading) * 1.2, "y": phys.pos.y - sin(phys.heading) * 1.2, "z": phys.pos.z + 1.5,
			"vx": randf_range(-0.5, 0.5), "vy": randf_range(-0.5, 0.5), "vz": 1.4,
			"life": 0.65, "max_life": 0.65, "col": Color("#8d95a1", 0.65), "size": 4.0
		})
	for i in range(_particles.size() - 1, -1, -1):
		var pt: Dictionary = _particles[i]
		pt["life"] = float(pt["life"]) - dt
		if float(pt["life"]) <= 0.0:
			_particles.remove_at(i)
			continue
		pt["x"] = float(pt["x"]) + float(pt["vx"]) * dt
		pt["y"] = float(pt["y"]) + float(pt["vy"]) * dt
		pt["z"] = float(pt["z"]) + float(pt["vz"]) * dt
		pt["vz"] = float(pt["vz"]) - 4.2 * dt

	# Kamera arac + hiz ileri bakis
	var look := Iso.world_dir_to_iso_dir(phys.vel) * minf(phys.vel.length() * 4.5, 58.0)
	cam.position = Iso.vec3_to_iso(phys.pos) + look

	_check_nearby_interactions()
	queue_redraw()

func _check_nearby_interactions() -> void:
	var wp := Vector2(phys.pos.x, phys.pos.y)
	var found: Dictionary = {}

	# 1. Gozetleme kuleleri
	for wt in Catalog.map1.get("watchtowers", []):
		var wid: String = str(wt["id"])
		if wid in GameState.s.get("revealed_watchtowers", []):
			continue
		var t: Array = wt["tile"]
		var p := Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)
		if wp.distance_to(p) < 16.0:
			found = {"kind": "watchtower", "id": wid, "label": "Gözetleme Kulesini Aç (%s)" % str(wt["name"])}
			break

	# 2. Gizli yukseltmeler
	if found.is_empty():
		for up in Catalog.map1.get("upgrade_drops", []):
			var uid: String = str(up["id"])
			if uid in GameState.s.get("discovered_upgrades", []):
				continue
			var t: Array = up["tile"]
			var p := Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)
			if wp.distance_to(p) < 14.0:
				found = {"kind": "upgrade", "id": uid, "part": str(up["part"]), "label": "Gizli Yükseltmeyi Al"}
				break

	# 3. Mahsur araclar
	if found.is_empty():
		for sv in Catalog.map1.get("stranded_vehicles", []):
			var vid: String = str(sv["vehicle_id"])
			if vid in GameState.s.get("rescued_vehicles", []):
				continue
			var t: Array = sv["tile"]
			var p := Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)
			if wp.distance_to(p) < 16.0:
				var vname := str(Catalog.get_vehicle(vid).get("name", vid))
				found = {"kind": "rescue", "vehicle_id": vid, "task_id": str(sv["task_id"]), "pos": p, "label": "Mahsur Aracı Kurtar (%s)" % vname}
				break

	# 4. Altyapi onarimlari (kopru / heyelan)
	if found.is_empty():
		for inf in Catalog.map1.get("infrastructure_repairs", []):
			var iid: String = str(inf["id"])
			if iid in GameState.s.get("repaired_infra", []):
				continue
			var t: Array = inf["tile"]
			var p := Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)
			if wp.distance_to(p) < 22.0:
				found = {"kind": "deliver", "id": iid, "label": "Malzeme Teslim Et (%s)" % str(inf["name"])}
				break

	# 5. POIs (Garaj, Yakıt, Depo, Kereste, Tas Ocagi, Baraj)
	if found.is_empty():
		for poi in Catalog.map1.get("pois", []):
			var t: Array = poi["tile"]
			var p := Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)
			if wp.distance_to(p) < 20.0:
				var ptype: String = str(poi.get("type", ""))
				if ptype == "garage":
					found = {"kind": "garage", "id": str(poi["id"]), "label": "Garaja Gir (Yükseltme & Filo)"}
				elif ptype == "fuel":
					found = {"kind": "fuel", "id": str(poi["id"]), "label": "Yakıt Doldur (Ücretsiz İstasyon)"}
				elif ptype == "objective":
					found = {"kind": "deliver", "id": str(poi["id"]), "label": "Kargo Teslim Et (%s)" % str(poi["name"])}
				elif poi.has("cargo"):
					found = {"kind": "cargo", "id": str(poi["id"]), "poi": poi, "label": "Kargo Yükle / Teslim (%s)" % str(poi["name"])}
				break

	if found.get("id", "") != current_prompt.get("id", "") or found.get("kind", "") != current_prompt.get("kind", ""):
		current_prompt = found
		interaction_changed.emit(current_prompt)

func _daylight_tint() -> Color:
	var h: float = float(GameState.s.get("hour", 10.0))
	if h >= 7.0 and h <= 17.0:
		return Color.WHITE
	if h > 17.0 and h < 20.0:
		var t: float = (h - 17.0) / 3.0
		return Color.WHITE.lerp(Color(0.95, 0.72, 0.56), t)
	if h >= 20.0 or h < 5.0:
		return Color(0.42, 0.46, 0.64)
	var t2: float = (h - 5.0) / 2.0
	return Color(0.42, 0.46, 0.64).lerp(Color.WHITE, t2)

func _draw() -> void:
	var tint := _daylight_tint()
	var center_w := Iso.iso_to_world(cam.position.x, cam.position.y)
	var ctx: int = clampi(int(center_w.x / Iso.TILE_METERS), 0, TerrainMap.W - 1)
	var cty: int = clampi(int(center_w.y / Iso.TILE_METERS), 0, TerrainMap.H - 1)
	var span: int = int(ceilf(24.0 / maxf(0.55, cam.zoom.x)))

	var x0: int = maxi(1, ctx - span)
	var x1: int = mini(TerrainMap.W - 2, ctx + span)
	var y0: int = maxi(1, cty - span)
	var y1: int = mini(TerrainMap.H - 2, cty + span)

	# 1. Izometrik 2.5D arazi karolari
	for ty in range(y0, y1 + 1):
		for tx in range(x0, x1 + 1):
			var surf := terrain.tile_surface(tx, ty)
			var h00 := terrain.tile_height(tx, ty)
			var h10 := terrain.tile_height(tx + 1, ty)
			var h11 := terrain.tile_height(tx + 1, ty + 1)
			var h01 := terrain.tile_height(tx, ty + 1)
			var draw_h := h00
			if surf == TerrainMap.Surf.WATER:
				h00 = terrain.water_level; h10 = terrain.water_level; h11 = terrain.water_level; h01 = terrain.water_level

			var p0 := Iso.grid_to_iso(float(tx), float(ty), h00)
			var p1 := Iso.grid_to_iso(float(tx + 1), float(ty), h10)
			var p2 := Iso.grid_to_iso(float(tx + 1), float(ty + 1), h11)
			var p3 := Iso.grid_to_iso(float(tx), float(ty + 1), h01)

			var base_col: Color = TILE_COLORS.get(surf, Color("#557a42"))
			# Sol ust gunes isigi golgelemesi
			var shade: float = clampf(1.0 + (h00 - h11) * 0.11, 0.72, 1.24)
			var col := Color(base_col.r * shade, base_col.g * shade, base_col.b * shade) * tint
			var rut_v: float = terrain.ruts[ty * TerrainMap.W + tx]
			if rut_v > 0.03:
				col = col.lerp(Color("#361f12") * tint, clampf(rut_v * 1.6, 0.0, 0.78))
			if surf == TerrainMap.Surf.WATER:
				var wave: float = sin(_time * 2.5 + float(tx + ty) * 0.6) * 0.05
				col = col.lightened(maxf(0.0, wave))

			# Yuksek yamac etegi (cliff skirt)
			if draw_h > 3.6 and (h00 - h11) > 0.55:
				var drop := Vector2(0, 14.0)
				draw_colored_polygon(PackedVector2Array([p3, p2, p2 + drop, p3 + drop]), Color("#4f5259") * tint)
				draw_colored_polygon(PackedVector2Array([p2, p1, p1 + drop, p2 + drop]), Color("#3c3e45") * tint)

			draw_colored_polygon(PackedVector2Array([p0, p1, p2, p3]), col)
			if surf == TerrainMap.Surf.ASPHALT and (tx + ty) % 2 == 0:
				draw_line((p0 + p3) * 0.5, (p1 + p2) * 0.5, Color("#f5d138", 0.55) * tint, 1.5)
			elif surf == TerrainMap.Surf.BRIDGE:
				draw_polyline(PackedVector2Array([p0, p1, p2, p3, p0]), OUTLINE * tint, 1.2)
			elif rut_v > 0.06:
				draw_line((p0 + p3) * 0.5, (p1 + p2) * 0.5, Color("#2b180e", 0.75) * tint, 3.0)

	# 2. Y-Sirali Nesneler (Agaclar, Binalar, Kuleler, Mahsur Araclar, Oyuncu Araci)
	var draw_list: Array = []

	# Agac & Kaya prop'lari (yalnizca gorunen chunk'lar)
	var cx0: int = x0 / 16
	var cx1: int = x1 / 16
	var cy0: int = y0 / 16
	var cy1: int = y1 / 16
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			var ck := Vector2i(cx, cy)
			if not terrain.prop_buckets.has(ck):
				continue
			for pr in terrain.prop_buckets[ck]:
				var px: float = float(pr["x"]); var py: float = float(pr["y"])
				if absf(px - center_w.x) > float(span) * Iso.TILE_METERS or absf(py - center_w.y) > float(span) * Iso.TILE_METERS:
					continue
				draw_list.append({"d": Iso.depth_of(px, py), "type": "prop", "data": pr})

	# Binalar / POIs
	for poi in Catalog.map1.get("pois", []):
		var t: Array = poi["tile"]
		var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
		if absf(wx - center_w.x) < float(span + 6) * Iso.TILE_METERS and absf(wy - center_w.y) < float(span + 6) * Iso.TILE_METERS:
			draw_list.append({"d": Iso.depth_of(wx, wy, 2.0), "type": "poi", "data": poi})

	# Gozetleme kuleleri
	for wt in Catalog.map1.get("watchtowers", []):
		var t: Array = wt["tile"]
		var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
		if absf(wx - center_w.x) < float(span + 4) * Iso.TILE_METERS and absf(wy - center_w.y) < float(span + 4) * Iso.TILE_METERS:
			draw_list.append({"d": Iso.depth_of(wx, wy, 1.5), "type": "watchtower", "data": wt})

	# Gizli yukseltme isaretleri
	for up in Catalog.map1.get("upgrade_drops", []):
		if str(up["id"]) in GameState.s.get("discovered_upgrades", []):
			continue
		var t: Array = up["tile"]
		var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
		if absf(wx - center_w.x) < float(span + 2) * Iso.TILE_METERS and absf(wy - center_w.y) < float(span + 2) * Iso.TILE_METERS:
			draw_list.append({"d": Iso.depth_of(wx, wy), "type": "upgrade", "data": up})

	# Mahsur araclar + filodaki parkli araclar
	for sv in Catalog.map1.get("stranded_vehicles", []):
		if str(sv["vehicle_id"]) in GameState.s.get("rescued_vehicles", []):
			continue
		var t: Array = sv["tile"]
		var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
		if absf(wx - center_w.x) < float(span + 2) * Iso.TILE_METERS and absf(wy - center_w.y) < float(span + 2) * Iso.TILE_METERS:
			draw_list.append({"d": Iso.depth_of(wx, wy, 1.0), "type": "stranded", "data": sv})

	# Aktif oyuncu araci
	draw_list.append({"d": Iso.depth_of(phys.pos.x, phys.pos.y, 1.2), "type": "player", "data": GameState.active_vehicle()})

	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))

	for item in draw_list:
		match str(item["type"]):
			"prop": _draw_prop(item["data"], tint)
			"poi": _draw_poi(item["data"], tint)
			"watchtower": _draw_watchtower(item["data"], tint)
			"upgrade": _draw_upgrade_drop(item["data"], tint)
			"stranded": _draw_stranded(item["data"], tint)
			"player": _draw_active_vehicle(tint)

	# 3. Vinc celik halati
	if phys.winch_active:
		var v_iso := Iso.vec3_to_iso(phys.pos) + Vector2(0, -10)
		var asamp := terrain.sample(phys.winch_anchor.x, phys.winch_anchor.y)
		var a_iso := Iso.world_to_iso(phys.winch_anchor.x, phys.winch_anchor.y, float(asamp["z"])) + Vector2(0, -10)
		draw_line(v_iso, a_iso, OUTLINE, 4.0)
		draw_line(v_iso, a_iso, Color("#d9bf8d") if phys.winch_pulling else Color("#8d95a1"), 2.0)
		draw_circle(a_iso, 4.5, Color("#f2b83a"))

	# 4. Parcaciklar
	for pt in _particles:
		var p_iso := Iso.world_to_iso(float(pt["x"]), float(pt["y"]), float(pt["z"]))
		var c: Color = pt["col"]
		c.a *= clampf(float(pt["life"]) / float(pt["max_life"]), 0.0, 1.0)
		var sz: float = float(pt["size"])
		draw_rect(Rect2(p_iso - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), c)

	# 5. Yagmur
	if str(GameState.s.get("weather", "clear")) == "rain":
		for r in _rain:
			var rp: Vector2 = cam.position + r + Vector2(fmod(_time * -140.0, 40.0), fmod(_time * 420.0, 40.0))
			draw_line(rp, rp + Vector2(-4.0, 12.0), Color("#c2d2de", 0.48), 1.5)

func _draw_prop(pr: Dictionary, tint: Color) -> void:
	var wx: float = float(pr["x"]); var wy: float = float(pr["y"])
	var wz: float = float(terrain.sample(wx, wy)["z"])
	var base := Iso.world_to_iso(wx, wy, wz)
	var kind: String = str(pr["kind"])
	if kind == "rock":
		draw_colored_polygon(PackedVector2Array([base + Vector2(-12, 2), base + Vector2(-6, -9), base + Vector2(7, -7), base + Vector2(12, 3), base + Vector2(0, 6)]), Color("#6d7480") * tint)
		draw_polyline(PackedVector2Array([base + Vector2(-12, 2), base + Vector2(-6, -9), base + Vector2(7, -7), base + Vector2(12, 3), base + Vector2(0, 6), base + Vector2(-12, 2)]), OUTLINE, 1.5)
	elif kind == "stump":
		draw_rect(Rect2(base + Vector2(-5, -6), Vector2(10, 8)), Color("#7a4a2b") * tint)
		draw_rect(Rect2(base + Vector2(-5, -6), Vector2(10, 8)), OUTLINE, false, 1.5)
	else:
		# KocValley katmanli karacam agaci (#23150e dis cizgili)
		var sway: float = roundf(sin(_time * 1.4 + wx * 0.1) * 1.2)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-10, 3), base + Vector2(0, -2), base + Vector2(11, 3), base + Vector2(0, 8)]), Color("#23150e", 0.25))
		draw_rect(Rect2(base + Vector2(-3, -12), Vector2(6, 13)), Color("#5a351e") * tint)
		var c_dk := (Color("#243b24") if kind == "pine" else Color("#3b4d2a")) * tint
		var c_md := (Color("#33522f") if kind == "pine" else Color("#4f6134")) * tint
		var c_lt := (Color("#486e3b") if kind == "pine" else Color("#6b7d42")) * tint
		for tier in [[0.0, 16.0, -10.0, c_dk], [0.5, 13.0, -21.0, c_md], [1.0, 9.0, -31.0, c_lt]]:
			var sw: float = sway * float(tier[0])
			var w: float = float(tier[1]); var y: float = float(tier[2])
			var tri := PackedVector2Array([base + Vector2(sw, y - 16.0), base + Vector2(sw + w, y + 4.0), base + Vector2(sw - w, y + 4.0)])
			draw_colored_polygon(tri, tier[3])
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), OUTLINE, 1.5)

func _draw_poi(poi: Dictionary, tint: Color) -> void:
	var t: Array = poi["tile"]
	var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
	var wz := float(terrain.sample(wx, wy)["z"])
	var p := Iso.world_to_iso(wx, wy, wz)
	var ptype := str(poi.get("type", ""))
	var roof_col := Color("#c43c30") if ptype in ["garage", "farm"] else (Color("#e0a435") if ptype == "fuel" else Color("#4c617e"))
	# Izometrik bina kutusu
	var bw := 42.0; var bh := 22.0; var wall_h := 28.0
	var top := p + Vector2(0, -wall_h - bh)
	var rgt := p + Vector2(bw, -wall_h)
	var bot := p + Vector2(0, -wall_h + bh)
	var lft := p + Vector2(-bw, -wall_h)
	# Sol duvar (acik), sag duvar (golge)
	draw_colored_polygon(PackedVector2Array([lft, bot, bot + Vector2(0, wall_h), lft + Vector2(0, wall_h)]), Color("#d9bf8d") * tint)
	draw_colored_polygon(PackedVector2Array([bot, rgt, rgt + Vector2(0, wall_h), bot + Vector2(0, wall_h)]), Color("#b59a6d") * tint)
	# Kiremit cati
	draw_colored_polygon(PackedVector2Array([top, rgt, bot, lft]), roof_col * tint)
	draw_polyline(PackedVector2Array([top, rgt, rgt + Vector2(0, wall_h), bot + Vector2(0, wall_h), lft + Vector2(0, wall_h), lft, top]), OUTLINE, 2.0)
	draw_polyline(PackedVector2Array([lft, bot, rgt]), OUTLINE, 1.5)
	# Garaj / pencere sicak isigi
	draw_rect(Rect2(p + Vector2(-18, -16), Vector2(14, 14)), Color("#ffd98a") if float(GameState.s.get("hour", 10.0)) > 18.0 or float(GameState.s.get("hour", 10.0)) < 6.0 else Color("#3a3a46"))
	# Ust etiket
	UiKit.draw_text(self, p + Vector2(-70, -wall_h - bh - 12), str(poi["name"]), 14, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 140.0, OUTLINE)

func _draw_watchtower(wt: Dictionary, tint: Color) -> void:
	var t: Array = wt["tile"]
	var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
	var wz := float(terrain.sample(wx, wy)["z"])
	var p := Iso.world_to_iso(wx, wy, wz)
	var opened: bool = str(wt["id"]) in GameState.s.get("revealed_watchtowers", [])
	# Ahsap kule ayaklari & gozetleme kabini
	draw_line(p + Vector2(-14, 4), p + Vector2(-8, -42), Color("#7a4a2b") * tint, 4.0)
	draw_line(p + Vector2(14, 4), p + Vector2(8, -42), Color("#7a4a2b") * tint, 4.0)
	draw_line(p + Vector2(-12, -16), p + Vector2(12, -26), Color("#5a351e") * tint, 2.5)
	draw_line(p + Vector2(12, -16), p + Vector2(-12, -26), Color("#5a351e") * tint, 2.5)
	draw_rect(Rect2(p + Vector2(-14, -58), Vector2(28, 18)), Color("#a56a3c") * tint)
	draw_rect(Rect2(p + Vector2(-14, -58), Vector2(28, 18)), OUTLINE, false, 2.0)
	draw_colored_polygon(PackedVector2Array([p + Vector2(0, -70), p + Vector2(18, -56), p + Vector2(-18, -56)]), (Color("#58c46a") if opened else Color("#f2b83a")) * tint)
	if not opened:
		var pulse: float = 12.0 + sin(_time * 4.0) * 3.0
		draw_arc(p + Vector2(0, -64), pulse, 0.0, TAU, 16, Color("#f2b83a", 0.75), 2.0)

func _draw_upgrade_drop(up: Dictionary, _tint: Color) -> void:
	var t: Array = up["tile"]
	var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
	var wz := float(terrain.sample(wx, wy)["z"])
	var p := Iso.world_to_iso(wx, wy, wz)
	var bob: float = sin(_time * 4.0) * 3.0
	draw_rect(Rect2(p + Vector2(-10, -14 + bob), Vector2(20, 14)), Color("#f2b83a"))
	draw_rect(Rect2(p + Vector2(-10, -14 + bob), Vector2(20, 14)), OUTLINE, false, 2.0)
	draw_arc(p + Vector2(0, -4), 16.0 + bob, 0.0, TAU, 18, Color("#ffd98a", 0.7), 2.0)

func _draw_stranded(sv: Dictionary, tint: Color) -> void:
	var t: Array = sv["tile"]
	var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
	var wz := float(terrain.sample(wx, wy)["z"])
	var spec := Catalog.get_vehicle(str(sv["vehicle_id"]))
	_draw_iso_truck(Iso.world_to_iso(wx, wy, wz), 0.4, spec, Color(str(spec.get("default_color", "#8d95a1"))).darkened(0.25) * tint, false, 0.0, [], false, 0.0)
	var p := Iso.world_to_iso(wx, wy, wz)
	UiKit.draw_text(self, p + Vector2(-60, -42), "MAHSUR ARAÇ", 12, Color("#f2b83a"), HORIZONTAL_ALIGNMENT_CENTER, 120.0, OUTLINE)

func _draw_active_vehicle(tint: Color) -> void:
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	var base := Iso.vec3_to_iso(phys.pos)
	var lift: float = 4.5 if Catalog.suspension_kind(str(v.get("suspension", ""))) == "raised" else 0.0
	var sink_px: float = phys.mud_sink * 8.0
	var p_col := Color(str(v.get("paint", spec.get("default_color", "#c43c30")))) * tint
	var night_lights: bool = float(GameState.s.get("hour", 10.0)) >= 18.5 or float(GameState.s.get("hour", 10.0)) <= 6.0
	_draw_iso_truck(base + Vector2(0, sink_px - lift), phys.heading, spec, p_col, night_lights, lift, v.get("cargo", []), bool(v.get("snorkel", false)), phys.roll)

func _draw_iso_truck(center: Vector2, heading: float, spec: Dictionary, paint: Color, headlights: bool, lift_px: float, cargo: Array, snorkel: bool, roll_ang: float) -> void:
	var cls: String = str(spec.get("class", "scout"))
	var axles: int = int(spec.get("axles", 2))
	var half_l: float = 2.0 if cls == "scout" else (2.4 if cls == "minivan" else (2.8 if cls in ["pickup", "panelvan"] else (3.6 if axles == 3 else 4.3)))
	var half_w: float = 1.05 if cls in ["scout", "minivan"] else (1.2 if cls in ["pickup", "panelvan"] else 1.45)
	var body_h: float = 14.0 if cls == "scout" else (16.0 if cls in ["minivan", "panelvan"] else (13.0 if cls == "pickup" else 20.0))

	var fwd_w := Vector2(cos(heading), sin(heading))
	var rgt_w := Vector2(-fwd_w.y, fwd_w.x)
	var f_iso := Iso.world_dir_to_iso_dir(fwd_w) * (half_l * 7.2)
	var r_iso := Iso.world_dir_to_iso_dir(rgt_w) * (half_w * 7.2)

	# 1. Zemin golgesi
	var sh_off := Vector2(0, 6.0 + lift_px * 0.7)
	var sh_poly := PackedVector2Array([
		center + sh_off + f_iso * 1.05 - r_iso * 1.05,
		center + sh_off + f_iso * 1.05 + r_iso * 1.05,
		center + sh_off - f_iso * 1.05 + r_iso * 1.05,
		center + sh_off - f_iso * 1.05 - r_iso * 1.05
	])
	draw_colored_polygon(sh_poly, Color("#23150e", 0.30))

	# 2. Tekerlekler (2, 3 veya 4 aks!)
	var axle_t: Array = [-0.68, 0.68] if axles == 2 else ([-0.74, -0.15, 0.72] if axles == 3 else [-0.80, -0.32, 0.25, 0.78])
	var wheel_r: float = 5.2 if cls in ["scout", "minivan"] else (6.0 if cls in ["pickup", "panelvan"] else 7.6)
	for at in axle_t:
		for side in [-1.0, 1.0]:
			var wp: Vector2 = center + f_iso * float(at) + r_iso * float(side) * 0.96 + Vector2(0, 4.0)
			draw_circle(wp, wheel_r + 1.2, OUTLINE)
			draw_circle(wp, wheel_r, Color("#1d1e24"))
			draw_circle(wp, wheel_r * 0.45, Color("#8d95a1"))

	# 3. Govde (alt sasi + kabin / kasa)
	var tilt := Vector2(roll_ang * 5.0, 0.0)
	var b0 := center + f_iso - r_iso + tilt
	var b1 := center + f_iso + r_iso + tilt
	var b2 := center - f_iso + r_iso + tilt
	var b3 := center - f_iso - r_iso + tilt
	var up_v := Vector2(0, -body_h * 0.55)
	var top_v := Vector2(0, -body_h)

	# Alt sasi duvarlari
	draw_colored_polygon(PackedVector2Array([b3, b2, b2 + up_v, b3 + up_v]), paint.darkened(0.28))
	draw_colored_polygon(PackedVector2Array([b2, b1, b1 + up_v, b2 + up_v]), paint.darkened(0.16))
	draw_colored_polygon(PackedVector2Array([b0, b1, b1 + up_v, b0 + up_v]), paint.darkened(0.08))
	draw_colored_polygon(PackedVector2Array([b3, b0, b0 + up_v, b3 + up_v]), paint)
	draw_colored_polygon(PackedVector2Array([b0 + up_v, b1 + up_v, b2 + up_v, b3 + up_v]), paint.lightened(0.12))
	draw_polyline(PackedVector2Array([b0 + up_v, b1 + up_v, b2 + up_v, b3 + up_v, b0 + up_v]), OUTLINE, 1.8)

	# Kabin ustu (Sinifa gore farkli siluet!)
	var cab_front: float = 0.72 if cls in ["panelvan", "minivan"] or axles == 3 else 0.35
	var cab_back: float = -0.82 if cls in ["scout", "panelvan", "minivan"] else -0.18
	var c0 := center + f_iso * cab_front - r_iso * 0.86 + up_v + tilt
	var c1 := center + f_iso * cab_front + r_iso * 0.86 + up_v + tilt
	var c2 := center + f_iso * cab_back + r_iso * 0.86 + up_v + tilt
	var c3 := center + f_iso * cab_back - r_iso * 0.86 + up_v + tilt
	var cab_h := top_v - up_v
	var roof_col := Color("#efe8d8") if str(spec.get("id", "")) in ["scout_bozkurt_suv", "panelvan_yolcu_4x4"] else paint.lightened(0.18)
	# Cam rengi
	var glass := Color("#4c617e")
	draw_colored_polygon(PackedVector2Array([c0, c1, c1 + cab_h, c0 + cab_h]), glass)
	draw_colored_polygon(PackedVector2Array([c1, c2, c2 + cab_h, c1 + cab_h]), glass if cls in ["minivan", "scout"] else paint.darkened(0.12))
	draw_colored_polygon(PackedVector2Array([c3, c0, c0 + cab_h, c3 + cab_h]), glass if cls in ["minivan", "scout"] else paint.darkened(0.06))
	draw_colored_polygon(PackedVector2Array([c0 + cab_h, c1 + cab_h, c2 + cab_h, c3 + cab_h]), roof_col)
	draw_polyline(PackedVector2Array([c0 + cab_h, c1 + cab_h, c2 + cab_h, c3 + cab_h, c0 + cab_h]), OUTLINE, 1.8)

	# Snorkel
	if snorkel:
		var sn := c0 + Vector2(0, 2)
		draw_line(sn, sn + cab_h - Vector2(0, 4), Color("#26262f"), 3.0)

	# Kasadaki kargo kutulari / tomruklar
	if not cargo.is_empty():
		var k_pos := center - f_iso * 0.45 + up_v + Vector2(0, -5)
		var kc := Color("#7a4a2b") if "log" in str(cargo[0]) or "plank" in str(cargo[0]) else Color("#8d95a1")
		draw_rect(Rect2(k_pos - Vector2(11, 7), Vector2(22, 12)), kc)
		draw_rect(Rect2(k_pos - Vector2(11, 7), Vector2(22, 12)), OUTLINE, false, 1.8)

	# Farlar (gece sicak isik konisi)
	var fl := center + f_iso * 1.02 - r_iso * 0.62 + up_v * 0.45
	var fr := center + f_iso * 1.02 + r_iso * 0.62 + up_v * 0.45
	draw_circle(fl, 2.4, Color("#ffd98a"))
	draw_circle(fr, 2.4, Color("#ffd98a"))
	if headlights:
		var beam := f_iso.normalized() * 88.0
		var perp := Vector2(-beam.y, beam.x).normalized() * 24.0
		draw_colored_polygon(PackedVector2Array([fl, fl + beam - perp, fr + beam + perp, fr]), Color("#ffd98a", 0.22))
