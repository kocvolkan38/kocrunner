class_name Hud
extends Control
## KocValley mirasli dinamik Offroad HUD:
## Sol ust bolge & gorev, sag ust kose mini haritasi & kisayollar,
## sol alt kompakt devir/hiz/yakit/zemin gostergesi, sag alt vites/AWD/Diff-Lock/Vinc konsolu,
## orta alt etkilesim balonu, toast bildirimleri ve Android dokunmatik dugmeleri.

signal open_garage
signal open_map
signal open_missions
signal open_settings
signal open_pause
signal interact_pressed
signal winch_pressed

var stage: WorldStage
var _top_left: PanelContainer
var _top_right: VBoxContainer
var _minimap: CornerMinimap
var _lbl_mission: Label
var _lbl_cargo: Label
var _lbl_status: Label
var _prompt_btn: Button
var _gauge_box: Control
var _gear_btns: Dictionary = {}
var _btn_awd: Button
var _btn_diff: Button
var _btn_winch: Button
var _toast_box: VBoxContainer
var _touch_root: Control
var _drive_fade: float = 1.0
var _drive_timer: float = 0.0
var _last_gears_sig: String = ""
var _gear_row: HBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	_build()
	GameState.toast_requested.connect(_show_toast)
	GameState.state_changed.connect(_refresh_static)

func bind(st: WorldStage) -> void:
	stage = st
	_minimap.bind(st.terrain, st.phys)
	st.interaction_changed.connect(_on_prompt_changed)
	_refresh_static()

func _build() -> void:
	# SOL UST: Bolge + Aktif Gorev + Kargo
	_top_left = UiKit.panel("hud", [12, 8])
	_top_left.position = Vector2(14, 14)
	_top_left.custom_minimum_size = Vector2(300, 0)
	add_child(_top_left)
	var tlv := UiKit.col(4)
	_top_left.add_child(tlv)
	tlv.add_child(UiKit.label("KARAÇAM VADİSİ", UiKit.F, Color("#f2b83a")))
	_lbl_mission = UiKit.label("Görev: Vadiyi Yeniden Bağla", 14, UiKit.CREAM)
	tlv.add_child(_lbl_mission)
	_lbl_cargo = UiKit.label("Kargo: Boş (0 slot)", 13, UiKit.CREAM)
	tlv.add_child(_lbl_cargo)

	# SAG UST: Durum + Kisayol Dugmeleri + Pusulali Mini Harita
	_top_right = UiKit.col(6)
	_top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_top_right.offset_left = -290
	_top_right.offset_right = -14
	_top_right.offset_top = 14
	add_child(_top_right)

	var stat_p := UiKit.panel("hud", [10, 6])
	_top_right.add_child(stat_p)
	_lbl_status = UiKit.label("12.500 TL • Sv.1 • 09:30", 14, UiKit.CREAM)
	_lbl_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stat_p.add_child(_lbl_status)

	var qrow := UiKit.row(4)
	qrow.alignment = BoxContainer.ALIGNMENT_END
	_top_right.add_child(qrow)
	for qb in [["Garaj", "gold", func(): open_garage.emit()], ["Harita", "cream", func(): open_map.emit()], ["Görev", "cream", func(): open_missions.emit()], ["Menü", "wood", func(): open_pause.emit()]]:
		var b := UiKit.button(qb[0], qb[1], qb[2])
		b.custom_minimum_size = Vector2(58, 34)
		qrow.add_child(b)

	var mm_wrap := UiKit.row(0)
	mm_wrap.alignment = BoxContainer.ALIGNMENT_END
	_top_right.add_child(mm_wrap)
	_minimap = CornerMinimap.new()
	_minimap.clicked.connect(func() -> void: open_map.emit())
	mm_wrap.add_child(_minimap)

	# SOL ALT: Kompakt Offroad Gosterge Paneli (Elle cizilen devir + hiz + yakit + zemin)
	_gauge_box = Control.new()
	_gauge_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_gauge_box.offset_left = 14
	_gauge_box.offset_top = -142
	_gauge_box.offset_right = 294
	_gauge_box.offset_bottom = -14
	_gauge_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gauge_box.draw.connect(_draw_gauges)
	add_child(_gauge_box)

	# SAG ALT: Aktarma & Vinc Konsolu (Vites + AWD + Diff-Lock + Vinc)
	var drv_p := UiKit.panel("hud", [10, 8])
	drv_p.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	drv_p.offset_left = -356
	drv_p.offset_right = -14
	drv_p.offset_top = -126
	drv_p.offset_bottom = -14
	add_child(drv_p)
	var dv := UiKit.col(6)
	drv_p.add_child(dv)

	_gear_row = UiKit.row(4)
	_gear_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_child(_gear_row)

	var sys_row := UiKit.row(6)
	sys_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dv.add_child(sys_row)

	_btn_awd = UiKit.button("AWD [Q]", "cream", func() -> void: _toggle_awd())
	_btn_diff = UiKit.button("KİLİT [Z]", "cream", func() -> void: _toggle_diff())
	_btn_winch = UiKit.button("VİNÇ [F]", "gold", func() -> void: winch_pressed.emit())
	sys_row.add_child(_btn_awd)
	sys_row.add_child(_btn_diff)
	sys_row.add_child(_btn_winch)

	# ORTA ALT: Etkilesim Balonu
	_prompt_btn = UiKit.button("[E] Etkileşim", "green", func() -> void: interact_pressed.emit())
	_prompt_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_btn.offset_left = -190
	_prompt_btn.offset_right = 190
	_prompt_btn.offset_top = -72
	_prompt_btn.offset_bottom = -22
	_prompt_btn.visible = false
	add_child(_prompt_btn)

	# TOAST BILDIRIMLERI
	_toast_box = UiKit.col(6)
	_toast_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_box.offset_left = -220
	_toast_box.offset_right = 220
	_toast_box.offset_top = 18
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)

	# DOKUNMATIK KONTROLLER (Android / dokunmatik mod)
	_build_touch_controls()

