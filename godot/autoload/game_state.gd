extends Node
## Oyun durumu, filo, yukselme, gorev ilerlemesi ve coklu slot kayit/yukleme sistemi.

signal state_changed
signal toast_requested(text: String, kind: String)

const SAVE_DIR := "user://saves"
const AUTOSAVE_SLOT := "autosave"
const MANUAL_SLOTS := ["slot_0", "slot_1", "slot_2"]

var in_game: bool = false
var paused: bool = false
var s: Dictionary = {}
var _autosave_timer: float = 0.0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	new_game_data()

func new_game_data() -> void:
	var garage_tile: Array = Catalog.map1.get("pois", [{}])[0].get("tile", [78, 118])
	var gx: float = float(garage_tile[0]) * Iso.TILE_METERS
	var gy: float = float(garage_tile[1]) * Iso.TILE_METERS

	var starter := _make_vehicle_instance("scout_dagci_4x4", Vector2(gx + 10.0, gy + 8.0), 0.3)
	s = {
		"version": 1,
		"map_id": "01_karacam_vadisi",
		"money": 12500,
		"xp": 0,
		"level": 1,
		"day": 1,
		"hour": 9.5,
		"weather": "clear",
		"total_km": 0.0,
		"active_vehicle_uid": starter["uid"],
		"fleet": {starter["uid"]: starter},
		"revealed_watchtowers": [],
		"repaired_infra": [],
		"discovered_upgrades": [],
		"rescued_vehicles": [],
		"completed_contracts": [],
		"completed_tasks": [],
		"contract_progress": {},
		"tracked_mission": "c_connect_valley",
		"timestamp": ""
	}
	state_changed.emit()

func _make_vehicle_instance(veh_id: String, wpos: Vector2, heading: float = 0.0) -> Dictionary:
	var spec := Catalog.get_vehicle(veh_id)
	var defs: Dictionary = spec.get("default_parts", {})
	var tire_str: String = str(defs.get("tires", "tire_31_at"))
	var tire_parts := tire_str.split("_")
	var tire_size: int = int(tire_parts[1]) if tire_parts.size() >= 3 else 32
	var tire_code: String = tire_parts[2] if tire_parts.size() >= 3 else "at"
	var tire_type := "all_terrain"
	match tire_code:
		"hw": tire_type = "highway"
		"at": tire_type = "all_terrain"
		"off": tire_type = "offroad"
		"mud": tire_type = "mud"
		"hm": tire_type = "heavy_mud"
	return {
		"uid": "%s_%d" % [veh_id, randi() % 90000 + 10000],
		"vehicle_id": veh_id,
		"x": wpos.x,
		"y": wpos.y,
		"heading": heading,
		"fuel": float(spec.get("fuel_capacity_l", 70)),
		"damage": 0.0,
		"engine": str(defs.get("engine", "eng_s_17")),
		"gearbox": str(defs.get("gearbox", "gbx_scout_bal")),
		"suspension": str(defs.get("suspension", "susp_scout_std")),
		"tire_type": tire_type,
		"tire_size": tire_size,
		"snorkel": false,
		"awd_installed": str(spec.get("awd_mode", "switchable")) != "upgrade_required",
		"difflock_installed": str(spec.get("difflock_mode", "switchable")) != "upgrade_required",
		"awd_on": str(spec.get("awd_mode", "")) == "always_on",
		"difflock_on": str(spec.get("difflock_mode", "")) == "always_on",
		"paint": str(spec.get("default_color", "#c43c30")),
		"cargo": []
	}

func active_vehicle() -> Dictionary:
	var uid: String = str(s.get("active_vehicle_uid", ""))
	var fleet: Dictionary = s.get("fleet", {})
	if fleet.has(uid):
		return fleet[uid]
	for k in fleet:
		s["active_vehicle_uid"] = k
		return fleet[k]
	return {}

func active_spec() -> Dictionary:
	var v := active_vehicle()
	return Catalog.get_vehicle(str(v.get("vehicle_id", "scout_dagci_4x4")))

func notify(text: String, kind: String = "info") -> void:
	toast_requested.emit(text, kind)

func add_xp(amount: int) -> void:
	s["xp"] = int(s.get("xp", 0)) + amount
	var new_lvl: int = 1 + int(s["xp"]) / 450
	if new_lvl > int(s.get("level", 1)):
		s["level"] = new_lvl
		notify("Seviye %d oldun! Yeni kamyon ve lastikler açıldı." % new_lvl, "good")
		RetroAudio.success()

