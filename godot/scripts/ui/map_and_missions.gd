class_name MapAndMissions
extends Control
## Tam Bolge Haritasi, Sozlesmeler & Gorevler, Kargo Yukleme ve Duraklatma / Kayit Penceresi.

signal closed
signal return_to_menu
signal open_settings
signal open_garage
signal vehicle_changed

var mode: String = "map" ## map | missions | cargo | pause
var _title_lbl: Label
var _body: VBoxContainer
var _cargo_poi: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	_build()

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color("#160f0b", 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var board := UiKit.panel("board", [22, 18])
	board.custom_minimum_size = Vector2(820, 540)
	cc.add_child(board)

	var root := UiKit.col(10)
	board.add_child(root)

	var head := UiKit.row(10)
	root.add_child(head)
	var hdr := UiKit.panel("header")
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl = UiKit.label("HARİTA", UiKit.F_BIG, UiKit.CREAM)
	hdr.add_child(_title_lbl)
	head.add_child(hdr)
	head.add_child(UiKit.button("Kapat", "red", func() -> void:
		visible = false
		closed.emit()
	))

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(sc)
	_body = UiKit.col(10)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_body)

func open_mode(m: String, extra: Dictionary = {}) -> void:
	mode = m
	_cargo_poi = extra
	visible = true
	refresh()

func refresh() -> void:
	UiKit.clear(_body)
	match mode:
		"map": _build_map()
		"missions": _build_missions()
		"cargo": _build_cargo()
		"pause": _build_pause()

func _build_map() -> void:
	_title_lbl.text = "KARAÇAM VADİSİ — TEK PARÇA BÖLGE HARİTASI"
	var map_tex: Texture2D = load("res://assets/sprites/map1_preview.png") if ResourceLoader.exists("res://assets/sprites/map1_preview.png") else null
	if map_tex != null:
		var pic := UiKit.picture(map_tex, Vector2(740, 290))
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_body.add_child(pic)

	var info := UiKit.row(8)
	_body.add_child(info)
	info.add_child(UiKit.chip("Gözetleme Kuleleri: %d / %d" % [(GameState.s["revealed_watchtowers"] as Array).size(), (Catalog.map1.get("watchtowers", []) as Array).size()]))
	info.add_child(UiKit.chip("Onarılan Köprü/Yol: %d / 4" % (GameState.s["repaired_infra"] as Array).size()))
	info.add_child(UiKit.chip("Gizli Yükseltme: %d / 8" % (GameState.s["discovered_upgrades"] as Array).size()))

	var actions := UiKit.row(8)
	_body.add_child(actions)
	actions.add_child(UiKit.button("Garaja Çek & Tamir", "gold", func() -> void:
		GameState.recover_active_to_garage()
		vehicle_changed.emit()
		visible = false
		closed.emit()
	))
	actions.add_child(UiKit.button("Garaj Penceresini Aç", "green", func() -> void:
		visible = false
		open_garage.emit()
	))

	_body.add_child(UiKit.label("Bölge Noktaları (Kargo Kaynakları & Altyapı)", UiKit.F, UiKit.INK))
	for poi in Catalog.map1.get("pois", []):
		var cargo_arr: Array = poi.get("cargo", [])
		var cnames: Array = []
		for cid in cargo_arr:
			cnames.append(str(Catalog.get_cargo(str(cid))["name"]))
		var line := str(poi["name"]) + (" — Kargolar: " + ", ".join(cnames) if not cnames.is_empty() else "")
		_body.add_child(UiKit.chip(line))

func _build_missions() -> void:
	_title_lbl.text = "SÖZLEŞMELER & GÖREVLER"
	var done_c: Array = GameState.s.get("completed_contracts", [])
	var prog: Dictionary = GameState.s.get("contract_progress", {})
	var tracked: String = str(GameState.s.get("tracked_mission", ""))

	_body.add_child(UiKit.label("Ana Sözleşmeler (Bölgesel Lojistik)", UiKit.F_BIG, UiKit.INK))
	for c in Catalog.contracts:
		var cid: String = str(c["id"])
		var is_done: bool = cid in done_c
		var card := UiKit.panel("card_done" if is_done else ("card_hot" if cid == tracked else "card"))
		_body.add_child(card)
		var r := UiKit.row(10)
		card.add_child(r)
		var col := UiKit.col(3)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(col)
		col.add_child(UiKit.label("%s  (+%s, +%d DP)" % [str(c["title"]), Loc.money(int(c["reward_money"])), int(c["reward_xp"])], UiKit.F, UiKit.INK))
		col.add_child(UiKit.body(str(c["desc"])))
		var parts: Array = []
		var cp: Dictionary = prog.get(cid, {})
		for item_id in c.get("needs", {}):
			parts.append("%s: %d/%d" % [str(Catalog.get_cargo(str(item_id))["name"]), int(cp.get(item_id, 0)), int(c["needs"][item_id])])
		col.add_child(UiKit.label("Gerekli: " + " • ".join(parts), 14, UiKit.MONEY if is_done else UiKit.SOFT))
		if is_done:
			r.add_child(UiKit.tag("BİTTİ", "green"))
		elif cid == tracked:
			r.add_child(UiKit.tag("TAKİPTE", "gold"))
		else:
			r.add_child(UiKit.button("Takip Et", "cream", func() -> void:
				GameState.s["tracked_mission"] = cid
				GameState.state_changed.emit()
				refresh()
			))

	_body.add_child(UiKit.rule())
	_body.add_child(UiKit.label("Kurtarma Görevleri (Bedava Araç Ödüllü)", UiKit.F_BIG, UiKit.INK))
	var done_t: Array = GameState.s.get("completed_tasks", [])
	for t in Catalog.tasks:
		var tid: String = str(t["id"])
		var is_done: bool = tid in done_t
		var card := UiKit.panel("card_done" if is_done else "card")
		_body.add_child(card)
		var col := UiKit.col(2)
		card.add_child(col)
		col.add_child(UiKit.label("%s (%s)" % [str(t["title"]), "TAMAMLANDI" if is_done else "+%s + Araç" % Loc.money(int(t["reward_money"]))], UiKit.F, UiKit.INK))
		col.add_child(UiKit.body(str(t["desc"])))

