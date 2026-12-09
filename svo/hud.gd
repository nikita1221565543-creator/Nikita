extends CanvasLayer

var main: Node3D
var root: Control
var joystick_base: Control
var joystick_knob: Control
var joy_touch_idx := -1
var joy_origin := Vector2.ZERO
var look_touch_idx := -1
var look_last := Vector2.ZERO
var fire_btn: Button
var ads_btn: Button
var jump_btn: Button
var crouch_btn: Button
var reload_btn: Control
var weapon_btn: Control
var drone_btn: Control
var drone_up_btn: Control
var drone_down_btn: Control
var drone_boom_btn: Control
var fpv_label: Label
var health_bar: ColorRect
var health_bar_bg: ColorRect
var health_label: Label
var protect_label: Label
var ammo_label: Label
var weapon_label: Label
var point_a: Label
var point_b: Label
var cap_bar: ProgressBar
var ticket_label: Label
var feed_box: VBoxContainer
var hitmarker: Label
var dmg_overlay: ColorRect
var death_panel: Control
var death_label: Label
var end_panel: Control
var msg_panel: Control
var msg_label: Label
var menu_layer: CanvasLayer
var obj_label: Label
var sub_label: Label
var cmd_fol_btn: Control
var cmd_adv_btn: Control
var cmd_heal_btn: Control
var gren_btn: Control
var grab_btn: Control
var transport_panel: Control

func _ready() -> void:
	layer = 3

func build_menu(menu_layer: CanvasLayer) -> void:
	self.menu_layer = menu_layer
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.05, 0.07, 0.92)
	menu_layer.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 40
	box.offset_bottom = -30
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	menu_layer.add_child(box)
	var title := Label.new()
	title.text = "СВО"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "МИССИИ · ОТРЯД · FPV-ДРОНЫ · АРТИЛЛЕРИЯ · ТАНКИ"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 17)
	sub.add_theme_color_override("font_color", Color(0.65, 0.68, 0.72))
	box.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 24)
	box.add_child(spacer)
	var m1 := _menu_button("МИССИЯ 1 — ВЫСАДКА", Color(0.85, 0.32, 0.16))
	m1.pressed.connect(func():
		Sfx.play("click", -6.0)
		main.start_match("m1")
	)
	box.add_child(m1)
	var m2 := _menu_button("МИССИЯ 2 — АЭРОДРОМ", Color(0.16, 0.45, 0.62))
	m2.pressed.connect(func():
		Sfx.play("click", -6.0)
		main.start_match("m2")
	)
	box.add_child(m2)
	var sbx := _menu_button("ПЕСОЧНИЦА — ВОЛНЫ", Color(0.2, 0.5, 0.28))
	sbx.pressed.connect(func():
		Sfx.play("click", -6.0)
		main.start_match("sandbox")
	)
	box.add_child(sbx)
	var settings_b := _menu_button("НАСТРОЙКИ", Color(0.16, 0.3, 0.42))
	settings_b.pressed.connect(func():
		Sfx.play("click", -8.0)
		_open_settings(menu_layer)
	)
	box.add_child(settings_b)
	var help := Label.new()
	help.text = "Левая половина экрана — джойстик хода\nПравая половина — обзор камеры\nОгонь · прицел · прыжок · присесть · перезарядка · смена оружия — кнопки справа"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", Color(0.5, 0.53, 0.58))
	box.add_child(help)

func _menu_button(text: String, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 62)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_left = 12
	sb.corner_radius_bottom_right = 12
	b.add_theme_stylebox_override("normal", sb)
	var sb2: StyleBoxFlat = sb.duplicate()
	sb2.bg_color = col.lightened(0.2)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	return b

var settings_panel: Control = null