func buy_vehicle(veh_id: String) -> bool:
	var spec := Catalog.get_vehicle(veh_id)
	var price: int = int(spec.get("price", 15000))
	if int(s.get("money", 0)) < price:
		notify("Yetersiz bakiye!", "bad")
		RetroAudio.warn()
		return false
	s["money"] = int(s["money"]) - price
	var g_pos := garage_spawn_pos()
	var inst := _make_vehicle_instance(veh_id, g_pos, 0.35)
	s["fleet"][inst["uid"]] = inst
	s["active_vehicle_uid"] = inst["uid"]
	notify("%s garaja teslim edildi!" % str(spec["name"]), "good")
	RetroAudio.success()
	save_slot(AUTOSAVE_SLOT, true)
	state_changed.emit()
	return true

func grant_rescued_vehicle(veh_id: String, task_id: String, wpos: Vector2) -> void:
	var rescued: Array = s.get("rescued_vehicles", [])
	if veh_id in rescued:
		return
	rescued.append(veh_id)
	s["rescued_vehicles"] = rescued
	var inst := _make_vehicle_instance(veh_id, wpos, 0.0)
	s["fleet"][inst["uid"]] = inst
	var completed: Array = s.get("completed_tasks", [])
	if task_id not in completed:
		completed.append(task_id)
		s["completed_tasks"] = completed
		for t in Catalog.tasks:
			if str(t["id"]) == task_id:
				s["money"] = int(s["money"]) + int(t["reward_money"])
				add_xp(int(t["reward_xp"]))
	var spec := Catalog.get_vehicle(veh_id)
	notify("%s kurtarıldı ve filona katıldı!" % str(spec["name"]), "good")
	RetroAudio.success()
	save_slot(AUTOSAVE_SLOT, true)
	state_changed.emit()

func garage_spawn_pos() -> Vector2:
	for poi in Catalog.map1.get("pois", []):
		if str(poi.get("type", "")) == "garage":
			var t: Array = poi.get("tile", [78, 118])
			return Vector2(float(t[0]) * Iso.TILE_METERS + 10.0, float(t[1]) * Iso.TILE_METERS + 8.0)
	return Vector2(480.0, 716.0)

func recover_active_to_garage() -> void:
	var v := active_vehicle()
	var spec := active_spec()
	if v.is_empty():
		return
	var g := garage_spawn_pos()
	v["x"] = g.x
	v["y"] = g.y
	v["heading"] = 0.35
	v["fuel"] = float(spec.get("fuel_capacity_l", 70))
	v["damage"] = 0.0
	v["cargo"] = []
	notify("Araç Ana Garaja çekildi, tamir edildi ve yakıtı doldu.", "info")
	save_slot(AUTOSAVE_SLOT, true)
	state_changed.emit()

func deliver_cargo_at(target_poi_id: String) -> bool:
	var v := active_vehicle()
	var cargo: Array = v.get("cargo", [])
	if cargo.is_empty():
		return false
	var prog: Dictionary = s.get("contract_progress", {})
	var delivered_any := false
	for c in Catalog.contracts:
		var cid: String = str(c["id"])
		if cid in s.get("completed_contracts", []):
			continue
		if str(c.get("target_poi", "")) != target_poi_id:
			continue
		var needs: Dictionary = c.get("needs", {})
		var cprog: Dictionary = prog.get(cid, {})
		for item_id in needs:
			var want: int = int(needs[item_id])
			var have: int = int(cprog.get(item_id, 0))
			while have < want and item_id in cargo:
				cargo.erase(item_id)
				have += 1
				delivered_any = true
			cprog[item_id] = have
		prog[cid] = cprog
		# Tamamlandi mi kontrol et
		var all_done := true
		for item_id in needs:
			if int(cprog.get(item_id, 0)) < int(needs[item_id]):
				all_done = false
				break
		if all_done:
			s["completed_contracts"].append(cid)
			s["money"] = int(s["money"]) + int(c["reward_money"])
			add_xp(int(c["reward_xp"]))
			var infra_id: String = str(c.get("infra_id", ""))
			if infra_id != "" and infra_id not in s["repaired_infra"]:
				s["repaired_infra"].append(infra_id)
			notify("Sözleşme tamamlandı: %s (+%d TL)" % [str(c["title"]), int(c["reward_money"])], "good")
			RetroAudio.success()
			_pick_next_tracked_mission()
	v["cargo"] = cargo
	s["contract_progress"] = prog
	if delivered_any:
		save_slot(AUTOSAVE_SLOT, true)
		state_changed.emit()
	return delivered_any

