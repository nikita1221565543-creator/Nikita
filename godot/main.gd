extends Node3D

enum GameMode { MENU, PLAY, WRECKED }

var mode := GameMode.MENU
var car: PlayerCar
var current_id := "sedan"
var controls := {"gas": false, "brake": false, "left": false, "right": false}
var cam_mode := 0
var ui: GameUI
var cam: Camera3D
var orbit_yaw := 0.0
var orbit_pitch := 0.28
var shake := 0.0
var menu_time := 0.0
var preview: PlayerCar
var sun: DirectionalLight3D
var _traffic_snapshot := PackedVector3Array()

func _ready() -> void:
	sun = WorldBuilder.build(self)
	ui = GameUI.new()
	add_child(ui)
	ui.start_selected.connect(_on_start)
	ui.hold.connect(_on_hold)
	ui.camera_toggled.connect(_on_camera)
	ui.menu_requested.connect(_on_menu)
	ui.restart_requested.connect(_on_restart)
	ui.settings_changed.connect(_apply_settings)
	ui.select_changed.connect(_on_select_changed)
	_apply_settings(ui.set_shadows, ui.set_quality)
	WorldBuilder.spawn_traffic(self)

func _apply_settings(shadows: bool, quality: int) -> void:
	if sun != null:
		sun.shadow_enabled = shadows
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.55, 0.75, 1.0][quality]
	if cam == null:
		cam = Camera3D.new()
		cam.fov = 72.0
		add_child(cam)
		cam.current = true
		_spawn_preview("sedan")

func _on_select_changed(id: String) -> void:
	if mode == GameMode.MENU:
		_spawn_preview(id)

func _spawn_preview(id: String) -> void:
	if preview != null:
		preview.queue_free()
		preview = null
	preview = PlayerCar.create(id)
	preview.position = Vector3(0, 1.4, 0)
	add_child(preview)

func _on_start(id: String) -> void:
	current_id = id
	if preview != null:
		preview.queue_free()
		preview = null
	if car != null:
		car.queue_free()
		car = null
	car = PlayerCar.create(id)
	car.position = Vector3(0, 1.2, 20)
	add_child(car)
	car.impacted.connect(_on_impact)
	car.wrecked.connect(_on_wrecked)
	for key in controls:
		controls[key] = false
	cam_mode = 0
	orbit_yaw = 0.0
	orbit_pitch = 0.28
	mode = GameMode.PLAY
	ui.show_hud(car.spec["display_name"])

func _on_hold(id: String, pressed: bool) -> void:
	controls[id] = pressed

func _on_camera() -> void:
	cam_mode = (cam_mode + 1) % 2

func _on_menu() -> void:
	if car != null:
		car.queue_free()
		car = null
	for key in controls:
		controls[key] = false
	mode = GameMode.MENU
	_spawn_preview(current_id)
	ui.show_menu()

func _on_restart() -> void:
	if car != null:
		car.queue_free()
	car = PlayerCar.create(current_id)
	car.position = Vector3(0, 1.2, 20)
	add_child(car)
	car.impacted.connect(_on_impact)
	car.wrecked.connect(_on_wrecked)
	for key in controls:
		controls[key] = false
	mode = GameMode.PLAY
	ui.show_hud(car.spec["display_name"])

func _on_impact(world_pos: Vector3, strength: float) -> void:
	shake = clampf(strength / 30.0, 0.1, 1.0)

func _on_wrecked() -> void:
	mode = GameMode.WRECKED
	ui.show_wrecked()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag and mode != GameMode.MENU:
		orbit_yaw -= event.relative.x * 0.006
		orbit_pitch = clampf(orbit_pitch + event.relative.y * 0.005, -0.15, 1.1)

func _process(dt: float) -> void:
	shake = maxf(0.0, shake - dt * 2.5)
	if car != null:
		car.controls = controls
	if mode == GameMode.MENU:
		menu_time += dt
		var target := Vector3(0, 1.4, 0)
		var ang := menu_time * 0.35
		var pos := target + Vector3(cos(ang) * 8.0, 2.6, sin(ang) * 8.0)
		cam.global_position = cam.global_position.lerp(pos, 1.0 - exp(-4.0 * dt))
		cam.look_at(target + Vector3(0, 0.7, 0))
		return
	if car == null:
		return
	orbit_yaw = lerpf(orbit_yaw, 0.0, 1.0 - exp(-0.5 * dt))
	var speed := car.get_speed_kmh()
	ui.set_speed(speed)
	ui.set_damage(car.damage)
	var cam_pos: Vector3
	var look_pos: Vector3
	if cam_mode == 0:
		var fwd := -car.global_transform.basis.z
		var dir := Basis(Vector3.UP, orbit_yaw) * fwd
		dir = dir.rotated(car.global_transform.basis.x, orbit_pitch * 0.7).normalized()
		var dist: float = car.spec["length"] * 0.55 + 3.5 + speed * 0.02
		var lift: float = car.spec["length"] * 0.14 + 1.6 + orbit_pitch * 2.0
		cam_pos = car.global_position - dir * dist + Vector3(0, lift, 0)
		look_pos = car.global_position + Vector3(0, 1.1, 0) + fwd * car.spec["length"] * 0.3
	else:
		var cpos: Vector3 = car.spec["cockpit"]
		cam_pos = car.to_global(cpos)
		var fwd2 := -car.global_transform.basis.z
		var dir2 := Basis(Vector3.UP, orbit_yaw) * fwd2
		look_pos = cam_pos + dir2 * 10.0 - Vector3(0, orbit_pitch * 4.0, 0)
	var w := 1.0 - exp(-10.0 * dt)
	cam.global_position = cam.global_position.lerp(cam_pos, w)
	if shake > 0.0:
		cam.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake * 0.25
	cam.look_at(look_pos)
