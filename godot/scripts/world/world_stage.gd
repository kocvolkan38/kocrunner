class_name WorldStage
extends Node2D
## 60 FPS Tek Parca 2:1 Izometrik Karacam Vadisi Sahnesi:
## - Onceden pismis 16x16 dokulu piksel chunk'lari (4-9 draw_texture/kare!)
## - 10 baslangic araci x 8 gercek izometrik yon sprite'i
## - Katmanli karacam agaclari, "Break the Box" kahraman binalar, yikik/onarilmis kopruler
## - KocValley Daylight (24 saat), FxArt (camur/su/duman/toz/kivilcim), yagmur,
##   dere baliklari (piksel bukme), vadi kuslari (gaga sabitli) ve kamera hissi!

signal interaction_changed(prompt: Dictionary)

const OUTLINE := Color("#23150e")
const TILE_COLORS := {
	TerrainMap.Surf.GRASS: Color("#557a42"),
	TerrainMap.Surf.DIRT: Color("#8c6d4d"),
	TerrainMap.Surf.GRAVEL: Color("#8a8c91"),
	TerrainMap.Surf.ASPHALT: Color("#48464d"),
	TerrainMap.Surf.MUD: Color("#54321e"),
	TerrainMap.Surf.ROCK: Color("#6d7480"),
	TerrainMap.Surf.WATER: Color("#2f7bbd"),
	TerrainMap.Surf.BRIDGE: Color("#a56a3c")
}

var terrain: TerrainMap
var phys: OffroadPhysics
var chunks: ChunkCache
var cam: Camera2D
var touch_throttle: float = 0.0
var touch_steer: float = 0.0
var touch_handbrake: bool = false
var current_prompt: Dictionary = {}

var _veh_tex: Dictionary = {}      ## "veh_id_d0" -> Texture2D
var _env_tex: Dictionary = {}      ## "pine_0", "b_garage", ... -> Texture2D
var _fx_list: Array = []           ## {kind, x, y, z, vx, vy, vz, life, max_life, scale}
var _ruts_decals: Array = []       ## {p0: Vector2, p1: Vector2, col: Color} (lightweight tire tracks!)
var _fish: Array = []              ## Living mountain trout in the river!
var _birds: Array = []             ## Living soaring valley birds!
var _rain: Array = []
var _time: float = 0.0
var _water_warn_cd: float = 0.0
var _shake: float = 0.0
var _prev_gear: String = "A1"
var _last_rut_pos: Vector2 = Vector2(-999, -999)
var _infra_sig: int = -1

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	terrain = TerrainMap.new()
	phys = OffroadPhysics.new()
	chunks = ChunkCache.new()
	_preload_sprites()

	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.5
	add_child(cam)
	cam.make_current()
	phys.sync_from_state(terrain)
	cam.position = Iso.vec3_to_iso(phys.pos)

	# Yagmur, dere alabaliklari ve vadi kuslari
	for _i in range(72):
		_rain.append(Vector2(randf() * 1440.0 - 720.0, randf() * 860.0 - 430.0))
	for i in range(18):
		var ty: float = 35.0 + float(i) * 11.5
		var rx: float = terrain._river_center_x(ty) + randf_range(-2.2, 2.2)
		_fish.append({"x": rx * Iso.TILE_METERS, "y": ty * Iso.TILE_METERS, "phase": randf() * TAU, "speed": randf_range(2.2, 4.0)})
	for i in range(6):
		_birds.append({"x": randf_range(220.0, 1250.0), "y": randf_range(220.0, 1250.0), "ang": randf() * TAU, "phase": randf() * TAU, "spd": randf_range(16.0, 24.0)})

	# Baslangic gorunur chunk'larini hemen pisir (ilk kare sifir bosluk!)
	_prewarm_nearby_chunks()

func _preload_sprites() -> void:
	for v in Catalog.vehicles:
		var vid: String = str(v["id"])
		for d in range(8):
			var key := "%s_d%d" % [vid, d]
			var p := "res://assets/sprites/vehicles/%s.png" % key
			if ResourceLoader.exists(p):
				_veh_tex[key] = load(p)
	for name in [
		"pine_0", "pine_1", "pine_2", "pine_3",
		"swamp_tree_0", "swamp_tree_1",
		"rock_0", "rock_1", "rock_2",
		"log_pile", "stump", "upgrade_crate",
		"b_garage", "b_fuel", "b_sawmill", "b_warehouse", "b_quarry", "b_farm", "b_dam", "b_watchtower",
		"bridge_broken", "bridge_repaired"
	]:
		var p := "res://assets/sprites/env/%s.png" % name
		if ResourceLoader.exists(p):
			_env_tex[name] = load(p)

