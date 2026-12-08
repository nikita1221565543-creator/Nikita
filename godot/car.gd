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
		"accent": Color(0.87, 0.87, 0.9),
		"mass": 1400.0,
		"engine_force": 5400.0,
		"brake_force": 60.0,
		"max_speed_kmh": 180.0,
		"max_steer": 0.55,
		"length": 4.6,
		"width": 1.9,
		"bottom_y": 0.24,
		"body_top": 0.74,
		"cabin_from": 0.34,
		"cabin_to": 0.74,
		"cabin_h": 0.56,
		"wheel_r": 0.34,
		"wheel_w": 0.24,
		"stiffness": 34.0,
		"travel": 0.26,
		"rest": 0.3,
		"node_y": 0.0,
		"max_susp": 15000.0,
		"damping_c": 1.0,
		"damping_r": 1.6,
		"grip": 2.3,
		"roll": 0.012,
		"shape_pow": 2.8,
		"sections": 24,
		"ring": 16,
		"com_y": 0.35,
		"tumble": 0.22,
		"profile": [[0.0, 0.8], [0.12, 0.85], [0.24, 0.92], [0.38, 1.23], [0.56, 1.26], [0.68, 0.79], [0.95, 0.73], [1.0, 0.62]],
		"boxes": [[0.4, 0.7, 1.02, 0.5]],
		"cockpit": Vector3(0, 1.08, -0.3),
		"axles": [
			{"z": -1.48, "steer": true, "traction": false},
			{"z": 1.48, "steer": false, "traction": true},
		],
	},
	"truck": {
		"display_name": "FH16 750",
		"body_color": Color(0.07, 0.07, 0.08),
		"accent": Color(0.78, 0.62, 0.16),
		"mass": 6000.0,
		"engine_force": 14000.0,
		"brake_force": 240.0,
		"max_speed_kmh": 120.0,
		"max_steer": 0.45,
		"length": 6.6,
		"width": 2.5,
		"bottom_y": 0.6,
		"body_top": 1.1,
		"cabin_from": 0.56,
		"cabin_to": 0.99,
		"cabin_h": 1.7,
		"wheel_r": 0.52,
		"wheel_w": 0.36,
		"stiffness": 46.0,
		"travel": 0.34,
		"rest": 0.37,
		"node_y": 0.06,
		"max_susp": 25000.0,
		"damping_c": 1.2,
		"damping_r": 1.8,
		"grip": 2.6,
		"roll": 0.008,
		"shape_pow": 4.2,
		"sections": 26,
		"ring": 16,
		"com_y": 0.9,
		"tumble": 0.02,
		"profile": [[0.0, 2.3], [0.03, 2.42], [0.68, 2.42], [0.72, 2.8], [0.96, 2.8], [1.0, 1.2]],
		"boxes": [[0.74, 0.97, 1.95, 1.7], [0.05, 0.7, 1.76, 1.3]],
		"cockpit": Vector3(0, 2.45, -2.2),
		"axles": [
			{"z": -2.45, "steer": true, "traction": false},
			{"z": 1.5, "steer": false, "traction": true},
			{"z": 2.7, "steer": false, "traction": true},
		],
	},
}

var car_id := "sedan"
var spec: Dictionary
var controls := {"gas": false, "brake": false, "left": false, "right": false}
var damage := 0.0

