extends Node3D
# ============================================================================
#  ШТУРМ АЭРОДРОМА «ВИХРЬ» — вся игра в одном файле (Godot 4.3+, Forward+)
#  Запуск: пустой проект -> сцена с Node3D -> этот скрипт на корень -> F6.
#  Опционально для макс. FPS: Project Settings -> Rendering -> Occlusion
#  Culling -> Use Occlusion Culling = On (окклюдеры уже расставлены в уровне).
# ============================================================================

var level
var fx
var sfx
var hud
var player
var allies: Array = []
var enemies: Array = []
var objectives: Array = []
var env: Environment
var ended := false
var elapsed := 0.0
var squad_kills := 0
var quality_high := true
var sound_on := true
var rumble_t := 6.0

# ============================ ЗВУК (синтез PCM) =============================
class Sfx extends Node:
	const RATE := 22050
	var shot: AudioStreamWAV
	var boom: AudioStreamWAV
	var step: AudioStreamWAV
	var click: AudioStreamWAV
	var hit: AudioStreamWAV
	var wind: AudioStreamWAV

	func _ready() -> void:
		shot = _build("shot", 0.18)
		boom = _build("boom", 1.3)
		step = _build("step", 0.09)
		click = _build("click", 0.06)
		hit = _build("hit", 0.09)
		wind = _build("wind", 4.0, true)

	func _build(kind: String, dur: float, looping := false) -> AudioStreamWAV:
		var n := int(dur * RATE)
		var bytes := PackedByteArray()
		bytes.resize(n * 2)
		var brown := 0.0
		var rng := RandomNumberGenerator.new()
		for i in n:
			var t := float(i) / RATE
			var w := rng.randf_range(-1.0, 1.0)
			var v := 0.0
			match kind:
				"shot":
					v = w * exp(-t * 42.0) * 0.85 + sin(TAU * 90.0 * t) * exp(-t * 26.0) * 0.8
				"boom":
					brown = clampf(brown + w * 0.12, -1.0, 1.0)
					v = brown * exp(-t * 3.2) * 2.2 + sin(TAU * 52.0 * t) * exp(-t * 5.0) * 0.9
				"step":
					v = w * exp(-t * 60.0) * 0.5
				"click":
					v = sin(TAU * 1800.0 * t) * exp(-t * 160.0) * 0.5
				"hit":
					v = sin(TAU * 1200.0 * t) * exp(-t * 90.0) * 0.6
				"wind":
					brown = clampf(brown + w * 0.03, -1.0, 1.0)
					v = brown * 1.5
			bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = RATE
		wav.stereo = false
		wav.data = bytes
		if looping:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = n
		return wav

# ======================= ЭФФЕКТЫ (пулы) + ВЗРЫВЫ ============================
class Fx extends Node3D:
	var game
	var sfx
	var shake_power := 0.0
	var _tracers: Array = []
	var _tracer_i := 0
	var _decals: Array = []
	var _decal_i := 0
	var _impacts: Array = []
	var _impact_i := 0
	var _sparks: Array = []
	var _spark_i := 0
	var _booms: Array = []
	var _boom_i := 0
	var _lights: Array = []
	var _light_i := 0
	var _voices: Array = []
	var _voice_i := 0

	func _ready() -> void:
		sfx = game.sfx
		var hole := _make_hole_texture()
		for i in 40:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.03, 0.03, 1.0)
			m.mesh = bm
			m.material_override = _quad_mat(Color(2.0, 1.5, 0.7), true)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visible = false
			add_child(m)
			_tracers.append(m)
		for i in 48:
			var m := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.16, 0.16)
			m.mesh = qm
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = hole
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visible = false
			add_child(m)
			_decals.append(m)
		for i in 14:
			_impacts.append(_make_burst(false, Color(0.6, 0.58, 0.55), 0.45, 1.5, 4.0, Vector3(0, -6, 0), 0.06, 0.14))
		for i in 14:
			_sparks.append(_make_burst(true, Color(2.5, 1.6, 0.7), 0.3, 3.0, 8.0, Vector3(0, -14, 0), 0.03, 0.07))
		for i in 5:
			_booms.append(_make_boom())
		for i in 6:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.8, 0.5)
			l.omni_range = 7.0
			l.light_energy = 0.0
			l.shadow_enabled = false
			add_child(l)
			_lights.append(l)
		for i in 24:
			var p := AudioStreamPlayer3D.new()
			p.max_distance = 150.0
			add_child(p)
			_voices.append(p)

	func _process(delta: float) -> void:
		shake_power = move_toward(shake_power, 0.0, delta * 1.6)

	func _quad_mat(color: Color, additive: bool) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = color
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if additive:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		return m

	func _make_hole_texture() -> ImageTexture:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for x in 32:
			for y in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
				var a := pow(clampf(1.0 - d, 0.0, 1.0), 1.5) * 0.9
				img.set_pixel(x, y, Color(0.04, 0.04, 0.04, a))
		return ImageTexture.create_from_image(img)

	func _make_burst(additive: bool, color: Color, life: float, vmin: float, vmax: float, grav: Vector3, smin: float, smax: float) -> GPUParticles3D:
		var p := GPUParticles3D.new()
		p.amount = 14
		p.lifetime = life
		p.one_shot = true
		p.explosiveness = 1.0
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-10, -10, -10), Vector3(20, 20, 20))
		var mat := ParticleProcessMaterial.new()
		mat.direction = Vector3.UP
		mat.spread = 50.0
		mat.initial_velocity_min = vmin
		mat.initial_velocity_max = vmax
		mat.gravity = grav
		mat.damping_min = 1.0
		mat.damping_max = 3.0
		mat.scale_min = smin
		mat.scale_max = smax
		mat.color = color
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 1.0))
		curve.add_point(Vector2(1.0, 0.1))
		var ct := CurveTexture.new()
		ct.curve = curve
		mat.scale_curve = ct
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var gt := GradientTexture1D.new()
		gt.gradient = g
		mat.color_ramp = gt
		p.process_material = mat
		var qm := QuadMesh.new()
		qm.size = Vector2(1, 1)
		qm.material = _quad_mat(Color(1, 1, 1), additive)
		p.draw_pass_1 = qm
		p.emitting = false
		add_child(p)
		return p

	func _make_boom() -> Dictionary:
		var fire := GPUParticles3D.new()
		fire.amount = 36
		fire.lifetime = 0.55
		fire.one_shot = true
		fire.explosiveness = 1.0
		fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fire.visibility_aabb = AABB(Vector3(-12, -12, -12), Vector3(24, 24, 24))
		var fm := ParticleProcessMaterial.new()
		fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		fm.emission_sphere_radius = 0.4
		fm.direction = Vector3.UP
		fm.spread = 180.0
		fm.initial_velocity_min = 4.0
		fm.initial_velocity_max = 10.0
		fm.gravity = Vector3(0, 3, 0)
		fm.damping_min = 2.0
		fm.damping_max = 4.0
		fm.scale_min = 0.5
		fm.scale_max = 1.0
		var fc := Curve.new()
		fc.add_point(Vector2(0.0, 1.0))
		fc.add_point(Vector2(1.0, 0.05))
		var fct := CurveTexture.new()
		fct.curve = fc
		fm.scale_curve = fct
		var fg := Gradient.new()
		fg.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		fg.colors = PackedColorArray([Color(1.5, 1.2, 0.6, 1), Color(1.2, 0.4, 0.08, 0.9), Color(0.2, 0.05, 0.0, 0)])
		var fgt := GradientTexture1D.new()
		fgt.gradient = fg
		fm.color_ramp = fgt
		fire.process_material = fm
		var qm := QuadMesh.new()
		qm.size = Vector2(1, 1)
		qm.material = _quad_mat(Color(1, 1, 1), true)
		fire.draw_pass_1 = qm
		fire.emitting = false
		add_child(fire)
		var smoke := GPUParticles3D.new()
		smoke.amount = 18
		smoke.lifetime = 1.8
		smoke.one_shot = true
		smoke.explosiveness = 0.9
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.visibility_aabb = AABB(Vector3(-12, -12, -12), Vector3(24, 24, 24))
		var sm := ParticleProcessMaterial.new()
		sm.direction = Vector3.UP
		sm.spread = 60.0
		sm.initial_velocity_min = 1.0
		sm.initial_velocity_max = 3.0
		sm.gravity = Vector3(0, 1.5, 0)
		sm.damping_min = 0.5
		sm.damping_max = 1.5
		sm.scale_min = 0.7
		sm.scale_max = 1.2
		var sc := Curve.new()
		sc.add_point(Vector2(0.0, 0.5))
		sc.add_point(Vector2(1.0, 2.2))
		var sct := CurveTexture.new()
		sct.curve = sc
		sm.scale_curve = sct
		sm.color = Color(0.3, 0.28, 0.27, 0.55)
		var sg := Gradient.new()
		sg.offsets = PackedFloat32Array([0.0, 1.0])
		sg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var sgt := GradientTexture1D.new()
		sgt.gradient = sg
		sm.color_ramp = sgt
		smoke.process_material = sm
		var qm2 := QuadMesh.new()
		qm2.size = Vector2(1, 1)
		qm2.material = _quad_mat(Color(1, 1, 1), false)
		smoke.draw_pass_1 = qm2
		smoke.emitting = false
		add_child(smoke)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.6, 0.25)
		light.light_energy = 0.0
		light.shadow_enabled = false
		add_child(light)
		return {"fire": fire, "smoke": smoke, "light": light}

	func _basis_towards(dir: Vector3) -> Basis:
		var d := dir.normalized()
		if d.dot(Vector3.BACK) > 0.9999:
			return Basis()
		if d.dot(Vector3.BACK) < -0.9999:
			return Basis(Vector3.UP, PI)
		return Basis(Quaternion(Vector3.BACK, d))

	func tracer(a: Vector3, b: Vector3) -> void:
		var length := a.distance_to(b)
		if length < 0.3:
			return
		var m: MeshInstance3D = _tracers[_tracer_i]
		_tracer_i = (_tracer_i + 1) % _tracers.size()
		m.global_position = (a + b) * 0.5
		m.global_basis = _basis_towards(b - a)
		m.scale = Vector3(1, 1, length)
		m.transparency = 0.0
		m.visible = true
		if m.has_meta("tw"):
			var old: Tween = m.get_meta("tw")
			if old and old.is_valid():
				old.kill()
		var tw := create_tween()
		tw.tween_property(m, "transparency", 1.0, 0.07)
		tw.tween_callback(func(): m.visible = false)
		m.set_meta("tw", tw)

	func decal(pos: Vector3, normal: Vector3, scale_mul := 1.0) -> void:
		var m: MeshInstance3D = _decals[_decal_i]
		_decal_i = (_decal_i + 1) % _decals.size()
		m.global_position = pos + normal * 0.012
		m.global_basis = _basis_towards(normal)
		m.rotate_object_local(Vector3.BACK, randf() * TAU)
		m.scale = Vector3.ONE * randf_range(0.8, 1.4) * scale_mul
		m.visible = true

	func impact(pos: Vector3, normal: Vector3, with_decal := true) -> void:
		var p: GPUParticles3D = _impacts[_impact_i]
		_impact_i = (_impact_i + 1) % _impacts.size()
		p.process_material.color = Color(0.6, 0.58, 0.55)
		p.process_material.direction = normal
		p.global_position = pos
		p.restart()
		p.emitting = true
		if with_decal:
			decal(pos, normal)

	func blood(pos: Vector3, dir: Vector3) -> void:
		var p: GPUParticles3D = _impacts[_impact_i]
		_impact_i = (_impact_i + 1) % _impacts.size()
		p.process_material.color = Color(0.45, 0.03, 0.03)
		p.process_material.direction = dir
		p.global_position = pos
		p.restart()
		p.emitting = true

	func sparks(pos: Vector3, dir: Vector3, color: Color, spread := 45.0) -> void:
		var p: GPUParticles3D = _sparks[_spark_i]
		_spark_i = (_spark_i + 1) % _sparks.size()
		p.process_material.color = color
		p.process_material.direction = dir
		p.process_material.spread = spread
		p.global_position = pos
		p.restart()
		p.emitting = true

	func muzzle(pos: Vector3) -> void:
		var l: OmniLight3D = _lights[_light_i]
		_light_i = (_light_i + 1) % _lights.size()
		l.global_position = pos
		l.light_energy = 2.5
		if l.has_meta("tw"):
			var old: Tween = l.get_meta("tw")
			if old and old.is_valid():
				old.kill()
		var tw := create_tween()
		tw.tween_property(l, "light_energy", 0.0, 0.06)
		l.set_meta("tw", tw)
		sparks(pos, Vector3.UP, Color(2.5, 1.6, 0.7), 120.0)

	func play3d(stream: AudioStream, pos: Vector3, pitch := 1.0, unit := 9.0, maxd := 150.0) -> void:
		var v: AudioStreamPlayer3D = _voices[_voice_i]
		_voice_i = (_voice_i + 1) % _voices.size()
		v.stop()
		v.stream = stream
		v.global_position = pos
		v.pitch_scale = pitch
		v.unit_size = unit
		v.max_distance = maxd
		v.play()

	func explode(pos: Vector3, radius: float, dmg: float, source: Node = null) -> void:
		var b: Dictionary = _booms[_boom_i]
		_boom_i = (_boom_i + 1) % _booms.size()
		var fire: GPUParticles3D = b.fire
		var smoke: GPUParticles3D = b.smoke
		var light: OmniLight3D = b.light
		fire.global_position = pos
		fire.restart()
		fire.emitting = true
		smoke.global_position = pos
		smoke.restart()
		smoke.emitting = true
		light.global_position = pos + Vector3.UP * 0.5
		light.omni_range = radius * 2.2
		light.light_energy = 14.0
		if light.has_meta("tw"):
			var old: Tween = light.get_meta("tw")
			if old and old.is_valid():
				old.kill()
		var tw := create_tween()
		tw.tween_property(light, "light_energy", 0.0, 0.35)
		light.set_meta("tw", tw)
		play3d(sfx.boom, pos, randf_range(0.85, 1.15), 26.0, 500.0)
		if pos.y < 2.0:
			decal(Vector3(pos.x, 0.02, pos.z), Vector3.UP, 3.0)
		var pl = game.player
		if is_instance_valid(pl):
			var d = pl.global_position.distance_to(pos)
			if d < 30.0:
				shake_power = maxf(shake_power, (1.0 - d / 30.0) * 0.9)
		var space := get_world_3d().direct_space_state
		var params := PhysicsShapeQueryParameters3D.new()
		var sph := SphereShape3D.new()
		sph.radius = radius
		params.shape = sph
		params.transform = Transform3D(Basis(), pos)
		params.collision_mask = 2 | 4
		var exclude: Array[RID] = []
		if source is PhysicsBody3D:
			exclude.append((source as PhysicsBody3D).get_rid())
		params.exclude = exclude
		var hits := space.intersect_shape(params, 48)
		var src_team = null
		if source != null and is_instance_valid(source):
			src_team = source.get("team")
		var seen := {}
		for h in hits:
			var body = h.collider
			if body == null or seen.has(body):
				continue
			seen[body] = true
			var center: Vector3 = (body as Node3D).global_position + Vector3.UP * 0.9
			var to := center - pos
			var d := to.length()
			var falloff := clampf(1.0 - d / radius, 0.0, 1.0)
			if body is RigidBody3D:
				(body as RigidBody3D).apply_central_impulse(to.normalized() * 7.0 * falloff * (body as RigidBody3D).mass)
			if body.has_method("apply_damage"):
				var vt = body.get("team")
				if src_team != null and vt != null and src_team == vt:
					continue # без friendly fire от своих гранат
				var rq := PhysicsRayQueryParameters3D.create(pos, center, 1)
				if not space.intersect_ray(rq).is_empty():
					continue # стена защищает
				body.apply_damage(dmg * (0.35 + 0.65 * falloff), to.normalized(), pos, source)
		if is_instance_valid(game):
			game.noise(pos, 80.0)