func _build_cargo() -> void:
	_title_lbl.text = "KARGO YÜKLEME — %s" % str(_cargo_poi.get("name", "Depo"))
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	var max_slots: int = int(spec.get("cargo_slots", 0))
	var cargo: Array = v.get("cargo", [])
	var used_slots: int = 0
	for cid in cargo:
		used_slots += int(Catalog.get_cargo(str(cid)).get("slots", 1))

	_body.add_child(UiKit.chip("Aktif Araç: %s • Kasa Doluluğu: %d / %d slot" % [str(spec["name"]), used_slots, max_slots]))
	if max_slots <= 0:
		_body.add_child(UiKit.body("Bu aracın kargo kasası yok (Scout sınıfı). Kargo taşımak için Garajdan Kamyonet, Panelvan, Minivan veya Büyük Kamyon seç."))
		return

	# Bu noktada teslim edilebilecek kargo varsa dugme goster
	var poi_id: String = str(_cargo_poi.get("id", ""))
	if not cargo.is_empty():
		var act := UiKit.row(8)
		_body.add_child(act)
		act.add_child(UiKit.button("Buraya Teslim Et", "green", func() -> void:
			if GameState.deliver_cargo_at(poi_id):
				refresh()
			else:
				GameState.notify("Bu noktada teslim edilecek eşleşen kargo yok.", "warn")
		))
		act.add_child(UiKit.button("Kasayı Boşalt", "red", func() -> void:
			v["cargo"] = []
			GameState.state_changed.emit()
			refresh()
		))

	for cid in _cargo_poi.get("cargo", []):
		var c := Catalog.get_cargo(str(cid))
		var need_s: int = int(c.get("slots", 1))
		var card := UiKit.panel("card")
		_body.add_child(card)
		var r := UiKit.row(10)
		card.add_child(r)
		var col := UiKit.col(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UiKit.label(str(c["name"]), UiKit.F, UiKit.INK))
		col.add_child(UiKit.label("%d slot • %d kg (Süspansiyon ve ağırlık merkezini etkiler)" % [need_s, int(c["mass_kg"])], 13, UiKit.SOFT))
		r.add_child(col)
		var load_btn := UiKit.button("Yükle", "gold", func() -> void:
			if used_slots + need_s > max_slots:
				GameState.notify("Kasada yeterli boş slot yok! (%d/%d)" % [used_slots, max_slots], "warn")
				RetroAudio.warn()
				return
			cargo.append(str(cid))
			v["cargo"] = cargo
			RetroAudio.shift_clunk()
			GameState.notify("%s araca yüklendi." % str(c["name"]), "good")
			GameState.state_changed.emit()
			refresh()
		)
		r.add_child(load_btn)

func _build_pause() -> void:
	_title_lbl.text = "MENÜ & KAYIT YÖNETİMİ"
	var top_btns := UiKit.row(8)
	_body.add_child(top_btns)
	top_btns.add_child(UiKit.button("Oyuna Dön", "green", func() -> void:
		visible = false
		closed.emit()
	))
	top_btns.add_child(UiKit.button("Ayarlar", "cream", func() -> void:
		visible = false
		open_settings.emit()
	))
	top_btns.add_child(UiKit.button("Ana Menüye Dön", "red", func() -> void:
		GameState.save_slot(GameState.AUTOSAVE_SLOT, true)
		visible = false
		return_to_menu.emit()
	))

	_body.add_child(UiKit.rule())
	_body.add_child(UiKit.label("Kayıt Yuvaları (Kaydet / Yükle)", UiKit.F_BIG, UiKit.INK))

	for sl in [GameState.AUTOSAVE_SLOT] + GameState.MANUAL_SLOTS:
		var info := GameState.slot_summary(sl)
		var card := UiKit.panel("card")
		_body.add_child(card)
		var r := UiKit.row(8)
		card.add_child(r)
		var col := UiKit.col(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(col)
		if info.is_empty():
			col.add_child(UiKit.label(GameState.slot_label(sl), UiKit.F, UiKit.SOFT))
			col.add_child(UiKit.label("Boş kayıt yuvası", 13, UiKit.SOFT))
		else:
			col.add_child(UiKit.label("%s — %s (%s)" % [str(info["label"]), str(info["vehicle"]), str(info["timestamp"])], UiKit.F, UiKit.INK))
			col.add_child(UiKit.label("Gün %d • Sv.%d • %s • %.1f km" % [int(info["day"]), int(info["level"]), Loc.money(int(info["money"])), float(info["km"])], 13, UiKit.SOFT))
		var target_sl := str(sl)
		if target_sl != GameState.AUTOSAVE_SLOT:
			r.add_child(UiKit.button("Kaydet", "gold", func() -> void:
				GameState.save_slot(target_sl)
				refresh()
			))
		if not info.is_empty():
			r.add_child(UiKit.button("Yükle", "green", func() -> void:
				if GameState.load_slot(target_sl):
					vehicle_changed.emit()
					visible = false
					closed.emit()
			))
