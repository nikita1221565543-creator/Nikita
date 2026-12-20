extends Node3D

# ============================================================
# ROAD PHYSICS EXTREME SIMULATOR
# GODOT 4.x — SINGLE FILE PROJECT
# ============================================================

const CAR_DATA := [
	{"name":"Седан","mass":1300.0,"power":4200.0,"size":Vector3(1.8,0.65,4.4),"wheel":0.36,"spring":28.0,"color":Color(0.75,0.05,0.05)},
	{"name":"Купе","mass":1100.0,"power":4800.0,"size":Vector3(1.9,0.62,4.2),"wheel":0.36,"spring":30.0,"color":Color(0.1,0.3,0.8)},
	{"name":"Внедорожник","mass":2000.0,"power":5500.0,"size":Vector3(2.0,0.85,4.6),"wheel":0.43,"spring":24.0,"color":Color(0.08,0.08,0.08)},
	{"name":"Грузовик","mass":4500.0,"power":6500.0,"size":Vector3(2.4,1.0,6.5),"wheel":0.5,"spring":22.0,"color":Color(0.9,0.65,0.1)}
]

const ROAD_HALF := 180.0
const TRAFFIC_COUNT := 28
const PEOPLE_COUNT := 36
const NPC_STEP := 0.10

const TOUCH_BUTTONS := {
	"left":Rect2(0.025,0.66,0.12,0.29),
	"right":Rect2(0.16,0.66,0.12,0.29),
	"brake":Rect2(0.65,0.73,0.14,0.22),
	"gas":Rect2(0.81,0.62,0.17,0.33),
	"hand":Rect2(0.65,0.59,0.14,0.11),
	"cam":Rect2(0.44,0.02,0.08,0.10),
	"reset":Rect2(0.53,0.02,0.09,0.10),
	"car":Rect2(0.83,0.02,0.08,0.10),
	"repair":Rect2(0.63,0.02,0.09,0.10)
}

var car: VehicleBody3D
var wheels: Array[VehicleWheel3D] = []
var camera: Camera3D
var hud: Label
var controls_layer: CanvasLayer

var buttons := {}
var pressed := {}
var touch_points := {}

var car_index := 0
var camera_mode := 0
var engine_on := true
var automatic := true
var gear := 1
var rpm := 900.0
var fuel := 100.0
var damage := 0.0

var car_color := Color(0.75,0.05,0.05)
var npc_timer := 0.0
var npc_clock := 0.0

var rng := RandomNumberGenerator.new()

var traffic_data: Array[Dictionary] = []
var people_data: Array[Dictionary] = []

var traffic_mesh: MultiMeshInstance3D
var people_mesh: MultiMeshInstance3D
var traffic_cabin_mesh: MultiMeshInstance3D
var people_head_mesh: MultiMeshInstance3D

var traffic_colors: Array[Color] = []
var people_colors: Array[Color] = []

var sun: DirectionalLight3D


# ============================================================
# INITIALIZATION
# ============================================================

func _ready() -> void:
	rng.seed = 73421

	_build_world()
	_build_city()
	_build_player_car()
	_build_npcs()
	_build_ui()
	_build_camera()
	_update_npcs(0.0)


# ============================================================
# MATERIALS AND OBJECT CREATION
# ============================================================

func _build_material(
	color: Color,
	rough := 0.8,
	metal := 0.0
) -> StandardMaterial3D:

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	material.metallic = metal

	return material


func _add_box(
	parent: Node,
	pos: Vector3,
	size: Vector3,
	material: Material,
	collision := false
) -> Node3D:

	var root: Node3D

	if collision:
		root = StaticBody3D.new()
	else:
		root = Node3D.new()

	root.position = pos
	parent.add_child(root)

	var mesh := BoxMesh.new()
	mesh.size = size

	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	root.add_child(visual)

	if collision:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()

		box.size = size
		shape.shape = box

		root.add_child(shape)

	return root


# ============================================================
# WORLD AND ENVIRONMENT
# ============================================================