var _hull_mesh_instance: MeshInstance3D
var _base_verts := PackedVector3Array()
var _dents := PackedVector3Array()
var _indices := PackedInt32Array()
var _skeleton := PackedVector3Array()
var _glass_meshes: Array[MeshInstance3D] = []
var _glass_clear_mat: StandardMaterial3D
var _glass_crack_mat: StandardMaterial3D
var _glass_stage := 0
var _tail_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _hood_pivot: Node3D
var _hood_open := false
var _hood_gone := false
var _engine_group: Node3D
var _steer_spin: Node3D
var _wind_player: AudioStreamPlayer
var _smoke: CPUParticles3D
var _shards: CPUParticles3D
var _wheels: Array = []
var _bumpers := {}
var _sparks: CPUParticles3D
var _prev_vel := Vector3.ZERO
var _engine_player: AudioStreamPlayer
var _skid_player: AudioStreamPlayer
var _crash_player: AudioStreamPlayer
var _glass_player: AudioStreamPlayer
var _pitch := 0.6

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
	_build_hull_data()
	_build_body()
	_build_wheels()
	_build_details()
	_build_interior()
	_build_glass()
	_build_particles()
	_build_audio()
	_prev_vel = linear_velocity

func get_speed_kmh() -> float:
	return linear_velocity.length() * 3.6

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
	_tail_mat.emission_energy_multiplier = 4.0 if brake else 1.1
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
	var wind := clampf(linear_velocity.length() / 42.0, 0.0, 1.0)
	_wind_player.volume_db = lerpf(-60.0, -16.0, wind * wind)
	_wind_player.pitch_scale = 0.85 + wind * 0.5
	if slip > 4.0 and f_speed > 4.0 and damage < 1.0:
		if not _skid_player.playing:
			_skid_player.play()
		_skid_player.pitch_scale = randf_range(0.9, 1.1)
	elif _skid_player.playing:
		_skid_player.stop()

func _update_wheels_visual(dt: float) -> void:
	for w in _wheels:
		var vis: Node3D = w["vis"]
		var wheel: VehicleWheel3D = w["node"]
		vis.rotate_object_local(Vector3(-1, 0, 0), wheel.get_rpm() / 60.0 * TAU * dt)
		var spring: Node3D = w["spring"]
		spring.scale.y = clampf(spec["node_y"] + 0.02 - wheel.transform.origin.y, 0.1, spec["rest"] + spec["travel"] + 0.16)
	if _steer_spin != null:
		_steer_spin.rotation.y = steering * -7.0
	if _hood_open and not _hood_gone and _hood_pivot != null:
		_hood_pivot.rotation.x = lerpf(_hood_pivot.rotation.x, -1.15, 1.0 - exp(-6.0 * dt))

var _grace := 0.0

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
	deform_at(local_pos, strength * 0.03)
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
	dm.material_override = _body_mat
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
	var radius: float = clampf(0.5 + strength * 0.6, 0.5, 2.0)
	var push := (global_transform.origin - to_global(local_pos)).normalized()
	if push.length_squared() < 0.5:
		push = Vector3(0, 0.2, 1)
	var local_push := global_transform.basis.inverse() * push
	for i in _base_verts.size():
		var d := _base_verts[i] + _dents[i] - local_pos
		var dist := d.length()
		if dist < radius:
			var falloff := 1.0 - dist / radius
			var add := local_push * strength * falloff * falloff
			var total := _dents[i] + add
			if total.length() > 0.45:
				total = total.normalized() * 0.45
			_dents[i] = total
	for i in _skeleton.size():
		if _skeleton[i].distance_to(local_pos) < radius * 1.4:
			_skeleton[i] += local_push * strength * 0.35
	_rebuild_mesh()

func _top_y(t: float) -> float:
	var pts: Array = spec["profile"]
	var u: float = clampf(t, 0.0, 1.0)
	for i in pts.size() - 1:
		var t0: float = pts[i][0]
		var t1: float = pts[i + 1][0]
		if u <= t1:
			var k: float = (u - t0) / maxf(t1 - t0, 0.0001)
			var s := 0.5 - 0.5 * cos(k * PI)
			return lerpf(pts[i][1], pts[i + 1][1], s)
	return pts[pts.size() - 1][1]

func _bottom_y(t: float) -> float:
	return spec["bottom_y"] + 0.2 * pow(absf(t - 0.5) * 2.0, 3.0)

