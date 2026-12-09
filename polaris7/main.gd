extends Node3D

const WORLD_SIZE := 180.0
const PLAYER_SPEED := 7.0
const MOUSE_SENS := 0.0025

var health := 100
var ammo := 30
var score := 0
var fire_cooldown := 0.0
var enemies: Array[Node3D] = []
var allies: Array[Node3D] = []
var joystick := Vector2.ZERO
var touch_look := Vector2.ZERO

var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var health_label: Label
var ammo_label: Label
var status_label: Label
var crosshair: Label
var fire_button: Button

func _ready():
	randomize()
	create_environment()
	create_player()
	create_airport()
	create_units()
	create_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func create_environment():
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.65, 0.72, 0.82)
	environment.ambient_light_energy = 0.8
	env.environment = environment
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.light_energy = 1.4
	add_child(sun)

func make_box(pos: Vector3, size: Vector3, color: Color):
	var body := StaticBody3D.new()
	body.position = pos

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	mesh.material_override = material
	body.add_child(mesh)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)

	add_child(body)
	return body

func create_airport():
	make_box(Vector3(0, -0.5, 0), Vector3(180, 1, 180), Color(0.28, 0.34, 0.27))

	# Большая взлётная полоса
	make_box(Vector3(0, 0.03, -35), Vector3(150, 0.12, 25), Color(0.13, 0.14, 0.15))

	for i in range(15):
		make_box(
			Vector3(0, 0.1, -104 + i * 9),
			Vector3(2, 0.05, 0.5),
			Color.WHITE
		)

	# Ангары
	make_box(Vector3(-48, 7, 15), Vector3(30, 14, 35), Color(0.42, 0.45, 0.48))
	make_box(Vector3(48, 7, 15), Vector3(30, 14, 35), Color(0.38, 0.42, 0.46))

	# Ангарные ворота
	make_box(Vector3(-48, 3, -2.6), Vector3(18, 6, 0.4), Color(0.16, 0.18, 0.2))
	make_box(Vector3(48, 3, -2.6), Vector3(18, 6, 0.4), Color(0.16, 0.18, 0.2))

	# Диспетчерская вышка
	make_box(Vector3(0, 9, 48), Vector3(5, 18, 5), Color(0.52, 0.55, 0.57))
	make_box(Vector3(0, 19, 48), Vector3(11, 5, 11), Color(0.15, 0.25, 0.32))

	# Терминал
	make_box(Vector3(0, 5, 72), Vector3(45, 10, 15), Color(0.62, 0.64, 0.66))

	# Контейнеры
	for i in range(12):
		var x := randf_range(-75, 75)
		var z := randf_range(-70, 65)
		make_box(
			Vector3(x, 1.2, z),
			Vector3(6, 2.4, 3),
			Color(0.25, 0.36, 0.43)
		)

	# Ограждения по краям
	for x in [-88.0, 88.0]:
		make_box(Vector3(x, 1.5, 0), Vector3(1, 3, 170), Color(0.25, 0.28, 0.3))

func create_player():
	player = CharacterBody3D.new()
	player.position = Vector3(0, 2, 65)
	add_child(player)

	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.9
	player.add_child(collision)

	camera = Camera3D.new()
	camera.position.y = 1.6
	camera.fov = 85
	player.add_child(camera)
	camera.current = true

	var weapon := MeshInstance3D.new()
	var weapon_mesh := BoxMesh.new()
	weapon_mesh.size = Vector3(0.18, 0.18, 0.65)
	weapon.mesh = weapon_mesh
	weapon.position = Vector3(0.35, -0.3, -0.7)

	var weapon_material := StandardMaterial3D.new()
	weapon_material.albedo_color = Color(0.12, 0.16, 0.21)
	weapon.material_override = weapon_material
	camera.add_child(weapon)

func create_units():
	# Союзники
	for i in range(6):
		var ally := create_robot(Color(0.1, 0.4, 1.0))
		ally.position = Vector3(
			randf_range(-20, 20),
			1,
			randf_range(45, 65)
		)
		allies.append(ally)

	# Игровые противники
	for i in range(10):
		var enemy := create_robot(Color(1.0, 0.28, 0.12))
		enemy.position = Vector3(
			randf_range(-70, 70),
			1,
			randf_range(-65, 25)
		)
		enemies.append(enemy)