func _prewarm_nearby_chunks() -> void:
	var c0x: int = clampi(int(floorf((cam.position.x - ChunkCache.ORIGIN_X) / ChunkCache.CHUNK_WORLD_PX)), 0, ChunkCache.GRID_X - 1)
	var c0y: int = clampi(int(floorf((cam.position.y - ChunkCache.ORIGIN_Y) / ChunkCache.CHUNK_WORLD_PX)), 0, ChunkCache.GRID_Y - 1)
	chunks.begin_frame()
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			chunks.get_chunk_tex(c0x + dx, c0y + dy)

func reset_to_active_vehicle() -> void:
	phys.sync_from_state(terrain)
	cam.position = Iso.vec3_to_iso(phys.pos)
	_last_rut_pos = Vector2(phys.pos.x, phys.pos.y)
	_prewarm_nearby_chunks()

func toggle_winch() -> void:
	if phys.winch_active:
		phys.winch_active = false
		phys.winch_pulling = false
		GameState.notify("Vinç bırakıldı.", "info")
		return
	var anchor := terrain.find_nearest_winch_anchor(Vector2(phys.pos.x, phys.pos.y), 26.0)
	if anchor == Vector2.ZERO:
		GameState.notify("Menzilde bağlanacak ağaç veya direk yok.", "warn")
		RetroAudio.warn()
		return
	phys.winch_active = true
	phys.winch_pulling = true
	_shake = maxf(_shake, 3.0)
	_spawn_fx("fx_spark", anchor.x, anchor.y, float(terrain.sample(anchor.x, anchor.y)["z"]) + 1.0, 0.35, 1.8)
	GameState.notify("Vinç ağaca bağlandı! Çekiliyor...", "good")
	RetroAudio.winch_tick()

func _spawn_fx(kind: String, wx: float, wy: float, wz: float, max_life: float, scale: float = 2.0, vel3: Vector3 = Vector3.ZERO) -> void:
	if _fx_list.size() > 64:
		_fx_list.pop_front()
	_fx_list.append({
		"kind": kind, "x": wx, "y": wy, "z": wz,
		"vx": vel3.x, "vy": vel3.y, "vz": vel3.z,
		"life": max_life, "max_life": max_life, "scale": scale
	})