# ============================ УРОВЕНЬ (аэродром) ============================
class Level extends NavigationRegion3D:
	var game
	var cover_points: Array = []
	var enemy_posts: Array = []
	var player_start := Vector3(0, 0.2, 92)
	var reinforce_points := [Vector3(-60, 0.2, -88), Vector3(0, 0.2, -88), Vector3(60, 0.2, -88)]
	var objective_defs := [
		{"pos": Vector3(0, 0, 0), "radius": 15.0, "title": "ВПП"},
		{"pos": Vector3(0, 0, -46), "radius": 30.0, "title": "Ангары"},
		{"pos": Vector3(72, 0, -52), "radius": 12.0, "title": "Вышка"},
	]
	var mats := {}

	func _ready() -> void:
		_materials()
		_ground_and_runway()
		_hangars()
		_tower()
		_fuel()
		_fences()
		_cover_props()
		_wreck()
		_grass()
		_floodlights()

	func _materials() -> void:
		_mat("grass", Color(0.22, 0.26, 0.16), 1.0)
		_mat("concrete", Color(0.42, 0.42, 0.44), 0.95)
		_mat("asphalt", Color(0.25, 0.25, 0.27), 0.95)
		_mat("white", Color(0.85, 0.85, 0.8), 0.9)
		_mat("hangar", Color(0.5, 0.48, 0.45), 0.8, 0.2)
		_mat("roof", Color(0.32, 0.32, 0.34), 0.85)
		_mat("dark", Color(0.2, 0.21, 0.23), 0.8)
		_mat("glass", Color(0.35, 0.8, 1.0), 0.3, 0.0, 2.0)
		_mat("metal", Color(0.55, 0.55, 0.58), 0.5, 0.6)
		_mat("fence", Color(0.3, 0.32, 0.33), 0.7, 0.4)
		_mat("sandbag", Color(0.55, 0.5, 0.35), 1.0)
		_mat("wood", Color(0.45, 0.33, 0.2), 0.9)
		_mat("burnt", Color(0.3, 0.3, 0.32), 1.0)
		_mat("lamp", Color(1.0, 0.85, 0.55), 0.5, 0.0, 3.0)
		_mat("redlamp", Color(3.0, 0.2, 0.2), 0.5, 0.0, 2.0)

	func _mat(n: String, color: Color, rough := 0.9, metal := 0.0, emit := 0.0) -> void:
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		if emit > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = emit
		mats[n] = m

	func box(pos: Vector3, size: Vector3, mat: Material, solid := true, occlude := false, shadow := true) -> MeshInstance3D:
		var bm := BoxMesh.new()
		bm.size = size
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if solid:
			var body := StaticBody3D.new()
			body.collision_layer = 1
			body.position = pos
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = size
			cs.shape = sh
			body.add_child(cs)
			body.add_child(mi)
			add_child(body)
			if occlude:
				var oc := OccluderInstance3D.new()
				var bo := BoxOccluder3D.new()
				bo.size = size
				oc.occluder = bo
				oc.position = pos
				add_child(oc)
		else:
			mi.position = pos
			add_child(mi)
		return mi

	func _ground_and_runway() -> void:
		box(Vector3(0, -0.5, 10), Vector3(430, 1, 330), mats.grass)
		box(Vector3(0, 0.03, -38), Vector3(210, 0.14, 78), mats.concrete)
		box(Vector3(0, 0.07, 0), Vector3(172, 0.16, 16), mats.asphalt)
		box(Vector3(0, 0.05, -17), Vector3(172, 0.12, 7), mats.asphalt)
		for x in range(-80, 81, 8):
			box(Vector3(x, 0.16, 0), Vector3(4, 0.02, 0.35), mats.white, false, false, false)
		for side in [-78.0, 78.0]:
			for i in range(-3, 4):
				box(Vector3(side, 0.16, i * 1.7), Vector3(6, 0.02, 0.8), mats.white, false, false, false)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sm.radial_segments = 6
		sm.rings = 4
		mm.mesh = sm
		var positions: Array = []
		for x in range(-84, 85, 8):
			positions.append(Vector3(x, 0.2, 8.4))
			positions.append(Vector3(x, 0.2, -8.4))
		mm.instance_count = positions.size()
		for i in positions.size():
			mm.set_instance_transform(i, Transform3D(Basis(), positions[i]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mats.lamp
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		for p in [Vector3(-70, 0.2, -9), Vector3(-40, 0.2, 9), Vector3(-10, 0.2, -8), Vector3(10, 0.2, 8),
				Vector3(-10, 0.2, 8), Vector3(10, 0.2, -8), Vector3(40, 0.2, -9), Vector3(70, 0.2, 9)]:
			enemy_posts.append(p)

	func _hangars() -> void:
		for x in [-45.0, -15.0, 15.0, 45.0]:
			box(Vector3(x, 3.5, -54), Vector3(16, 7, 0.5), mats.hangar, true, true)
			box(Vector3(x - 8, 3.5, -48), Vector3(0.5, 7, 12), mats.hangar, true, true)
			box(Vector3(x + 8, 3.5, -48), Vector3(0.5, 7, 12), mats.hangar, true, true)
			box(Vector3(x, 7.2, -48), Vector3(17, 0.5, 13), mats.roof, true, true)
			box(Vector3(x, 6.4, -42), Vector3(16, 1.6, 0.5), mats.hangar, true, true)
			box(Vector3(x - 7.7, 3.2, -42), Vector3(0.6, 6.4, 0.5), mats.hangar, true, true)
			box(Vector3(x + 7.7, 3.2, -42), Vector3(0.6, 6.4, 0.5), mats.hangar, true, true)
			_rigid_crate(Vector3(x + 3, 0.6, -50))
			enemy_posts.append(Vector3(x, 0.2, -50))
			enemy_posts.append(Vector3(x, 0.2, -39))
			cover_points.append(Vector3(x - 9, 0, -41))
			cover_points.append(Vector3(x + 9, 0, -41))

	func _tower() -> void:
		box(Vector3(72, 7, -52), Vector3(5, 14, 5), mats.concrete, true, true)
		box(Vector3(72, 15.6, -52), Vector3(8, 3.2, 8), mats.dark, true, true)
		box(Vector3(72, 15.6, -52), Vector3(8.15, 1.1, 8.15), mats.glass, false, false, false)
		box(Vector3(72, 17.4, -52), Vector3(8.6, 0.4, 8.6), mats.roof, true, false)
		box(Vector3(72, 19.5, -52), Vector3(0.12, 4, 0.12), mats.metal, false)
		box(Vector3(72, 21.6, -52), Vector3(0.3, 0.3, 0.3), mats.redlamp, false, false, false)
		for p in [Vector3(66, 0.2, -46), Vector3(78, 0.2, -46), Vector3(72, 0.2, -58),
				Vector3(64, 0.2, -58), Vector3(72, 0.2, -42), Vector3(80, 0.2, -56)]:
			enemy_posts.append(p)
			cover_points.append(p + Vector3(1.2, 0, 0.8))

	func _fuel() -> void:
		for p in [Vector3(-72, 3, -44), Vector3(-81, 3, -52), Vector3(-64, 3, -56)]:
			var body := StaticBody3D.new()
			body.collision_layer = 1
			body.position = p
			var cs := CollisionShape3D.new()
			var sh := CylinderShape3D.new()
			sh.radius = 3.0
			sh.height = 6.0
			cs.shape = sh
			body.add_child(cs)
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 3.0
			cm.bottom_radius = 3.0
			cm.height = 6.0
			cm.radial_segments = 16
			mi.mesh = cm
			mi.material_override = mats.metal
			body.add_child(mi)
			add_child(body)
			cover_points.append(Vector3(p.x, 0, p.z + 3.8))
		for p in [Vector3(-68, 0.5, -40), Vector3(-66.8, 0.5, -40.5), Vector3(-69, 0.5, -41.2),
				Vector3(-58, 0.5, -48), Vector3(20, 0.5, -35), Vector3(-20, 0.5, -33),
				Vector3(50, 0.5, -40), Vector3(35, 0.5, 5)]:
			game.spawn_barrel(p)
		enemy_posts.append(Vector3(-70, 0.2, -40))
		enemy_posts.append(Vector3(-60, 0.2, -52))

	func _fences() -> void:
		for x in range(-100, 101, 10):
			if absf(x) < 6.0:
				continue # ворота
			box(Vector3(x, 1.25, 62), Vector3(9.6, 2.5, 0.15), mats.fence, true, false, false)
		for x in range(-100, 101, 10):
			box(Vector3(x, 1.25, -95), Vector3(9.6, 2.5, 0.15), mats.fence, true, false, false)

	func _cover_props() -> void:
		for p in [Vector3(-20, 0.5, 40), Vector3(-8, 0.5, 46), Vector3(6, 0.5, 38), Vector3(18, 0.5, 44),
				Vector3(-30, 0.5, 30), Vector3(28, 0.5, 28), Vector3(-2, 0.5, 24), Vector3(12, 0.5, 16),
				Vector3(-14, 0.5, 14), Vector3(36, 0.5, 8), Vector3(-38, 0.5, 10), Vector3(0, 0.5, 52)]:
			box(p, Vector3(2.6, 1.0, 0.7), mats.sandbag)
			cover_points.append(Vector3(p.x, 0, p.z + 1.1))
			cover_points.append(Vector3(p.x, 0, p.z - 1.1))
		for p in [Vector3(-25, 0.6, 12), Vector3(25, 0.6, 12), Vector3(-55, 0.6, -12), Vector3(55, 0.6, -12)]:
			box(p, Vector3(3, 1.2, 0.6), mats.concrete)
			cover_points.append(Vector3(p.x, 0, p.z + 1.0))
		for p in [Vector3(-10, 0.55, -30), Vector3(10, 0.55, -30), Vector3(40, 0.55, -30), Vector3(-40, 0.55, -28)]:
			box(p, Vector3(1.1, 1.1, 1.1), mats.wood)
			box(p + Vector3(0.2, 1.1, 0.1), Vector3(1.1, 1.1, 1.1), mats.wood)
			cover_points.append(Vector3(p.x, 0, p.z + 1.3))
		for p in [Vector3(5, 0.55, -20), Vector3(-6, 0.55, -22), Vector3(30, 0.55, -44), Vector3(-30, 0.55, -44)]:
			_rigid_crate(p)

	func _rigid_crate(pos: Vector3) -> void:
		var b := RigidBody3D.new()
		b.mass = 22.0
		b.collision_layer = 4
		b.collision_mask = 1 | 4
		b.position = pos
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.05, 1.05, 1.05)
		cs.shape = sh
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.05, 1.05, 1.05)
		mi.mesh = bm
		mi.material_override = mats.wood
		b.add_child(mi)
		add_child(b)

	func _wreck() -> void:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.position = Vector3(-32, 2.1, 24)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(20, 4.2, 4.2)
		cs.shape = sh
		body.add_child(cs)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.0
		cm.bottom_radius = 2.0
		cm.height = 20.0
		cm.radial_segments = 14
		mi.mesh = cm
		mi.material_override = mats.burnt
		mi.rotation.z = PI / 2.0
		body.add_child(mi)
		add_child(body)
		box(Vector3(-32, 2.1, 24), Vector3(3.6, 0.28, 22), mats.burnt, true, false)
		box(Vector3(-42, 4.6, 24), Vector3(0.25, 2.6, 2.0), mats.burnt, true, false)
		cover_points.append(Vector3(-32, 0, 20.5))
		cover_points.append(Vector3(-32, 0, 27.5))
		enemy_posts.append(Vector3(-34, 0.2, 18))
		enemy_posts.append(Vector3(-24, 0.2, 26))

	func _grass() -> void:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var qm := QuadMesh.new()
		qm.size = Vector2(0.24, 0.42)
		mm.mesh = qm
		var rng := RandomNumberGenerator.new()
		rng.seed = 12345
		var xf: Array = []
		var cols: Array = []
		var attempts := 0
		while xf.size() < 2200 and attempts < 20000:
			attempts += 1
			var x := rng.randf_range(-100, 100)
			var z := rng.randf_range(-92, 60)
			if absf(x) < 88 and absf(z) < 10:
				continue
			if z > -78 and z < 2 and absf(x) < 106:
				continue
			if absf(x + 32) < 12 and absf(z - 24) < 12:
				continue
			var s := rng.randf_range(0.7, 1.5)
			var b := Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(s, s, s))
			xf.append(Transform3D(b, Vector3(x, 0.2 * s, z)))
			cols.append(Color(0.2, 0.26, 0.14).lerp(Color(0.42, 0.4, 0.2), rng.randf()))
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
			mm.set_instance_color(i, cols[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mmi.material_override = mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 55.0
		add_child(mmi)

	func _floodlights() -> void:
		for p in [Vector3(-40, 0, -14), Vector3(40, 0, -14)]:
			box(Vector3(p.x, 4.5, p.z), Vector3(0.24, 9, 0.24), mats.metal, true)
			box(Vector3(p.x, 9.1, p.z), Vector3(1.2, 0.4, 0.5), mats.lamp, false, false, false)
			var spot := SpotLight3D.new()
			spot.position = Vector3(p.x, 9.0, p.z)
			spot.rotation_degrees = Vector3(-65, 180, 0)
			spot.light_color = Color(1.0, 0.85, 0.65)
			spot.light_energy = 5.0
			spot.spot_range = 38.0
			spot.spot_angle = 55.0
			spot.shadow_enabled = false
			add_child(spot)

	func bake_nav() -> void:
		var nm := NavigationMesh.new()
		nm.agent_radius = 0.4
		nm.agent_height = 1.8
		nm.agent_max_climb = 0.45
		nm.agent_max_slope = 40.0
		nm.cell_size = 0.25
		nm.cell_height = 0.25
		nm.region_min_size = 4.0
		nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nm.geometry_collision_mask = 1
		nm.filter_baking_aabb = AABB(Vector3(-112, -2, -102), Vector3(224, 25, 210))
		navigation_mesh = nm
		bake_navigation_mesh(true)
		await bake_finished

# ====================== ФИЗИКА-ПРОПЫ: БОЧКА И ГРАНАТА =======================
class Barrel extends RigidBody3D:
	var game
	var hp := 25.0
	var exploded := false

	func _ready() -> void:
		mass = 35.0
		collision_layer = 4
		collision_mask = 1 | 4
		var col := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.36
		sh.height = 0.95
		col.shape = sh
		add_child(col)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.36
		cm.bottom_radius = 0.36
		cm.height = 0.95
		cm.radial_segments = 12
		mi.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.16, 0.1)
		mat.roughness = 0.7
		mat.metallic = 0.3
		mi.material_override = mat
		add_child(mi)

	func apply_damage(amount: float, _dir: Vector3, _pos: Vector3, _attacker: Node) -> void:
		if exploded:
			return
		hp -= amount
		if hp <= 0.0:
			exploded = true
			if is_instance_valid(game):
				game.fx.explode(global_position + Vector3.UP * 0.5, 5.5, 70.0, null)
			queue_free()

class Grenade extends RigidBody3D:
	var game
	var owner_player: Node = null
	var fuse := 2.2
	var blink: MeshInstance3D

	func _ready() -> void:
		mass = 0.4
		collision_layer = 4
		collision_mask = 1 | 4
		physics_material_override = PhysicsMaterial.new()
		physics_material_override.bounce = 0.45
		physics_material_override.friction = 0.4
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.09
		col.shape = sph
		add_child(col)
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		m.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.15, 0.2, 0.12)
		mat.roughness = 0.6
		m.material_override = mat
		add_child(m)
		blink = MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.03
		bm.height = 0.06
		blink.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_color = Color(3, 0.3, 0.2)
		blink.material_override = bmat
		blink.position = Vector3(0, 0.1, 0)
		add_child(blink)

	func _physics_process(delta: float) -> void:
		fuse -= delta
		blink.visible = fmod(fuse * (4.0 + (2.2 - fuse) * 6.0), 1.0) < 0.5
		if fuse <= 0.0:
			if is_instance_valid(game):
				game.fx.explode(global_position, 6.0, 95.0, owner_player)
			queue_free()