func _build_touch_controls() -> void:
	_touch_root = Control.new()
	_touch_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_touch_root)

	# Sol alt yon oklari (gostergenin ustunde)
	var lrow := UiKit.row(12)
	lrow.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	lrow.offset_left = 18; lrow.offset_top = -220; lrow.offset_right = 190; lrow.offset_bottom = -152
	_touch_root.add_child(lrow)
	var b_l := _hold_btn("←", func(down: bool) -> void: if stage: stage.touch_steer = -1.0 if down else 0.0)
	var b_r := _hold_btn("→", func(down: bool) -> void: if stage: stage.touch_steer = 1.0 if down else 0.0)
	lrow.add_child(b_l); lrow.add_child(b_r)

	# Sag alt gaz / fren / el freni
	var rrow := UiKit.row(10)
	rrow.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	rrow.offset_left = -256; rrow.offset_right = -18; rrow.offset_top = -208; rrow.offset_bottom = -140
	_touch_root.add_child(rrow)
	rrow.add_child(_hold_btn("FREN", func(down: bool) -> void: if stage: stage.touch_throttle = -1.0 if down else 0.0))
	rrow.add_child(_hold_btn("GAZ", func(down: bool) -> void: if stage: stage.touch_throttle = 1.0 if down else 0.0))
	rrow.add_child(_hold_btn("P", func(down: bool) -> void: if stage: stage.touch_handbrake = down))

func _hold_btn(txt: String, cb: Callable) -> Button:
	var b := UiKit.button(txt, "gold")
	b.custom_minimum_size = Vector2(72, 64)
	b.button_down.connect(func() -> void: cb.call(true))
	b.button_up.connect(func() -> void: cb.call(false))
	return b

