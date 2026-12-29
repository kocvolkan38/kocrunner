extends Node
## KocRunner ana sahne denetleyicisi:
## Tek parca WorldStage + Ana Menu + Ayarlar + Garaj + Harita/Gorevler/Kayit + HUD.

var stage: WorldStage
var ui_layer: CanvasLayer
var main_menu: MainMenu
var hud: Hud
var garage: GarageBoard
var map_board: MapAndMissions
var settings: SettingsBoard

func _ready() -> void:
	Loc.setup()
	UiPrefs.setup()

	stage = WorldStage.new()
	add_child(stage)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	hud = Hud.new()
	hud.visible = false
	ui_layer.add_child(hud)
	hud.bind(stage)
	hud.open_garage.connect(_open_garage)
	hud.open_map.connect(func() -> void: _open_board("map"))
	hud.open_missions.connect(func() -> void: _open_board("missions"))
	hud.open_settings.connect(_open_settings)
	hud.open_pause.connect(func() -> void: _open_board("pause"))
	hud.interact_pressed.connect(_do_interact)
	hud.winch_pressed.connect(func() -> void: stage.toggle_winch())

	garage = GarageBoard.new()
	garage.visible = false
	ui_layer.add_child(garage)
	garage.closed.connect(_on_modal_closed)
	garage.vehicle_switched.connect(func() -> void: stage.reset_to_active_vehicle())

	map_board = MapAndMissions.new()
	map_board.visible = false
	ui_layer.add_child(map_board)
	map_board.closed.connect(_on_modal_closed)
	map_board.open_settings.connect(_open_settings)
	map_board.open_garage.connect(_open_garage)
	map_board.vehicle_changed.connect(func() -> void: stage.reset_to_active_vehicle())
	map_board.return_to_menu.connect(_return_to_main_menu)

	settings = SettingsBoard.new()
	settings.visible = false
	ui_layer.add_child(settings)
	settings.closed.connect(_on_modal_closed)

	main_menu = MainMenu.new()
	ui_layer.add_child(main_menu)
	main_menu.start_new_game.connect(_start_new_game)
	main_menu.continue_save.connect(_load_and_play)
	main_menu.open_settings.connect(_open_settings)

func _start_new_game() -> void:
	GameState.new_game_data()
	GameState.in_game = true
	GameState.paused = false
	GameState.save_slot(GameState.AUTOSAVE_SLOT, true)
	stage.reset_to_active_vehicle()
	main_menu.visible = false
	hud.visible = true
	GameState.notify("Karaçam Vadisine hoş geldin! Gözetleme kulelerini aç, köprüleri onar.", "good")

func _load_and_play(slot_id: String) -> void:
	if GameState.load_slot(slot_id):
		stage.reset_to_active_vehicle()
		main_menu.visible = false
		hud.visible = true
		GameState.notify("Kayıt yüklendi (%s)." % GameState.slot_label(slot_id), "good")

func _return_to_main_menu() -> void:
	GameState.in_game = false
	GameState.paused = false
	hud.visible = false
	garage.visible = false
	map_board.visible = false
	settings.visible = false
	main_menu.refresh()
	main_menu.visible = true

func _any_modal_open() -> bool:
	return garage.visible or map_board.visible or settings.visible

func _on_modal_closed() -> void:
	GameState.paused = _any_modal_open()

func _open_garage() -> void:
	if not GameState.in_game:
		return
	map_board.visible = false
	settings.visible = false
	GameState.paused = true
	garage.open()

func _open_board(m: String, extra: Dictionary = {}) -> void:
	if not GameState.in_game:
		return
	garage.visible = false
	settings.visible = false
	GameState.paused = true
	map_board.open_mode(m, extra)

func _open_settings() -> void:
	garage.visible = false
	map_board.visible = false
	if GameState.in_game:
		GameState.paused = true
	settings.open()

func _do_interact() -> void:
	var pr := stage.current_prompt
	if pr.is_empty():
		return
	match str(pr.get("kind", "")):
		"garage":
			_open_garage()
		"fuel":
			var v := GameState.active_vehicle()
			var spec := GameState.active_spec()
			v["fuel"] = float(spec.get("fuel_capacity_l", 70))
			RetroAudio.success()
			GameState.notify("Yakıt deposu tamamen dolduruldu!", "good")
			GameState.save_slot(GameState.AUTOSAVE_SLOT, true)
		"watchtower":
			var wid: String = str(pr["id"])
			if wid not in GameState.s["revealed_watchtowers"]:
				GameState.s["revealed_watchtowers"].append(wid)
				GameState.add_xp(150)
				RetroAudio.success()
				GameState.notify("Gözetleme Kulesi açıldı! Harita sisi dağıldı.", "good")
				GameState.save_slot(GameState.AUTOSAVE_SLOT, true)
				GameState.state_changed.emit()
		"upgrade":
			var uid: String = str(pr["id"])
			if uid not in GameState.s["discovered_upgrades"]:
				GameState.s["discovered_upgrades"].append(uid)
				GameState.s["money"] = int(GameState.s["money"]) + 1500
				GameState.add_xp(200)
				RetroAudio.success()
				GameState.notify("Gizli Yükseltme bulundu! (+1.500 TL & Garajda açıldı)", "good")
				GameState.save_slot(GameState.AUTOSAVE_SLOT, true)
				GameState.state_changed.emit()
		"rescue":
			GameState.grant_rescued_vehicle(str(pr["vehicle_id"]), str(pr["task_id"]), pr["pos"])
		"cargo":
			_open_board("cargo", pr["poi"])
		"deliver":
			if not GameState.deliver_cargo_at(str(pr["id"])):
				GameState.notify("Bu nokta için gerekli kargo kasanda yok! Görevlere [J] bak.", "warn")
				RetroAudio.warn()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and GameState.in_game and not _any_modal_open():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			UiPrefs.cam_zoom = clampf(UiPrefs.cam_zoom + 0.08, 0.65, 1.45)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			UiPrefs.cam_zoom = clampf(UiPrefs.cam_zoom - 0.08, 0.65, 1.45)

	if not GameState.in_game:
		if event.is_action_pressed("pause") and settings.visible:
			settings.visible = false
		return

	if event.is_action_pressed("pause"):
		if _any_modal_open():
			garage.visible = false
			map_board.visible = false
			settings.visible = false
			GameState.paused = false
		else:
			_open_board("pause")
		return

	if _any_modal_open():
		return

	if event.is_action_pressed("open_garage"): _open_garage()
	elif event.is_action_pressed("open_map"): _open_board("map")
	elif event.is_action_pressed("open_missions"): _open_board("missions")
	elif event.is_action_pressed("quick_save"): GameState.save_slot("slot_0")
	elif event.is_action_pressed("interact"): _do_interact()
	elif event.is_action_pressed("winch"): stage.toggle_winch()
	elif event.is_action_pressed("awd_toggle"): hud._toggle_awd()
	elif event.is_action_pressed("difflock_toggle"): hud._toggle_diff()
	elif event.is_action_pressed("gear_up"): stage.phys.shift_gear(1)
	elif event.is_action_pressed("gear_down"): stage.phys.shift_gear(-1)
	elif event.is_action_pressed("horn"): RetroAudio.horn(int(GameState.active_spec().get("axles", 2)) >= 3)
	elif event.is_action_pressed("camera_zoom_in"): UiPrefs.cam_zoom = clampf(UiPrefs.cam_zoom + 0.1, 0.65, 1.45)
	elif event.is_action_pressed("camera_zoom_out"): UiPrefs.cam_zoom = clampf(UiPrefs.cam_zoom - 0.1, 0.65, 1.45)