# ============================ БОЕЦ с ИИ (обе стороны) =======================
class Soldier extends CharacterBody3D:
	const L_ENV := 1
	const L_CHAR := 2
	const L_PROP := 4
	var game
	var fx
	var hud
	var sfx
	var team := 1
	var squad: Array = []
	var hostiles: Array = []
	var hp := 100.0
	var dead := false
	var speed := 4.4
	var damage := 11.0
	var accuracy := 0.035
	var target: Node3D = null
	var can_see := false
	var last_known := Vector3.ZERO
	var has_last_known := false
	var has_order := false
	var order_point := Vector3.ZERO
	var home := Vector3.ZERO
	var home_yaw := 0.0
	var formation_idx := 0
	var phase := 0.0
	var agent: NavigationAgent3D
	var muzzle: Marker3D
	var visual: Node3D
	var meshes: Array = []
	var col: CollisionShape3D
	var think_t := 0.0
	var mag := 30
	var reload_t := 0.0
	var burst_left := 0
	var shot_t := 0.0
	var pause_t := 0.0
	var reposition_t := 0.0
	var want_move := false
	var walk_phase := 0.0

	func _ready() -> void:
		fx = game.fx
		hud = game.hud
		sfx = game.sfx
		collision_layer = L_CHAR
		collision_mask = L_ENV | L_PROP
		col = CollisionShape3D.new()
		var sh := CapsuleShape3D.new()
		sh.radius = 0.35
		sh.height = 1.8
		col.shape = sh
		col.position.y = 0.9
		add_child(col)
		_build_body()
		agent = NavigationAgent3D.new()
		agent.path_desired_distance = 0.6
		agent.target_desired_distance = 1.2
		add_child(agent)
		home = position
		home_yaw = rotation.y
		phase = randf() * 10.0
		think_t = randf() * 0.3

	func _build_body() -> void:
		visual = Node3D.new()
		add_child(visual)
		var uniform := Color(0.3, 0.35, 0.25) if team == 0 else Color(0.35, 0.37, 0.42)
		var band := Color(0.3, 0.8, 2.5) if team == 0 else Color(2.5, 2.0, 0.3)
		var m_uni := StandardMaterial3D.new()
		m_uni.albedo_color = uniform
		m_uni.roughness = 0.95
		var m_dark := StandardMaterial3D.new()
		m_dark.albedo_color = uniform.darkened(0.35)
		m_dark.roughness = 0.95
		var m_skin := StandardMaterial3D.new()
		m_skin.albedo_color = Color(0.7, 0.55, 0.45)
		var m_gun := StandardMaterial3D.new()
		m_gun.albedo_color = Color(0.12, 0.12, 0.13)
		m_gun.metallic = 0.5
		m_gun.roughness = 0.5
		var m_band := StandardMaterial3D.new()
		m_band.albedo_color = band
		m_band.emission_enabled = true
		m_band.emission = band
		m_band.emission_energy_multiplier = 1.5
		_part(BoxMesh.new(), Vector3(0.5, 0.65, 0.28), Vector3(0, 1.15, 0), m_uni)
		_part(BoxMesh.new(), Vector3(0.4, 0.75, 0.22), Vector3(0, 0.42, 0), m_dark)
		var head := SphereMesh.new()
		head.radius = 0.16
		head.height = 0.32
		_part(head, Vector3.ZERO, Vector3(0, 1.62, 0), m_skin, false)
		_part(BoxMesh.new(), Vector3(0.36, 0.14, 0.36), Vector3(0, 1.76, 0), m_dark, false)
		_part(BoxMesh.new(), Vector3(0.07, 0.1, 0.7), Vector3(0.2, 1.32, -0.4), m_gun, false)
		_part(BoxMesh.new(), Vector3(0.14, 0.1, 0.14), Vector3(-0.3, 1.25, 0), m_band, false)
		if team == 0:
			var ind := SphereMesh.new()
			ind.radius = 0.06
			ind.height = 0.12
			var m_ind := StandardMaterial3D.new()
			m_ind.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m_ind.albedo_color = Color(0.4, 1.2, 2.5)
			_part(ind, Vector3.ZERO, Vector3(0, 2.05, 0), m_ind, false)
		muzzle = Marker3D.new()
		muzzle.position = Vector3(0.2, 1.32, -0.8)
		visual.add_child(muzzle)

	func _part(mesh: Mesh, size: Vector3, pos: Vector3, mat: Material, shadow := true) -> void:
		if mesh is BoxMesh and size != Vector3.ZERO:
			(mesh as BoxMesh).size = size
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = pos
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(mi)
		meshes.append(mi)

	func _physics_process(delta: float) -> void:
		if dead:
			return
		think_t -= delta
		if think_t <= 0.0:
			think_t = 0.25 + randf() * 0.1
			think()
		if reload_t > 0.0:
			reload_t -= delta
			if reload_t <= 0.0:
				mag = 30
		elif burst_left > 0:
			shot_t -= delta
			if shot_t <= 0.0:
				if is_instance_valid(target) and not target.dead and can_see:
					_fire_once()
					burst_left -= 1
					shot_t = 0.12
					if burst_left == 0:
						pause_t = randf_range(0.6, 1.5)
				else:
					burst_left = 0
					pause_t = 0.4
		else:
			pause_t -= delta
		var desired := Vector3.ZERO
		if want_move and not agent.is_navigation_finished():
			var next := agent.get_next_path_position()
			var d := next - global_position
			d.y = 0.0
			if d.length() > 0.15:
				desired = d.normalized() * speed
		var sep := Vector3.ZERO
		for s in squad:
			if s == self or not is_instance_valid(s) or s.dead:
				continue
			var away = global_position - s.global_position
			away.y = 0.0
			var l = away.length()
			if l > 0.001 and l < 1.0:
				sep += away / l * (1.0 - l)
		if team == 0 and is_instance_valid(game.player):
			var away = global_position - game.player.global_position
			away.y = 0.0
			var l = away.length()
			if l > 0.001 and l < 1.0:
				sep += away / l * (1.0 - l)
		desired += sep * 3.0
		velocity.x = move_toward(velocity.x, desired.x, 30.0 * delta)
		velocity.z = move_toward(velocity.z, desired.z, 30.0 * delta)
		velocity.y -= 14.0 * delta
		move_and_slide()
		var desired_yaw := rotation.y
		if target != null and can_see:
			var f := target.global_position - global_position
			desired_yaw = atan2(-f.x, -f.z)
		elif Vector2(velocity.x, velocity.z).length() > 0.4:
			desired_yaw = atan2(-velocity.x, -velocity.z)
		elif team == 1:
			desired_yaw = home_yaw + sin(Time.get_ticks_msec() * 0.00035 + phase) * 0.8
		elif is_instance_valid(game.player):
			desired_yaw = game.player.rotation.y
		rotation.y = lerp_angle(rotation.y, desired_yaw, minf(1.0, 8.0 * delta))
		var spd := Vector2(velocity.x, velocity.z).length()
		walk_phase += spd * delta * 2.6
		visual.position.y = absf(sin(walk_phase)) * 0.05 if spd > 0.4 else 0.0

	func think() -> void:
		_scan()
		reposition_t -= 0.25
		var my := global_position
		if target != null and can_see:
			var d := my.distance_to(target.global_position)
			if d > 27.0:
				_set_goal(target.global_position)
			elif team == 1 and reposition_t <= 0.0:
				reposition_t = randf_range(2.0, 4.5)
				var cp = _pick_cover(my, target.global_position)
				if cp != null:
					_set_goal(cp)
				else:
					want_move = false
			else:
				want_move = false
			if reload_t <= 0.0 and burst_left == 0 and pause_t <= 0.0:
				if mag <= 0:
					reload_t = 2.4
					fx.play3d(sfx.click, my, 0.8, 4.0, 30.0)
				else:
					burst_left = 3 + randi() % 3
					shot_t = 0.0
		elif has_last_known:
			_set_goal(last_known)
			if my.distance_to(last_known) < 2.5 or agent.is_navigation_finished():
				has_last_known = false
				want_move = false
		elif team == 0:
			if has_order:
				if my.distance_to(order_point) > 1.6:
					_set_goal(order_point)
				else:
					want_move = false
			elif is_instance_valid(game.player) and not game.player.dead:
				var b = game.player.global_transform.basis
				var fp: Vector3 = game.player.global_position + b.z * 2.6 + b.x * ((formation_idx - 2) * 1.5)
				if my.distance_to(fp) > 3.2:
					_set_goal(fp)
				else:
					want_move = false
		else:
			if my.distance_to(home) > 4.0:
				_set_goal(home)
			else:
				want_move = false

	func _set_goal(p: Vector3) -> void:
		agent.target_position = p
		want_move = true

	func _scan() -> void:
		can_see = false
		var eye := global_position + Vector3(0, 1.55, 0)
		var space := get_world_3d().direct_space_state
		var fwd := -global_transform.basis.z
		var best: Node3D = null
		var best_d := 65.0
		for h in hostiles:
			if not is_instance_valid(h) or h.dead:
				continue
			var to: Vector3 = h.global_position - global_position
			var d := to.length()
			if d > best_d:
				continue
			if not has_last_known and d > 6.0:
				if fwd.dot(to / maxf(d, 0.001)) < -0.1:
					continue
			var q := PhysicsRayQueryParameters3D.create(eye, h.global_position + Vector3(0, 1.2, 0), L_ENV)
			if not space.intersect_ray(q).is_empty():
				continue
			best = h
			best_d = d
		target = best
		if best != null:
			can_see = true
			last_known = best.global_position
			has_last_known = true
			for s in squad:
				if is_instance_valid(s) and not s.dead and s != self and not s.has_last_known:
					s.has_last_known = true
					s.last_known = last_known

	func _pick_cover(my: Vector3, tp: Vector3):
		var best = null
		var best_d := 16.0
		for cp in game.level.cover_points:
			var d := my.distance_to(cp)
			if d < 2.0 or d > best_d:
				continue
			var dt = cp.distance_to(tp)
			if dt < 8.0 or dt > 34.0:
				continue
			best = cp
			best_d = d
		return best

	func _fire_once() -> void:
		mag -= 1
		var from := muzzle.global_position
		var aim := target.global_position + Vector3(0, 1.15, 0)
		var dir := (aim - from).normalized()
		dir = (dir + Vector3(randf_range(-accuracy, accuracy), randf_range(-accuracy, accuracy) * 0.6, randf_range(-accuracy, accuracy))).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, L_ENV | L_CHAR | L_PROP, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var end := from + dir * 120.0
		if not hit.is_empty():
			end = hit.position
			var c = hit.collider
			if c.has_method("apply_damage") and c.get("team") != null and c.team != team:
				c.apply_damage(damage * randf_range(0.85, 1.15), dir, end, self)
				fx.blood(end, -dir)
			elif c is RigidBody3D:
				(c as RigidBody3D).apply_impulse(dir * 2.0, end - (c as Node3D).global_position)
				fx.impact(end, hit.normal, false)
				if c.has_method("apply_damage"):
					c.apply_damage(damage, dir, end, self)
			elif c is StaticBody3D:
				fx.impact(end, hit.normal)
		fx.tracer(from, end)
		fx.muzzle(from)
		fx.play3d(sfx.shot, from, randf_range(0.9, 1.1), 9.0, 150.0)
		game.noise(global_position, 40.0)

	func apply_damage(amount: float, _dir: Vector3, pos: Vector3, attacker: Node) -> void:
		if dead:
			return
		hp -= amount
		fx.blood(pos, Vector3.UP)
		if attacker != null and is_instance_valid(attacker):
			has_last_known = true
			last_known = (attacker as Node3D).global_position
		if hp <= 0.0:
			_die(attacker)

	func _die(attacker: Node) -> void:
		dead = true
		target = null
		col.set_deferred("disabled", true)
		set_physics_process(false)
		var tw := create_tween()
		tw.tween_property(self, "rotation:x", deg_to_rad(85.0 if randf() < 0.5 else -85.0), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "position:y", 0.22, 0.4)
		tw.tween_interval(7.0)
		tw.tween_method(_fade, 0.0, 1.0, 1.2)
		tw.tween_callback(queue_free)
		var killer_team = null
		if attacker != null and is_instance_valid(attacker):
			killer_team = attacker.get("team")
		if team == 1:
			if killer_team == 0:
				game.squad_kills += 1
			hud.kill_feed("Гарнизон -1", Color(1, 0.75, 0.3))
			hud.set_enemies(game.alive(game.enemies))
		else:
			hud.kill_feed("Штурм -1", Color(0.5, 0.7, 1))
			hud.set_squad(game.alive(game.allies), game.allies.size())

	func _fade(v: float) -> void:
		for m in meshes:
			m.transparency = v