func _half_w(t: float) -> float:
	var hw: float = spec["width"] / 2.0
	var u := absf(t - 0.5) * 2.0
	hw *= 1.0 - 0.18 * pow(u, 3.0)
	var roofk: float = clampf((_top_y(t) - spec["body_top"]) / maxf(spec["cabin_h"], 0.01), 0.0, 1.0)
	hw *= 1.0 - spec["tumble"] * roofk
	return hw

func _build_hull_data() -> void:
	var sections: int = spec["sections"]
	var ring: int = spec["ring"]
	var n_pow: float = spec["shape_pow"]
	var verts := PackedVector3Array()
	for s in sections:
		var t := float(s) / float(sections - 1)
		var z: float = (0.5 - t) * spec["length"]
		var hw := _half_w(t)
		var yb := _bottom_y(t)
		var yt := _top_y(t)
		var cy := (yb + yt) / 2.0
		var b := (yt - yb) / 2.0
		for r in ring:
			var ang := TAU * float(r) / float(ring)
			var c := absf(cos(ang))
			var si := absf(sin(ang))
			var x := signf(cos(ang)) * hw * pow(c, 2.0 / n_pow)
			var y := cy + signf(sin(ang)) * b * pow(si, 2.0 / n_pow)
			verts.append(Vector3(x, y, z))
	for s in sections - 1:
		for r in ring:
			var r2 := (r + 1) % ring
			var a := s * ring + r
			var b2 := s * ring + r2
			var c2 := (s + 1) * ring + r
			var d := (s + 1) * ring + r2
			_indices.append_array([a, b2, d, a, d, c2])
	var front_center := verts.size()
	verts.append(Vector3(0, (_bottom_y(1.0) + _top_y(1.0)) / 2.0, -(spec["length"] / 2.0 + 0.02)))
	var rear_center := verts.size()
	verts.append(Vector3(0, (_bottom_y(0.0) + _top_y(0.0)) / 2.0, spec["length"] / 2.0 + 0.02))
	var nose_base: int = (spec["sections"] - 1) * ring
	for r in ring:
		verts.append(verts[nose_base + r])
		indices_around(nose_base, r, front_center, true)
	for r in ring:
		verts.append(verts[r])
		indices_around(0, r, rear_center, false)
	_base_verts = verts
	_dents.resize(verts.size())
	_skeleton = PackedVector3Array([
		Vector3(spec["width"] / 2.0, spec["body_top"], -spec["length"] / 2.0),
		Vector3(-spec["width"] / 2.0, spec["body_top"], -spec["length"] / 2.0),
		Vector3(spec["width"] / 2.0, spec["body_top"], spec["length"] / 2.0),
		Vector3(-spec["width"] / 2.0, spec["body_top"], spec["length"] / 2.0),
		Vector3(0, spec["body_top"] + spec["cabin_h"], -spec["length"] * 0.2),
		Vector3(0, 0, 0),
	])
	_hull_mesh_instance = MeshInstance3D.new()
	_hull_mesh_instance.name = "Hull"
	add_child(_hull_mesh_instance)
	_rebuild_mesh()

func indices_around(section_base: int, r: int, center: int, front: bool) -> void:
	var ring: int = spec["ring"]
	var r2 := (r + 1) % ring
	var a := section_base + r
	var b2 := section_base + r2
	if front:
		_indices.append_array([a, b2, center])
	else:
		_indices.append_array([b2, a, center])

func _rebuild_mesh() -> void:
	if _body_mat == null:
		_body_mat = StandardMaterial3D.new()
		_body_mat.albedo_color = spec["body_color"]
		_body_mat.metallic = 0.4
		_body_mat.roughness = 0.34
	var verts := PackedVector3Array()
	verts.resize(_base_verts.size())
	for i in _base_verts.size():
		verts[i] = _base_verts[i] + _dents[i]
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in range(0, _indices.size(), 3):
		var a := _indices[i]
		var b := _indices[i + 1]
		var c := _indices[i + 2]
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
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _indices.size():
		var vi := _indices[i]
		st.set_normal(normals[vi])
		st.add_vertex(verts[vi])
	var mesh := st.commit()
	mesh.surface_set_material(0, _body_mat)
	_hull_mesh_instance.mesh = mesh