func _open_settings(menu_layer: CanvasLayer) -> void:
	if settings_panel != null:
		menu_layer.remove_child(settings_panel)
		settings_panel.queue_free()
		settings_panel = null
		return
	settings_panel = PanelContainer.new()
	settings_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_panel.offset_left = 220
	settings_panel.offset_right = -220
	settings_panel.offset_top = 90
	settings_panel.offset_bottom = -90
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.11, 0.14, 0.98)
	sb.corner_radius_top_left = 16
	sb.corner_radius_top_right = 16
	sb.corner_radius_bottom_left = 16
	sb.corner_radius_bottom_right = 16
	(settings_panel as PanelContainer).add_theme_stylebox_override("panel", sb)
	menu_layer.add_child(settings_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	settings_panel.add_child(v)
	var t := Label.new()
	t.text = "НАСТРОЙКИ"
	t.add_theme_font_size_override("font_size", 26)
	v.add_child(t)
	var sens_row := HBoxContainer.new()
	v.add_child(sens_row)
	var sens_l := Label.new()
	sens_l.text = "Чувствительность"
	sens_l.custom_minimum_size = Vector2(260, 0)
	sens_row.add_child(sens_l)
	var sens := HSlider.new()
	sens.min_value = 0.4
	sens.max_value = 2.5
	sens.step = 0.1
	sens.value = main.settings["sensitivity"]
	sens.custom_minimum_size = Vector2(240, 30)
	sens.value_changed.connect(func(val): main.settings["sensitivity"] = val)
	sens_row.add_child(sens)
	var sh_row := HBoxContainer.new()
	v.add_child(sh_row)
	var sh_l := Label.new()
	sh_l.text = "Тени"
	sh_l.custom_minimum_size = Vector2(260, 0)
	sh_row.add_child(sh_l)
	var sh := CheckButton.new()
	sh.button_pressed = main.settings["shadows"]
	sh.toggled.connect(func(on): main.settings["shadows"] = on)
	sh_row.add_child(sh)
	var close := _menu_button("ГОТОВО", Color(0.16, 0.42, 0.24))
	close.pressed.connect(func():
		main.save_settings()
		menu_layer.remove_child(settings_panel)
		settings_panel.queue_free()
		settings_panel = null
	)
	v.add_child(close)

func enter_match() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_hud()
	_build_controls()

func exit_match() -> void:
	if root != null:
		root.queue_free()
		root = null
	joy_touch_idx = -1
	look_touch_idx = -1

func _build_hud() -> void:
	health_bar_bg = ColorRect.new()
	health_bar_bg.color = Color(0.1, 0.1, 0.12, 0.75)
	health_bar_bg.position = Vector2(24, 468)
	health_bar_bg.size = Vector2(250, 22)
	root.add_child(health_bar_bg)
	health_bar = ColorRect.new()
	health_bar.color = Color(0.25, 0.85, 0.35)
	health_bar.position = Vector2(26, 470)
	health_bar.size = Vector2(246, 18)
	root.add_child(health_bar)
	health_label = Label.new()
	health_label.position = Vector2(24, 440)
	health_label.add_theme_font_size_override("font_size", 16)
	health_label.add_theme_color_override("font_color", Color(0.9, 0.92, 0.9))
	root.add_child(health_label)
	protect_label = Label.new()
	protect_label.position = Vector2(24, 505)
	protect_label.add_theme_font_size_override("font_size", 15)
	protect_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	protect_label.visible = false
	root.add_child(protect_label)
	ammo_label = Label.new()
	ammo_label.position = Vector2(700, 440)
	ammo_label.add_theme_font_size_override("font_size", 34)
	ammo_label.add_theme_color_override("font_color", Color(0.95, 0.93, 0.85))
	root.add_child(ammo_label)
	weapon_label = Label.new()
	weapon_label.position = Vector2(700, 480)
	weapon_label.add_theme_font_size_override("font_size", 16)
	weapon_label.add_theme_color_override("font_color", Color(0.6, 0.62, 0.66))
	root.add_child(weapon_label)
	point_a = _point_label(Vector2(370, 14))
	point_b = _point_label(Vector2(540, 14))
	root.add_child(point_a)
	root.add_child(point_b)
	point_a.visible = false
	point_b.visible = false
	cap_bar = ProgressBar.new()
	cap_bar.position = Vector2(390, 56)
	cap_bar.size = Vector2(180, 10)
	cap_bar.min_value = 0
	cap_bar.max_value = 1
	cap_bar.show_percentage = false
	cap_bar.visible = false
	root.add_child(cap_bar)
	ticket_label = Label.new()
	ticket_label.position = Vector2(390, 70)
	ticket_label.add_theme_font_size_override("font_size", 15)
	ticket_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	root.add_child(ticket_label)
	obj_label = Label.new()
	obj_label.position = Vector2(200, 40)
	obj_label.size = Vector2(560, 30)
	obj_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obj_label.add_theme_font_size_override("font_size", 18)
	obj_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	root.add_child(obj_label)
	sub_label = Label.new()
	sub_label.position = Vector2(120, 8)
	sub_label.size = Vector2(720, 26)
	sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_label.add_theme_font_size_override("font_size", 16)
	sub_label.add_theme_color_override("font_color", Color(0.75, 0.92, 1.0))
	sub_label.modulate.a = 0.0
	root.add_child(sub_label)
	msg_label = Label.new()
	msg_label.position = Vector2(240, 170)
	msg_label.size = Vector2(480, 40)
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.add_theme_font_size_override("font_size", 30)
	msg_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.8))
	msg_label.modulate.a = 0.0
	msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(msg_label)
	feed_box = VBoxContainer.new()
	feed_box.position = Vector2(690, 90)
	feed_box.add_theme_constant_override("separation", 2)
	root.add_child(feed_box)
	hitmarker = Label.new()
	hitmarker.text = "×"
	hitmarker.set_anchors_preset(Control.PRESET_CENTER)
	hitmarker.add_theme_font_size_override("font_size", 42)
	hitmarker.add_theme_color_override("font_color", Color(1, 0.95, 0.6, 0.0))
	hitmarker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hitmarker)
	dmg_overlay = ColorRect.new()
	dmg_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	dmg_overlay.color = Color(0.8, 0.05, 0.02, 0.0)
	dmg_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dmg_overlay)
	death_panel = Control.new()
	death_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_panel.visible = false
	root.add_child(death_panel)
	var dp_bg := ColorRect.new()
	dp_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dp_bg.color = Color(0.25, 0.02, 0.02, 0.45)
	death_panel.add_child(dp_bg)
	death_label = Label.new()
	death_label.set_anchors_preset(Control.PRESET_CENTER)
	death_label.add_theme_font_size_override("font_size", 30)
	death_label.add_theme_color_override("font_color", Color(1, 0.9, 0.9))
	death_panel.add_child(death_label)
	end_panel = null