# ============================ ИГРОК (FPS-контроллер) ========================
class Player extends CharacterBody3D:
	const L_ENV := 1
	const L_CHAR := 2
	const L_PROP := 4
	const DMG := 34.0
	var game
	var fx
	var hud
	var sfx
	var team := 0
	var hp := 100.0
	var dead := false
	var kills := 0
	var shots := 0
	var hits := 0
	var yaw := 0.0
	var pitch := 0.0
	var sens := 0.0022
	var recoil := Vector2.ZERO
	var sway := Vector2.ZERO
	var kick := 0.0
	var ads_t := 0.0
	var crouch_t := 0.0
	var sprint_t := 0.0
	var bob_phase := 0.0
	var step_acc := 0.0
	var damage_timer := 99.0
	var mag := 30
	var reserve := 120
	var grenades := 3
	var fire_cd := 0.0
	var reload_t := 0.0
	var grenade_cd := 0.0
	var camera: Camera3D
	var gun: Node3D
	var muzzle: Marker3D
	var flash: MeshInstance3D
	var flash_light: OmniLight3D
	var voice: AudioStreamPlayer

	func _ready() -> void:
		fx = game.fx
		hud = game.hud
		sfx = game.sfx
		collision_layer = L_CHAR
		collision_mask = L_ENV | L_CHAR | L_PROP
		var col := CollisionShape3D.new()
		var sh := CapsuleShape3D.new()
		sh.radius = 0.35
		sh.height = 1.8
		col.shape = sh
		col.position.y = 0.9
		add_child(col)
		camera = Camera3D.new()
		camera.fov = 75.0
		camera.near = 0.05
		camera.far = 500.0
		camera.position = Vector3(0, 1.62, 0)
		add_child(camera)
		camera.make_current()
		_build_gun()
		voice = AudioStreamPlayer.new()
		voice.volume_db = -6.0
		add_child(voice)
		hud.set_ammo(mag, reserve)
		hud.set_grenades(grenades)
		hud.set_health(hp)

	func _build_gun() -> void:
		gun = Node3D.new()
		camera.add_child(gun)
		gun.position = Vector3(0.22, -0.2, -0.45)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.13, 0.13, 0.14)
		m.metallic = 0.5
		m.roughness = 0.45
		var m2 := StandardMaterial3D.new()
		m2.albedo_color = Color(0.25, 0.2, 0.14)
		m2.roughness = 0.8
		_gpart(Vector3(0.06, 0.09, 0.42), Vector3(0, 0, 0), m)
		_gpart(Vector3(0.035, 0.035, 0.3), Vector3(0, 0.01, -0.35), m)
		_gpart(Vector3(0.05, 0.16, 0.09), Vector3(0, -0.11, 0.05), m2)
		_gpart(Vector3(0.05, 0.08, 0.18), Vector3(0, -0.01, 0.28), m2)
		_gpart(Vector3(0.01, 0.05, 0.01), Vector3(0, 0.075, -0.18), m)
		_gpart(Vector3(0.01, 0.04, 0.01), Vector3(-0.02, 0.07, 0.05), m)
		_gpart(Vector3(0.01, 0.04, 0.01), Vector3(0.02, 0.07, 0.05), m)
		muzzle = Marker3D.new()
		muzzle.position = Vector3(0, 0.01, -0.52)
		gun.add_child(muzzle)
		flash = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.16, 0.16)
		flash.mesh = qm
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(3.0, 2.0, 0.8, 0.9)
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		flash.material_override = fm
		flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flash.visible = false
		muzzle.add_child(flash)
		flash_light = OmniLight3D.new()
		flash_light.light_color = Color(1, 0.8, 0.5)
		flash_light.omni_range = 6.0
		flash_light.light_energy = 0.0
		flash_light.shadow_enabled = false
		muzzle.add_child(flash_light)

	func _gpart(size: Vector3, pos: Vector3, mat: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gun.add_child(mi)

	func _unhandled_input(event: InputEvent) -> void:
		if dead or game.ended:
			return
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var rel: Vector2 = event.relative
			var mul := lerpf(1.0, 0.6, ads_t)
			yaw -= rel.x * sens * mul
			pitch = clampf(pitch - rel.y * sens * mul, -1.5, 1.5)
			sway += rel * 0.0004
			sway = sway.clamp(Vector2(-0.03, -0.03), Vector2(0.03, 0.03))
		if event.is_action_pressed("reload"):
			_start_reload()
		elif event.is_action_pressed("grenade"):
			_throw_grenade()
		elif event.is_action_pressed("command"):
			_order_squad()
		elif event.is_action_pressed("follow"):
			_follow_me()

	func _physics_process(delta: float) -> void:
		if dead:
			return
		rotation.y = yaw
		fire_cd -= delta
		grenade_cd -= delta
		damage_timer += delta
		if reload_t > 0.0:
			reload_t -= delta
			if reload_t <= 0.0:
				var take := mini(30 - mag, reserve)
				mag += take
				reserve -= take
				hud.set_ammo(mag, reserve)
		if hp < 100.0 and damage_timer > 6.0:
			hp = minf(100.0, hp + 9.0 * delta)
			hud.set_health(hp)
		var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var wish := (global_transform.basis.x * iv.x + global_transform.basis.z * iv.y)
		if wish.length() > 1.0:
			wish = wish.normalized()
		var aiming := Input.is_action_pressed("aim") and reload_t <= 0.0
		ads_t = move_toward(ads_t, 1.0 if aiming else 0.0, delta * 8.0)
		var crouching := Input.is_action_pressed("crouch")
		crouch_t = move_toward(crouch_t, 1.0 if crouching else 0.0, delta * 7.0)
		var sprinting := Input.is_action_pressed("sprint") and iv.y < -0.3 and not aiming and not crouching
		sprint_t = move_toward(sprint_t, 1.0 if sprinting else 0.0, delta * 6.0)
		var spd := 4.6
		spd = lerpf(spd, 7.0, sprint_t)
		spd = lerpf(spd, 2.2, crouch_t)
		spd = lerpf(spd, spd * 0.55, ads_t)
		var accel := 40.0 if is_on_floor() else 10.0
		velocity.x = move_toward(velocity.x, wish.x * spd, accel * delta)
		velocity.z = move_toward(velocity.z, wish.z * spd, accel * delta)
		velocity.y -= 14.0 * delta
		if is_on_floor() and Input.is_action_just_pressed("jump"):
			velocity.y = 5.3
		move_and_slide()
		for i in get_slide_collision_count():
			var c := get_slide_collision(i)
			var b := c.get_collider()
			if b is RigidBody3D:
				(b as RigidBody3D).apply_central_impulse(-c.get_normal() * (b as RigidBody3D).mass * 0.08)
		if Input.is_action_pressed("fire") and fire_cd <= 0.0 and reload_t <= 0.0:
			_shoot()
		var hspd := Vector2(velocity.x, velocity.z).length()
		if is_on_floor() and hspd > 0.5:
			bob_phase += hspd * delta * 1.9
			step_acc += hspd * delta
			if step_acc > 2.3:
				step_acc = 0.0
				voice.stream = sfx.step
				voice.pitch_scale = randf_range(0.85, 1.15)
				voice.volume_db = -16.0
				voice.play()
		var bob_amp := lerpf(1.0, 0.3, ads_t) * clampf(hspd / 5.0, 0.0, 1.0)
		var cam_y := lerpf(1.62, 1.05, crouch_t)
		camera.position = Vector3(cos(bob_phase) * 0.02 * bob_amp, cam_y + absf(sin(bob_phase)) * 0.035 * bob_amp, 0.0)
		recoil = recoil.lerp(Vector2.ZERO, minf(1.0, 10.0 * delta))
		sway = sway.lerp(Vector2.ZERO, minf(1.0, 8.0 * delta))
		kick = move_toward(kick, 0.0, delta * 0.6)
		var sh: float = fx.shake_power
		camera.rotation.x = pitch + recoil.x + randf_range(-1, 1) * 0.02 * sh
		camera.rotation.y = randf_range(-1, 1) * 0.02 * sh
		camera.rotation.z = -iv.x * 0.012 + sway.x * 0.4
		camera.fov = lerpf(75.0, 58.0, ads_t) + sprint_t * 4.0
		var hip := Vector3(0.22, -0.2, -0.45)
		var ads := Vector3(0.0, -0.077, -0.32)
		gun.position = hip.lerp(ads, ads_t) + Vector3(sway.x, sway.y - sprint_t * 0.05, kick)
		gun.rotation = Vector3(sway.y * 2.0 + sprint_t * 0.35, sway.x * 2.0, 0.0)
		if reload_t > 0.0:
			gun.rotation.x -= 0.5 * sin((1.9 - reload_t) / 1.9 * PI)
		hud.set_crosshair(6.0 + _spread(hspd) * 1400.0, ads_t < 0.6)

	func _spread(hspd: float) -> float:
		var s := lerpf(0.012, 0.0035, ads_t)
		s += 0.012 * clampf(hspd / 7.0, 0.0, 1.0)
		s += 0.02 if not is_on_floor() else 0.0
		s = lerpf(s, s * 0.6, crouch_t)
		return s

	func _shoot() -> void:
		if mag <= 0:
			voice.stream = sfx.click
			voice.pitch_scale = 1.0
			voice.volume_db = -8.0
			voice.play()
			_start_reload()
			return
		mag -= 1
		shots += 1
		fire_cd = 0.095
		var basis := camera.global_transform.basis
		var s := _spread(Vector2(velocity.x, velocity.z).length())
		var dir := (-basis.z + basis.x * randf_range(-s, s) + basis.y * randf_range(-s, s)).normalized()
		var from := camera.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 200.0, L_ENV | L_CHAR | L_PROP, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var end := from + dir * 200.0
		if not hit.is_empty():
			end = hit.position
			var c = hit.collider
			if c.has_method("apply_damage") and c.get("team") != null and c.team != team:
				var headshot: bool = hit.position.y - (c as Node3D).global_position.y > 1.45
				hits += 1
				c.apply_damage(DMG * (2.0 if headshot else 1.0), dir, end, self)
				fx.blood(end, -dir)
				hud.hitmarker(headshot)
				voice.stream = sfx.hit
				voice.pitch_scale = 1.4 if headshot else 1.0
				voice.volume_db = -10.0
				voice.play()
				if c.get("dead") == true:
					kills += 1
					reserve = mini(reserve + 15, 240)
			elif c is RigidBody3D:
				(c as RigidBody3D).apply_impulse(dir * 3.0, end - (c as Node3D).global_position)
				fx.impact(end, hit.normal, false)
				if c.has_method("apply_damage"):
					c.apply_damage(DMG, dir, end, self)
			elif c is StaticBody3D:
				fx.impact(end, hit.normal)
		fx.tracer(muzzle.global_position, end)
		flash.visible = true
		flash.rotate_object_local(Vector3.BACK, randf() * TAU)
		flash_light.light_energy = 3.0
		var tw := create_tween()
		tw.tween_property(flash_light, "light_energy", 0.0, 0.05)
		tw.tween_callback(func(): flash.visible = false)
		voice.stream = sfx.shot
		voice.pitch_scale = randf_range(0.95, 1.05)
		voice.volume_db = -6.0
		voice.play()
		recoil += Vector2(0.011 + randf() * 0.005, randf_range(-0.004, 0.004))
		kick = 0.07
		hud.set_ammo(mag, reserve)
		game.noise(global_position, 45.0)

	func _start_reload() -> void:
		if mag < 30 and reserve > 0 and reload_t <= 0.0:
			reload_t = 1.9
			voice.stream = sfx.click
			voice.pitch_scale = 0.8
			voice.volume_db = -8.0
			voice.play()

	func _throw_grenade() -> void:
		if grenades <= 0 or grenade_cd > 0.0:
			return
		grenades -= 1
		grenade_cd = 0.8
		hud.set_grenades(grenades)
		var dir := -camera.global_transform.basis.z
		game.spawn_grenade(camera.global_position + dir * 0.4, dir * 13.0 + Vector3.UP * 3.5 + velocity * 0.6, self)

	func _order_squad() -> void:
		var dir := -camera.global_transform.basis.z
		var q := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + dir * 90.0, L_ENV)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		var point: Vector3 = hit.position if not hit.is_empty() else global_position + dir * 25.0
		point.y = 0.2
		var i := 0
		for a in game.allies:
			if is_instance_valid(a) and not a.dead:
				a.has_order = true
				a.order_point = point + Vector3((i - 2) * 1.4, 0, 0)
				i += 1
		fx.sparks(point + Vector3.UP * 0.3, Vector3.UP, Color(0.4, 2.5, 0.8), 90.0)
		hud.msg("Группа: занять позицию!", Color(0.5, 1, 0.6))

	func _follow_me() -> void:
		for a in game.allies:
			if is_instance_valid(a) and not a.dead:
				a.has_order = false
		hud.msg("Группа: за мной!", Color(0.5, 0.8, 1))

	func apply_damage(amount: float, _dir: Vector3, _pos: Vector3, _attacker: Node) -> void:
		if dead:
			return
		hp -= amount
		damage_timer = 0.0
		hud.set_health(hp)
		hud.damage()
		fx.shake_power = maxf(fx.shake_power, 0.45)
		if hp <= 0.0:
			dead = true
			hp = 0.0
			hud.set_health(0)
			set_physics_process(false)
			var tw := create_tween()
			tw.tween_property(camera, "rotation:z", 0.5, 0.6)
			tw.parallel().tween_property(camera, "position:y", 0.5, 0.6)
			game.end(false)