func _toggle_awd() -> void:
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	if str(spec.get("awd_mode", "")) == "always_on":
		GameState.notify("Bu araçta AWD kalıcı olarak açık.", "info")
		return
	if not bool(v.get("awd_installed", true)):
		GameState.notify("Bu araçta AWD takılı değil! Garajdan yükseltme ekle.", "warn")
		RetroAudio.warn()
		return
	v["awd_on"] = not bool(v.get("awd_on", false))
	RetroAudio.shift_clunk()
	GameState.notify("AWD %s" % ("AÇIK" if bool(v["awd_on"]) else "KAPALI"), "info")

func _toggle_diff() -> void:
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	if str(spec.get("difflock_mode", "")) == "always_on":
		GameState.notify("Bu araçta Diferansiyel Kilidi kalıcı olarak açık.", "info")
		return
	if not bool(v.get("difflock_installed", true)):
		GameState.notify("Diferansiyel kilidi takılı değil! Garajdan takabilirsin.", "warn")
		RetroAudio.warn()
		return
	v["difflock_on"] = not bool(v.get("difflock_on", false))
	RetroAudio.shift_clunk()
	GameState.notify("Diferansiyel Kilidi %s" % ("AÇIK" if bool(v["difflock_on"]) else "KAPALI"), "info")

func _rebuild_gears() -> void:
	if stage == null:
		return
	var gears := stage.phys.available_gears()
	var sig := ",".join(gears)
	if sig == _last_gears_sig:
		return
	_last_gears_sig = sig
	UiKit.clear(_gear_row)
	_gear_btns.clear()
	for g in gears:
		var gm := str(g)
		var b := UiKit.button(gm, "cream", func() -> void:
			stage.phys.set_gear_mode(gm)
		)
		b.custom_minimum_size = Vector2(38, 36)
		_gear_btns[gm] = b
		_gear_row.add_child(b)

func _on_prompt_changed(pr: Dictionary) -> void:
	if pr.is_empty():
		_prompt_btn.visible = false
	else:
		_prompt_btn.text = "[E] %s" % str(pr.get("label", "Etkileşim"))
		_prompt_btn.visible = true

func _refresh_static() -> void:
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	var tracked := str(GameState.s.get("tracked_mission", ""))
	var m_txt := "Serbest Keşif (Tüm sözleşmeler tamam)"
	for c in Catalog.contracts:
		if str(c["id"]) == tracked:
			m_txt = "Sözleşme: %s" % str(c["title"])
			break
	_lbl_mission.text = m_txt
	var cargo: Array = v.get("cargo", [])
	var max_s: int = int(spec.get("cargo_slots", 0))
	if cargo.is_empty():
		_lbl_cargo.text = "%s • Kasa: Boş (0/%d slot)" % [str(spec.get("name", "")), max_s]
	else:
		var names: Array = []
		for cid in cargo:
			names.append(str(Catalog.get_cargo(str(cid))["name"]))
		_lbl_cargo.text = "Yük: " + ", ".join(names)

func _process(delta: float) -> void:
	if not visible or stage == null:
		return
	_touch_root.visible = UiPrefs.is_touch() and not GameState.paused
	_rebuild_gears()

	# Dinamik HUD soluklastirma (KocValley ozelligi)
	if UiPrefs.dynamic_hud and stage.phys.speed_kmh > 8.0 and not GameState.paused:
		_drive_timer += delta
	else:
		_drive_timer = 0.0
	var want_a: float = 0.55 if _drive_timer > 2.8 else 1.0
	_drive_fade = lerpf(_drive_fade, want_a, delta * 4.0)
	_top_left.modulate.a = _drive_fade

	# Durum saati & para
	var h: float = float(GameState.s.get("hour", 9.5))
	var hh: int = int(floorf(h))
	var mm: int = int(floorf((h - float(hh)) * 60.0))
	var w_lbl := "Yağmurlu" if str(GameState.s.get("weather", "clear")) == "rain" else "Açık"
	_lbl_status.text = "%s • Sv.%d • %02d:%02d (%s)" % [Loc.money(int(GameState.s.get("money", 0))), int(GameState.s.get("level", 1)), hh, mm, w_lbl]

	# Vites ve AWD/Diff buton renkleri
	for gm in _gear_btns:
		UiKit.skin(_gear_btns[gm], "gold" if stage.phys.gear_mode == gm else "cream")
	var v := GameState.active_vehicle()
	UiKit.skin(_btn_awd, "green" if bool(v.get("awd_on", false)) else "cream")
	UiKit.skin(_btn_diff, "green" if bool(v.get("difflock_on", false)) else "cream")
	UiKit.skin(_btn_winch, "red" if stage.phys.winch_active else "gold")
	_gauge_box.queue_redraw()

