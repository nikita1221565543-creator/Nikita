class_name PlayerCar
extends VehicleBody3D

signal impacted(world_pos: Vector3, strength: float)
signal damaged(value: float)
signal glass_broken
signal wrecked

const CARS := {
	"sedan": {
		"display_name": "КЛАССИК РЕД V8",
		"body_color": Color(0.8, 0.07, 0.05),
		"model": "res://models/muscle-car.glb",
		"mass": 1400.0,
		"engine_force": 5400.0,
		"brake_force": 60.0,
		"max_speed_kmh": 180.0,
		"max_steer": 0.55,
		"length": 4.7,
		"width": 1.95,
		"wheel_r": 0.33,
		"node_y": 0.0,
		"rest": 0.3,
		"stiffness": 34.0,
		"travel": 0.26,
		"max_susp": 15000.0,
		"damping_c": 1.0,
		"damping_r": 1.6,
		"grip": 2.3,
		"roll": 0.012,
		"com_y": 0.45,
		"axles": [
			{"z": -1.518, "x": 0.74, "keys": ["fl", "fr"], "steer": true, "traction": false},
			{"z": 1.342, "x": 0.76, "keys": ["rl", "rr"], "steer": false, "traction": true},
		],
		"colliders": [
			{"size": Vector3(1.8, 1.0, 4.3), "pos": Vector3(0, 0.75, 0)},
			{"size": Vector3(1.5, 0.5, 2.1), "pos": Vector3(0, 1.4, 0.6)},
		],
		"bumper_f": {"size": Vector3(1.72, 0.17, 0.22), "pos": Vector3(0, 0.42, -2.28)},
		"bumper_r": {"size": Vector3(1.72, 0.17, 0.22), "pos": Vector3(0, 0.48, 2.3)},
		"cockpit": Vector3(-0.36, 1.15, 0.5),
		"steer_pos": Vector3(-0.36, 1.0, 0.0),
		"dash_pos": Vector3(0, 0.95, -0.35),
		"seat_z": 0.75,
		"hood": {"pos": Vector3(0, 0.99, -1.5), "size": Vector3(1.42, 0.045, 1.0)},
		"engine_pos": Vector3(0, 0.78, -1.55),
		"smoke_pos": Vector3(0, 1.05, -1.9),
	},
	"truck": {
		"display_name": "FH16 750",
		"body_color": Color(0.07, 0.07, 0.08),
		"model": "res://models/semi-truck.glb",
		"mass": 7500.0,
		"engine_force": 26000.0,
		"brake_force": 400.0,
		"max_speed_kmh": 110.0,
		"max_steer": 0.45,
		"length": 18.2,
		"width": 2.95,
		"wheel_r": 0.52,
		"node_y": 0.06,
		"rest": 0.37,
		"stiffness": 46.0,
		"travel": 0.34,
		"max_susp": 25000.0,
		"damping_c": 1.2,
		"damping_r": 1.8,
		"grip": 2.6,
		"roll": 0.008,
		"com_y": 1.2,
		"axles": [
			{"z": -7.296, "x": 1.02, "keys": ["fl", "fr"], "steer": true, "traction": false},
			{"z": -2.796, "x": 0.9, "keys": ["d1l", "d1r"], "steer": false, "traction": true},
			{"z": -1.476, "x": 0.9, "keys": ["d2l", "d2r"], "steer": false, "traction": true},
			{"z": 8.95, "x": 0.9, "keys": ["t1l", "t1r"], "steer": false, "traction": false},
			{"z": 10.25, "x": 0.9, "keys": ["t2l", "t2r"], "steer": false, "traction": false},
		],
		"colliders": [
			{"size": Vector3(2.7, 2.9, 7.9), "pos": Vector3(0, 1.85, -4.95)},
			{"size": Vector3(2.6, 3.0, 11.8), "pos": Vector3(0, 2.0, 2.9)},
		],
		"bumper_f": {"size": Vector3(2.7, 0.45, 0.28), "pos": Vector3(0, 0.7, -8.95)},
		"bumper_r": {"size": Vector3(2.5, 0.4, 0.24), "pos": Vector3(0, 0.75, 9.0)},
		"cockpit": Vector3(-0.75, 2.62, -2.55),
		"steer_pos": Vector3(-0.75, 2.35, -2.9),
		"dash_pos": Vector3(0, 2.25, -3.1),
		"seat_z": -2.0,
		"hood": null,
		"engine_pos": Vector3.ZERO,
		"smoke_pos": Vector3(0, 1.3, -8.7),
	},
}