func _build_world() -> void:

	var ground_mat := _build_material(Color(0.22,0.31,0.19))

	_add_box(
		self,
		Vector3(0,-0.6,0),
		Vector3(1200,1,1200),
		ground_mat,
		true
	)

	var env := Environment.new()

	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()

	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.0015

	var world_env := WorldEnvironment.new()
	world_env.environment = env

	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,25,0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65.0

	add_child(sun)

	var road_mat := _build_material(Color(0.105,0.11,0.12),0.95)
	var line_mat := _build_material(Color(0.95,0.78,0.16),0.8)
	var sidewalk_mat := _build_material(Color(0.43,0.44,0.45),0.9)

	_add_box(
		self,
		Vector3(0,0.02,0),
		Vector3(12,0.12,ROAD_HALF*2.0),
		road_mat,
		true
	)

	_add_box(
		self,
		Vector3(0,0.03,40),
		Vector3(ROAD_HALF*2.0,0.12,12),
		road_mat,
		true
	)

	for z in range(-170,181,12):
		_add_box(
			self,
			Vector3(0,0.091,float(z)),
			Vector3(0.16,0.015,5.0),
			line_mat
		)

	for x in [-80.0,80.0]:
		_add_box(
			self,
			Vector3(x,0.02,0),
			Vector3(10,0.12,ROAD_HALF*2.0),
			road_mat,
			true
		)

	for z in [-80.0,160.0]:
		_add_box(
			self,
			Vector3(0,0.02,z),
			Vector3(ROAD_HALF*2.0,0.12,10),
			road_mat,
			true
		)

	for x in [-80.0,0.0,80.0]:
		for side in [-1.0,1.0]:
			_add_box(
				self,
				Vector3(x+side*8.0,0.08,0),
				Vector3(3.0,0.18,ROAD_HALF*2.0),
				sidewalk_mat,
				true
			)

	for z in [-80.0,40.0,160.0]:
		for side in [-1.0,1.0]:
			_add_box(
				self,
				Vector3(0,0.08,z+side*8.0),
				Vector3(ROAD_HALF*2.0,0.18,3.0),
				sidewalk_mat,
				true
			)


# ============================================================
# CITY GENERATION
# ============================================================

func _build_city() -> void:

	var palette := [
		_build_material(Color(0.48,0.50,0.52)),
		_build_material(Color(0.62,0.57,0.49)),
		_build_material(Color(0.37,0.43,0.48)),
		_build_material(Color(0.68,0.66,0.61)),
		_build_material(Color(0.46,0.42,0.38)),
		_build_material(Color(0.55,0.59,0.58))
	]

	var window_mat := _build_material(
		Color(0.10,0.19,0.25),
		0.25,
		0.25
	)

	for x in range(-160,161,40):
		for z in range(-160,161,40):

			if _near_road(float(x),float(z)):
				continue

			var w := rng.randf_range(12.0,19.0)
			var d := rng.randf_range(12.0,19.0)
			var h := rng.randf_range(10.0,32.0)

			var mat: Material = palette[
				rng.randi_range(0,palette.size()-1)
			]

			var building := StaticBody3D.new()
			building.position = Vector3(x,h*0.5,z)

			add_child(building)

			var bm := BoxMesh.new()
			bm.size = Vector3(w,h,d)

			var visual := MeshInstance3D.new()
			visual.mesh = bm
			visual.material_override = mat
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

			building.add_child(visual)

			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()

			bs.size = bm.size
			cs.shape = bs

			building.add_child(cs)

			for floor_i in range(maxi(2,int(h/3.2))):
				for col_i in range(3):

					var win := BoxMesh.new()
					win.size = Vector3(1.25,1.0,0.08)

					var wi := MeshInstance3D.new()
					wi.mesh = win
					wi.material_override = window_mat

					wi.position = Vector3(
						(col_i-1)*w*0.27,
						-h*0.5+2.0+floor_i*2.8,
						-d*0.5-0.045
					)

					wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

					building.add_child(wi)

			_add_box(
				self,
				Vector3(x,h+0.25,z),
				Vector3(w+0.6,0.5,d+0.6),
				_build_material(Color(0.22,0.23,0.25))
			)

	var trunk := _build_material(Color(0.28,0.17,0.09))
	var leaves := _build_material(Color(0.10,0.31,0.12))

	for i in 90:

		var x := rng.randf_range(-220,220)
		var z := rng.randf_range(-220,220)

		if _near_road(x,z) or (absf(x)<25 and absf(z)<25):
			continue

		_add_box(
			self,
			Vector3(x,1.5,z),
			Vector3(0.45,3.0,0.45),
			trunk
		)

		var crown := SphereMesh.new()
		crown.radius = 2.0
		crown.height = 4.0
		crown.radial_segments = 7
		crown.rings = 4

		var tree_top := MeshInstance3D.new()
		tree_top.mesh = crown
		tree_top.material_override = leaves
		tree_top.position = Vector3(x,4.0,z)
		tree_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		add_child(tree_top)