func _physics_process(dt: float) -> void:
	_time += dt
	var target_zoom: float = UiPrefs.cam_zoom
	cam.zoom = cam.zoom.lerp(Vector2(target_zoom, target_zoom), dt * 6.0)

	var cur_inf: int = (GameState.s.get("repaired_infra", []) as Array).size()
	if cur_inf != _infra_sig:
		_infra_sig = cur_inf

	# Canli doga guncellemesi (dere baliklari ve kuslar)
	for f in _fish:
		f["y"] = float(f["y"]) + float(f["speed"]) * dt
		if float(f["y"]) > 240.0 * Iso.TILE_METERS:
			f["y"] = 20.0 * Iso.TILE_METERS
		f["x"] = terrain._river_center_x(float(f["y"]) / Iso.TILE_METERS) * Iso.TILE_METERS + sin(_time * 1.4 + float(f["phase"])) * 8.0
	for b in _birds:
		var ang: float = float(b["ang"]) + sin(_time * 0.4 + float(b["phase"])) * 0.15 * dt
		b["ang"] = ang
		b["x"] = wrapf(float(b["x"]) + cos(ang) * float(b["spd"]) * dt, 80.0, 1450.0)
		b["y"] = wrapf(float(b["y"]) + sin(ang) * float(b["spd"]) * dt, 80.0, 1450.0)

	if not GameState.in_game:
		var gpos := GameState.garage_spawn_pos()
		var orbit := Vector2(cos(_time * 0.15) * 42.0, sin(_time * 0.11) * 30.0)
		cam.position = cam.position.lerp(Iso.world_to_iso(gpos.x + orbit.x, gpos.y + orbit.y, 3.0), dt * 2.2)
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

	# Vites gecis kamera hissi (KocValley juice!)
	var g_now := phys.current_gear_label()
	if g_now != _prev_gear:
		_prev_gear = g_now
		_shake = maxf(_shake, 2.2)
	if phys.wheel_slip > 0.35 and phys.surface_type in [TerrainMap.Surf.MUD, TerrainMap.Surf.ROCK]:
		_shake = maxf(_shake, 1.2)
	_shake = maxf(0.0, _shake - dt * 8.0)

	if phys.water_warning:
		_water_warn_cd -= dt
		if _water_warn_cd <= 0.0:
			_water_warn_cd = 2.8
			GameState.notify("DİKKAT: Derin su! Motor su alabilir (Şnorkel önerilir).", "warn")
			RetroAudio.warn()

	# Kalici hafif camur/toprak teker izi (sifir chunk yeniden pisirme takilmasi!)
	var cur_xy := Vector2(phys.pos.x, phys.pos.y)
	if phys.surface_type in [TerrainMap.Surf.MUD, TerrainMap.Surf.DIRT, TerrainMap.Surf.GRASS] and cur_xy.distance_to(_last_rut_pos) > 1.8:
		var fwd := Vector2(cos(phys.heading), sin(phys.heading))
		var rgt := Vector2(-fwd.y, fwd.x) * 0.95
		var p_now := Iso.vec3_to_iso(phys.pos)
		var p_old := Iso.world_to_iso(_last_rut_pos.x, _last_rut_pos.y, phys.pos.z)
		var r_iso := Iso.world_dir_to_iso_dir(rgt) * 8.0
		var rcol := Color("#3b2214", 0.72) if phys.surface_type == TerrainMap.Surf.MUD else Color("#6e4d32", 0.45)
		for side in [-1.0, 1.0]:
			_ruts_decals.append({"p0": p_old + r_iso * float(side), "p1": p_now + r_iso * float(side), "col": rcol})
		while _ruts_decals.size() > 160:
			_ruts_decals.pop_front()
		_last_rut_pos = cur_xy

	# KocValley FxArt animasyonlu piksel VFX (camur sicramasi, su spreyi, toz, dizel egzoz)
	var back := Vector2(-cos(phys.heading), -sin(phys.heading))
	if phys.wheel_slip > 0.16 and randf() < 0.45:
		if phys.surface_type == TerrainMap.Surf.MUD:
			_spawn_fx("fx_mud", phys.pos.x + back.x * 1.9, phys.pos.y + back.y * 1.9, phys.pos.z + 0.3, 0.42, 2.0, Vector3(back.x * 3.0, back.y * 3.0, 1.8))
		elif phys.surface_type == TerrainMap.Surf.WATER:
			_spawn_fx("fx_water", phys.pos.x + back.x * 1.6, phys.pos.y + back.y * 1.6, phys.pos.z + 0.3, 0.42, 2.2, Vector3(back.x * 2.5, back.y * 2.5, 2.0))
		elif phys.surface_type in [TerrainMap.Surf.DIRT, TerrainMap.Surf.GRAVEL] and phys.speed_kmh > 10.0:
			_spawn_fx("fx_dust", phys.pos.x + back.x * 2.1, phys.pos.y + back.y * 2.1, phys.pos.z + 0.2, 0.55, 1.8, Vector3(back.x * 1.5, back.y * 1.5, 0.9))
	if randf() < (0.09 + (phys.rpm / 5000.0) * 0.18) and float(GameState.active_vehicle().get("fuel", 0.0)) > 0.1:
		_spawn_fx("fx_smoke", phys.pos.x + back.x * 1.0, phys.pos.y + back.y * 1.0, phys.pos.z + 1.8, 0.72, 1.6, Vector3(0.0, 0.0, 1.4))

	for i in range(_fx_list.size() - 1, -1, -1):
		var fx: Dictionary = _fx_list[i]
		fx["life"] = float(fx["life"]) - dt
		if float(fx["life"]) <= 0.0:
			_fx_list.remove_at(i)
			continue
		fx["x"] = float(fx["x"]) + float(fx["vx"]) * dt
		fx["y"] = float(fx["y"]) + float(fx["vy"]) * dt
		fx["z"] = float(fx["z"]) + float(fx["vz"]) * dt

	var look := Iso.world_dir_to_iso_dir(phys.vel) * minf(phys.vel.length() * 4.2, 54.0)
	var shake_v := Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)) if _shake > 0.1 else Vector2.ZERO
	cam.position = Iso.vec3_to_iso(phys.pos) + look + shake_v

	_check_nearby_interactions()
	queue_redraw()

