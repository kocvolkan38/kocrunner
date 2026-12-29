class_name GarageBoard
extends Control
## Garaj Penceresi: Motor, Sanziman, Suspansiyon, Lastik, Snorkel/AWD/Kilit/Boya yukseltmeleri
## ve 5 siniftaki 10 baslangic aracinin filo/magaza yonetimi.

signal closed
signal vehicle_switched

var _tab: String = "upgrades"
var _sub_cat: String = "engine"
var _tab_btns: Dictionary = {}
var _left_col: VBoxContainer
var _right_col: VBoxContainer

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

	var board := UiKit.panel("board", [20, 16])
	board.custom_minimum_size = Vector2(960, 580)
	cc.add_child(board)

	var root := UiKit.col(10)
	board.add_child(root)

	var head := UiKit.row(10)
	root.add_child(head)
	var hdr := UiKit.panel("header")
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(UiKit.label("ANA GARAJ — MEKANİK YÜKSELTME & FİLO", UiKit.F_BIG, UiKit.CREAM))
	head.add_child(hdr)
	head.add_child(UiKit.button("Yola Çık", "green", func() -> void:
		visible = false
		closed.emit()
	))

	var tabs := UiKit.row(6)
	root.add_child(tabs)
	for td in [["upgrades", "Yükseltmeler"], ["fleet", "Filom"], ["shop", "Araç Mağazası (10 Araç)"]]:
		var tid: String = td[0]
		var b := UiKit.button(td[1], "tab", func() -> void:
			_tab = tid
			refresh()
		)
		_tab_btns[tid] = b
		tabs.add_child(b)

	var split := UiKit.row(14)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(split)

	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_stretch_ratio = 1.45
	split.add_child(sc)
	_left_col = UiKit.col(8)
	_left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_left_col)

	var rpanel := UiKit.panel("card", [12, 10])
	rpanel.custom_minimum_size = Vector2(310, 0)
	split.add_child(rpanel)
	_right_col = UiKit.col(6)
	rpanel.add_child(_right_col)

func open() -> void:
	visible = true
	# Garaja girince arac otomatik tamir + yakit ikmali
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	if not v.is_empty():
		v["fuel"] = float(spec.get("fuel_capacity_l", 70))
		v["damage"] = 0.0
	refresh()

func refresh() -> void:
	for k in _tab_btns:
		UiKit.skin(_tab_btns[k], "tab_on" if k == _tab else "tab")
	UiKit.clear(_left_col)
	UiKit.clear(_right_col)
	_build_stats_panel()

	if _tab == "upgrades":
		_build_upgrades_tab()
	elif _tab == "fleet":
		_build_fleet_tab()
	else:
		_build_shop_tab()

func _add_stat_bar(title: String, val: float, max_v: float, fill: String, txt: String) -> void:
	var r := UiKit.row(6)
	var l := UiKit.label(title, 13, UiKit.SOFT)
	l.custom_minimum_size.x = 108
	r.add_child(l)
	var b := UiKit.bar(fill, 14)
	b.max_value = max_v
	b.value = clampf(val, 0.0, max_v)
	r.add_child(b)
	var lv := UiKit.label(txt, 13, UiKit.INK)
	lv.custom_minimum_size.x = 52
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(lv)
	_right_col.add_child(r)