func _build_body() -> void:
	var body_h: float = spec["body_top"] - spec["bottom_y"]
	var low := CollisionShape3D.new()
	var low_box := BoxShape3D.new()
	low_box.size = Vector3(spec["width"] * 0.9, body_h, spec["length"] * 0.94)
	low.shape = low_box
	low.position = Vector3(0, spec["bottom_y"] + body_h / 2.0, 0)
	add_child(low)
	for b in spec["boxes"]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var t_mid: float = (b[0] + b[1]) / 2.0
		box.size = Vector3(spec["width"] * 0.86, b[3], (b[1] - b[0]) * spec["length"] * 0.95)
		cs.shape = box
		cs.position = Vector3(0, b[2], (0.5 - t_mid) * spec["length"])
		add_child(cs)

func _mat(color: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _build_wheels() -> void:
	var r: float = spec["wheel_r"]
	var ww: float = spec["wheel_w"]
	var half_track: float = spec["width"] / 2.0 - ww / 2.0 + 0.03
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.09, 0.09, 0.1)
	tire_mat.roughness = 0.95
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = spec["accent"] if car_id == "truck" else Color(0.75, 0.76, 0.8)
	rim_mat.metallic = 1.0
	rim_mat.roughness = 0.25
	for axle in spec["axles"]:
		for side in [-1.0, 1.0]:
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
			w.position = Vector3(side * half_track, spec["node_y"], axle["z"])
			var arch := MeshInstance3D.new()
			var arch_mesh := CylinderMesh.new()
			arch_mesh.top_radius = r * 1.28
			arch_mesh.bottom_radius = r * 1.28
			arch_mesh.height = ww + 0.14
			arch.mesh = arch_mesh
			arch.material_override = _mat(Color(0.05, 0.05, 0.06), 0.95)
			arch.rotation.z = PI / 2.0
			arch.position = Vector3(side * (half_track - 0.02), spec["node_y"] + 0.02, axle["z"])
			add_child(arch)
			var spring := Node3D.new()
			spring.position = Vector3(side * (half_track - ww * 0.5 - 0.06), spec["node_y"] + 0.02, axle["z"])
			var coil_mat := StandardMaterial3D.new()
			coil_mat.albedo_color = Color(0.85, 0.12, 0.1) if car_id == "sedan" else spec["accent"]
			coil_mat.metallic = 0.7
			coil_mat.roughness = 0.35
			for i in 8:
				var coil := MeshInstance3D.new()
				var torus := TorusMesh.new()
				torus.inner_radius = 0.07
				torus.outer_radius = 0.16
				coil.mesh = torus
				coil.material_override = coil_mat
				coil.position.y = -0.06 - i * 0.125
				spring.add_child(coil)
			var damper := MeshInstance3D.new()
			var damper_mesh := CylinderMesh.new()
			damper_mesh.top_radius = 0.032
			damper_mesh.bottom_radius = 0.032
			damper_mesh.height = 1.0
			damper.mesh = damper_mesh
			damper.material_override = _mat(Color(0.16, 0.17, 0.19), 0.4, 0.8)
			damper.position.y = -0.5
			spring.add_child(damper)
			add_child(spring)
			var vis := Node3D.new()
			var tire := MeshInstance3D.new()
			var tire_mesh := CylinderMesh.new()
			tire_mesh.top_radius = r
			tire_mesh.bottom_radius = r
			tire_mesh.height = ww
			tire_mesh.radial_segments = 20
			tire.mesh = tire_mesh
			tire.material_override = tire_mat
			tire.rotation.z = PI / 2.0
			vis.add_child(tire)
			var rim := MeshInstance3D.new()
			var rim_mesh := CylinderMesh.new()
			rim_mesh.top_radius = r * 0.55
			rim_mesh.bottom_radius = r * 0.55
			rim_mesh.height = ww + 0.02
			rim_mesh.radial_segments = 12
			rim.mesh = rim_mesh
			rim.material_override = rim_mat
			rim.rotation.z = PI / 2.0
			vis.add_child(rim)
			var hub := MeshInstance3D.new()
			var hub_mesh := CylinderMesh.new()
			hub_mesh.top_radius = 0.07
			hub_mesh.bottom_radius = 0.07
			hub_mesh.height = ww + 0.04
			hub.mesh = hub_mesh
			hub.material_override = _mat(Color(0.3, 0.31, 0.33), 0.4, 0.9)
			hub.rotation.z = PI / 2.0
			vis.add_child(hub)
			for sp in 5:
				var spoke := MeshInstance3D.new()
				var spoke_mesh := BoxMesh.new()
				spoke_mesh.size = Vector3(0.04, r * 0.82, 0.05)
				spoke.mesh = spoke_mesh
				spoke.material_override = rim_mat
				var ang := TAU * float(sp) / 5.0
				spoke.position = Vector3(0, cos(ang) * r * 0.42, sin(ang) * r * 0.42)
				spoke.rotation.x = -ang
				vis.add_child(spoke)
			w.add_child(vis)
			add_child(w)
			_wheels.append({"node": w, "vis": vis, "spring": spring})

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
	var w: float = spec["width"]
	var l: float = spec["length"]
	var head := _light_mat(Color(1.0, 0.98, 0.9), 3.0)
	_tail_mat = _light_mat(Color(0.9, 0.05, 0.02), 1.1)
	var mirror_mat := _mat(spec["body_color"].darkened(0.15), 0.4, 0.5)
	var glass_mat := _mat(Color(0.75, 0.82, 0.88), 0.15, 0.8)
	for side in [-1.0, 1.0]:
		_detail_box(Vector3(0.16, 0.03, 0.08), Vector3(side * (w / 2.0 - 0.05), spec["body_top"] + spec["cabin_h"] * 0.28, -(l * 0.5 - spec["length"] * 0.36)), dark)
		_detail_box(Vector3(0.06, 0.09, 0.2), Vector3(side * (w / 2.0 + 0.05), spec["body_top"] + spec["cabin_h"] * 0.34, -(l * 0.5 - spec["length"] * 0.36)), mirror_mat)
	if car_id == "sedan":
		_bumpers["front"] = _detail_box(Vector3(w * 0.92, 0.16, 0.22), Vector3(0, 0.42, -l / 2.0 + 0.02), dark)
		_bumpers["rear"] = _detail_box(Vector3(w * 0.92, 0.16, 0.22), Vector3(0, 0.46, l / 2.0 - 0.02), dark)
		_detail_box(Vector3(0.55, 0.13, 0.06), Vector3(0, 0.55, -l / 2.0 + 0.045), chrome)
		_detail_box(Vector3(0.26, 0.12, 0.06), Vector3(-0.5, 0.55, -l / 2.0 + 0.04), head)
		_detail_box(Vector3(0.26, 0.12, 0.06), Vector3(0.5, 0.55, -l / 2.0 + 0.04), head)
		_detail_box(Vector3(0.4, 0.12, 0.06), Vector3(-0.55, 0.68, l / 2.0 - 0.045), _tail_mat)
		_detail_box(Vector3(0.4, 0.12, 0.06), Vector3(0.55, 0.68, l / 2.0 - 0.045), _tail_mat)
		_detail_box(Vector3(0.05, 0.1, l * 0.46), Vector3(-w / 2.0 + 0.03, 0.32, 0), dark)
		_detail_box(Vector3(0.05, 0.1, l * 0.46), Vector3(w / 2.0 - 0.03, 0.32, 0), dark)
		_detail_box(Vector3(0.44, 0.13, 0.03), Vector3(0, 0.5, -l / 2.0 + 0.05), _mat(Color(0.85, 0.85, 0.82), 0.5))
		_detail_box(Vector3(0.44, 0.13, 0.03), Vector3(0, 0.52, l / 2.0 - 0.05), _mat(Color(0.85, 0.85, 0.82), 0.5))
		for side2 in [-1.0, 1.0]:
			_detail_box(Vector3(0.015, 0.02, l * 0.34), Vector3(side2 * (_half_w(0.62) + 0.005), 0.5, -l * 0.09), dark)
			_detail_box(Vector3(0.015, 0.02, l * 0.2), Vector3(side2 * (_half_w(0.24) + 0.005), 0.55, l * 0.26), dark)
			_detail_box(Vector3(0.02, 0.045, 0.16), Vector3(side2 * (_half_w(0.6) - 0.005), 0.72, -l * 0.06), chrome)
			_detail_box(Vector3(0.02, 0.045, 0.14), Vector3(side2 * (_half_w(0.24) - 0.005), 0.74, l * 0.24), chrome)
		var exhaust := MeshInstance3D.new()
		var ex_mesh := CylinderMesh.new()
		ex_mesh.top_radius = 0.045
		ex_mesh.bottom_radius = 0.045
		ex_mesh.height = 0.18
		exhaust.mesh = ex_mesh
		exhaust.material_override = chrome
		exhaust.rotation.x = PI / 2.0
		exhaust.position = Vector3(-0.45, 0.3, l / 2.0 + 0.02)
		add_child(exhaust)
		_engine_group = Node3D.new()
		_engine_group.position = Vector3(0, 0.78, -1.5)
		_engine_group.visible = false
		add_child(_engine_group)
		var block := MeshInstance3D.new()
		var block_mesh := BoxMesh.new()
		block_mesh.size = Vector3(0.68, 0.3, 0.55)
		block.mesh = block_mesh
		block.material_override = _mat(Color(0.22, 0.23, 0.25), 0.5, 0.7)
		_engine_group.add_child(block)
		var cover := MeshInstance3D.new()
		var cover_mesh := BoxMesh.new()
		cover_mesh.size = Vector3(0.56, 0.12, 0.42)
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
			ribm.position = Vector3(0, 0.28, -0.13 + rib * 0.13)
			_engine_group.add_child(ribm)
		for pipe in 2:
			var pipe_m := MeshInstance3D.new()
			var pipe_mesh := CylinderMesh.new()
			pipe_mesh.top_radius = 0.05
			pipe_mesh.bottom_radius = 0.05
			pipe_mesh.height = 0.34
			pipe_m.mesh = pipe_mesh
			pipe_m.material_override = chrome
			pipe_m.rotation.z = PI / 2.0
			pipe_m.position = Vector3(0, 0.3, -0.2 + pipe * 0.4)
			_engine_group.add_child(pipe_m)
		var pulley := MeshInstance3D.new()
		var pulley_mesh := CylinderMesh.new()
		pulley_mesh.top_radius = 0.1
		pulley_mesh.bottom_radius = 0.1
		pulley_mesh.height = 0.06
		pulley.mesh = pulley_mesh
		pulley.material_override = chrome
		pulley.rotation.z = PI / 2.0
		pulley.position = Vector3(0, 0.1, -0.32)
		_engine_group.add_child(pulley)
		_hood_pivot = Node3D.new()
		_hood_pivot.position = Vector3(0, 0.81, -0.86)
		add_child(_hood_pivot)
		var hood := MeshInstance3D.new()
		var hood_mesh := BoxMesh.new()
		hood_mesh.size = Vector3(w * 0.76, 0.035, 1.16)
		hood.mesh = hood_mesh
		hood.material_override = _body_mat
		hood.position = Vector3(0, 0.035, -0.62)
		hood.rotation.x = -0.04
		_hood_pivot.add_child(hood)
	else:
		var gold := StandardMaterial3D.new()
		gold.albedo_color = spec["accent"]
		gold.metallic = 0.9
		gold.roughness = 0.3
		_bumpers["front"] = _detail_box(Vector3(w * 0.92, 0.4, 0.28), Vector3(0, 0.75, -l / 2.0 + 0.1), dark)
		_bumpers["rear"] = _detail_box(Vector3(w * 0.92, 0.4, 0.28), Vector3(0, 0.9, l / 2.0 - 0.1), dark)
		_detail_box(Vector3(1.9, 0.5, 0.1), Vector3(0, 1.45, -l / 2.0 + 0.09), dark)
		_detail_box(Vector3(0.4, 0.25, 0.1), Vector3(-0.75, 1.45, -l / 2.0 + 0.09), head)
		_detail_box(Vector3(0.4, 0.25, 0.1), Vector3(0.75, 1.45, -l / 2.0 + 0.09), head)
		_detail_box(Vector3(0.45, 0.2, 0.08), Vector3(-0.85, 1.45, l / 2.0 - 0.09), _tail_mat)
		_detail_box(Vector3(0.45, 0.2, 0.08), Vector3(0.85, 1.45, l / 2.0 - 0.09), _tail_mat)
		_detail_box(Vector3(0.035, 0.4, 1.5), Vector3(-w / 2.0 + 0.03, 2.2, -2.2), gold)
		_detail_box(Vector3(0.035, 0.4, 1.5), Vector3(w / 2.0 - 0.03, 2.2, -2.2), gold)
		_detail_box(Vector3(0.035, 0.5, 3.0), Vector3(-w / 2.0 + 0.03, 1.85, 0.9), gold)
		_detail_box(Vector3(0.035, 0.5, 3.0), Vector3(w / 2.0 - 0.03, 1.85, 0.9), gold)

