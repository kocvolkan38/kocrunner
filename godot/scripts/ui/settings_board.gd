class_name SettingsBoard
extends Control
## KocValley tarzi 3 sekmeli Ayarlar Penceresi (Arayuz/Dunya, Surus/Kontroller, Ses).

signal closed

var _tab: String = "ui"
var _body: VBoxContainer
var _tab_btns: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	_build()

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color("#160f0b", 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var board := UiKit.panel("board", [22, 18])
	board.custom_minimum_size = Vector2(640, 480)
	cc.add_child(board)

	var root := UiKit.col(10)
	board.add_child(root)

	var head_row := UiKit.row(10)
	root.add_child(head_row)
	var hdr := UiKit.panel("header")
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(UiKit.label("AYARLAR", UiKit.F_BIG, UiKit.CREAM))
	head_row.add_child(hdr)
	head_row.add_child(UiKit.button("Kapat", "red", func() -> void:
		UiPrefs.save()
		visible = false
		closed.emit()
	))

	var tabs := UiKit.row(6)
	root.add_child(tabs)
	for td in [["ui", "Arayüz & Dünya"], ["drive", "Sürüş & Kontroller"], ["audio", "Ses"]]:
		var tid: String = td[0]
		var tb := UiKit.button(td[1], "tab", func() -> void:
			_tab = tid
			_rebuild_body()
		)
		_tab_btns[tid] = tb
		tabs.add_child(tb)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(sc)
	_body = UiKit.col(10)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_body)
	_rebuild_body()

func open() -> void:
	visible = true
	_rebuild_body()

func _add_toggle_row(title: String, hint: String, val: bool, on_change: Callable) -> void:
	var card := UiKit.panel("card")
	_body.add_child(card)
	var r := UiKit.row(10)
	card.add_child(r)
	var c := UiKit.col(2)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(UiKit.label(title, UiKit.F, UiKit.INK))
	c.add_child(UiKit.label(hint, 13, UiKit.SOFT))
	r.add_child(c)
	r.add_child(UiKit.toggle(val, func() -> void:
		on_change.call(not val)
		UiPrefs.save()
		_rebuild_body()
	))

func _add_slider_row(title: String, min_v: float, max_v: float, step_v: float, val: float, fmt: Callable, on_change: Callable) -> void:
	var card := UiKit.panel("card")
	_body.add_child(card)
	var c := UiKit.col(4)
	card.add_child(c)
	var top := UiKit.row(8)
	c.add_child(top)
	var l_t := UiKit.label(title, UiKit.F, UiKit.INK)
	l_t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(l_t)
	var l_v := UiKit.label(str(fmt.call(val)), UiKit.F, UiKit.MONEY)
	top.add_child(l_v)
	var sl := UiKit.slider(min_v, max_v, step_v, val)
	sl.value_changed.connect(func(nv: float) -> void:
		on_change.call(nv)
		l_v.text = str(fmt.call(nv))
		UiPrefs.save()
	)
	c.add_child(sl)

func _rebuild_body() -> void:
	for k in _tab_btns:
		UiKit.skin(_tab_btns[k], "tab_on" if k == _tab else "tab")
	UiKit.clear(_body)

	if _tab == "ui":
		_add_toggle_row("Dinamik Arayüz (KocValley)", "Sürerken üst panelleri hafifçe soluklaştırıp yolu açar.", UiPrefs.dynamic_hud, func(v: bool) -> void: UiPrefs.dynamic_hud = v)
		_add_toggle_row("24 Saatlik Gündüz-Gece Döngüsü", "Güneş ışığı, akşam farları ve hava değişimi aktif olur.", UiPrefs.day_night_cycle, func(v: bool) -> void: UiPrefs.day_night_cycle = v)
		_add_toggle_row("Gerçekçi Hasar Simülasyonu", "Derin su girişi ve asfaltta Diff-Lock motor/aks hasarı verir.", UiPrefs.realistic_damage, func(v: bool) -> void: UiPrefs.realistic_damage = v)
		_add_slider_row("Kamera Yakınlaştırma", 0.65, 1.45, 0.05, UiPrefs.cam_zoom, func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)), func(v: float) -> void: UiPrefs.cam_zoom = v)

	elif _tab == "drive":
		_add_slider_row("Direksiyon Hassasiyeti", 0.35, 1.15, 0.05, UiPrefs.steer_sens, func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)), func(v: float) -> void: UiPrefs.steer_sens = v)
		_add_toggle_row("Ekranda Dokunmatik Kontroller", "Android dışında da dokunmatik direksiyon/gaz düğmelerini göster.", UiPrefs.force_touch, func(v: bool) -> void: UiPrefs.force_touch = v)
		var kc := UiKit.panel("card")
		_body.add_child(kc)
		var kv := UiKit.col(4)
		kc.add_child(kv)
		kv.add_child(UiKit.label("Klavye Kısayolları", UiKit.F, UiKit.INK))
		kv.add_child(UiKit.body("W/S/A/D veya Oklar: Gaz, Fren, Direksiyon  •  Boşluk: El Freni\nQ: AWD (4x4/6x6/8x8)  •  Z: Diferansiyel Kilidi  •  F/V: Vinç\nR / T: Vites Yükselt / Düşür (R, N, L-, L, L+, A, H)  •  H: Korna\nE: Etkileşim  •  G: Garaj  •  M: Harita  •  J: Görevler  •  F5: Hızlı Kayıt"))

	elif _tab == "audio":
		_add_toggle_row("Tüm Sesler Açık", "Motor, efekt ve arka plan müziğini aç/kapat.", not RetroAudio.muted, func(v: bool) -> void: RetroAudio.muted = not v)
		_add_toggle_row("Müzik Açık", "Sakin dağ/vadi arka plan müziği.", not RetroAudio.music_muted, func(v: bool) -> void: RetroAudio.music_muted = not v)
		_add_slider_row("Ana Ses Düzeyi", 0.0, 1.0, 0.05, RetroAudio.master_volume, func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)), func(v: float) -> void: RetroAudio.master_volume = v)
		_add_slider_row("Motor & Efekt Sesi", 0.0, 1.0, 0.05, RetroAudio.sfx_volume, func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)), func(v: float) -> void: RetroAudio.sfx_volume = v)
		_add_slider_row("Müzik Sesi", 0.0, 1.0, 0.05, RetroAudio.music_volume, func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)), func(v: float) -> void: RetroAudio.music_volume = v)