func _build_stats_panel() -> void:
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	if v.is_empty():
		return
	var eng := Catalog.get_engine(str(v["engine"]))
	var gbx := Catalog.get_gearbox(str(v["gearbox"]))
	var tprof := Catalog.get_tire_profile(str(v["tire_type"]))
	var mass_t: float = float(spec.get("mass_kg", 1500.0)) / 1000.0
	var pwr: float = float(eng.get("power_kw", 70.0)) / maxf(0.8, mass_t)

	_right_col.add_child(UiKit.label(str(spec["name"]), UiKit.F_BIG, UiKit.INK))
	var preview_path := "res://assets/sprites/vehicles/hero_%s.png" % str(spec["id"])
	if not ResourceLoader.exists(preview_path):
		preview_path = "res://assets/sprites/vehicles/%s_d0.png" % str(spec["id"])
	if ResourceLoader.exists(preview_path):
		var ptex: Texture2D = load(preview_path)
		var pr := UiKit.picture(ptex, Vector2(210, 128))
		pr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_right_col.add_child(pr)
	_right_col.add_child(UiKit.label("%s • Bakiye: %s" % [Catalog.vehicle_class_label(str(spec["class"])), Loc.money(int(GameState.s["money"]))], 14, UiKit.MONEY))
	_right_col.add_child(UiKit.rule())

	_add_stat_bar("Güç / Ağırlık", pwr, 95.0, "gold", "%d kW/t" % int(pwr))
	_add_stat_bar("Tepe Tork", float(eng.get("peak_torque_nm", 200)), 2450.0, "green", "%d Nm" % int(eng.get("peak_torque_nm", 200)))
	_add_stat_bar("Asfalt Tut.", float(tprof.get("asphalt", 0.9)), 1.35, "blue", "%.2f" % float(tprof.get("asphalt", 0.9)))
	_add_stat_bar("Toprak Tut.", float(tprof.get("dirt", 0.85)), 1.35, "gold", "%.2f" % float(tprof.get("dirt", 0.85)))
	_add_stat_bar("Çamur Tut.", float(tprof.get("mud", 0.55)), 1.35, "green", "%.2f" % float(tprof.get("mud", 0.55)))

	_right_col.add_child(UiKit.rule())
	_right_col.add_child(UiKit.chip("Motor: %s" % str(eng.get("name", ""))))
	_right_col.add_child(UiKit.chip("Şanzıman: %s" % str(gbx.get("name", ""))))
	_right_col.add_child(UiKit.chip("Süspansiyon: %s" % ("Yükseltilmiş" if Catalog.suspension_kind(str(v["suspension"])) == "raised" else "Standart")))
	_right_col.add_child(UiKit.chip("Lastik: %d\" %s" % [int(v["tire_size"]), str(tprof.get("label", ""))]))
	_right_col.add_child(UiKit.chip("Kasa Slotu: %d • Yakıt: %d L" % [int(spec.get("cargo_slots", 0)), int(spec.get("fuel_capacity_l", 70))]))

	var b_rec := UiKit.button("Aracı Garaja Çek & Tamir", "gold", func() -> void:
		GameState.recover_active_to_garage()
		vehicle_switched.emit()
		refresh()
	)
	_right_col.add_child(b_rec)