# ============================ ТОЧКА ЗАХВАТА ================================
class Objective extends Node3D:
	var game
	var hud
	var idx := 0
	var title := ""
	var radius := 15.0
	var active := false
	var captured := false
	var progress := 0.0
	var tick := 0.0
	var beacon: MeshInstance3D
	var ring: MeshInstance3D
	var label: Label3D

	func _ready() -> void:
		hud = game.hud
		var bm := CylinderMesh.new()
		bm.top_radius = 0.4
		bm.bottom_radius = 0.4
		bm.height = 26.0
		bm.radial_segments = 10
		beacon = MeshInstance3D.new()
		beacon.mesh = bm
		beacon.position.y = 13.0
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		beacon.material_override = bmat
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beacon)
		var tm := TorusMesh.new()
		tm.inner_radius = radius - 0.2
		tm.outer_radius = radius + 0.2
		ring = MeshInstance3D.new()
		ring.mesh = tm
		ring.position.y = 0.25
		ring.material_override = bmat.duplicate()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		label = Label3D.new()
		label.text = title
		label.font_size = 42
		label.pixel_size = 0.005
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.outline_size = 8
		label.outline_modulate = Color(0, 0, 0, 0.6)
		label.position.y = 6.0
		add_child(label)
		_apply_state()

	func activate() -> void:
		active = true
		tick = 0.0
		_apply_state()
		hud.msg("Задача: захватить «%s»" % title, Color(1, 0.8, 0.4))

	func _apply_state() -> void:
		var c := Color(0.5, 0.5, 0.5)
		if captured:
			c = Color(0.3, 1.0, 0.4)
		elif active:
			c = Color(1.0, 0.55, 0.15)
		(beacon.material_override as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 0.15)
		(ring.material_override as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 0.35)
		label.modulate = c
		label.text = title + (" — ВЗЯТО" if captured else "")

	func _process(delta: float) -> void:
		tick += delta
		var pulse := 0.12 + 0.06 * sin(Time.get_ticks_msec() * 0.003)
		(beacon.material_override as StandardMaterial3D).albedo_color.a = pulse if active and not captured else 0.05
		if tick < 0.15:
			return
		var step := minf(tick, 0.5)
		tick = 0.0
		if not active or captured:
			return
		var attackers := 0
		var enemies := 0
		var pl = game.player
		if is_instance_valid(pl) and not pl.dead and pl.global_position.distance_to(global_position) < radius:
			attackers += 1
		for a in game.allies:
			if is_instance_valid(a) and not a.dead and a.global_position.distance_to(global_position) < radius:
				attackers += 1
		for e in game.enemies:
			if is_instance_valid(e) and not e.dead and e.global_position.distance_to(global_position) < radius:
				enemies += 1
		var status := ""
		if enemies > 0:
			status = "Противник в зоне: %d" % enemies
		elif attackers > 0:
			progress = minf(1.0, progress + step / 8.0)
			status = "Захват: %d%%" % int(progress * 100.0)
		else:
			progress = maxf(0.0, progress - step / 12.0)
			status = "Войдите в зону"
		hud.set_objective(title, progress, status)
		if progress >= 1.0:
			captured = true
			_apply_state()
			game.objective_captured(idx)

