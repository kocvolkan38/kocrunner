class_name MainMenu
extends Control
## KocValley tarzi sicak ahsap-kagit Ana Menu + Gorsel Kayit/Yukle Penceresi.
## Sol tarafta Nano Banana amblem ve baslik, sag tarafta Devam Et / Yeni Oyun / Kayit Yukle / Ayarlar.

signal start_new_game
signal continue_save(slot_id: String)
signal open_settings

var _menu_box: Control
var _saves_box: Control
var _saves_list: VBoxContainer
var _btn_continue: Button
var _continue_info: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	_build()
	refresh()

func _build() -> void:
	# Hafif koyu perde (arkada canli izometrik vadi gorunur)
	var bg := ColorRect.new()
	bg.color = Color("#160f0b", 0.48)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var h := UiKit.row(36)
	center.add_child(h)

	# SOL: Amblem + Baslik Karti
	var left_panel := UiKit.panel("board", [26, 22])
	left_panel.custom_minimum_size = Vector2(360, 0)
	h.add_child(left_panel)
	var lv := UiKit.col(10)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	left_panel.add_child(lv)

	var logo_tex: Texture2D = load("res://assets/sprites/logo_kocrunner.png") if ResourceLoader.exists("res://assets/sprites/logo_kocrunner.png") else null
	if logo_tex != null:
		var lr := UiKit.picture(logo_tex, Vector2(184, 184))
		lr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lv.add_child(lr)

	var title := UiKit.label("KOÇRUNNER", UiKit.F_HUGE, UiKit.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(title)

	var sub := UiKit.label("KARAÇAM VADİSİ • OFFROAD SİMÜLASYONU", UiKit.F, UiKit.SOFT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(sub)

	lv.add_child(UiKit.rule())
	var desc := UiKit.body("Tek parça 2:1 izometrik açık dünyada gerçekçi motor, şanzıman, süspansiyon, lastik, AWD, diferansiyel kilidi ve vinç simülasyonu. 5 sınıfta 10 başlangıç aracıyla vadiyi fethet.")
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(desc)

	# SAG: Ana Menu Dugmeleri
	_menu_box = UiKit.panel("board", [24, 20])
	_menu_box.custom_minimum_size = Vector2(330, 0)
	h.add_child(_menu_box)
	var mv := UiKit.col(10)
	_menu_box.add_child(mv)

	var hdr := UiKit.panel("header")
	var hl := UiKit.label("ANA MENÜ", UiKit.F_BIG, UiKit.CREAM)
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_child(hl)
	mv.add_child(hdr)

	_btn_continue = UiKit.button("Devam Et", "green", func() -> void:
		var sl := GameState.latest_slot()
		if sl != "":
			continue_save.emit(sl)
	)
	_btn_continue.custom_minimum_size = Vector2(270, 48)
	mv.add_child(_btn_continue)

	_continue_info = UiKit.label("", 14, UiKit.SOFT)
	_continue_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(_continue_info)

	var b_new := UiKit.button("Yeni Sefer Başlat", "gold", func() -> void: start_new_game.emit())
	b_new.custom_minimum_size = Vector2(270, 46)
	mv.add_child(b_new)

	var b_load := UiKit.button("Kayıt Yükle", "cream", func() -> void: _show_saves())
	b_load.custom_minimum_size = Vector2(270, 44)
	mv.add_child(b_load)

	var b_set := UiKit.button("Ayarlar", "cream", func() -> void: open_settings.emit())
	b_set.custom_minimum_size = Vector2(270, 44)
	mv.add_child(b_set)

	if not OS.has_feature("web"):
		var b_quit := UiKit.button("Çıkış", "red", func() -> void: get_tree().quit())
		b_quit.custom_minimum_size = Vector2(270, 42)
		mv.add_child(b_quit)

	var ver := UiKit.label("v0.3.0 • Godot 4.8 • KocValley Piksel Sanat & 60 FPS", 12, UiKit.SOFT)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(ver)

	# KAYIT YUKLE ALT PENCERESI
	_saves_box = UiKit.panel("board", [24, 20])
	_saves_box.custom_minimum_size = Vector2(460, 0)
	_saves_box.visible = false
	h.add_child(_saves_box)
	var sv := UiKit.col(10)
	_saves_box.add_child(sv)

	var shdr := UiKit.panel("header")
	var shl := UiKit.label("KAYIT YÜKLE", UiKit.F_BIG, UiKit.CREAM)
	shl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shdr.add_child(shl)
	sv.add_child(shdr)

	_saves_list = UiKit.col(8)
	sv.add_child(_saves_list)

	var b_back := UiKit.button("Geri", "cream", func() -> void:
		_saves_box.visible = false
		_menu_box.visible = true
	)
	sv.add_child(b_back)

func refresh() -> void:
	_saves_box.visible = false
	_menu_box.visible = true
	var latest := GameState.latest_slot()
	_btn_continue.disabled = latest == ""
	if latest != "":
		var info := GameState.slot_summary(latest)
		_continue_info.text = "%s • %s • %s • %.1f km" % [
			str(info.get("label", "")),
			str(info.get("vehicle", "")),
			Loc.money(int(info.get("money", 0))),
			float(info.get("km", 0.0))
		]
		_continue_info.visible = true
	else:
		_continue_info.visible = false

func _show_saves() -> void:
	_menu_box.visible = false
	_saves_box.visible = true
	UiKit.clear(_saves_list)
	for sl in [GameState.AUTOSAVE_SLOT] + GameState.MANUAL_SLOTS:
		var info := GameState.slot_summary(sl)
		var card := UiKit.panel("card" if not info.is_empty() else "card_off")
		_saves_list.add_child(card)
		var r := UiKit.row(10)
		card.add_child(r)
		var col := UiKit.col(3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(col)
		if info.is_empty():
			col.add_child(UiKit.label(GameState.slot_label(sl), UiKit.F, UiKit.SOFT))
			col.add_child(UiKit.label("Boş kayıt yuvası", 14, UiKit.SOFT))
		else:
			col.add_child(UiKit.label("%s — %s" % [str(info["label"]), str(info["vehicle"])], UiKit.F, UiKit.INK))
			col.add_child(UiKit.label("Gün %d • Sv.%d • %s • %.1f km • %d/5 Sözleşme" % [
				int(info["day"]), int(info["level"]), Loc.money(int(info["money"])), float(info["km"]), int(info["contracts"])
			], 13, UiKit.SOFT))
			if str(info["timestamp"]) != "":
				col.add_child(UiKit.label(str(info["timestamp"]), 12, UiKit.SOFT))
			var b_load := UiKit.button("Yükle", "green", func() -> void: continue_save.emit(sl))
			r.add_child(b_load)
			var b_del := UiKit.button("Sil", "red", func() -> void:
				GameState.delete_slot(sl)
				_show_saves()
				refresh()
				_menu_box.visible = false
				_saves_box.visible = true
			)
			r.add_child(b_del)