func _build_upgrades_tab() -> void:
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	var comp: Dictionary = spec.get("compatible_parts", {})

	var sub_row := UiKit.flow(6)
	_left_col.add_child(sub_row)
	for c in [["engine", "Motor"], ["gearbox", "Şanzıman"], ["suspension", "Süspansiyon"], ["tires", "Lastikler"], ["extras", "AWD/Kilit/Boya"]]:
		var cid: String = c[0]
		var b := UiKit.button(c[1], "gold" if _sub_cat == cid else "cream", func() -> void:
			_sub_cat = cid
			refresh()
		)
		sub_row.add_child(b)

	if _sub_cat == "engine":
		for eid in comp.get("engines", []):
			var e := Catalog.get_engine(str(eid))
			var equipped: bool = str(v["engine"]) == str(eid)
			var price: int = int(e.get("price", 2000))
			_add_part_card(
				str(e["name"]),
				"%d kW • %d Nm Tork • Yükte %.1f L/dk" % [int(e["power_kw"]), int(e["peak_torque_nm"]), float(e["fuel_load_lpm"])],
				price, equipped,
				func() -> void:
					if _buy_and_apply(price):
						v["engine"] = str(eid)
						refresh()
			)
	elif _sub_cat == "gearbox":
		for gid in comp.get("gearboxes", []):
			var g := Catalog.get_gearbox(str(gid))
			var equipped: bool = str(v["gearbox"]) == str(gid)
			var price: int = int(g.get("price", 2500))
			var g_list := ", ".join(g.get("gears", []))
			_add_part_card(
				str(g["name"]),
				"Vitesler: %s • AWD Yakıt ×%.2f" % [g_list, float(g.get("awd_fuel_mult", 1.25))],
				price, equipped,
				func() -> void:
					if _buy_and_apply(price):
						v["gearbox"] = str(gid)
						refresh()
			)
	elif _sub_cat == "suspension":
		for sid in comp.get("suspensions", []):
			var is_raised: bool = Catalog.suspension_kind(str(sid)) == "raised"
			var equipped: bool = str(v["suspension"]) == str(sid)
			var price: int = 3800 if is_raised else 0
			_add_part_card(
				"Yükseltilmiş Offroad Süspansiyon" if is_raised else "Standart Fabrika Süspansiyonu",
				"+11 cm yerden yükseklik, en büyük lastiklere izin verir; yan eğimde dikkat ister." if is_raised else "Dengeli ağırlık merkezi, standart yükseklik.",
				price, equipped,
				func() -> void:
					if _buy_and_apply(price):
						v["suspension"] = str(sid)
						refresh()
			)
	elif _sub_cat == "tires":
		var sizes: Array = comp.get("tire_sizes_in", [31, 34, 38])
		var sz_row := UiKit.row(6)
		sz_row.add_child(UiKit.label("Lastik Çapı:", UiKit.F, UiKit.INK))
		var raised: bool = Catalog.suspension_kind(str(v["suspension"])) == "raised"
		for idx in range(sizes.size()):
			var inch: int = int(sizes[idx])
			var locked: bool = idx == sizes.size() - 1 and not raised
			var sb := UiKit.button("%d\"%s" % [inch, " (Yükseltme)" if locked else ""], "green" if int(v["tire_size"]) == inch else "cream", func() -> void:
				if locked:
					GameState.notify("En büyük lastik çapı için Yükseltilmiş Süspansiyon gerekir!", "warn")
					return
				v["tire_size"] = inch
				GameState.save_slot(GameState.AUTOSAVE_SLOT, true)
				refresh()
			)
			sz_row.add_child(sb)
		_left_col.add_child(sz_row)

		for tt in comp.get("tire_types", ["all_terrain", "offroad", "mud"]):
			var tp := Catalog.get_tire_profile(str(tt))
			var equipped: bool = str(v["tire_type"]) == str(tt)
			var price: int = int(roundf(1600.0 * float(tp.get("price_mult", 1.0))))
			_add_part_card(
				"%s Lastik Seti" % str(tp.get("label", tt)),
				"Asfalt: %.2f • Toprak: %.2f • Çamur: %.2f" % [float(tp["asphalt"]), float(tp["dirt"]), float(tp["mud"])],
				price, equipped,
				func() -> void:
					if _buy_and_apply(price):
						v["tire_type"] = str(tt)
						refresh()
			)
	elif _sub_cat == "extras":
		_add_part_card("Şnorkel Hava Girişi", "Derin nehir geçişlerinde motorun su almasını önler.", 2200, bool(v.get("snorkel", false)), func() -> void:
			if _buy_and_apply(2200):
				v["snorkel"] = true
				refresh()
		)
		if not bool(v.get("awd_installed", true)):
			_add_part_card("AWD (4x4) Transfer Kutusu", "Ön aksa güç aktarımı ekler; bataklık ve tırmanışta dev fark yaratır.", 4500, false, func() -> void:
				if _buy_and_apply(4500):
					v["awd_installed"] = true
					v["awd_on"] = true
					refresh()
			)
		if not bool(v.get("difflock_installed", true)):
			_add_part_card("Diferansiyel Kilidi", "Sağ-sol teker hızını kilitleyerek çamurdan çıkışı kolaylaştırır.", 3800, false, func() -> void:
				if _buy_and_apply(3800):
					v["difflock_installed"] = true
					refresh()
			)
		var pc := UiKit.panel("card")
		_left_col.add_child(pc)
		var pv := UiKit.col(6)
		pc.add_child(pv)
		pv.add_child(UiKit.label("Gövde Boyası (Ücretsiz)", UiKit.F, UiKit.INK))
		var pf := UiKit.flow(6)
		pv.add_child(pf)
		for p in Catalog.PAINT_PRESETS:
			var hx: String = str(p["hex"])
			var pb := UiKit.button(str(p["name"]), "green" if str(v["paint"]) == hx else "cream", func() -> void:
				v["paint"] = hx
				GameState.save_slot(GameState.AUTOSAVE_SLOT, true)
				refresh()
			)
			pf.add_child(pb)