func _near_road(x: float,z: float) -> bool:

	for rx in [-80.0,0.0,80.0]:
		if absf(x-rx)<17.0:
			return true

	for rz in [-80.0,40.0,160.0]:
		if absf(z-rz)<17.0:
			return true

	return false


# ============================================================
# PLAYER VEHICLE
# ============================================================

func _build_player_car() -> void:

	if is_instance_valid(car):
		car.queue_free()

	wheels.clear()

	var data: Dictionary = CAR_DATA[car_index]

	car = VehicleBody3D.new()
	car.name = "PlayerVehicle"
	car.mass = data.mass

	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = Vector3(0,-0.45,0)

	car.position = Vector3(0,1.1,0)

	add_child(car)

	var body_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()

	box.size = data.size
	body_shape.shape = box

	car.add_child(body_shape)

	var body_mesh := BoxMesh.new()
	body_mesh.size = data.size

	var body_visual := MeshInstance3D.new()
	body_visual.mesh = body_mesh

	car_color = data.color

	body_visual.material_override = _build_material(
		car_color,
		0.32,
		0.55
	)

	body_visual.position.y = 0.12

	car.add_child(body_visual)

	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(
		data.size.x*0.78,
		data.size.y*0.85,
		data.size.z*0.42
	)

	var cabin := MeshInstance3D.new()
	cabin.mesh = cabin_mesh

	cabin.material_override = _build_material(
		Color(0.12,0.17,0.21,0.78),
		0.18,
		0.2
	)

	cabin.position = Vector3(0,data.size.y*0.72,0.05)

	car.add_child(cabin)

	var tire_mesh := CylinderMesh.new()
	tire_mesh.top_radius = data.wheel
	tire_mesh.bottom_radius = data.wheel
	tire_mesh.height = 0.28
	tire_mesh.radial_segments = 14

	for i in 4:

		var front := i<2
		var side := -1.0 if i%2==0 else 1.0

		var wheel := VehicleWheel3D.new()

		wheel.position = Vector3(
			side*(data.size.x*0.5-0.06),
			-0.12,
			(-1.0 if front else 1.0)*data.size.z*0.32
		)

		wheel.use_as_steering = front
		wheel.use_as_traction = not front

		wheel.wheel_radius = data.wheel
		wheel.wheel_rest_length = 0.16
		wheel.suspension_travel = 0.25
		wheel.suspension_stiffness = data.spring
		wheel.suspension_max_force = data.mass*6.0
		wheel.damping_compression = 0.85
		wheel.damping_relaxation = 0.9
		wheel.wheel_friction_slip = 3.0

		var tire := MeshInstance3D.new()
		tire.mesh = tire_mesh
		tire.rotation_degrees.z = 90

		tire.material_override = _build_material(
			Color(0.025,0.025,0.028),
			0.95
		)

		wheel.add_child(tire)
		car.add_child(wheel)

		wheels.append(wheel)

	gear = 1
	rpm = 900.0


# ============================================================
# CAMERA
# ============================================================

func _build_camera() -> void:

	camera = Camera3D.new()
	camera.fov = 78.0
	camera.far = 500.0

	add_child(camera)

	camera.make_current()


# ============================================================
# USER INTERFACE
# ============================================================