func _build_interior() -> void:
	var dark := _mat(Color(0.1, 0.1, 0.12), 0.8)
	var seat_mat := _mat(Color(0.16, 0.17, 0.2), 0.9)
	var wheel_pos: Vector3
	var dash_pos: Vector3
	var seat_z: float
	if car_id == "sedan":
		wheel_pos = Vector3(-0.36, 0.92, -0.52)
		dash_pos = Vector3(0, 0.86, -0.78)
		seat_z = 0.12
	else:
		wheel_pos = Vector3(-0.72, 2.12, -2.5)
		dash_pos = Vector3(0, 2.05, -2.75)
		seat_z = -1.95
	var dash := _detail_box(Vector3(spec["width"] * 0.72, 0.14, 0.3), dash_pos, dark)
	dash.rotation.x = -0.15
	var screen := MeshInstance3D.new()
	var screen_mesh := BoxMesh.new()
	screen_mesh.size = Vector3(0.3, 0.16, 0.02)
	screen.mesh = screen_mesh
	screen.material_override = _light_mat(Color(0.2, 0.5, 0.9), 1.6)
	screen.position = dash_pos + Vector3(0.3, 0.08, 0.14)
	screen.rotation.x = -0.15
	add_child(screen)
	for side in [-1.0, 1.0]:
		var seat := MeshInstance3D.new()
		var seat_mesh := BoxMesh.new()
		seat_mesh.size = Vector3(0.48, 0.5, 0.5)
		seat.mesh = seat_mesh
		seat.material_override = seat_mat
		seat.position = Vector3(side * spec["width"] * 0.18, spec["bottom_y"] + 0.42, seat_z)
		add_child(seat)
		var back := MeshInstance3D.new()
		var back_mesh := BoxMesh.new()
		back_mesh.size = Vector3(0.48, 0.55, 0.12)
		back.mesh = back_mesh
		back.material_override = seat_mat
		back.position = Vector3(side * spec["width"] * 0.18, spec["bottom_y"] + 0.85, seat_z + 0.26)
		back.rotation.x = 0.15
		add_child(back)
	var wheel_rig := Node3D.new()
	wheel_rig.position = wheel_pos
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