# ============================ HUD (весь интерфейс) ==========================
class Hud extends CanvasLayer:
	var game
	var root: Control
	var cross: Control
	var cross_rects: Array = []
	var hitmark: Control
	var hit_tw: Tween
	var hp_bar: ProgressBar
	var hp_label: Label
	var squad_label: Label
	var enemy_label: Label
	var gren_label: Label
	var ammo_label: Label
	var obj_title: Label
	var obj_bar: ProgressBar
	var obj_status: Label
	var msg_label: Label
	var msg_tw: Tween
	var feed: VBoxContainer
	var vig_mat: ShaderMaterial
	var fps_label: Label
	var brief: PanelContainer
	var pause_panel: PanelContainer
	var end_panel: PanelContainer
	var end_title: Label
	var end_stats: Label
	var quality_btn: Button
	var sound_btn: Button
	var flash := 0.0
	var hp_cache := -1
	var fps_t := 0.0

	func _ready() -> void:
		layer = 10
		process_mode = Node.PROCESS_MODE_ALWAYS
		root = Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root)
		_build_crosshair()
		_build_vignette()
		_build_bottom()
		_build_objective()
		_build_top()
		_build_panels()

	func _panel_style() -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.06, 0.08, 0.78)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		return sb

	func _label(parent: Node, text: String, size: int, color: Color) -> Label:
		var l := Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_color", color)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(l)
		return l

	func _anchors(c: Control, preset: int, l: float, t: float, r: float, b: float) -> void:
		c.set_anchors_preset(preset)
		c.offset_left = l
		c.offset_top = t
		c.offset_right = r
		c.offset_bottom = b

	func _build_crosshair() -> void:
		cross = Control.new()
		cross.set_anchors_preset(Control.PRESET_CENTER)
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(cross)
		for i in 4:
			var r := ColorRect.new()
			r.color = Color(1, 1, 1, 0.85)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cross.add_child(r)
			cross_rects.append(r)
		hitmark = Control.new()
		hitmark.set_anchors_preset(Control.PRESET_CENTER)
		hitmark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hitmark.modulate.a = 0.0
		root.add_child(hitmark)
		for i in 4:
			var r := ColorRect.new()
			r.size = Vector2(2, 9)
			r.pivot_offset = Vector2(1, 4.5)
			r.rotation_degrees = 45.0 if i % 2 == 0 else -45.0
			r.position = Vector2(6 if i < 2 else -8, 6 if i % 2 == 0 else -8)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hitmark.add_child(r)

	func _build_vignette() -> void:
		var vignette := ColorRect.new()
		vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
		vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nuniform float strength = 0.0;\nvoid fragment() {\n\tfloat d = distance(UV, vec2(0.5, 0.5));\n\tfloat a = smoothstep(0.32, 0.72, d) * strength;\n\tCOLOR = vec4(0.55, 0.02, 0.02, a);\n}\n"
		vig_mat = ShaderMaterial.new()
		vig_mat.shader = sh
		vignette.material = vig_mat
		root.add_child(vignette)

	func _build_bottom() -> void:
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_anchors(box, Control.PRESET_BOTTOM_LEFT, 24, -110, 300, -20)
		root.add_child(box)
		hp_label = _label(box, "100", 18, Color(0.5, 1, 0.5))
		hp_bar = ProgressBar.new()
		hp_bar.custom_minimum_size = Vector2(240, 16)
		hp_bar.show_percentage = false
		hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.35, 0.9, 0.4)
		hp_bar.add_theme_stylebox_override("fill", fill)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.1, 0.1, 0.1, 0.8)
		hp_bar.add_theme_stylebox_override("background", bg)
		box.add_child(hp_bar)
		squad_label = _label(box, "Отряд: 5/5", 15, Color(0.5, 0.8, 1))
		gren_label = _label(box, "Гранаты: 3 (G)", 15, Color(0.9, 0.9, 0.8))
		var right := VBoxContainer.new()
		right.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_anchors(right, Control.PRESET_BOTTOM_RIGHT, -300, -110, -24, -20)
		root.add_child(right)
		ammo_label = _label(right, "30 / 120", 34, Color(0.95, 0.95, 0.9))
		ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_label(right, "Автомат «Шквал» • АВ", 14, Color(0.6, 0.6, 0.6)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var hint := _label(root, "Q — приказ группе • F — за мной • M — звук • Esc — пауза", 13, Color(1, 1, 1, 0.45))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_anchors(hint, Control.PRESET_CENTER_BOTTOM, -320, -30, 320, -10)

	func _build_objective() -> void:
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_anchors(box, Control.PRESET_TOP_LEFT, 24, 30, 360, 130)
		root.add_child(box)
		obj_title = _label(box, "Задача: —", 20, Color(1, 0.8, 0.4))
		obj_bar = ProgressBar.new()
		obj_bar.custom_minimum_size = Vector2(260, 10)
		obj_bar.show_percentage = false
		obj_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(1, 0.65, 0.2)
		obj_bar.add_theme_stylebox_override("fill", fill)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.1, 0.1, 0.1, 0.8)
		obj_bar.add_theme_stylebox_override("background", bg)
		box.add_child(obj_bar)
		obj_status = _label(box, "", 14, Color(0.8, 0.8, 0.8))
		enemy_label = _label(box, "Гарнизон: 26", 14, Color(1, 0.7, 0.4))
		fps_label = _label(root, "", 12, Color(1, 1, 1, 0.4))
		_anchors(fps_label, Control.PRESET_TOP_LEFT, 24, 8, 200, 26)

	func _build_top() -> void:
		msg_label = _label(root, "", 22, Color(1, 1, 1))
		msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		msg_label.modulate.a = 0.0
		_anchors(msg_label, Control.PRESET_CENTER_TOP, -400, 80, 400, 120)
		feed = VBoxContainer.new()
		feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_anchors(feed, Control.PRESET_TOP_RIGHT, -320, 16, -20, 220)
		root.add_child(feed)

	func _build_panels() -> void:
		brief = PanelContainer.new()
		brief.add_theme_stylebox_override("panel", _panel_style())
		_anchors(brief, Control.PRESET_CENTER, -320, 30, 320, 300)
		root.add_child(brief)
		var bl := _label(brief, "ШТУРМ АЭРОДРОМА «ВИХРЬ»\n\nГруппа «Сокол», вы — командир. Захватите три точки:\nВПП » Ангары » Диспетчерская вышка.\n\nWASD — движение, Shift — спринт, Ctrl — присед, Space — прыжок\nЛКМ — огонь, ПКМ — прицел, R — перезарядка, G — граната\nQ — приказ группе занять позицию, F — группа за мной\nM — звук вкл/выкл, Esc — пауза", 15, Color(0.9, 0.9, 0.9))
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var tw := create_tween()
		tw.tween_interval(12.0)
		tw.tween_property(brief, "modulate:a", 0.0, 1.0)
		tw.tween_callback(func(): brief.visible = false)
		pause_panel = PanelContainer.new()
		pause_panel.add_theme_stylebox_override("panel", _panel_style())
		_anchors(pause_panel, Control.PRESET_CENTER, -150, -170, 150, 170)
		pause_panel.visible = false
		root.add_child(pause_panel)
		var pv := VBoxContainer.new()
		pause_panel.add_child(pv)
		_label(pv, "ПАУЗА", 26, Color(1, 1, 1)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var b1 := Button.new()
		b1.text = "Продолжить"
		b1.pressed.connect(func(): game.toggle_pause())
		pv.add_child(b1)
		sound_btn = Button.new()
		sound_btn.text = "Звук: Вкл"
		sound_btn.pressed.connect(func(): game.toggle_sound())
		pv.add_child(sound_btn)
		quality_btn = Button.new()
		quality_btn.text = "Графика: Высокая"
		quality_btn.pressed.connect(func(): game.toggle_quality())
		pv.add_child(quality_btn)
		var b2 := Button.new()
		b2.text = "Заново"
		b2.pressed.connect(func(): game.restart())
		pv.add_child(b2)
		var b3 := Button.new()
		b3.text = "Выход"
		b3.pressed.connect(func(): get_tree().quit())
		pv.add_child(b3)
		end_panel = PanelContainer.new()
		end_panel.add_theme_stylebox_override("panel", _panel_style())
		_anchors(end_panel, Control.PRESET_CENTER, -220, -160, 220, 160)
		end_panel.visible = false
		root.add_child(end_panel)
		var ev := VBoxContainer.new()
		end_panel.add_child(ev)
		end_title = _label(ev, "", 32, Color(1, 1, 1))
		end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		end_stats = _label(ev, "", 18, Color(0.85, 0.85, 0.85))
		end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var rb := Button.new()
		rb.text = "Штурмовать снова"
		rb.pressed.connect(func(): game.restart())
		ev.add_child(rb)

	func _process(delta: float) -> void:
		flash = move_toward(flash, 0.0, delta * 2.0)
		var low := 0.0
		if hp_cache >= 0 and hp_cache < 35:
			low = (1.0 - hp_cache / 35.0) * 0.45 * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.004))
		vig_mat.set_shader_parameter("strength", clampf(flash + low, 0.0, 1.0))
		fps_t += delta
		if fps_t > 0.5:
			fps_t = 0.0
			fps_label.text = "%d FPS" % Engine.get_frames_per_second()

	func set_crosshair(gap: float, show: bool) -> void:
		cross.visible = show
		if not show:
			return
		cross_rects[0].position = Vector2(-1, -gap - 10)
		cross_rects[0].size = Vector2(2, 10)
		cross_rects[1].position = Vector2(-1, gap)
		cross_rects[1].size = Vector2(2, 10)
		cross_rects[2].position = Vector2(-gap - 10, -1)
		cross_rects[2].size = Vector2(10, 2)
		cross_rects[3].position = Vector2(gap, -1)
		cross_rects[3].size = Vector2(10, 2)

	func hitmarker(headshot: bool) -> void:
		hitmark.modulate = Color(1, 0.3, 0.2) if headshot else Color(1, 1, 1)
		hitmark.modulate.a = 1.0
		if hit_tw and hit_tw.is_valid():
			hit_tw.kill()
		hit_tw = create_tween()
		hit_tw.tween_property(hitmark, "modulate:a", 0.0, 0.25)

	func damage() -> void:
		flash = 0.85

	func set_health(v: float) -> void:
		var iv := int(v)
		if iv == hp_cache:
			return
		hp_cache = iv
		hp_bar.value = iv
		hp_label.text = str(iv)
		var c := Color(0.5, 1, 0.5) if iv > 60 else (Color(1, 0.85, 0.3) if iv > 30 else Color(1, 0.35, 0.3))
		hp_label.add_theme_color_override("font_color", c)
		var fill := hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
		fill.bg_color = c

	func set_ammo(m: int, r: int) -> void:
		ammo_label.text = "%d / %d" % [m, r]
		ammo_label.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if m <= 5 else Color(0.95, 0.95, 0.9))

	func set_grenades(n: int) -> void:
		gren_label.text = "Гранаты: %d (G)" % n

	func set_squad(a: int, t: int) -> void:
		squad_label.text = "Отряд: %d/%d" % [a, t]

	func set_enemies(n: int) -> void:
		enemy_label.text = "Гарнизон: %d" % n

	func set_objective(t: String, p: float, status: String) -> void:
		obj_title.text = "Задача: «%s»" % t
		obj_bar.value = p * 100.0
		obj_status.text = status

	func msg(text: String, color := Color(1, 1, 1)) -> void:
		msg_label.text = text
		msg_label.modulate = color
		msg_label.modulate.a = 1.0
		if msg_tw and msg_tw.is_valid():
			msg_tw.kill()
		msg_tw = create_tween()
		msg_tw.tween_interval(2.2)
		msg_tw.tween_property(msg_label, "modulate:a", 0.0, 0.8)

	func kill_feed(text: String, color: Color) -> void:
		var l := _label(feed, text, 15, color)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if feed.get_child_count() > 6:
			feed.get_child(0).queue_free()
		var tw := create_tween()
		tw.tween_interval(3.0)
		tw.tween_property(l, "modulate:a", 0.0, 1.0)
		tw.tween_callback(l.queue_free)

	func show_pause(v: bool) -> void:
		pause_panel.visible = v
		cross.visible = not v

	func set_quality(high: bool) -> void:
		quality_btn.text = "Графика: Высокая" if high else "Графика: Быстрая"

	func set_sound(on: bool) -> void:
		sound_btn.text = "Звук: Вкл" if on else "Звук: Выкл"

	func end_screen(win: bool, stats: Dictionary) -> void:
		cross.visible = false
		end_panel.visible = true
		end_title.text = "АЭРОДРОМ ПОД КОНТРОЛЕМ" if win else "ШТУРМ ЗАХЛЕБНУЛСЯ"
		end_title.add_theme_color_override("font_color", Color(0.4, 1, 0.5) if win else Color(1, 0.35, 0.3))
		end_stats.text = "Время: %02d:%02d\nЛиквидировано: %d\nТочность: %d%%\nОтряд выжил: %d/5" % [
			stats.minutes, stats.seconds, stats.kills, stats.accuracy, stats.squad]