func _build_ui() -> void:

	controls_layer = CanvasLayer.new()

	add_child(controls_layer)

	hud = Label.new()
	hud.position = Vector2(16,12)

	hud.add_theme_font_size_override("font_size",22)
	hud.add_theme_color_override("font_color",Color.WHITE)
	hud.add_theme_color_override("font_outline_color",Color.BLACK)
	hud.add_theme_constant_override("outline_size",5)

	controls_layer.add_child(hud)

	for key in TOUCH_BUTTONS:

		var panel := ColorRect.new()

		panel.color = Color(1,1,1,0.22)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var label := Label.new()

		label.text = {
			"left":"◀",
			"right":"▶",
			"gas":"ГАЗ",
			"brake":"ТОРМ",
			"hand":"РУЧ",
			"cam":"КАМ",
			"reset":"СБРОС",
			"car":"АВТО",
			"repair":"РЕМОНТ"
		}[key]

		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

		label.add_theme_font_size_override("font_size",18)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE

		panel.add_child(label)
		controls_layer.add_child(panel)

		buttons[key] = panel

	_layout_ui()


func _layout_ui() -> void:

	var size := get_viewport().get_visible_rect().size

	for key in TOUCH_BUTTONS:

		var r: Rect2 = TOUCH_BUTTONS[key]

		buttons[key].position = Vector2(
			r.position.x*size.x,
			r.position.y*size.y
		)

		buttons[key].size = Vector2(
			r.size.x*size.x,
			r.size.y*size.y
		)


# ============================================================
# INPUT
# ============================================================

func _input(event: InputEvent) -> void:

	if event is InputEventScreenTouch:

		if event.pressed:
			touch_points[event.index] = event.position
		else:
			touch_points.erase(event.index)

	elif event is InputEventScreenDrag:

		touch_points[event.index] = event.position

	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:

		if event.pressed:
			touch_points[-1] = event.position
		else:
			touch_points.erase(-1)


func _button_down(name: String) -> bool:

	var size := get_viewport().get_visible_rect().size
	var r: Rect2 = TOUCH_BUTTONS[name]

	var screen_rect := Rect2(
		r.position*size,
		r.size*size
	)

	for point in touch_points.values():

		if screen_rect.has_point(point):
			return true

	return false


# ============================================================
# MAIN PROCESS
# ============================================================

func _process(delta: float) -> void:

	if not is_instance_valid(car):
		return

	for key in TOUCH_BUTTONS:

		var down := _button_down(key)
		var was_down: bool = pressed.get(key,false)

		pressed[key] = down

		buttons[key].color = Color(
			1,1,1,
			0.42 if down else 0.22
		)

		if down and not was_down and key in ["cam","reset","car","repair"]:
			_button_action(key)

	_update_camera(delta)

	npc_timer += delta

	if npc_timer >= NPC_STEP:

		var step := npc_timer
		npc_timer = 0.0

		npc_clock += step

		_update_npcs(step)

	var speed := car.linear_velocity.length()*3.6

	hud.text = "%s   %d км/ч   %d об/мин   Передача %d\nТопливо %d%%   Повреждения %d%%   %s" % [
		CAR_DATA[car_index].name,
		int(speed),
		int(rpm),
		gear,
		int(fuel),
		int(damage),
		"ДВИГАТЕЛЬ ВЫКЛ" if not engine_on else "ДВИГАТЕЛЬ ВКЛ"
	]


# ============================================================
# BUTTON ACTIONS
# ============================================================

func _button_action(key: String) -> void:

	match key:

		"cam":
			camera_mode = (camera_mode+1)%3

		"reset":

			car.global_transform = Transform3D(
				Basis(Vector3.UP,car.rotation.y),
				Vector3(0,1.2,0)
			)

			car.linear_velocity = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO

		"repair":

			damage = 0.0
			fuel = 100.0

			_build_player_car()

		"car":

			car_index = (car_index+1)%CAR_DATA.size()

			_build_player_car()


# ============================================================
# VEHICLE PHYSICS
# ============================================================