func _check_nearby_interactions() -> void:
	var wp := Vector2(phys.pos.x, phys.pos.y)
	var found: Dictionary = {}

	for wt in Catalog.map1.get("watchtowers", []):
		var wid: String = str(wt["id"])
		if wid in GameState.s.get("revealed_watchtowers", []):
			continue
		var t: Array = wt["tile"]
		if wp.distance_to(Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)) < 18.0:
			found = {"kind": "watchtower", "id": wid, "label": "Gözetleme Kulesini Aç (%s)" % str(wt["name"])}
			break

	if found.is_empty():
		for up in Catalog.map1.get("upgrade_drops", []):
			var uid: String = str(up["id"])
			if uid in GameState.s.get("discovered_upgrades", []):
				continue
			var t: Array = up["tile"]
			if wp.distance_to(Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)) < 15.0:
				found = {"kind": "upgrade", "id": uid, "part": str(up["part"]), "label": "Gizli Yükseltmeyi Al"}
				break

	if found.is_empty():
		for sv in Catalog.map1.get("stranded_vehicles", []):
			var vid: String = str(sv["vehicle_id"])
			if vid in GameState.s.get("rescued_vehicles", []):
				continue
			var t: Array = sv["tile"]
			var p := Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)
			if wp.distance_to(p) < 18.0:
				var vname := str(Catalog.get_vehicle(vid).get("name", vid))
				found = {"kind": "rescue", "vehicle_id": vid, "task_id": str(sv["task_id"]), "pos": p, "label": "Mahsur Aracı Kurtar (%s)" % vname}
				break

	if found.is_empty():
		for inf in Catalog.map1.get("infrastructure_repairs", []):
			var iid: String = str(inf["id"])
			if iid in GameState.s.get("repaired_infra", []):
				continue
			var t: Array = inf["tile"]
			if wp.distance_to(Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)) < 24.0:
				found = {"kind": "deliver", "id": iid, "label": "Malzeme Teslim Et (%s)" % str(inf["name"])}
				break

	if found.is_empty():
		for poi in Catalog.map1.get("pois", []):
			var t: Array = poi["tile"]
			if wp.distance_to(Vector2(float(t[0]) * Iso.TILE_METERS, float(t[1]) * Iso.TILE_METERS)) < 22.0:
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

func _visible_world_rect() -> Rect2:
	var vp := get_viewport_rect().size / maxf(0.55, cam.zoom.x)
	return Rect2(cam.position - vp * 0.5 - Vector2(220, 220), vp + Vector2(440, 440))

func _dir_index_from_heading(h: float) -> int:
	# Maps world heading (-PI..PI) cleanly to 8 pre-rendered iso angles 0..7
	var idx: int = int(roundf(fposmod(h, TAU) / (TAU / 8.0))) % 8
	return idx