# ============================ СБОРКА ИГРЫ (корень) ==========================
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	var vp := get_viewport()
	vp.use_taa = true
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	sfx = Sfx.new()
	add_child(sfx)
	fx = Fx.new()
	fx.game = self
	add_child(fx)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	_build_world()
	level = Level.new()
	level.game = self
	add_child(level)
	hud.msg("Подготовка зоны...", Color(0.8, 0.8, 0.8))
	await level.bake_nav()
	elapsed = 0.0
	player = Player.new()
	player.game = self
	player.position = level.player_start
	add_child(player)
	for i in 5:
		var s := Soldier.new()
		s.game = self
		s.team = 0
		s.squad = allies
		s.hostiles = enemies
		s.formation_idx = i
		s.hp = 120.0
		s.accuracy = 0.03
		s.position = level.player_start + Vector3((i - 2) * 1.6, 0, 3.0 + absf(i - 2) * 0.8)
		allies.append(s)
		add_child(s)
	var hostile_list := allies.duplicate()
	hostile_list.append(player)
	for p in level.enemy_posts:
		_spawn_enemy(p, hostile_list)
	for i in level.objective_defs.size():
		var d: Dictionary = level.objective_defs[i]
		var o := Objective.new()
		o.game = self
		o.idx = i
		o.title = d.title
		o.radius = d.radius
		o.position = d.pos
		objectives.append(o)
		add_child(o)
	objectives[0].activate()
	hud.set_squad(5, 5)
	hud.set_enemies(enemies.size())
	var wind := AudioStreamPlayer.new()
	wind.stream = sfx.wind
	wind.volume_db = -26.0
	wind.autoplay = true
	wind.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(wind)

