class_name GameUI
extends CanvasLayer

signal start_selected(car_id: String)
signal select_changed(car_id: String)
signal hold(id: String, pressed: bool)
signal camera_toggled
signal menu_requested
signal restart_requested
signal settings_changed(shadows: bool, quality: int)

const SETTINGS_PATH := "user://settings.cfg"

var selected_id := "sedan"
var set_shadows := true
var set_quality := 1
var _main_scr: Control
var _settings_scr: Control
var _select_scr: Control
var _hud: Control
var _wrecked: Control
var _speed_label: Label
var _damage_bar: ProgressBar
var _car_label: Label
var _cards := {}
var _select_marks := {}
var _shadow_btn: Button
var _quality_btn: Button
const QUALITY_NAMES := ["НИЗКОЕ", "СРЕДНЕЕ", "ВЫСОКОЕ"]

func _ready() -> void:
	_load_settings()
	_build_main()
	_build_settings()
	_build_select()
	_build_hud()
	_build_wrecked()
	show_main()

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		set_shadows = cfg.get_value("gfx", "shadows", true)
		set_quality = clampi(int(cfg.get_value("gfx", "quality", 1)), 0, 2)

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("gfx", "shadows", set_shadows)
	cfg.set_value("gfx", "quality", set_quality)
	cfg.save(SETTINGS_PATH)

func _full(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _style(bg: Color, radius := 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb

func _label(text: String, size: int, color := Color.WHITE, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", outline)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _button(text: String, font_size: int, bg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 0.8))
	b.add_theme_stylebox_override("normal", _style(bg, 12))
	b.add_theme_stylebox_override("hover", _style(bg.lightened(0.15), 12))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.25), 12))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b

func _screen_bg() -> Control:
	var scr := Control.new()
	scr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scr)
	_full(scr)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.1, 0.85)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.add_child(bg)
	_full(bg)
	return scr

func _build_main() -> void:
	_main_scr = _screen_bg()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 30
	box.offset_right = -30
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_main_scr.add_child(box)
	box.add_child(_label("ГОНКИ 3D", 46, Color(1.0, 0.82, 0.25), 10))
	box.add_child(_label("ГОРОД • ШОССЕ • ПУСТЫНЯ", 16, Color(0.75, 0.78, 0.85)))
	var play := _button("ИГРАТЬ", 30, Color(0.15, 0.55, 0.2))
	play.custom_minimum_size = Vector2(260, 60)
	var wrap1 := HBoxContainer.new()
	wrap1.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap1.add_child(play)
	box.add_child(wrap1)
	play.pressed.connect(func(): show_menu())
	var opts := _button("НАСТРОЙКИ", 22, Color(0.22, 0.28, 0.4))
	opts.custom_minimum_size = Vector2(200, 48)
	var wrap2 := HBoxContainer.new()
	wrap2.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap2.add_child(opts)
	box.add_child(wrap2)
	opts.pressed.connect(func(): show_settings())
	box.add_child(_label("Палец по экрану — камера. Слева руль, справа газ и тормоз.", 13, Color(0.6, 0.63, 0.7)))

func _build_settings() -> void:
	_settings_scr = _screen_bg()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 30
	box.offset_right = -30
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	_settings_scr.add_child(box)
	box.add_child(_label("НАСТРОЙКИ", 34, Color(1.0, 0.82, 0.25), 8))
	box.add_child(_label("ГРАФИКА", 17, Color(0.7, 0.74, 0.82)))
	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	row1.add_theme_constant_override("separation", 12)
	var l1 := _label("Тени", 19)
	l1.custom_minimum_size.x = 130
	row1.add_child(l1)
	_shadow_btn = _button("ВКЛ" if set_shadows else "ВЫКЛ", 19, Color(0.2, 0.45, 0.3))
	_shadow_btn.custom_minimum_size = Vector2(150, 46)
	_shadow_btn.pressed.connect(_toggle_shadows)
	row1.add_child(_shadow_btn)
	box.add_child(row1)
	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 12)
	var l2 := _label("Качество", 19)
	l2.custom_minimum_size.x = 130
	row2.add_child(l2)
	_quality_btn = _button(QUALITY_NAMES[set_quality], 19, Color(0.25, 0.35, 0.5))
	_quality_btn.custom_minimum_size = Vector2(150, 46)
	_quality_btn.pressed.connect(_toggle_quality)
	row2.add_child(_quality_btn)
	box.add_child(row2)
	box.add_child(_label("Низкое качество — плавнее на слабых телефонах", 13, Color(0.6, 0.63, 0.7)))
	var back := _button("НАЗАД", 22, Color(0.3, 0.3, 0.35))
	back.custom_minimum_size = Vector2(170, 48)
	var wrap := HBoxContainer.new()
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_child(back)
	box.add_child(wrap)
	back.pressed.connect(func(): show_main())