func _draw() -> void:
	chunks.begin_frame()
	var minutes: float = float(GameState.s.get("hour", 9.5)) * 60.0
	var is_rain: bool = str(GameState.s.get("weather", "clear")) == "rain"
	var rain_f: float = 1.0 if is_rain else 0.0
	var atmo: Color = Daylight.atmosphere_tint(minutes, rain_f)
	var sun_sh: Dictionary = Daylight.sun_shadow(minutes, rain_f)
	var lamp_f: float = Daylight.lamp_factor(minutes)
	var view_rect := _visible_world_rect()

	# 1. ONCEDEN PISMIS ORGANIK KOCVALLEY ZEMIN CHUNK'LARI (0.0ms pisirme, 4-6 draw_texture!)
	var gx0: int = clampi(int(floorf((view_rect.position.x - ChunkCache.ORIGIN_X) / ChunkCache.CHUNK_WORLD_PX)), 0, ChunkCache.GRID_X - 1)
	var gx1: int = clampi(int(floorf((view_rect.end.x - ChunkCache.ORIGIN_X) / ChunkCache.CHUNK_WORLD_PX)), 0, ChunkCache.GRID_X - 1)
	var gy0: int = clampi(int(floorf((view_rect.position.y - ChunkCache.ORIGIN_Y) / ChunkCache.CHUNK_WORLD_PX)), 0, ChunkCache.GRID_Y - 1)
	var gy1: int = clampi(int(floorf((view_rect.end.y - ChunkCache.ORIGIN_Y) / ChunkCache.CHUNK_WORLD_PX)), 0, ChunkCache.GRID_Y - 1)
	for gy in range(gy0, gy1 + 1):
		for gx in range(gx0, gx1 + 1):
			var ctex := chunks.get_chunk_tex(gx, gy)
			if ctex != null:
				draw_texture_rect(ctex, chunks.chunk_rect(gx, gy), false)

	var cw := Iso.iso_to_world(cam.position.x, cam.position.y)
	var ccx: int = clampi(int(cw.x / Iso.TILE_METERS) / 16, 0, 15)
	var ccy: int = clampi(int(cw.y / Iso.TILE_METERS) / 16, 0, 15)

	# 2. DINAMIK CAMUR TEKER IZLERI & DERE ALABALIKLARI
	for r in _ruts_decals:
		var p0: Vector2 = r["p0"]
		if view_rect.has_point(p0):
			draw_line(p0, r["p1"], r["col"], 5.0)

	var fish_f: int = int(_time * 6.0)
	var fish_tex := FxArt.frame("river_fish", fish_f)
	if fish_tex != null:
		for f in _fish:
			var fp := Iso.world_to_iso(float(f["x"]), float(f["y"]), terrain.water_level)
			if view_rect.has_point(fp):
				var fsz := fish_tex.get_size() * 1.4
				draw_texture_rect(fish_tex, Rect2(fp - fsz * 0.5, fsz), false, Color(1, 1, 1, 0.78))

	# 3. Y-SIRALI NESNELER (Yalnizca ekrandaki agac, bina, kopru, kule, mahsur & oyuncu araci!)
	var draw_list: Array = []
	var player_iso := Iso.vec3_to_iso(phys.pos)

	for cy in range(maxi(0, ccy - 1), mini(16, ccy + 2)):
		for cx in range(maxi(0, ccx - 1), mini(16, ccx + 2)):
			var ck := Vector2i(cx, cy)
			if not terrain.prop_buckets.has(ck):
				continue
			for pr in terrain.prop_buckets[ck]:
				var wx: float = float(pr["x"]); var wy: float = float(pr["y"])
				var sp := Iso.world_to_iso(wx, wy, 3.0)
				if not view_rect.has_point(sp):
					continue
				draw_list.append({"d": Iso.depth_of(wx, wy), "type": "prop", "data": pr})

	for poi in Catalog.map1.get("pois", []):
		var t: Array = poi["tile"]
		var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
		if view_rect.has_point(Iso.world_to_iso(wx, wy, 3.0)):
			draw_list.append({"d": Iso.depth_of(wx, wy, 2.0), "type": "poi", "data": poi})

	for wt in Catalog.map1.get("watchtowers", []):
		var t: Array = wt["tile"]
		var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
		if view_rect.has_point(Iso.world_to_iso(wx, wy, 3.0)):
			draw_list.append({"d": Iso.depth_of(wx, wy, 1.5), "type": "watchtower", "data": wt})

	for inf in Catalog.map1.get("infrastructure_repairs", []):
		var iid: String = str(inf["id"])
		if "bridge" not in iid:
			continue
		var t: Array = inf["tile"]
		var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
		if view_rect.has_point(Iso.world_to_iso(wx, wy, 2.5)):
			draw_list.append({"d": Iso.depth_of(wx, wy, -1.0), "type": "bridge", "data": inf})

	for up in Catalog.map1.get("upgrade_drops", []):
		if str(up["id"]) in GameState.s.get("discovered_upgrades", []):
			continue
		var t: Array = up["tile"]
		var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
		if view_rect.has_point(Iso.world_to_iso(wx, wy, 3.0)):
			draw_list.append({"d": Iso.depth_of(wx, wy), "type": "upgrade", "data": up})

	for sv in Catalog.map1.get("stranded_vehicles", []):
		if str(sv["vehicle_id"]) in GameState.s.get("rescued_vehicles", []):
			continue
		var t: Array = sv["tile"]
		var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
		if view_rect.has_point(Iso.world_to_iso(wx, wy, 3.0)):
			draw_list.append({"d": Iso.depth_of(wx, wy, 1.0), "type": "stranded", "data": sv})

	draw_list.append({"d": Iso.depth_of(phys.pos.x, phys.pos.y, 1.2), "type": "player", "data": null})
	draw_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))

	var sh_col: Color = sun_sh["color"]
	var sh_vec: Vector2 = sun_sh["vec"]
	var player_d: float = Iso.depth_of(phys.pos.x, phys.pos.y, 1.2)

	for item in draw_list:
		var item_d: float = float(item["d"])
		match str(item["type"]):
			"prop": _draw_prop(item["data"], sh_col, sh_vec, player_iso, item_d > player_d)
			"poi": _draw_poi(item["data"], sh_col, player_iso, item_d > player_d)
			"watchtower": _draw_watchtower(item["data"], sh_col, player_iso, item_d > player_d)
			"bridge": _draw_bridge(item["data"])
			"upgrade": _draw_upgrade_drop(item["data"])
			"stranded": _draw_stranded(item["data"], sh_col)
			"player": _draw_active_vehicle(sh_col, lamp_f)

	# 4. VINC CELIK HALATI
	if phys.winch_active:
		var v_iso := Iso.vec3_to_iso(phys.pos) + Vector2(0, -14)
		var asamp := terrain.sample(phys.winch_anchor.x, phys.winch_anchor.y)
		var a_iso := Iso.world_to_iso(phys.winch_anchor.x, phys.winch_anchor.y, float(asamp["z"])) + Vector2(0, -12)
		draw_line(v_iso, a_iso, OUTLINE, 4.5)
		draw_line(v_iso, a_iso, Color("#ffd98a") if phys.winch_pulling else Color("#8d95a1"), 2.0)
		draw_circle(a_iso, 5.0, Color("#f2b83a"))

	# 5. KOCVALLEY FXART ANIMASYONLU PIKSEL VFX
	for fx in _fx_list:
		var prog: float = 1.0 - (float(fx["life"]) / float(fx["max_life"]))
		var tex := FxArt.frame_at(str(fx["kind"]), prog)
		if tex == null:
			continue
		var p_iso := Iso.world_to_iso(float(fx["x"]), float(fx["y"]), float(fx["z"]))
		var sz: Vector2 = tex.get_size() * float(fx["scale"])
		draw_texture_rect(tex, Rect2(p_iso - sz * 0.5, sz), false)

	# 6. CANLI VADI KUSLARI (GAGA SABITLI)
	var b_tex := FxArt.frame("valley_bird", int(_time * 6.0))
	if b_tex != null:
		for b in _birds:
			var bp := Iso.world_to_iso(float(b["x"]), float(b["y"]), 14.0)
			if view_rect.has_point(bp):
				var bsz := b_tex.get_size() * 1.8
				draw_texture_rect(b_tex, Rect2(bp - bsz * 0.5, bsz), false)

	# 7. KOCVALLEY 24 SAAT DAYLIGHT ATMOSFER ORTUSU + YAGMUR
	if atmo.a > 0.01:
		draw_rect(view_rect, atmo)
	if is_rain:
		for r in _rain:
			var rp: Vector2 = cam.position + r + Vector2(fmod(_time * -150.0, 48.0), fmod(_time * 440.0, 48.0))
			draw_line(rp, rp + Vector2(-4.0, 12.0), Color("#c2d2de", 0.52), 1.5)