var car_id := "sedan"
var spec: Dictionary
var controls := {"gas": false, "brake": false, "left": false, "right": false}
var damage := 0.0

var _wheels: Array = []
var _targets: Array = []
var _glass_mi: MeshInstance3D
var _glass_crack_mat: StandardMaterial3D
var _glass_stage := 0
var _tail_mat: StandardMaterial3D
var _hood_pivot: Node3D
var _hood_open := false
var _hood_gone := false
var _engine_group: Node3D
var _steer_spin: Node3D
var _wind_player: AudioStreamPlayer
var _smoke: CPUParticles3D
var _shards: CPUParticles3D
var _bumpers := {}
var _sparks: CPUParticles3D
var _prev_vel := Vector3.ZERO
var _engine_player: AudioStreamPlayer
var _skid_player: AudioStreamPlayer
var _crash_player: AudioStreamPlayer
var _glass_player: AudioStreamPlayer
var _pitch := 0.6
var _grace := 0.0

static func create(id: String) -> PlayerCar:
	var car := PlayerCar.new()
	car.car_id = id
	return car

func _ready() -> void:
	spec = CARS[car_id]
	mass = spec["mass"]
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, spec["com_y"], 0)
	linear_damp = 0.05
	angular_damp = 1.2
	contact_monitor = true
	max_contacts_reported = 6
	var found := _build_model()
	_build_wheels(found)
	_build_colliders()
	_build_details()
	_build_interior()
	_build_glass_fx(found)
	_build_particles()
	_build_audio()
	_prev_vel = linear_velocity

func get_speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func _classify(node: Node, found: Dictionary) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			var nm := String(c.name)
			if "_wheel_" in nm:
				var key := nm.substr(nm.rfind("_wheel_") + 7)
				found["wheel_" + key] = c
			elif nm.ends_with("_windows"):
				found["glass"] = c
			elif nm.ends_with("_body") or nm.ends_with("_trailer"):
				(found["deform"] as Array).append(c)
		_classify(c, found)

func _build_model() -> Dictionary:
	var found := {"deform": [], "other": []}
	var holder := Node3D.new()
	holder.rotation.y = PI
	holder.position.y = spec["node_y"] - spec["rest"] - spec["wheel_r"]
	add_child(holder)
	var scene: PackedScene = load(spec["model"])
	var inst: Node3D = scene.instantiate()
	holder.add_child(inst)
	_classify(inst, found)
	for mi in found["deform"]:
		_prepare_deform(mi as MeshInstance3D)
	return found

func _prepare_deform(mi: MeshInstance3D) -> void:
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_mat := mi.get_active_material(0)
	if src_mat == null:
		src_mat = mi.mesh.surface_get_material(0)
	var mat: StandardMaterial3D = null
	if src_mat is StandardMaterial3D:
		mat = (src_mat as StandardMaterial3D).duplicate()
		mat.vertex_color_use_as_albedo = true
		mi.set_surface_override_material(0, mat)
	var colors := PackedColorArray()
	colors.resize(verts.size())
	for i in verts.size():
		colors[i] = Color(1, 1, 1)
	var dents := PackedVector3Array()
	dents.resize(verts.size())
	_targets.append({
		"mi": mi,
		"base": verts,
		"uvs": arrays[Mesh.ARRAY_TEX_UV],
		"idx": arrays[Mesh.ARRAY_INDEX],
		"dents": dents,
		"colors": colors,
		"mat": mat,
	})