func _draw_gauges() -> void:
	if stage == null:
		return
	var p := stage.phys
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	var eng := Catalog.get_engine(str(v.get("engine", "eng_s_17")))
	var sz := _gauge_box.size
	_gauge_box.draw_style_box(UiKit.box("hud_dark"), Rect2(Vector2.ZERO, sz))

	# Devir saati yayi (sol)
	var c := Vector2(54, 54)
	_gauge_box.draw_circle(c, 36.0, Color("#17181d"))
	_gauge_box.draw_arc(c, 36.0, PI * 0.75, PI * 2.25, 24, Color("#8d95a1"), 2.0)
	var redline: float = float(eng.get("redline_rpm", 4800.0))
	var rpm_f: float = clampf(p.rpm / maxf(1000.0, redline), 0.0, 1.0)
	var ang: float = lerpf(PI * 0.75, PI * 2.25, rpm_f)
	_gauge_box.draw_line(c, c + Vector2(cos(ang), sin(ang)) * 30.0, Color("#e0463a") if rpm_f > 0.82 else Color("#f2b83a"), 3.0)
	UiKit.draw_text(_gauge_box, Vector2(18, 76), "%d" % int(roundf(p.speed_kmh)), 20, UiKit.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 72.0)
	UiKit.draw_text(_gauge_box, Vector2(18, 92), "km/s", 11, UiKit.NIGHT_SOFT, HORIZONTAL_ALIGNMENT_CENTER, 72.0)

	# Sag bilgi satirlari: Vites, Zemin, Yakit, Hasar
	UiKit.draw_text(_gauge_box, Vector2(104, 28), "VİTES: %s" % p.current_gear_label(), 16, Color("#f2b83a"))
	var surf_txt := stage.terrain.surface_name(p.surface_type)
	if p.belly_drag:
		surf_txt += " (OTURDU!)"
	UiKit.draw_text(_gauge_box, Vector2(104, 48), surf_txt, 13, Color("#ff9a3c") if p.belly_drag else UiKit.CREAM)

	# Yakit cubugu + anlik L/dk
	var f_cur: float = float(v.get("fuel", 0.0))
	var f_max: float = maxf(1.0, float(spec.get("fuel_capacity_l", 70.0)))
	var f_pct: float = clampf(f_cur / f_max, 0.0, 1.0)
	_gauge_box.draw_rect(Rect2(104, 62, 160, 14), Color("#17181d"))
	var f_col := Color("#e0463a") if f_pct < 0.2 else Color("#58c46a")
	_gauge_box.draw_rect(Rect2(106, 64, 156.0 * f_pct, 10), f_col)
	UiKit.draw_text(_gauge_box, Vector2(104, 92), "YAKIT: %dL (%.1f L/dk)" % [int(f_cur), p.fuel_lpm], 12, Color("#ff9a3c") if f_pct < 0.2 else UiKit.CREAM)

	var dmg_pct: int = int(roundf(float(v.get("damage", 0.0)) * 100.0))
	UiKit.draw_text(_gauge_box, Vector2(104, 112), "HASAR: %%%d  •  %.1f km" % [dmg_pct, float(GameState.s.get("total_km", 0.0))], 12, Color("#e0463a") if dmg_pct > 45 else UiKit.NIGHT_SOFT)

func _show_toast(text: String, kind: String) -> void:
	var p := UiKit.panel("toast_" + (kind if kind in ["info", "good", "bad", "warn"] else "info"))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(UiKit.label(text, 14, UiKit.INK))
	_toast_box.add_child(p)
	var tw := create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.35)
	tw.tween_callback(p.queue_free)