func _draw_prop(pr: Dictionary, sh_col: Color, sh_vec: Vector2, player_iso: Vector2, in_front: bool) -> void:
	var wx: float = float(pr["x"]); var wy: float = float(pr["y"])
	var wz: float = float(terrain.sample(wx, wy)["z"])
	var base := Iso.world_to_iso(wx, wy, wz)
	var kind: String = str(pr["kind"])
	var idx: int = absi(int(wx * 3.0 + wy * 7.0))
	var key := "pine_%d" % (idx % 4)
	if kind == "rock": key = "rock_%d" % (idx % 3)
	elif kind == "swamp_tree": key = "swamp_tree_%d" % (idx % 2)
	elif kind == "stump": key = "stump"

	var tex: Texture2D = _env_tex.get(key)
	if tex == null:
		return
	var sz := tex.get_size() * 2.0
	# Ruzgarda tam piksel salinim + gunes golgesi
	var sway: float = roundf(sin(_time * 1.3 + wx * 0.08) * 1.5) if "tree" in key or "pine" in key else 0.0
	if sh_col.a > 0.02 and kind != "stump":
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-sz.x * 0.28, 2), base + sh_vec * 0.7 + Vector2(0, -4),
			base + Vector2(sz.x * 0.28, 4), base + Vector2(0, 10)
		]), sh_col)
	# Oyuncu uzun agacin arkasindaysa see-through saydamlik
	var mod := Color.WHITE
	if in_front and ("pine" in key or "tree" in key) and base.distance_to(player_iso) < 76.0:
		mod.a = 0.42
	draw_texture_rect(tex, Rect2(Vector2(base.x - sz.x * 0.5 + sway, base.y - sz.y + 10.0), sz), false, mod)