func create_robot(color: Color) -> CharacterBody3D:
	var robot := CharacterBody3D.new()

	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	mesh.mesh = capsule

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.55
	material.roughness = 0.4
	mesh.material_override = material
	mesh.position.y = 0.9
	robot.add_child(mesh)

	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	collision.shape = shape
	collision.position.y = 0.9
	robot.add_child(collision)

	add_child(robot)
	return robot

func create_hud():
	hud = CanvasLayer.new()
	add_child(hud)

	health_label = Label.new()
	health_label.position = Vector2(20, 20)
	health_label.add_theme_font_size_override("font_size", 25)
	hud.add_child(health_label)

	ammo_label = Label.new()
	ammo_label.position = Vector2(20, 55)
	ammo_label.add_theme_font_size_override("font_size", 22)
	hud.add_child(ammo_label)

	status_label = Label.new()
	status_label.position = Vector2(20, 95)
	status_label.add_theme_font_size_override("font_size", 19)
	hud.add_child(status_label)

	crosshair = Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.add_theme_font_size_override("font_size", 32)
	hud.add_child(crosshair)

	fire_button = Button.new()
	fire_button.text = "ОГОНЬ"
	fire_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fire_button.position = Vector2(-125, -110)
	fire_button.size = Vector2(105, 75)
	fire_button.pressed.connect(shoot)
	hud.add_child(fire_button)

	update_hud()

func update_hud():
	health_label.text = "ЗДОРОВЬЕ: %d" % health
	ammo_label.text = "ЭНЕРГИЯ: %d" % ammo
	status_label.text = "ЦЕЛИ: %d | ОЧКИ: %d" % [enemies.size(), score]

func _unhandled_input(event):
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			player.rotate_y(-event.relative.x * MOUSE_SENS)
			camera.rotate_x(-event.relative.y * MOUSE_SENS)
			camera.rotation.x = clamp(camera.rotation.x, -1.5, 1.5)

	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.keycode == KEY_SPACE:
			shoot()

func _physics_process(delta):
	fire_cooldown = maxf(0.0, fire_cooldown - delta)

	var direction := Vector3.ZERO

	if Input.is_key_pressed(KEY_W):
		direction.z -= 1
	if Input.is_key_pressed(KEY_S):
		direction.z += 1
	if Input.is_key_pressed(KEY_A):
		direction.x -= 1
	if Input.is_key_pressed(KEY_D):
		direction.x += 1

	direction = direction.normalized()
	var movement := player.global_transform.basis * direction

	player.velocity.x = movement.x * PLAYER_SPEED
	player.velocity.z = movement.z * PLAYER_SPEED

	if not player.is_on_floor():
		player.velocity.y -= 20.0 * delta
	else:
		player.velocity.y = 0

	player.move_and_slide()

	for enemy in enemies:
		if is_instance_valid(enemy):
			var distance := enemy.global_position.distance_to(player.global_position)
			if distance < 22:
				var dir := (player.global_position - enemy.global_position).normalized()
				enemy.velocity.x = -dir.x * 2.0
				enemy.velocity.z = -dir.z * 2.0
				enemy.move_and_slide()

	for ally in allies:
		if is_instance_valid(ally):
			var target := player.global_position + Vector3(
				randf_range(-3, 3), 0, randf_range(3, 6)
			)
			var dir := target - ally.global_position
			if dir.length() > 5:
				ally.velocity.x = dir.normalized().x * 3
				ally.velocity.z = dir.normalized().z * 3
				ally.move_and_slide()

func shoot():
	if ammo <= 0 or fire_cooldown > 0:
		return

	ammo -= 1
	fire_cooldown = 0.25

	var space := get_world_3d().direct_space_state
	var from := camera.global_position
	var to := from + (-camera.global_transform.basis.z * 100)

	var query := PhysicsRayQueryParameters3D.create(from, to)
	var result := space.intersect_ray(query)

	if result:
		var target = result.collider
		if target is CharacterBody3D and enemies.has(target):
			enemies.erase(target)
			target.queue_free()
			score += 100

	update_hud()

func _process(_delta):
	if health <= 0:
		status_label.text = "МИССИЯ ПРОВАЛЕНА"