func _glass_span(t1: float, t2: float, wfrac: float) -> void:
	var l: float = spec["length"]
	var y1: float = _top_y(t1) - 0.03
	var y2: float = _top_y(t2) - 0.03
	var z1: float = (0.5 - t1) * l
	var z2: float = (0.5 - t2) * l
	var mid := Vector3(0, (y1 + y2) / 2.0, (z1 + z2) / 2.0)
	var dir := Vector3(0, y2 - y1, z2 - z1).normalized()
	var xax := Vector3(1, 0, 0)
	var yax := dir.cross(xax).normalized()
	var ln := Vector3(0, y2 - y1, z2 - z1).length() + 0.02
	var hw: float = _half_w((t1 + t2) / 2.0) * wfrac
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(hw * 2.0, 0.03, ln)
	mi.mesh = box
	mi.material_override = _glass_clear_mat
	mi.position = mid - yax * 0.02
	mi.basis = Basis(xax, yax, dir)
	add_child(mi)
	_glass_meshes.append(mi)

func _side_glass(t1: float, t2: float, y_lo: float, y_hi: float) -> void:
	var l: float = spec["length"]
	var t_mid := (t1 + t2) / 2.0
	var hw: float = _half_w(t_mid)
	var box := BoxMesh.new()
	box.size = Vector3(0.03, y_hi - y_lo, (t2 - t1) * l * 0.9)
	for side in [-1.0, 1.0]:
		var pane := MeshInstance3D.new()
		pane.mesh = box
		pane.material_override = _glass_clear_mat
		pane.position = Vector3(side * (hw - 0.035), (y_lo + y_hi) / 2.0, (0.5 - t_mid) * l)
		add_child(pane)
		_glass_meshes.append(pane)