func _draw_poi(poi: Dictionary, sh_col: Color, player_iso: Vector2, in_front: bool) -> void:
	var t: Array = poi["tile"]
	var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
	var wz := float(terrain.sample(wx, wy)["z"])
	var p := Iso.world_to_iso(wx, wy, wz)
	var ptype := str(poi.get("type", ""))
	var key := "b_warehouse"
	match ptype:
		"garage": key = "b_garage"
		"fuel": key = "b_fuel"
		"sawmill", "logging": key = "b_sawmill"
		"quarry": key = "b_quarry"
		"farm": key = "b_farm"
		"objective": key = "b_dam"
	var tex: Texture2D = _env_tex.get(key)
	if tex != null:
		var sz := tex.get_size() * 2.0
		if sh_col.a > 0.02:
			draw_colored_polygon(PackedVector2Array([p + Vector2(-sz.x * 0.36, 4), p + Vector2(0, -14), p + Vector2(sz.x * 0.36, 4), p + Vector2(0, 22)]), sh_col)
		var mod := Color(1, 1, 1, 0.52) if (in_front and p.distance_to(player_iso) < 110.0) else Color.WHITE
		draw_texture_rect(tex, Rect2(Vector2(p.x - sz.x * 0.5, p.y - sz.y + 34.0), sz), false, mod)
		# Kereste fabrikasinin yanina tomruk yigini dekoru!
		if ptype in ["sawmill", "logging"] and _env_tex.has("log_pile"):
			var lt: Texture2D = _env_tex["log_pile"]
			var lsz := lt.get_size() * 2.0
			draw_texture_rect(lt, Rect2(p + Vector2(68, -16), lsz), false)
		UiKit.draw_text(self, Vector2(p.x - 90.0, p.y - sz.y + 24.0), str(poi["name"]), 14, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 180.0, OUTLINE)

func _draw_watchtower(wt: Dictionary, sh_col: Color, player_iso: Vector2, in_front: bool) -> void:
	var t: Array = wt["tile"]
	var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
	var wz := float(terrain.sample(wx, wy)["z"])
	var p := Iso.world_to_iso(wx, wy, wz)
	var opened: bool = str(wt["id"]) in GameState.s.get("revealed_watchtowers", [])
	var tex: Texture2D = _env_tex.get("b_watchtower")
	if tex != null:
		var sz := tex.get_size() * 2.0
		if sh_col.a > 0.02:
			draw_colored_polygon(PackedVector2Array([p + Vector2(-34, 4), p + Vector2(0, -10), p + Vector2(34, 4), p + Vector2(0, 18)]), sh_col)
		var mod := Color(1, 1, 1, 0.48) if (in_front and p.distance_to(player_iso) < 90.0) else Color.WHITE
		draw_texture_rect(tex, Rect2(Vector2(p.x - sz.x * 0.5, p.y - sz.y + 24.0), sz), false, mod)
		if not opened:
			var pulse: float = 14.0 + sin(_time * 4.0) * 4.0
			draw_arc(Vector2(p.x, p.y - sz.y + 38.0), pulse, 0.0, TAU, 18, Color("#f2b83a", 0.85), 2.5)

func _draw_bridge(inf: Dictionary) -> void:
	var t: Array = inf["tile"]
	var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
	var p := Iso.world_to_iso(wx, wy, terrain.water_level + 0.5)
	var rep := terrain.is_bridge_repaired(str(inf["id"]))
	var tex: Texture2D = _env_tex.get("bridge_repaired" if rep else "bridge_broken")
	if tex != null:
		var sz := tex.get_size() * 2.0
		draw_texture_rect(tex, Rect2(p - sz * 0.5, sz), false)
		if not rep:
			UiKit.draw_text(self, Vector2(p.x - 80, p.y - 44), "YIKIK KÖPRÜ", 13, Color("#f2b83a"), HORIZONTAL_ALIGNMENT_CENTER, 160.0, OUTLINE)