func _physics_process(delta: float) -> void:

	if not is_instance_valid(car):
		return

	var gas := 1.0 if (
		_button_down("gas")
		or Input.is_key_pressed(KEY_W)
		or Input.is_key_pressed(KEY_UP)
	) else 0.0

	var brake_input := 1.0 if (
		_button_down("brake")
		or Input.is_key_pressed(KEY_S)
		or Input.is_key_pressed(KEY_DOWN)
	) else 0.0

	var hand := (
		_button_down("hand")
		or Input.is_key_pressed(KEY_SPACE)
	)

	var steer := float(
		_button_down("right")
		or Input.is_key_pressed(KEY_D)
		or Input.is_key_pressed(KEY_RIGHT)
	)-float(
		_button_down("left")
		or Input.is_key_pressed(KEY_A)
		or Input.is_key_pressed(KEY_LEFT)
	)

	var forward := -car.global_transform.basis.z

	var forward_speed := car.linear_velocity.dot(forward)

	car.steering = move_toward(
		car.steering,
		-steer*0.52/(1.0+absf(forward_speed)*0.035),
		delta*2.8
	)

	var data: Dictionary = CAR_DATA[car_index]

	var max_rpm := 7000.0 if car_index<2 else 5200.0

	var reversing := (
		brake_input>0.0
		and gas==0.0
		and forward_speed<1.0
	)

	var ratios := [3.6,2.3,1.6,1.2,0.95]

	var ratio = 3.2 if reversing else ratios[clampi(gear-1,0,4)]

	var wheel_rpm = (
		absf(forward_speed)
		/float(data.wheel)
		*ratio*3.4*9.549
	)

	rpm = clampf(
		lerpf(
			rpm,
			maxf(850.0,wheel_rpm+gas*1500.0),
			0.12
		),
		850.0,
		max_rpm
	)

	if automatic and not reversing:

		if rpm>max_rpm*0.84 and gear<5:
			gear+=1

		elif rpm<max_rpm*0.30 and gear>1:
			gear-=1

	var power_factor := clampf(
		1.0-damage/140.0,
		0.35,
		1.0
	)

	var force := 0.0

	if engine_on and fuel>0.0:

		force = gas*float(data.power)*power_factor

		if reversing:
			force = -brake_input*float(data.power)*0.55*power_factor

	car.engine_force = -force

	car.brake = 30.0*brake_input if not reversing else 0.0

	if hand:
		car.brake = 45.0

	for wheel in wheels:

		wheel.wheel_friction_slip = (
			1.25 if hand and not wheel.use_as_steering else 3.0
		)

	if gas>0.0 and engine_on:
		fuel = maxf(0.0,fuel-delta*0.025*gas)


# ============================================================
# MULTIMESH NPC SYSTEM
# ============================================================

func _add_multimesh(
	mesh: Mesh,
	count: int,
	material: Material,
	node_name: String,
	colors: bool
) -> MultiMeshInstance3D:

	var mm := MultiMesh.new()

	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = count

	var node := MultiMeshInstance3D.new()

	node.name = node_name
	node.multimesh = mm
	node.material_override = material

	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	add_child(node)

	return node


func _build_npcs() -> void:

	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.8,0.62,3.8)

	var traffic_vertex_mat := _build_material(Color.WHITE,0.45)
	traffic_vertex_mat.vertex_color_use_as_albedo = true

	traffic_mesh = _add_multimesh(
		body_mesh,
		TRAFFIC_COUNT,
		traffic_vertex_mat,
		"TrafficCars",
		true
	)

	var cabin := BoxMesh.new()
	cabin.size = Vector3(1.42,0.65,1.8)

	traffic_cabin_mesh = _add_multimesh(
		cabin,
		TRAFFIC_COUNT,
		_build_material(Color(0.08,0.13,0.17),0.2),
		"TrafficCabins",
		false
	)

	var person := CapsuleMesh.new()

	person.radius = 0.28
	person.height = 1.45

	var people_vertex_mat := _build_material(Color.WHITE)
	people_vertex_mat.vertex_color_use_as_albedo = true

	people_mesh = _add_multimesh(
		person,
		PEOPLE_COUNT,
		people_vertex_mat,
		"Pedestrians",
		true
	)

	var head := SphereMesh.new()

	head.radius = 0.19
	head.height = 0.38

	people_head_mesh = _add_multimesh(
		head,
		PEOPLE_COUNT,
		_build_material(Color(0.62,0.43,0.31)),
		"PedestrianHeads",
		false
	)

	var colors := [
		Color(0.75,0.08,0.05),
		Color(0.05,0.18,0.75),
		Color(0.85,0.85,0.82),
		Color(0.08,0.08,0.08),
		Color(0.85,0.58,0.08),
		Color(0.12,0.42,0.2)
	]

	for i in TRAFFIC_COUNT:

		var lane = [-2.7,2.7][i%2]

		var road_z = [-80.0,40.0,160.0][(i/2)%3]

		var horizontal := (i%4)<2

		var direction := 1.0 if i%2==0 else -1.0

		traffic_data.append({
			"horizontal":horizontal,
			"lane":lane,
			"road":road_z if horizontal else [-80.0,0.0,80.0][(i/2)%3],
			"pos":rng.randf_range(-ROAD_HALF,ROAD_HALF),
			"dir":direction,
			"speed":rng.randf_range(7.0,15.0)
		})

		traffic_colors.append(
			colors[rng.randi_range(0,colors.size()-1)]
		)

	for i in PEOPLE_COUNT:

		var x := rng.randf_range(-175,175)
		var z := rng.randf_range(-175,175)

		if _near_road(x,z):
			x += 12.0

		people_data.append({
			"pos":Vector3(x,0.95,z),
			"target":Vector3(
				x+rng.randf_range(-12,12),
				0.95,
				z+rng.randf_range(-12,12)
			),
			"speed":rng.randf_range(0.5,1.2),
			"phase":rng.randf_range(0,TAU)
		})

		people_colors.append(
			colors[rng.randi_range(0,colors.size()-1)]
		)

	for i in TRAFFIC_COUNT:
		traffic_mesh.multimesh.set_instance_color(
			i,
			traffic_colors[i]
		)

	for i in PEOPLE_COUNT:
		people_mesh.multimesh.set_instance_color(
			i,
			people_colors[i]
		)