func _build_glass() -> void:
	_glass_clear_mat = StandardMaterial3D.new()
	_glass_clear_mat.albedo_color = Color(0.55, 0.7, 0.85, 0.32)
	_glass_clear_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_clear_mat.metallic = 0.6
	_glass_clear_mat.roughness = 0.05
	_glass_crack_mat = _glass_clear_mat.duplicate()
	_glass_crack_mat.albedo_texture = _make_crack_texture()
	_glass_crack_mat.albedo_color = Color(0.7, 0.75, 0.8, 0.55)
	if car_id == "sedan":
		_glass_span(0.565, 0.675, 0.85)
		_glass_span(0.25, 0.37, 0.82)
		_side_glass(0.38, 0.62, 0.86, _top_y(0.47) - 0.09)
	else:
		_glass_span(0.955, 0.985, 0.88)
		_side_glass(0.75, 0.94, 2.02, 2.62)
	_shards = CPUParticles3D.new()
	_shards.emitting = false
	_shards.one_shot = true
	_shards.amount = 20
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
	if damage > 0.45:
		stage = 2
	if damage > 0.65:
		stage = 3
	if stage == _glass_stage:
		return
	_glass_stage = stage
	if stage >= 1:
		for mi in _glass_meshes:
			if mi.visible:
				mi.material_override = _glass_crack_mat
	if stage >= 2:
		_break_glass(0)
	if stage >= 3:
		_break_glass(1)
		_break_glass(2)
		_break_glass(3)

func _break_glass(idx: int) -> void:
	if idx >= _glass_meshes.size():
		return
	var mi := _glass_meshes[idx]
	if not mi.visible:
		return
	mi.visible = false
	_shards.global_position = mi.global_position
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
	_smoke.position = Vector3(0, spec["body_top"] + 0.15, -spec["length"] * 0.32)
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