func _build_wheels(found: Dictionary) -> void:
	var r: float = spec["wheel_r"]
	for axle in spec["axles"]:
		for si in 2:
			var side: float = -1.0 if si == 0 else 1.0
			var w := VehicleWheel3D.new()
			w.wheel_radius = r
			w.wheel_rest_length = spec["rest"]
			w.suspension_travel = spec["travel"]
			w.suspension_stiffness = spec["stiffness"]
			w.wheel_friction_slip = spec["grip"]
			w.suspension_max_force = spec["max_susp"]
			w.damping_compression = spec["damping_c"]
			w.damping_relaxation = spec["damping_r"]
			w.wheel_roll_influence = spec["roll"]
			w.use_as_steering = axle["steer"]
			w.use_as_traction = axle["traction"]
			w.position = Vector3(side * axle["x"], spec["node_y"], axle["z"])
			var vis := Node3D.new()
			var key: String = axle["keys"][si]
			var wm: MeshInstance3D = found.get("wheel_" + key)
			if wm != null:
				wm.get_parent().remove_child(wm)
				vis.add_child(wm)
				wm.transform = Transform3D.IDENTITY
			w.add_child(vis)
			add_child(w)
			_wheels.append({"node": w, "vis": vis})

func _build_colliders() -> void:
	for c in spec["colliders"]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = c["size"]
		cs.shape = box
		cs.position = c["pos"]
		add_child(cs)