func _toggle_shadows() -> void:
	set_shadows = not set_shadows
	_shadow_btn.text = "ВКЛ" if set_shadows else "ВЫКЛ"
	save_settings()
	settings_changed.emit(set_shadows, set_quality)

func _toggle_quality() -> void:
	set_quality = (set_quality + 1) % 3
	_quality_btn.text = QUALITY_NAMES[set_quality]
	save_settings()
	settings_changed.emit(set_shadows, set_quality)

func _stat_bar(parent: Control, name_text: String, value: float, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := _label(name_text, 13, Color(0.8, 0.82, 0.86))
	l.custom_minimum_size.x = 92
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(l)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(110, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_theme_stylebox_override("background", _style(Color(0.12, 0.13, 0.18), 4))
	bar.add_theme_stylebox_override("fill", _style(color, 4))
	row.add_child(bar)
	parent.add_child(row)

func _card(id: String) -> Button:
	var spec: Dictionary = PlayerCar.CARS[id]
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(252, 0)
	card.add_theme_stylebox_override("normal", _style(Color(0.13, 0.15, 0.2, 0.95), 14))
	card.add_theme_stylebox_override("hover", _style(Color(0.16, 0.19, 0.26, 0.95), 14))
	var sel := _style(Color(0.2, 0.34, 0.5, 0.98), 14)
	card.add_theme_stylebox_override("pressed", sel)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 10
	box.offset_right = -10
	box.offset_top = 8
	box.offset_bottom = -8
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 5)
	var chip := ColorRect.new()
	chip.color = spec["body_color"]
	chip.custom_minimum_size = Vector2(0, 26)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(chip)
	var name_l := _label(spec["display_name"], 19, Color.WHITE)
	box.add_child(name_l)
	_stat_bar(box, "Мощность", clampf(spec["engine_force"] / 14000.0, 0.05, 1.0), Color(0.95, 0.55, 0.15))
	_stat_bar(box, "Скорость", clampf(spec["max_speed_kmh"] / 180.0, 0.05, 1.0), Color(0.2, 0.75, 0.95))
	_stat_bar(box, "Масса", clampf(spec["mass"] / 6000.0, 0.05, 1.0), Color(0.6, 0.6, 0.65))
	var mark := _label("ВЫБРАНО", 13, Color(0.4, 1.0, 0.5))
	_select_marks[id] = mark
	box.add_child(mark)
	card.add_child(box)
	card.pressed.connect(func(): _select(id))
	_cards[id] = card
	return card

func _build_select() -> void:
	_select_scr = _screen_bg()
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 10
	box.offset_bottom = -8
	box.offset_left = 24
	box.offset_right = -24
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	_select_scr.add_child(box)
	box.add_child(_label("ВЫБОР МАШИНЫ", 32, Color(1.0, 0.82, 0.25), 8))
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 18)
	box.add_child(cards)
	cards.add_child(_card("sedan"))
	cards.add_child(_card("truck"))
	var start := _button("ПОЕХАЛИ", 28, Color(0.15, 0.55, 0.2))
	start.custom_minimum_size = Vector2(230, 54)
	var wrap := HBoxContainer.new()
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_child(start)
	box.add_child(wrap)
	start.pressed.connect(func(): start_selected.emit(selected_id))
	var back := _button("НАЗАД", 18, Color(0.3, 0.3, 0.35))
	back.custom_minimum_size = Vector2(150, 42)
	var wrap2 := HBoxContainer.new()
	wrap2.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap2.add_child(back)
	box.add_child(wrap2)
	back.pressed.connect(func(): show_main())

func _select(id: String) -> void:
	selected_id = id
	for key in _select_marks:
		_select_marks[key].visible = key == id
	select_changed.emit(id)

func _hide_all() -> void:
	_main_scr.visible = false
	_settings_scr.visible = false
	_select_scr.visible = false
	_hud.visible = false
	_wrecked.visible = false

func show_main() -> void:
	_hide_all()
	_main_scr.visible = true

func show_settings() -> void:
	_hide_all()
	_settings_scr.visible = true

func show_menu() -> void:
	_hide_all()
	_select_scr.visible = true
	_select(selected_id)

func show_hud(car_name: String) -> void:
	_hide_all()
	_hud.visible = true
	_car_label.text = car_name
	set_speed(0.0)
	set_damage(0.0)

func show_wrecked() -> void:
	_wrecked.visible = true