func _point_label(pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override("font_size", 30)
	l.add_theme_color_override("font_color", Color(0.9, 0.85, 0.3))
	return l

func _build_controls() -> void:
	joystick_base = Control.new()
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joystick_base)
	var base_dot := ColorRect.new()
	base_dot.color = Color(1, 1, 1, 0.12)
	base_dot.size = Vector2(140, 140)
	base_dot.position = Vector2(-70, -70)
	base_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_base.add_child(base_dot)
	joystick_knob = Control.new()
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_base.add_child(joystick_knob)
	var knob_dot := ColorRect.new()
	knob_dot.color = Color(1, 1, 1, 0.3)
	knob_dot.size = Vector2(60, 60)
	knob_dot.position = Vector2(-30, -30)
	knob_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joystick_knob.add_child(knob_dot)
	joystick_base.visible = false
	fire_btn = _touch_button("ОГОНЬ", Vector2(790, 350), Vector2(150, 110), Color(0.8, 0.2, 0.1, 0.6))
	fire_btn.button_down.connect(func():
		if main.player != null and main.player.alive:
			main.player.firing = true
	)
	fire_btn.button_up.connect(func():
		if main.player != null:
			main.player.firing = false
	)
	ads_btn = _touch_button("ПРИЦЕЛ", Vector2(660, 400), Vector2(110, 70), Color(0.2, 0.35, 0.6, 0.6))
	ads_btn.button_down.connect(func():
		if main.player != null and main.player.alive:
			main.player.ads = not main.player.ads
			Sfx.play("click", -14.0)
	)
	jump_btn = _touch_button("ПРЫЖОК", Vector2(660, 240), Vector2(110, 70), Color(0.25, 0.3, 0.25, 0.6))
	jump_btn.button_down.connect(func():
		if main.player != null and main.player.alive and main.player.is_on_floor():
			main.player.velocity.y = 4.8
	)
	crouch_btn = _touch_button("СЕСТЬ", Vector2(540, 400), Vector2(100, 70), Color(0.3, 0.3, 0.2, 0.6))
	crouch_btn.button_down.connect(func():
		if main.player != null and main.player.alive:
			main.player.crouching = not main.player.crouching
	)
	reload_btn = _touch_button("ЗАРЯДИТЬ", Vector2(540, 320), Vector2(100, 60), Color(0.35, 0.3, 0.15, 0.6))
	reload_btn.button_down.connect(func():
		if main.player != null and main.player.alive:
			main.player.start_reload()
	)
	weapon_btn = _touch_button("ОРУЖИЕ", Vector2(540, 240), Vector2(100, 60), Color(0.2, 0.35, 0.35, 0.6))
	weapon_btn.button_down.connect(func():
		if main.player != null and main.player.alive:
			main.player.cycle_weapon()
	)
	drone_btn = _touch_button("FPV ДРОН", Vector2(440, 320), Vector2(90, 60), Color(0.55, 0.38, 0.08, 0.6))
	drone_btn.button_down.connect(func():
		if main != null:
			main.try_spawn_drone()
	)
	drone_up_btn = _touch_button("ВВЕРХ", Vector2(790, 230), Vector2(110, 70), Color(0.2, 0.45, 0.25, 0.6))
	drone_up_btn.button_down.connect(func():
		if main.drone != null:
			main.drone.vert = 1.0
	)
	drone_up_btn.button_up.connect(func():
		if main.drone != null:
			main.drone.vert = 0.0
	)
	drone_down_btn = _touch_button("ВНИЗ", Vector2(790, 390), Vector2(110, 70), Color(0.2, 0.4, 0.5, 0.6))
	drone_down_btn.button_down.connect(func():
		if main.drone != null:
			main.drone.vert = -1.0
	)
	drone_down_btn.button_up.connect(func():
		if main.drone != null:
			main.drone.vert = 0.0
	)
	drone_boom_btn = _touch_button("БАБАХ", Vector2(660, 320), Vector2(110, 70), Color(0.85, 0.35, 0.05, 0.7))
	drone_boom_btn.button_down.connect(func():
		if main != null:
			main.drone_detonate()
	)
	fpv_label = Label.new()
	fpv_label.position = Vector2(330, 96)
	fpv_label.add_theme_font_size_override("font_size", 16)
	fpv_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.65))
	fpv_label.visible = false
	root.add_child(fpv_label)
	set_drone_mode(false)
	cmd_fol_btn = _touch_button("КО МНЕ", Vector2(330, 240), Vector2(100, 60), Color(0.2, 0.4, 0.2, 0.6))
	cmd_fol_btn.button_down.connect(func():
		if main != null:
			main.cmd_order("fol")
	)
	cmd_adv_btn = _touch_button("ВПЕРЁД", Vector2(330, 320), Vector2(100, 60), Color(0.45, 0.35, 0.1, 0.6))
	cmd_adv_btn.button_down.connect(func():
		if main != null:
			main.cmd_order("adv")
	)
	cmd_heal_btn = _touch_button("ЛЕЧИТЬ", Vector2(330, 400), Vector2(100, 60), Color(0.5, 0.2, 0.2, 0.6))
	cmd_heal_btn.button_down.connect(func():
		if main != null:
			main.heal_ally()
	)
	gren_btn = _touch_button("БРОСОК", Vector2(660, 160), Vector2(110, 60), Color(0.3, 0.42, 0.18, 0.6))
	gren_btn.button_down.connect(func():
		if main.player != null and main.player.alive:
			main.player.try_throw_grenade()
	)
	grab_btn = _touch_button("ЗА ПЕРЕКЛАДИНУ", Vector2(330, 420), Vector2(340, 80), Color(0.75, 0.55, 0.1, 0.75))
	grab_btn.add_theme_font_size_override("font_size", 22)
	grab_btn.button_down.connect(func():
		if main != null:
			main.hold_grab = true
	)
	grab_btn.button_up.connect(func():
		if main != null:
			main.hold_grab = false
	)
	grab_btn.visible = false
	transport_panel = Control.new()
	transport_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	transport_panel.visible = false
	root.add_child(transport_panel)
	var tp_bg := ColorRect.new()
	tp_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	tp_bg.color = Color(0.02, 0.03, 0.04, 0.55)
	tp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transport_panel.add_child(tp_bg)
	var tp_box := VBoxContainer.new()
	tp_box.set_anchors_preset(Control.PRESET_CENTER)
	tp_box.alignment = BoxContainer.ALIGNMENT_CENTER
	tp_box.add_theme_constant_override("separation", 14)
	transport_panel.add_child(tp_box)
	var tp_title := Label.new()
	tp_title.text = "ВЫБЕРИ ТРАНСПОРТ"
	tp_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tp_title.add_theme_font_size_override("font_size", 30)
	tp_box.add_child(tp_title)
	for pair in [["ВЕРТОЛЁТ", "heli"], ["ТАНК", "tank"], ["ГРУЗОВИК", "truck"]]:
		var b := _menu_button(pair[0], Color(0.25, 0.35, 0.45))
		var kind: String = pair[1]
		b.pressed.connect(func():
			Sfx.play("click", -6.0)
			main.choose_transport(kind)
		)
		tp_box.add_child(b)