func _mat(color: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _detail_box(size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi

func _chrome_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.86, 0.88)
	m.metallic = 1.0
	m.roughness = 0.12
	return m

func _light_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func _build_details() -> void:
	var chrome := _chrome_mat()
	var dark := _mat(Color(0.08, 0.08, 0.09), 0.6, 0.3)
	var head := _light_mat(Color(1.0, 0.98, 0.9), 3.0)
	_tail_mat = _light_mat(Color(0.9, 0.05, 0.02), 1.1)
	if car_id == "sedan":
		var w: float = spec["width"]
		for side in [-1.0, 1.0]:
			_detail_box(Vector3(0.06, 0.09, 0.2), Vector3(side * (w / 2.0 + 0.04), 1.05, -0.55), dark)
			_detail_box(Vector3(0.14, 0.08, 0.1), Vector3(side * (w / 2.0 + 0.06), 1.13, -0.55), chrome)
		_bumpers["front"] = _detail_box(spec["bumper_f"]["size"], spec["bumper_f"]["pos"], dark)
		_bumpers["rear"] = _detail_box(spec["bumper_r"]["size"], spec["bumper_r"]["pos"], dark)
		_detail_box(Vector3(0.6, 0.14, 0.05), Vector3(0, 0.58, -2.32), chrome)
		_detail_box(Vector3(0.28, 0.12, 0.05), Vector3(-0.6, 0.6, -2.33), head)
		_detail_box(Vector3(0.28, 0.12, 0.05), Vector3(0.6, 0.6, -2.33), head)
		_detail_box(Vector3(0.34, 0.11, 0.05), Vector3(-0.62, 0.74, 2.32), _tail_mat)
		_detail_box(Vector3(0.34, 0.11, 0.05), Vector3(0.62, 0.74, 2.32), _tail_mat)
		_detail_box(Vector3(0.44, 0.13, 0.03), Vector3(0, 0.47, -2.34), _mat(Color(0.85, 0.85, 0.82), 0.5))
		_detail_box(Vector3(0.44, 0.13, 0.03), Vector3(0, 0.55, 2.34), _mat(Color(0.85, 0.85, 0.82), 0.5))
		var exhaust := MeshInstance3D.new()
		var ex_mesh := CylinderMesh.new()
		ex_mesh.top_radius = 0.045
		ex_mesh.bottom_radius = 0.045
		ex_mesh.height = 0.18
		exhaust.mesh = ex_mesh
		exhaust.material_override = chrome
		exhaust.rotation.x = PI / 2.0
		exhaust.position = Vector3(-0.5, 0.28, 2.36)
		add_child(exhaust)
		_engine_group = Node3D.new()
		_engine_group.position = spec["engine_pos"]
		_engine_group.visible = false
		add_child(_engine_group)
		var block := MeshInstance3D.new()
		var block_mesh := BoxMesh.new()
		block_mesh.size = Vector3(0.68, 0.3, 0.6)
		block.mesh = block_mesh
		block.material_override = _mat(Color(0.22, 0.23, 0.25), 0.5, 0.7)
		_engine_group.add_child(block)
		var cover := MeshInstance3D.new()
		var cover_mesh := BoxMesh.new()
		cover_mesh.size = Vector3(0.56, 0.12, 0.44)
		cover.mesh = cover_mesh
		cover.material_override = _mat(Color(0.45, 0.08, 0.06), 0.4, 0.3)
		cover.position.y = 0.21
		_engine_group.add_child(cover)
		for rib in 3:
			var ribm := MeshInstance3D.new()
			var rib_mesh := BoxMesh.new()
			rib_mesh.size = Vector3(0.5, 0.03, 0.04)
			ribm.mesh = rib_mesh
			ribm.material_override = chrome
			ribm.position = Vector3(0, 0.28, -0.14 + rib * 0.14)
			_engine_group.add_child(ribm)
		for pipe in 2:
			var pipe_m := MeshInstance3D.new()
			var pipe_mesh := CylinderMesh.new()
			pipe_mesh.top_radius = 0.05
			pipe_mesh.bottom_radius = 0.05
			pipe_mesh.height = 0.36
			pipe_m.mesh = pipe_mesh
			pipe_m.material_override = chrome
			pipe_m.rotation.z = PI / 2.0
			pipe_m.position = Vector3(0, 0.3, -0.21 + pipe * 0.42)
			_engine_group.add_child(pipe_m)
		var pulley := MeshInstance3D.new()
		var pulley_mesh := CylinderMesh.new()
		pulley_mesh.top_radius = 0.1
		pulley_mesh.bottom_radius = 0.1
		pulley_mesh.height = 0.06
		pulley.mesh = pulley_mesh
		pulley.material_override = chrome
		pulley.rotation.z = PI / 2.0
		pulley.position = Vector3(0, 0.1, -0.34)
		_engine_group.add_child(pulley)
		var hd: Dictionary = spec["hood"]
		_hood_pivot = Node3D.new()
		_hood_pivot.position = hd["pos"]
		add_child(_hood_pivot)
		var hood := MeshInstance3D.new()
		var hood_mesh := BoxMesh.new()
		hood_mesh.size = hd["size"]
		hood.mesh = hood_mesh
		hood.material_override = _mat(Color(0.62, 0.06, 0.045), 0.3, 0.5)
		hood.position = Vector3(0, 0.03, -0.48)
		hood.rotation.x = -0.03
		_hood_pivot.add_child(hood)
	else:
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.78, 0.62, 0.16)
		gold.metallic = 0.9
		gold.roughness = 0.3
		_bumpers["front"] = _detail_box(spec["bumper_f"]["size"], spec["bumper_f"]["pos"], dark)
		_bumpers["rear"] = _detail_box(spec["bumper_r"]["size"], spec["bumper_r"]["pos"], dark)
		_detail_box(Vector3(1.7, 0.5, 0.08), Vector3(0, 1.5, -9.04), dark)
		_detail_box(Vector3(0.4, 0.22, 0.08), Vector3(-0.95, 1.15, -9.02), head)
		_detail_box(Vector3(0.4, 0.22, 0.08), Vector3(0.95, 1.15, -9.02), head)
		_detail_box(Vector3(0.5, 0.18, 0.06), Vector3(-0.95, 0.95, 9.03), _tail_mat)
		_detail_box(Vector3(0.5, 0.18, 0.06), Vector3(0.95, 0.95, 9.03), _tail_mat)
		for side in [-1.0, 1.0]:
			_detail_box(Vector3(0.035, 0.32, 1.7), Vector3(side * 1.46, 1.95, -5.8), gold)
			_detail_box(Vector3(0.03, 0.4, 3.2), Vector3(side * 1.33, 2.3, 1.6), gold)