func _build_world() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.15, 0.25, 0.45)
	sky_mat.sky_horizon_color = Color(0.9, 0.55, 0.3)
	sky_mat.ground_horizon_color = Color(0.5, 0.4, 0.35)
	sky_mat.ground_bottom_color = Color(0.2, 0.2, 0.22)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.7)
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.55, 0.5)
	env.fog_density = 0.0035
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-14, 115, 0)
	sun.light_color = Color(1.0, 0.75, 0.55)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

func spawn_barrel(pos: Vector3) -> void:
	var b := Barrel.new()
	b.game = self
	b.position = pos
	level.add_child(b)

func spawn_grenade(pos: Vector3, vel: Vector3, thrower: Node) -> void:
	var g := Grenade.new()
	g.game = self
	g.owner_player = thrower
	g.position = pos
	add_child(g)
	g.linear_velocity = vel
	g.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))

func _spawn_enemy(pos: Vector3, hostile_list: Array) -> void:
	var e := Soldier.new()
	e.game = self
	e.team = 1
	e.squad = enemies
	e.hostiles = hostile_list
	e.position = pos
	e.rotation.y = PI
	enemies.append(e)
	add_child(e)

func alive(arr: Array) -> int:
	var n := 0
	for s in arr:
		if is_instance_valid(s) and not s.dead:
			n += 1
	return n

func noise(pos: Vector3, radius: float) -> void:
	for e in enemies:
		if is_instance_valid(e) and not e.dead and not e.has_last_known:
			if e.global_position.distance_to(pos) < radius:
				e.has_last_known = true
				e.last_known = pos

func objective_captured(idx: int) -> void:
	if ended:
		return
	player.grenades += 1
	hud.set_grenades(player.grenades)
	if idx + 1 < objectives.size():
		objectives[idx + 1].activate()
		hud.msg("Точка взята! Контратака с севера!", Color(0.5, 1, 0.6))
		if alive(enemies) < 24:
			var hostile_list := allies.duplicate()
			hostile_list.append(player)
			for i in 6:
				var p: Vector3 = level.reinforce_points[i % 3] + Vector3(randf_range(-3, 3), 0, randf_range(-2, 2))
				_spawn_enemy(p, hostile_list)
				var e = enemies.back()
				e.has_last_known = true
				e.last_known = player.global_position
			hud.set_enemies(alive(enemies))
	else:
		end(true)

func end(win: bool) -> void:
	if ended:
		return
	ended = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.end_screen(win, {
		"minutes": int(elapsed / 60.0),
		"seconds": int(elapsed) % 60,
		"kills": player.kills + squad_kills,
		"accuracy": int(player.hits / maxf(player.shots, 1.0) * 100.0),
		"squad": alive(allies),
	})

func _process(delta: float) -> void:
	if ended or get_tree().paused:
		return
	elapsed += delta
	rumble_t -= delta
	if rumble_t <= 0.0:
		rumble_t = randf_range(8.0, 20.0)
		if is_instance_valid(player):
			var far = player.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 250.0
			fx.play3d(sfx.boom, far + Vector3.UP * 5.0, randf_range(0.4, 0.6), 60.0, 800.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not ended:
		toggle_pause()
	if event.is_action_pressed("mute"):
		toggle_sound()
	if event is InputEventMouseButton and event.pressed and not get_tree().paused and not ended:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	hud.show_pause(p)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED

func toggle_sound() -> void:
	sound_on = not sound_on
	AudioServer.set_bus_mute(0, not sound_on)
	hud.set_sound(sound_on)

func toggle_quality() -> void:
	quality_high = not quality_high
	env.volumetric_fog_enabled = quality_high
	env.ssao_enabled = quality_high
	env.glow_enabled = quality_high
	var vp := get_viewport()
	vp.scaling_3d_scale = 1.0 if quality_high else 0.7
	vp.use_taa = quality_high
	hud.set_quality(quality_high)

func restart() -> void:
	get_tree().paused = false
	AudioServer.set_bus_mute(0, false)
	get_tree().reload_current_scene()

func _setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "crouch": [KEY_CTRL],
		"reload": [KEY_R], "grenade": [KEY_G], "command": [KEY_Q],
		"follow": [KEY_F], "pause": [KEY_ESCAPE], "mute": [KEY_M],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var mice := {"fire": MOUSE_BUTTON_LEFT, "aim": MOUSE_BUTTON_RIGHT}
	for action in mice:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var ev := InputEventMouseButton.new()
		ev.button_index = mice[action]
		InputMap.action_add_event(action, ev)