func _pick_next_tracked_mission() -> void:
	for c in Catalog.contracts:
		if str(c["id"]) not in s.get("completed_contracts", []):
			s["tracked_mission"] = str(c["id"])
			return
	s["tracked_mission"] = ""

func tick_world(delta: float, day_cycle: bool) -> void:
	if not in_game or paused:
		return
	if day_cycle:
		s["hour"] = float(s.get("hour", 9.5)) + delta * 0.045
		if float(s["hour"]) >= 24.0:
			s["hour"] = float(s["hour"]) - 24.0
			s["day"] = int(s.get("day", 1)) + 1
			var weathers := ["clear", "clear", "rain", "fog"]
			s["weather"] = weathers[int(s["day"]) % weathers.size()]
	_autosave_timer += delta
	if _autosave_timer >= 90.0:
		_autosave_timer = 0.0
		save_slot(AUTOSAVE_SLOT, true)

# --- Kayit / Yukleme Sistemi ---------------------------------------------------
func slot_path(slot_id: String) -> String:
	return "%s/%s.json" % [SAVE_DIR, slot_id]

func has_any_save() -> bool:
	for sl in [AUTOSAVE_SLOT] + MANUAL_SLOTS:
		if FileAccess.file_exists(slot_path(sl)):
			return true
	return false

func latest_slot() -> String:
	var best_slot := ""
	var best_time := -1
	for sl in [AUTOSAVE_SLOT] + MANUAL_SLOTS:
		var p := slot_path(sl)
		if FileAccess.file_exists(p):
			var mt: int = int(FileAccess.get_modified_time(p))
			if mt > best_time:
				best_time = mt
				best_slot = sl
	return best_slot

func save_slot(slot_id: String, silent: bool = false) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var dt := Time.get_datetime_dict_from_system()
	s["timestamp"] = "%02d.%02d.%04d %02d:%02d" % [dt["day"], dt["month"], dt["year"], dt["hour"], dt["minute"]]
	var f := FileAccess.open(slot_path(slot_id), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(s, "\t"))
	f.close()
	if not silent:
		notify("Oyun kaydedildi (%s)" % slot_label(slot_id), "good")
		RetroAudio.click()
	return true

func load_slot(slot_id: String) -> bool:
	var p := slot_path(slot_id)
	if not FileAccess.file_exists(p):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (parsed is Dictionary) or not parsed.has("fleet"):
		return false
	s = parsed
	in_game = true
	paused = false
	state_changed.emit()
	return true

func delete_slot(slot_id: String) -> void:
	var p := slot_path(slot_id)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)

func slot_summary(slot_id: String) -> Dictionary:
	var p := slot_path(slot_id)
	if not FileAccess.file_exists(p):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (parsed is Dictionary):
		return {}
	var uid: String = str(parsed.get("active_vehicle_uid", ""))
	var fl: Dictionary = parsed.get("fleet", {})
	var vname := "Dağcı 4x4"
	if fl.has(uid):
		vname = str(Catalog.get_vehicle(str(fl[uid].get("vehicle_id", ""))).get("name", vname))
	return {
		"slot": slot_id,
		"label": slot_label(slot_id),
		"money": int(parsed.get("money", 0)),
		"level": int(parsed.get("level", 1)),
		"day": int(parsed.get("day", 1)),
		"vehicle": vname,
		"fleet_count": fl.size(),
		"contracts": (parsed.get("completed_contracts", []) as Array).size(),
		"watchtowers": (parsed.get("revealed_watchtowers", []) as Array).size(),
		"km": float(parsed.get("total_km", 0.0)),
		"timestamp": str(parsed.get("timestamp", ""))
	}

static func slot_label(slot_id: String) -> String:
	match slot_id:
		AUTOSAVE_SLOT: return "Otomatik Kayıt"
		"slot_0": return "Kayıt 1"
		"slot_1": return "Kayıt 2"
		"slot_2": return "Kayıt 3"
	return slot_id