func _build_interior() -> void:
	var dark := _mat(Color(0.1, 0.1, 0.12), 0.8)
	var seat_mat := _mat(Color(0.16, 0.17, 0.2), 0.9)
	var dash_pos: Vector3 = spec["dash_pos"]
	var dash := _detail_box(Vector3(spec["width"] * 0.62, 0.14, 0.3), dash_pos, dark)
	dash.rotation.x = -0.15
	var screen := MeshInstance3D.new()
	var screen_mesh := BoxMesh.new()
	screen_mesh.size = Vector3(0.3, 0.16, 0.02)
	screen.mesh = screen_mesh
	screen.material_override = _light_mat(Color(0.2, 0.5, 0.9), 1.6)
	screen.position = dash_pos + Vector3(0.28, 0.09, 0.15)
	screen.rotation.x = -0.15
	add_child(screen)
	var seat_y: float = 0.45 if car_id == "sedan" else 1.5
	for side in [-1.0, 1.0]:
		var seat := MeshInstance3D.new()
		var seat_mesh := BoxMesh.new()
		seat_mesh.size = Vector3(0.48, 0.5, 0.5)
		seat.mesh = seat_mesh
		seat.material_override = seat_mat
		seat.position = Vector3(side * spec["width"] * 0.16, seat_y, spec["seat_z"])
		add_child(seat)
		var back := MeshInstance3D.new()
		var back_mesh := BoxMesh.new()
		back_mesh.size = Vector3(0.48, 0.55, 0.12)
		back.mesh = back_mesh
		back.material_override = seat_mat
		back.position = Vector3(side * spec["width"] * 0.16, seat_y + 0.42, spec["seat_z"] + 0.26)
		back.rotation.x = 0.15
		add_child(back)
	var wheel_rig := Node3D.new()
	wheel_rig.position = spec["steer_pos"]
	wheel_rig.rotation.x = PI / 2.0 - 0.35
	add_child(wheel_rig)
	_steer_spin = Node3D.new()
	wheel_rig.add_child(_steer_spin)
	var rim := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.14
	rim_mesh.outer_radius = 0.18
	rim.mesh = rim_mesh
	rim.material_override = dark
	_steer_spin.add_child(rim)
	for k in 3:
		var spoke := MeshInstance3D.new()
		var spoke_mesh := BoxMesh.new()
		spoke_mesh.size = Vector3(0.035, 0.15, 0.02)
		spoke.mesh = spoke_mesh
		spoke.material_override = _mat(Color(0.25, 0.26, 0.28), 0.5, 0.6)
		var a := TAU * float(k) / 3.0
		spoke.position = Vector3(cos(a) * 0.08, sin(a) * 0.08, 0)
		spoke.rotation.z = a - PI / 2.0
		_steer_spin.add_child(spoke)

func _build_glass_fx(found: Dictionary) -> void:
	_glass_crack_mat = StandardMaterial3D.new()
	_glass_crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_crack_mat.albedo_texture = _make_crack_texture()
	_glass_crack_mat.albedo_color = Color(1, 1, 1, 0.75)
	_glass_mi = found.get("glass")
	_shards = CPUParticles3D.new()
	_shards.emitting = false
	_shards.one_shot = true
	_shards.amount = 26
	_shards.lifetime = 1.4
	_shards.explosiveness = 1.0
	_shards.direction = Vector3(0, 1, 0)
	_shards.spread = 70.0
	_shards.initial_velocity_min = 2.0
	_shards.initial_velocity_max = 5.0
	_shards.gravity = Vector3(0, -12, 0)
	_shards.scale_amount_min = 0.4
	_shards.scale_amount_max = 1.0
	var shard_mesh := BoxMesh.new()
	shard_mesh.size = Vector3(0.07, 0.02, 0.07)
	_shards.mesh = shard_mesh
	var shard_mat := StandardMaterial3D.new()
	shard_mat.albedo_color = Color(0.8, 0.9, 1.0, 0.7)
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shards.material_override = shard_mat
	add_child(_shards)