func _build_hud() -> void:
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_full(_hud)
	var top := HBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 14
	top.offset_right = -14
	top.offset_top = 8
	top.add_theme_constant_override("separation", 8)
	_hud.add_child(top)
	var speed_box := VBoxContainer.new()
	speed_box.add_theme_constant_override("separation", 0)
	top.add_child(speed_box)
	_car_label = _label("", 15, Color(0.85, 0.87, 0.92), 5)
	_car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	speed_box.add_child(_car_label)
	_speed_label = _label("0", 44, Color.WHITE, 8)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	speed_box.add_child(_speed_label)
	var kmh := _label("км/ч", 14, Color(0.8, 0.82, 0.88), 5)
	kmh.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	speed_box.add_child(kmh)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)
	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 6)
	right_box.alignment = BoxContainer.ALIGNMENT_END
	top.add_child(right_box)
	var dmg_l := _label("ЦЕЛОСТНОСТЬ", 12, Color(0.8, 0.82, 0.88), 4)
	right_box.add_child(dmg_l)
	_damage_bar = ProgressBar.new()
	_damage_bar.min_value = 0.0
	_damage_bar.max_value = 1.0
	_damage_bar.value = 0.0
	_damage_bar.show_percentage = false
	_damage_bar.custom_minimum_size = Vector2(150, 12)
	_damage_bar.add_theme_stylebox_override("background", _style(Color(0.1, 0.1, 0.12, 0.8), 4))
	_damage_bar.add_theme_stylebox_override("fill", _style(Color(0.2, 0.85, 0.3), 4))
	right_box.add_child(_damage_bar)
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_child(btn_row)
	var cam_btn := _button("КАМЕРА", 15, Color(0.2, 0.25, 0.35))
	cam_btn.custom_minimum_size = Vector2(90, 34)
	cam_btn.pressed.connect(func(): camera_toggled.emit())
	btn_row.add_child(cam_btn)
	var menu_btn := _button("МЕНЮ", 15, Color(0.25, 0.25, 0.3))
	menu_btn.custom_minimum_size = Vector2(70, 34)
	menu_btn.pressed.connect(func(): menu_requested.emit())
	btn_row.add_child(menu_btn)
	var left_group := Control.new()
	left_group.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	left_group.offset_left = 14
	left_group.offset_top = -112
	left_group.offset_bottom = -14
	left_group.offset_right = 204
	left_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(left_group)
	_touch_hold(left_group, "◀", Vector2(0, 0), Vector2(88, 98), Color(0.18, 0.22, 0.3), 36, "left")
	_touch_hold(left_group, "▶", Vector2(102, 0), Vector2(88, 98), Color(0.18, 0.22, 0.3), 36, "right")
	var right_group := Control.new()
	right_group.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	right_group.offset_left = -252
	right_group.offset_top = -120
	right_group.offset_bottom = -14
	right_group.offset_right = -14
	right_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(right_group)
	_touch_hold(right_group, "ТОРМОЗ", Vector2(0, 0), Vector2(112, 106), Color(0.6, 0.14, 0.1), 19, "brake")
	_touch_hold(right_group, "ГАЗ", Vector2(126, 0), Vector2(112, 106), Color(0.12, 0.5, 0.16), 24, "gas")

func _touch_hold(parent: Control, text: String, pos: Vector2, size: Vector2, bg: Color, font_size: int, id: String) -> void:
	var wrap := Control.new()
	wrap.position = pos
	wrap.size = size
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(wrap)
	var panel := Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", _style(bg, 12))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(panel)
	var label := _label(text, font_size, Color.WHITE)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(label)
	var tsb := TouchScreenButton.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	tsb.shape = shape
	tsb.position = size / 2.0
	wrap.add_child(tsb)
	tsb.pressed.connect(_on_hold_pressed.bind(id, panel, bg))
	tsb.released.connect(_on_hold_released.bind(id, panel, bg))

func _on_hold_pressed(id: String, panel: Panel, bg: Color) -> void:
	panel.add_theme_stylebox_override("panel", _style(bg.lightened(0.3), 12))
	hold.emit(id, true)

func _on_hold_released(id: String, panel: Panel, bg: Color) -> void:
	panel.add_theme_stylebox_override("panel", _style(bg, 12))
	hold.emit(id, false)

func _build_wrecked() -> void:
	_wrecked = Control.new()
	_wrecked.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wrecked)
	_full(_wrecked)
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.02, 0.02, 0.55)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wrecked.add_child(bg)
	_full(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	_wrecked.add_child(box)
	box.add_child(_label("МАШИНА РАЗБИТА", 42, Color(1.0, 0.3, 0.25), 10))
	var again := _button("ИСПЫТАТЬ ЗАНОВО", 24, Color(0.15, 0.55, 0.2))
	again.custom_minimum_size = Vector2(280, 58)
	var wrap := HBoxContainer.new()
	wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	wrap.add_child(again)
	box.add_child(wrap)
	again.pressed.connect(func(): restart_requested.emit())

func set_speed(kmh: float) -> void:
	_speed_label.text = str(int(round(kmh)))

func set_damage(d: float) -> void:
	_damage_bar.value = d
	var fill := _style(Color(0.2, 0.85, 0.3).lerp(Color(0.9, 0.15, 0.1), d), 4)
	_damage_bar.add_theme_stylebox_override("fill", fill)