func set_drone_mode(on: bool) -> void:
	for b in [fire_btn, ads_btn, jump_btn, crouch_btn, reload_btn, weapon_btn, drone_btn, gren_btn, cmd_fol_btn, cmd_adv_btn, cmd_heal_btn]:
		if b != null:
			b.visible = not on
	for b in [drone_up_btn, drone_down_btn, drone_boom_btn]:
		if b != null:
			b.visible = on
	if fpv_label != null:
		fpv_label.visible = on

func update_drone(alt: float, t: float) -> void:
	if fpv_label != null:
		fpv_label.text = "FPV · высота " + str(snapped(alt, 0.1)) + " м · сигнал " + str(snapped(t, 0.5)) + " с"

func _touch_button(text: String, pos: Vector2, size: Vector2, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.corner_radius_top_left = 14
	sb.corner_radius_top_right = 14
	sb.corner_radius_bottom_left = 14
	sb.corner_radius_bottom_right = 14
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	var sb2: StyleBoxFlat = sb.duplicate()
	sb2.bg_color = Color(col.r + 0.15, col.g + 0.15, col.b + 0.15, col.a + 0.2)
	b.add_theme_stylebox_override("pressed", sb2)
	root.add_child(b)
	return b

func _gui_input(_e: InputEvent) -> void:
	pass

func _input(event: InputEvent) -> void:
	if main.state != "playing" or root == null:
		return
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event
		var vp := root.get_viewport_rect().size
		if t.pressed:
			if t.position.x < vp.x * 0.45 and joy_touch_idx == -1:
				joy_touch_idx = t.index
				joy_origin = t.position
				joystick_base.position = t.position
				joystick_base.visible = true
			elif t.position.x >= vp.x * 0.45 and look_touch_idx == -1 and not _over_button(t.position):
				look_touch_idx = t.index
				look_last = t.position
		else:
			if t.index == joy_touch_idx:
				joy_touch_idx = -1
				joystick_base.visible = false
				if main.player != null:
					main.player.move_vec = Vector2.ZERO
			elif t.index == look_touch_idx:
				look_touch_idx = -1
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event
		if d.index == joy_touch_idx:
			var delta := d.position - joy_origin
			if delta.length() > 70.0:
				delta = delta.normalized() * 70.0
			joystick_knob.position = delta
			if main.player != null:
				main.player.move_vec = Vector2(delta.x / 70.0, delta.y / 70.0)
		elif d.index == look_touch_idx:
			if main.player != null:
				main.player.look_delta += d.position - look_last
			look_last = d.position

func _over_button(pos: Vector2) -> bool:
	for b in [fire_btn, ads_btn, jump_btn, crouch_btn, reload_btn, weapon_btn, drone_btn, drone_up_btn, drone_down_btn, drone_boom_btn, cmd_fol_btn, cmd_adv_btn, cmd_heal_btn, gren_btn, grab_btn]:
		if b != null and b.visible and b.get_global_rect().has_point(pos):
			return true
	return false

func update_objective(text: String) -> void:
	if obj_label != null and obj_label.text != text:
		obj_label.text = text

func update_counter(text: String) -> void:
	if ticket_label != null and ticket_label.text != text:
		ticket_label.text = text

func flash_msg(text: String) -> void:
	if msg_label == null:
		return
	msg_label.text = text
	msg_label.modulate.a = 1.0
	var tw := msg_label.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(msg_label, "modulate:a", 0.0, 0.8)

func say(nm: String, text: String) -> void:
	if sub_label == null:
		return
	sub_label.text = nm + ": " + text
	sub_label.modulate.a = 1.0
	var tw := sub_label.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(sub_label, "modulate:a", 0.0, 0.6)

func set_heli_hold(on: bool) -> void:
	if grab_btn != null:
		grab_btn.visible = on

func show_transport_choice(on: bool) -> void:
	if transport_panel != null:
		transport_panel.visible = on

func update_health(hp: float) -> void:
	if health_bar == null:
		return
	if health_bar != null:
		health_bar.size.x = 246.0 * clampf(hp / 100.0, 0.0, 1.0)
		health_bar.color = Color(0.25, 0.85, 0.35) if hp > 40 else Color(0.9, 0.25, 0.15)
		health_label.text = "ЗДОРОВЬЕ " + str(int(hp))

func update_protect(t: float) -> void:
	if protect_label == null:
		return
	if t > 0.0:
		protect_label.visible = true
		protect_label.text = "ЗАЩИТА СПАВНА: " + str(int(ceilf(t))) + " с — вы неуязвимы, пока не выстрелите"
	else:
		protect_label.visible = false

func update_ammo(mag: int, reserve: int) -> void:
	if ammo_label == null:
		return
	ammo_label.text = str(mag) + " / " + str(reserve)
	weapon_label.text = main.player.WEAPONS[main.player.weapon_idx]["name"]

func update_points(points: Array, tickets: Array, player: Node3D) -> void:
	var total_hold := 0.0
	for i in points.size():
		var p: Dictionary = points[i]
		var lbl: Label = point_a if i == 0 else point_b
		var col: Color
		if p["owner_team"] == 0:
			col = Color(0.3, 0.6, 1.0)
		elif p["owner_team"] == 1:
			col = Color(1.0, 0.3, 0.25)
		else:
			col = Color(0.9, 0.85, 0.3)
		lbl.add_theme_color_override("font_color", col)
		var prog: float = p["progress"]
		lbl.text = p["name"] + ("  ▲" if prog > 0.52 else "  ▼" if prog < 0.48 else "")
		total_hold = prog if i == 0 else total_hold
	if cap_bar != null:
		var nearest := 0.5
		var shown := false
		for p in points:
			if player != null and is_instance_valid(player) and player.global_position.distance_to(p["pos"]) < p["radius"]:
				shown = true
				nearest = p["progress"]
		cap_bar.visible = shown
		cap_bar.value = nearest
		if nearest > 0.5:
			(cap_bar as ProgressBar).modulate = Color(0.3, 0.6, 1.0)
		else:
			(cap_bar as ProgressBar).modulate = Color(1.0, 0.35, 0.3)
	if ticket_label != null:
		ticket_label.text = "СВОИ " + str(tickets[0]) + "   •   ПРОТИВНИК " + str(tickets[1])

func point_flash(idx: int, team: int) -> void:
	var lbl: Label = point_a if idx == 0 else point_b
	if lbl != null:
		var tw := lbl.create_tween()
		lbl.modulate = Color(2.5, 2.5, 2.5)
		tw.tween_property(lbl, "modulate", Color(1, 1, 1), 0.6)

func push_feed(name: String, team: int) -> void:
	if feed_box == null:
		return
	var l := Label.new()
	l.text = ("🔵 " if team == 0 else "🔴 ") + name + " погиб"
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85, 0.9))
	feed_box.add_child(l)
	if feed_box.get_child_count() > 5:
		var first: Node = feed_box.get_child(0)
		feed_box.remove_child(first)
		first.queue_free()
	var t := get_tree().create_timer(4.0)
	t.timeout.connect(func():
		if is_instance_valid(l):
			l.queue_free()
	)