func _make_crack_texture() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for k in 9:
		var ang := TAU * float(k) / 9.0 + rng.randf_range(-0.2, 0.2)
		var dir := Vector2(cos(ang), sin(ang))
		var p := Vector2(64, 64)
		for step in 46:
			p += dir * rng.randf_range(1.0, 2.4)
			dir = dir.rotated(rng.randf_range(-0.18, 0.18))
			if p.x < 0 or p.x > 127 or p.y < 0 or p.y > 127:
				break
			var a := 0.85 * (1.0 - float(step) / 46.0)
			img.set_pixel(int(p.x), int(p.y), Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

func _update_glass_stage() -> void:
	var stage := 0
	if damage > 0.25:
		stage = 1
	if damage > 0.5:
		stage = 2
	if stage == _glass_stage:
		return
	_glass_stage = stage
	if _glass_mi == null or not _glass_mi.visible:
		return
	if stage >= 1:
		_glass_mi.material_overlay = _glass_crack_mat
	if stage >= 2:
		_glass_mi.visible = false
		_glass_mi.material_overlay = null
		_shards.global_position = _glass_mi.global_position
		_shards.restart()
		_glass_player.pitch_scale = randf_range(0.85, 1.2)
		_glass_player.play()
		glass_broken.emit()

func _build_particles() -> void:
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.amount = 14
	_sparks.lifetime = 0.45
	_sparks.explosiveness = 1.0
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 60.0
	_sparks.initial_velocity_min = 3.0
	_sparks.initial_velocity_max = 7.0
	_sparks.gravity = Vector3(0, -9, 0)
	_sparks.scale_amount_min = 0.5
	_sparks.scale_amount_max = 1.0
	var spark_mesh := BoxMesh.new()
	spark_mesh.size = Vector3(0.06, 0.06, 0.06)
	_sparks.mesh = spark_mesh
	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(1.0, 0.75, 0.25)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(1.0, 0.7, 0.2)
	spark_mat.emission_energy_multiplier = 4.0
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sparks.material_override = spark_mat
	add_child(_sparks)
	_smoke = CPUParticles3D.new()
	_smoke.emitting = false
	_smoke.amount = 22
	_smoke.lifetime = 2.2
	_smoke.position = spec["smoke_pos"]
	_smoke.direction = Vector3(0, 1, 0)
	_smoke.spread = 25.0
	_smoke.initial_velocity_min = 1.2
	_smoke.initial_velocity_max = 2.4
	_smoke.gravity = Vector3(0, 1.5, 0)
	_smoke.scale_amount_min = 0.6
	_smoke.scale_amount_max = 1.6
	var sm := BoxMesh.new()
	sm.size = Vector3(0.3, 0.3, 0.3)
	_smoke.mesh = sm
	var smoke_mat := StandardMaterial3D.new()
	smoke_mat.albedo_color = Color(0.15, 0.15, 0.15, 0.5)
	smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke.material_override = smoke_mat
	add_child(_smoke)

func _build_audio() -> void:
	_engine_player = AudioStreamPlayer.new()
	_engine_player.stream = Sfx.engine_loop()
	_engine_player.volume_db = -16.0
	add_child(_engine_player)
	_engine_player.play()
	_wind_player = AudioStreamPlayer.new()
	_wind_player.stream = Sfx.wind_loop()
	_wind_player.volume_db = -60.0
	add_child(_wind_player)
	_wind_player.play()
	_skid_player = AudioStreamPlayer.new()
	_skid_player.stream = Sfx.skid_loop()
	_skid_player.volume_db = -10.0
	add_child(_skid_player)
	_crash_player = AudioStreamPlayer.new()
	_crash_player.stream = Sfx.crash()
	add_child(_crash_player)
	_glass_player = AudioStreamPlayer.new()
	_glass_player.stream = Sfx.glass()
	add_child(_glass_player)

func _physics_process(dt: float) -> void:
	var fwd := -global_transform.basis.z
	var f_speed := linear_velocity.dot(fwd)
	var max_ms: float = spec["max_speed_kmh"] / 3.6
	var power: float = spec["engine_force"]
	if damage > 0.7:
		power *= 0.55
	var gas: bool = controls["gas"]
	var braking: bool = controls["brake"]
	engine_force = 0.0
	brake = 0.0
	if f_speed * 3.6 < max_ms:
		if gas:
			engine_force = -power
	if braking:
		if f_speed > 1.0:
			brake = spec["brake_force"]
		elif f_speed > -max_ms * 0.4:
			engine_force = power * 0.5
		else:
			brake = spec["brake_force"]
	var steer_input: float = ((1.0 if controls["left"] else 0.0) - (1.0 if controls["right"] else 0.0))
	var steer_limit: float = spec["max_steer"] / (1.0 + absf(f_speed) * 0.075)
	var steer_target: float = steer_input * steer_limit
	steering = lerpf(steering, steer_target, 1.0 - exp(-6.5 * dt))
	_tail_mat.emission_energy_multiplier = 4.0 if braking else 1.1
	_update_audio(dt, gas, abs(f_speed), abs(linear_velocity.dot(global_transform.basis.x)))
	_update_wheels_visual(dt)

func _update_audio(dt: float, gas: bool, f_speed: float, slip: float) -> void:
	var rpm_norm: float = clampf(f_speed / (spec["max_speed_kmh"] / 3.6), 0.0, 1.0)
	var target: float = 0.55 + rpm_norm * 0.95 + (0.3 if gas else 0.0)
	if damage >= 1.0:
		target *= 0.5
	_pitch = lerpf(_pitch, target, 1.0 - exp(-4.0 * dt))
	_engine_player.pitch_scale = clampf(_pitch, 0.4, 2.2)
	_engine_player.volume_db = -16.0 + 9.0 * clampf(_pitch - 0.55, 0.0, 1.5)
	var wind: float = clampf(linear_velocity.length() / 42.0, 0.0, 1.0)
	_wind_player.volume_db = lerpf(-60.0, -16.0, wind * wind)
	_wind_player.pitch_scale = 0.85 + 0.5 * wind
	var skid_target := -10.0 if slip > 4.0 and abs(f_speed) > 6.0 else -60.0
	_skid_player.volume_db = lerpf(_skid_player.volume_db, skid_target, 1.0 - exp(-8.0 * dt))

func _update_wheels_visual(dt: float) -> void:
	for w in _wheels:
		var vis: Node3D = w["vis"]
		var node: VehicleWheel3D = w["node"]
		vis.rotate_object_local(Vector3(-1, 0, 0), node.get_rpm() / 60.0 * TAU * dt)
	if _steer_spin != null:
		_steer_spin.rotation.y = steering * -7.0
	if _hood_open and not _hood_gone and _hood_pivot != null:
		_hood_pivot.rotation.x = lerpf(_hood_pivot.rotation.x, -1.15, 1.0 - exp(-6.0 * dt))

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_grace += state.get_step()
	var v := state.linear_velocity
	var dv := v - _prev_vel
	_prev_vel = v
	var strength := dv.length()
	if strength > 6.5 and _grace > 0.6:
		var pos := global_position
		if state.get_contact_count() > 0:
			pos = state.get_contact_local_position(0)
		_on_impact(pos, strength)

func _on_impact(world_pos: Vector3, strength: float) -> void:
	if damage >= 1.0:
		return
	var local_pos := to_local(world_pos)
	deform_at(local_pos, strength)
	_sparks.global_position = world_pos
	_sparks.restart()
	if strength > 13.0:
		if local_pos.z < -spec["length"] * 0.3:
			_detach_bumper("front", strength)
			if car_id == "sedan" and not _hood_gone:
				if strength > 26.0:
					_detach_hood(strength)
				else:
					_hood_open = true
					_engine_group.visible = true
		elif local_pos.z > spec["length"] * 0.3:
			_detach_bumper("rear", strength)
	damage = clampf(damage + strength * 0.013, 0.0, 1.0)
	damaged.emit(damage)
	impacted.emit(world_pos, strength)
	_crash_player.volume_db = linear_to_db(clampf(strength / 40.0, 0.15, 1.0))
	_crash_player.play()
	if damage >= 1.0:
		_engine_player.volume_db = -30.0
		wrecked.emit()
	_update_glass_stage()
	_smoke.emitting = damage > 0.45

func _detach_bumper(key: String, strength: float) -> void:
	var mi: MeshInstance3D = _bumpers.get(key)
	if mi == null or not mi.visible:
		return
	mi.visible = false
	var box := BoxMesh.new()
	box.size = (mi.mesh as BoxMesh).size
	var debris := RigidBody3D.new()
	var dm := MeshInstance3D.new()
	dm.mesh = box
	dm.material_override = mi.material_override
	debris.add_child(dm)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	cs.shape = shape
	debris.add_child(cs)
	debris.mass = 9.0
	var parent := get_parent() if get_parent() != null else self
	parent.add_child(debris)
	debris.global_transform = mi.global_transform
	var push := (mi.global_position - global_position).normalized()
	if push.length_squared() < 0.5:
		push = Vector3(0, 0.3, 1)
	debris.linear_velocity = linear_velocity * 0.5 + push * (2.0 + strength * 0.12) + Vector3(0, 2.5, 0)
	debris.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	get_tree().create_timer(9.0).timeout.connect(debris.queue_free)

func _detach_hood(strength: float) -> void:
	if _hood_gone or _hood_pivot == null:
		return
	_hood_gone = true
	_hood_open = false
	_engine_group.visible = true
	var hood := _hood_pivot.get_child(0) as MeshInstance3D
	_hood_pivot.remove_child(hood)
	var debris := RigidBody3D.new()
	var dm := MeshInstance3D.new()
	dm.mesh = hood.mesh
	dm.material_override = hood.material_override
	debris.add_child(dm)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = (hood.mesh as BoxMesh).size
	cs.shape = shape
	debris.add_child(cs)
	debris.mass = 14.0
	var parent := get_parent() if get_parent() != null else self
	parent.add_child(debris)
	debris.global_transform = hood.global_transform
	debris.linear_velocity = linear_velocity * 0.6 + Vector3(0, 5.0, 3.0) + Vector3(randf_range(-1, 1), 0, 0)
	debris.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	get_tree().create_timer(9.0).timeout.connect(debris.queue_free)

func deform_at(local_pos: Vector3, strength: float) -> void:
	var push := to_global(Vector3(0, local_pos.y, 0)) - to_global(local_pos)
	if push.length_squared() < 0.01:
		push = Vector3(0, 0.2, 1)
	else:
		push = push.normalized()
	var radius: float = clampf(0.7 + strength * 0.1, 0.7, 2.4)
	var power: float = clampf(strength * 0.055, 0.05, 0.85)
	for t in _targets:
		var mi: MeshInstance3D = t["mi"]
		var mp: Vector3 = mi.to_local(to_global(local_pos))
		var push_m: Vector3 = mi.global_transform.basis.inverse() * (global_transform.basis * push)
		if push_m.length_squared() < 0.0001:
			push_m = Vector3(0, 0.2, 1)
		push_m = push_m.normalized()
		var base: PackedVector3Array = t["base"]
		var dents: PackedVector3Array = t["dents"]
		var colors: PackedColorArray = t["colors"]
		var touched := false
		for i in base.size():
			var d := base[i] + dents[i] - mp
			var dist := d.length()
			if dist < radius:
				var fall := exp(-3.0 * pow(dist / radius, 2.0))
				var total := dents[i] + push_m * power * fall
				if total.length() > 0.55:
					total = total.normalized() * 0.55
				if not total.is_equal_approx(dents[i]):
					touched = true
				dents[i] = total
				var s: float = clampf(total.length() / 0.3, 0.0, 0.85)
				colors[i] = Color(1.0 - s, 1.0 - s * 0.93, 1.0 - s * 0.86)
		if touched:
			_rebuild_target(t)

func _rebuild_target(t: Dictionary) -> void:
	var base: PackedVector3Array = t["base"]
	var dents: PackedVector3Array = t["dents"]
	var idx: PackedInt32Array = t["idx"]
	var verts := PackedVector3Array()
	verts.resize(base.size())
	for i in base.size():
		verts[i] = base[i] + dents[i]
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in range(0, idx.size(), 3):
		var a := idx[i]
		var b := idx[i + 1]
		var c := idx[i + 2]
		var n := (verts[b] - verts[a]).cross(verts[c] - verts[a])
		if n.length_squared() > 0.000001:
			n = n.normalized()
			normals[a] += n
			normals[b] += n
			normals[c] += n
	for i in normals.size():
		if normals[i].length_squared() < 0.000001:
			normals[i] = Vector3.UP
		else:
			normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = t["uvs"]
	arrays[Mesh.ARRAY_INDEX] = idx
	arrays[Mesh.ARRAY_COLOR] = t["colors"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if t["mat"] != null:
		mesh.surface_set_material(0, t["mat"])
	(t["mi"] as MeshInstance3D).mesh = mesh