func _draw_upgrade_drop(up: Dictionary) -> void:
	var t: Array = up["tile"]
	var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
	var wz := float(terrain.sample(wx, wy)["z"])
	var p := Iso.world_to_iso(wx, wy, wz)
	var bob: float = sin(_time * 3.8) * 3.0
	var tex: Texture2D = _env_tex.get("upgrade_crate")
	if tex != null:
		var sz := tex.get_size() * 2.0
		draw_arc(p + Vector2(0, -4), 22.0 + bob, 0.0, TAU, 20, Color("#ffd98a", 0.72), 2.0)
		draw_texture_rect(tex, Rect2(Vector2(p.x - sz.x * 0.5, p.y - sz.y + 8.0 + bob), sz), false)

func _draw_stranded(sv: Dictionary, sh_col: Color) -> void:
	var t: Array = sv["tile"]
	var wx := float(t[0]) * Iso.TILE_METERS; var wy := float(t[1]) * Iso.TILE_METERS
	var wz := float(terrain.sample(wx, wy)["z"])
	var p := Iso.world_to_iso(wx, wy, wz)
	var key := "%s_d0" % str(sv["vehicle_id"])
	var tex: Texture2D = _veh_tex.get(key)
	if tex != null:
		var sz := tex.get_size() * 2.0
		if sh_col.a > 0.02:
			draw_colored_polygon(PackedVector2Array([p + Vector2(-sz.x * 0.3, 4), p + Vector2(0, -10), p + Vector2(sz.x * 0.3, 4), p + Vector2(0, 14)]), sh_col)
		draw_texture_rect(tex, Rect2(Vector2(p.x - sz.x * 0.5, p.y - sz.y * 0.68), sz), false, Color(0.82, 0.76, 0.70))
		UiKit.draw_text(self, Vector2(p.x - 65, p.y - sz.y * 0.74), "MAHSUR ARAÇ", 12, Color("#f2b83a"), HORIZONTAL_ALIGNMENT_CENTER, 130.0, OUTLINE)

func _draw_active_vehicle(sh_col: Color, lamp_f: float) -> void:
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	var vid: String = str(v.get("vehicle_id", "scout_dagci_4x4"))
	var d_idx := _dir_index_from_heading(phys.heading)
	var tex: Texture2D = _veh_tex.get("%s_d%d" % [vid, d_idx])
	var base := Iso.vec3_to_iso(phys.pos)
	var lift: float = 5.0 if Catalog.suspension_kind(str(v.get("suspension", ""))) == "raised" else 0.0
	var sink_px: float = phys.mud_sink * 7.0
	var bounce: float = roundf(sin(phys.wheel_spin * 1.6) * clampf(phys.speed_kmh * 0.04, 0.0, 1.4))

	if tex != null:
		var sz := tex.get_size() * 2.0
		# Zemin golgesi
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-sz.x * 0.34, 6), base + Vector2(0, -8),
			base + Vector2(sz.x * 0.34, 6), base + Vector2(0, 18)
		]), Color("#23150e", maxf(0.28, sh_col.a)))
		# Aksam/gece sicak far isik konisi
		if lamp_f > 0.05:
			var f_iso := Iso.world_dir_to_iso_dir(Vector2(cos(phys.heading), sin(phys.heading)))
			var beam := f_iso * 115.0
			var perp := Vector2(-beam.y, beam.x).normalized() * 34.0
			var nose := base + f_iso * (sz.x * 0.28) + Vector2(0, -8)
			draw_colored_polygon(PackedVector2Array([nose, nose + beam - perp, nose + beam + perp]), Color("#ffd98a", 0.24 * lamp_f))
		draw_texture_rect(tex, Rect2(Vector2(base.x - sz.x * 0.5, base.y - sz.y * 0.66 + sink_px - lift + bounce), sz), false)
		# Kasadaki ek kargo gostergesi (yukluyse)
		var cargo: Array = v.get("cargo", [])
		if not cargo.is_empty():
			var cpos := Vector2(base.x - 10, base.y - sz.y * 0.62 - lift)
			draw_rect(Rect2(cpos, Vector2(20, 10)), Color("#c18a52"))
			draw_rect(Rect2(cpos, Vector2(20, 10)), OUTLINE, false, 2.0)
