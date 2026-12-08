class_name GameUI
extends CanvasLayer

signal start_selected(car_id: String)
signal hold(id: String, pressed: bool)
signal camera_toggled
signal menu_requested
signal restart_requested

var selected_id := "sedan"
var _menu: Control
var _hud: Control
var _wrecked: Control
var _speed_label: Label
var _damage_bar: ProgressBar
var _car_label: Label
var _cards := {}
var _select_marks := {}

func _ready() -> void:
	_build_menu()
	_build_hud()
	_build_wrecked()
	show_menu()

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

func _select(id: String) -> void:
	selected_id = id
	for key in _select_marks:
		_select_marks[key].visible = key == id

func _build_menu() -> void:
	_menu = Control.new()
	_menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_menu)
	_full(_menu)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.1, 0.82)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(bg)
	_full(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 10
	box.offset_bottom = -8
	box.offset_left = 24
	box.offset_right = -24
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	_menu.add_child(box)
	var title := _label("ГОНКИ 3D", 38, Color(1.0, 0.82, 0.25), 8)
	box.add_child(title)
	var sub := _label("GODOT EDITION • ГОРОД, ШОССЕ И ПУСТЫНЯ В ОДНОЙ КАРТЕ", 15, Color(0.75, 0.78, 0.85))
	box.add_child(sub)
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
	var hint := _label("Руль слева, газ и тормоз справа. Палец по экрану — камера.", 13, Color(0.6, 0.63, 0.7))
	box.add_child(hint)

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

func show_menu() -> void:
	_menu.visible = true
	_hud.visible = false
	_wrecked.visible = false
	_select(selected_id)

func show_hud(car_name: String) -> void:
	_menu.visible = false
	_wrecked.visible = false
	_hud.visible = true
	_car_label.text = car_name
	set_speed(0.0)
	set_damage(0.0)

func show_wrecked() -> void:
	_wrecked.visible = true

func set_speed(kmh: float) -> void:
	_speed_label.text = str(int(round(kmh)))

func set_damage(d: float) -> void:
	_damage_bar.value = d
	var fill := _style(Color(0.2, 0.85, 0.3).lerp(Color(0.9, 0.15, 0.1), d), 4)
	_damage_bar.add_theme_stylebox_override("fill", fill)