func show_hitmarker(headshot: bool) -> void:
	if hitmarker == null:
		return
	hitmarker.add_theme_color_override("font_color", Color(1, 0.3, 0.2, 1.0) if headshot else Color(1, 0.95, 0.6, 0.9))
	hitmarker.scale = Vector2(1.4, 1.4)
	var tw := hitmarker.create_tween()
	tw.tween_property(hitmarker, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func(): hitmarker.modulate.a = 1.0)

func damage_flash() -> void:
	if dmg_overlay == null:
		return
	dmg_overlay.color.a = 0.35
	var tw := dmg_overlay.create_tween()
	tw.tween_property(dmg_overlay, "color:a", 0.0, 0.5)

func show_death() -> void:
	if death_panel != null:
		death_panel.visible = true

func hide_death() -> void:
	if death_panel != null:
		death_panel.visible = false

func update_death(seconds: float) -> void:
	if death_label != null and death_panel != null and death_panel.visible:
		death_label.text = "ВЫ ПОГИБЛИ\nВозрождение через " + str(int(seconds))

func show_end(win: bool, reason: String) -> void:
	if end_panel != null:
		return
	end_panel = Control.new()
	end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(end_panel)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.1, 0.04, 0.85) if win else Color(0.12, 0.02, 0.02, 0.85)
	end_panel.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	end_panel.add_child(box)
	var t := Label.new()
	t.text = "ПОБЕДА!" if win else "ПОРАЖЕНИЕ"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 56)
	t.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5) if win else Color(1.0, 0.4, 0.35))
	box.add_child(t)
	var r := Label.new()
	r.text = reason
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_theme_font_size_override("font_size", 20)
	r.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	box.add_child(r)
	var back := _menu_button("В МЕНЮ", Color(0.25, 0.28, 0.34))
	back.pressed.connect(func():
		main.state = "menu"
		exit_match()
		end_panel.queue_free()
		end_panel = null
		main.back_to_menu()
	)
	box.add_child(back)