func _add_part_card(title: String, desc: String, price: int, equipped: bool, on_buy: Callable) -> void:
	var card := UiKit.panel("card_done" if equipped else "card")
	_left_col.add_child(card)
	var r := UiKit.row(10)
	card.add_child(r)
	var c := UiKit.col(2)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(UiKit.label(title, UiKit.F, UiKit.INK))
	c.add_child(UiKit.label(desc, 13, UiKit.SOFT))
	r.add_child(c)
	if equipped:
		r.add_child(UiKit.tag("TAKILI", "green"))
	else:
		r.add_child(UiKit.button("Tak (%s)" % (Loc.money(price) if price > 0 else "Ücretsiz"), "gold", on_buy))

func _buy_and_apply(price: int) -> bool:
	if price > 0 and int(GameState.s["money"]) < price:
		GameState.notify("Yetersiz bakiye!", "bad")
		RetroAudio.warn()
		return false
	GameState.s["money"] = int(GameState.s["money"]) - price
	RetroAudio.success()
	GameState.save_slot(GameState.AUTOSAVE_SLOT, true)
	GameState.state_changed.emit()
	return true

func _build_fleet_tab() -> void:
	var fleet: Dictionary = GameState.s.get("fleet", {})
	var cur_uid: String = str(GameState.s.get("active_vehicle_uid", ""))
	for uid in fleet:
		var inst: Dictionary = fleet[uid]
		var spec := Catalog.get_vehicle(str(inst["vehicle_id"]))
		var active: bool = str(uid) == cur_uid
		var card := UiKit.panel("card_done" if active else "card")
		_left_col.add_child(card)
		var r := UiKit.row(10)
		card.add_child(r)
		var spath := "res://assets/sprites/vehicles/hero_%s.png" % str(inst["vehicle_id"])
		if not ResourceLoader.exists(spath):
			spath = "res://assets/sprites/vehicles/%s_d0.png" % str(inst["vehicle_id"])
		if ResourceLoader.exists(spath):
			r.add_child(UiKit.picture(load(spath), Vector2(96, 62)))
		var c := UiKit.col(2)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(UiKit.label("%s (%s)" % [str(spec["name"]), Catalog.vehicle_class_label(str(spec["class"]))], UiKit.F, UiKit.INK))
		c.add_child(UiKit.label("Yakıt: %d/%d L • Kargo: %d/%d slot" % [
			int(inst.get("fuel", 0)), int(spec.get("fuel_capacity_l", 70)), (inst.get("cargo", []) as Array).size(), int(spec.get("cargo_slots", 0))
		], 13, UiKit.SOFT))
		r.add_child(c)
		if active:
			r.add_child(UiKit.tag("AKTİF", "green"))
		else:
			var target_uid := str(uid)
			r.add_child(UiKit.button("Bu Araca Geç", "green", func() -> void:
				GameState.s["active_vehicle_uid"] = target_uid
				vehicle_switched.emit()
				refresh()
			))

func _build_shop_tab() -> void:
	var owned_ids: Array = []
	for uid in GameState.s.get("fleet", {}):
		owned_ids.append(str(GameState.s["fleet"][uid]["vehicle_id"]))
	for spec in Catalog.vehicles:
		var vid: String = str(spec["id"])
		var card := UiKit.panel("card")
		_left_col.add_child(card)
		var r := UiKit.row(10)
		card.add_child(r)
		var spath := "res://assets/sprites/vehicles/hero_%s.png" % vid
		if not ResourceLoader.exists(spath):
			spath = "res://assets/sprites/vehicles/%s_d0.png" % vid
		if ResourceLoader.exists(spath):
			r.add_child(UiKit.picture(load(spath), Vector2(96, 62)))
		var c := UiKit.col(2)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(UiKit.label("%s — %s" % [str(spec["name"]), Catalog.vehicle_class_label(str(spec["class"]))], UiKit.F, UiKit.INK))
		c.add_child(UiKit.label("Kütle: %.1f t • %dx%d • Kasa: %d slot • Yakıt: %d L" % [
			float(spec["mass_kg"]) / 1000.0, int(spec["drive_wheels"]), int(spec["drive_wheels"]), int(spec["cargo_slots"]), int(spec["fuel_capacity_l"])
		], 13, UiKit.SOFT))
		r.add_child(c)
		if vid in owned_ids:
			r.add_child(UiKit.tag("FİLODA", "green"))
		var price: int = int(spec["price"])
		r.add_child(UiKit.button("Satın Al (%s)" % Loc.money(price), "gold", func() -> void:
			if GameState.buy_vehicle(vid):
				vehicle_switched.emit()
				refresh()
		))