# ============================================================
# NPC UPDATE
# ============================================================

func _update_npcs(delta: float) -> void:

	if traffic_mesh==null:
		return

	for i in TRAFFIC_COUNT:

		var d: Dictionary = traffic_data[i]

		d["pos"] = fposmod(
			float(d.pos)
			+float(d.dir)*float(d.speed)*delta
			+ROAD_HALF,
			ROAD_HALF*2.0
		)-ROAD_HALF

		traffic_data[i] = d

		var pos := (
			Vector3(float(d.road)+float(d.lane),0.58,float(d.pos))
			if not d.horizontal
			else Vector3(float(d.pos),0.58,float(d.road)+float(d.lane))
		)

		var yaw := 0.0 if d.horizontal else PI*0.5

		if float(d.dir)<0.0:
			yaw += PI

		var xf := Transform3D(
			Basis(Vector3.UP,yaw),
			pos
		)

		traffic_mesh.multimesh.set_instance_transform(i,xf)

		var cabin_pos := pos+Vector3(0,0.52,0)

		traffic_cabin_mesh.multimesh.set_instance_transform(
			i,
			Transform3D(Basis(Vector3.UP,yaw),cabin_pos)
		)

	for i in PEOPLE_COUNT:

		var d: Dictionary = people_data[i]

		var pos: Vector3 = d.pos
		var target: Vector3 = d.target

		var delta_vec := target-pos

		if delta_vec.length()<1.0:

			target = Vector3(
				rng.randf_range(-175,175),
				0.95,
				rng.randf_range(-175,175)
			)

			if _near_road(target.x,target.z):
				target.x += 14.0

			d.target = target

		else:

			pos += delta_vec.normalized()*float(d.speed)*delta

			d.pos = pos

		d.phase = float(d.phase)+delta*5.0

		people_data[i] = d

		var yaw := atan2(delta_vec.x,delta_vec.z)

		people_mesh.multimesh.set_instance_transform(
			i,
			Transform3D(Basis(Vector3.UP,yaw),pos)
		)

		people_head_mesh.multimesh.set_instance_transform(
			i,
			Transform3D(
				Basis.IDENTITY,
				pos+Vector3(0,0.86,0)
			)
		)


# ============================================================
# CAMERA UPDATE
# ============================================================

func _update_camera(delta: float) -> void:

	var t := car.global_transform

	var forward := -t.basis.z

	match camera_mode:

		0:

			var target := (
				t.origin
				-forward*8.0
				+Vector3(0,3.2,0)
			)

			camera.global_position = camera.global_position.lerp(
				target,
				minf(1.0,5.0*delta)
			)

			camera.look_at(t.origin+Vector3(0,0.8,0))

		1:

			camera.global_transform = Transform3D(
				t.basis,
				t*Vector3(0,1.0,-0.25)
			)

		2:

			camera.global_position = t.origin+Vector3(0,25,0.01)

			camera.look_at(t.origin)
