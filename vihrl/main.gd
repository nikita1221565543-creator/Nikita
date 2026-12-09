extends Node3D
# ВИХРЬ 2.0 — один файл. Godot 4.3+. Node3D + этот скрипт -> F6.
# Телефон: Renderer = Mobile. Тач-управление включается само.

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
var mobile := false
var rumble_t := 6.0
var callout_t := 0.0
var touch_move := Vector2.ZERO
var touch_look := Vector2.ZERO
var touch_fire := false
var touch_aim := false
var touch_crouch := false
var touch_jump := false
var touch_up := false
var touch_down := false
var piloting := false
var active_drone

# ============================== ЗВУК ==============================
class Sfx extends Node:
	const R := 22050
	var shot: AudioStreamWAV
	var shot_far: AudioStreamWAV
	var boom: AudioStreamWAV
	var flesh: AudioStreamWAV
	var ric: AudioStreamWAV
	var tink: AudioStreamWAV
	var click: AudioStreamWAV
	var magout: AudioStreamWAV
	var magin: AudioStreamWAV
	var bolt: AudioStreamWAV
	var step: AudioStreamWAV
	var wind: AudioStreamWAV
	var buzz: AudioStreamWAV
	func _ready() -> void:
		shot = _gen("shot", 0.42, 0.35)
		shot_far = _gen("far", 0.7, 0.5)
		boom = _gen("boom", 1.6, 0.45)
		flesh = _gen("flesh", 0.16, 0.0)
		ric = _gen("ric", 0.3, 0.2)
		tink = _gen("tink", 0.18, 0.15)
		click = _gen("click", 0.07, 0.0)
		magout = _gen("magout", 0.16, 0.05)
		magin = _gen("magin", 0.14, 0.05)
		bolt = _gen("bolt", 0.18, 0.08)
		step = _gen("step", 0.11, 0.0)
		wind = _gen("wind", 4.0, 0.0, true)
		buzz = _gen("buzz", 1.0, 0.0, true)
	func _gen(kind: String, dur: float, rev: float, loop := false) -> AudioStreamWAV:
		var n := int(dur * R)
		var buf := PackedFloat32Array()
		buf.resize(n)
		var brown := 0.0
		var lp := 0.0
		var rng := RandomNumberGenerator.new()
		for i in n:
			var t := float(i) / R
			var w := rng.randf_range(-1.0, 1.0)
			brown = clampf(brown + w * 0.11, -1.0, 1.0)
			lp = lerpf(lp, w, 0.12)
			var v := 0.0
			match kind:
				"shot":
					v = w * exp(-t * 190.0) * 0.95
					v += brown * exp(-t * 26.0) * 1.5
					v += sin(TAU * 72.0 * t) * exp(-t * 20.0) * 0.8
					v += sin(TAU * 2400.0 * t) * exp(-t * 320.0) * 0.12
					v += lp * exp(-t * 7.0) * 0.25
				"far":
					v = lp * exp(-t * 9.0) * 1.6 + sin(TAU * 58.0 * t) * exp(-t * 7.0) * 0.4
				"boom":
					v = brown * exp(-t * 3.0) * 2.4
					v += sin(TAU * 44.0 * t) * exp(-t * 4.0) * 1.1
					v += sin(TAU * 90.0 * t) * exp(-t * 9.0) * 0.5
					if rng.randf() < 0.004: v += w * 0.7 * exp(-t * 2.0)
				"flesh":
					v = lp * exp(-t * 45.0) * 1.2 + sin(TAU * 150.0 * t) * exp(-t * 60.0) * 0.5
				"ric":
					v = sin(TAU * (3000.0 - 4500.0 * t) * t) * exp(-t * 22.0) * 0.5 + w * exp(-t * 90.0) * 0.2
				"tink":
					v = sin(TAU * 3400.0 * t) * exp(-t * 45.0) * 0.35 + sin(TAU * 5100.0 * t) * exp(-t * 60.0) * 0.2
				"click": v = sin(TAU * 1900.0 * t) * exp(-t * 170.0) * 0.5 + w * exp(-t * 220.0) * 0.3
				"magout": v = sin(TAU * 700.0 * t) * exp(-t * 40.0) * 0.5 + w * exp(-t * 70.0) * 0.4
				"magin": v = sin(TAU * 1100.0 * t) * exp(-t * 60.0) * 0.5 + w * exp(-t * 110.0) * 0.45
				"bolt": v = sin(TAU * 1500.0 * t) * exp(-t * 55.0) * 0.45 + w * exp(-t * 90.0) * 0.5
				"step": v = lp * exp(-t * 55.0) * 0.9
				"wind":
					brown = clampf(brown + w * 0.02, -1.0, 1.0)
					v = brown * 1.6
				"buzz": v = (sin(TAU * 145.0 * t) + sin(TAU * 290.0 * t) * 0.5 + sin(TAU * 435.0 * t) * 0.25) * 0.22
			buf[i] = v
		if rev > 0.0:
			var d1 := int(0.055 * R)
			var d2 := int(0.113 * R)
			for i in n:
				var v := buf[i]
				if i > d1: v += buf[i - d1] * rev * 0.5
				if i > d2: v += buf[i - d2] * rev * 0.28
				buf[i] = v
		var bytes := PackedByteArray()
		bytes.resize(n * 2)
		for i in n:
			bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 31000.0))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = R
		wav.stereo = false
		wav.data = bytes
		if loop:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = n
		return wav

# ============================== ЭФФЕКТЫ ==============================
class Drop extends RigidBody3D:
	var fx
	var life := 0.0
	var blood := true
	func _ready() -> void:
		mass = 0.02
		collision_layer = 4
		collision_mask = 1
		continuous_cd = true
		var c := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.025
		c.shape = s
		add_child(c)
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.025
		sm.height = 0.05
		sm.radial_segments = 6
		sm.rings = 3
		m.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.32, 0.02, 0.02)
		mat.roughness = 0.35
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		freeze = true
		visible = false
	func launch(pos: Vector3, vel: Vector3, is_blood: bool) -> void:
		blood = is_blood
		life = 1.4
		freeze = false
		visible = true
		global_position = pos
		linear_velocity = vel
		angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		sleeping = false
	func _physics_process(d: float) -> void:
		if freeze: return
		life -= d
		var v := linear_velocity
		if v.length() > 0.4:
			var q := PhysicsRayQueryParameters3D.create(global_position - v.normalized() * 0.12, global_position + v.normalized() * 0.06, 1)
			var h := get_world_3d().direct_space_state.intersect_ray(q)
			if not h.is_empty():
				if blood: fx.blood_decal(h.position, h.normal, randf_range(0.35, 0.8))
				_park()
				return
		if life <= 0.0: _park()
	func _park() -> void:
		freeze = true
		visible = false
		linear_velocity = Vector3.ZERO
		global_position = Vector3(0, -200, 0)

class Casing extends RigidBody3D:
	var fx
	var life := 0.0
	var tinked := false
	var wait := 0.0
	func _ready() -> void:
		mass = 0.012
		collision_layer = 4
		collision_mask = 1
		physics_material_override = PhysicsMaterial.new()
		physics_material_override.bounce = 0.35
		var c := CollisionShape3D.new()
		var s := CylinderShape3D.new()
		s.radius = 0.007
		s.height = 0.026
		c.shape = s
		add_child(c)
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.006
		cm.bottom_radius = 0.007
		cm.height = 0.026
		cm.radial_segments = 6
		m.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.62, 0.48, 0.18)
		mat.metallic = 0.85
		mat.roughness = 0.3
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		freeze = true
		visible = false
	func launch(pos: Vector3, vel: Vector3) -> void:
		life = 3.5
		tinked = false
		wait = randf_range(0.35, 0.8)
		freeze = false
		visible = true
		global_position = pos
		linear_velocity = vel
		angular_velocity = Vector3(randf_range(-25, 25), randf_range(-25, 25), randf_range(-25, 25))
		sleeping = false
	func _physics_process(d: float) -> void:
		if freeze: return
		life -= d
		if not tinked:
			wait -= d
			if wait <= 0.0:
				tinked = true
				fx.play3d(fx.sfx.tink, global_position, randf_range(0.85, 1.2), 2.5, 22.0)
		if life <= 0.0:
			freeze = true
			visible = false
			global_position = Vector3(0, -200, 0)

class Fx extends Node3D:
	var game
	var sfx
	var shake := 0.0
	var _p_add: Array = []
	var _p_alp: Array = []
	var _ia := 0
	var _il := 0
	var _tr: Array = []
	var _it := 0
	var _dec: Array = []
	var _id := 0
	var _blood: Array = []
	var _ib := 0
	var _drops: Array = []
	var _idr := 0
	var _cas: Array = []
	var _ic := 0
	var _lit: Array = []
	var _ili := 0
	var _voi: Array = []
	var _iv := 0
	var _hole: ImageTexture
	var _blot: ImageTexture
	func _ready() -> void:
		sfx = game.sfx
		_hole = _tex(false)
		_blot = _tex(true)
		var na: int = 8 if game.mobile else 14
		var nl: int = 10 if game.mobile else 18
		for i in na: _p_add.append(_mk_p(true))
		for i in nl: _p_alp.append(_mk_p(false))
		for i in (20 if game.mobile else 36):
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.028, 0.028, 1.0)
			m.mesh = b
			m.material_override = _qm(Color(2.2, 1.6, 0.75), true)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visible = false
			add_child(m)
			_tr.append(m)
		for i in (24 if game.mobile else 44):
			var m := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.16, 0.16)
			m.mesh = q
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_texture = _hole
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visible = false
			add_child(m)
			_dec.append(m)
		for i in (14 if game.mobile else 26):
			var m := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.5, 0.5)
			m.mesh = q
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_texture = _blot
			m.material_override = mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.visible = false
			add_child(m)
			_blood.append(m)
		for i in (16 if game.mobile else 34):
			var d := Drop.new()
			d.fx = self
			add_child(d)
			_drops.append(d)
		for i in (8 if game.mobile else 16):
			var c := Casing.new()
			c.fx = self
			add_child(c)
			_cas.append(c)
		for i in (4 if game.mobile else 7):
			var l := OmniLight3D.new()
			l.shadow_enabled = false
			l.light_energy = 0.0
			add_child(l)
			_lit.append(l)
		for i in (12 if game.mobile else 24):
			var p := AudioStreamPlayer3D.new()
			p.max_distance = 160.0
			add_child(p)
			_voi.append(p)
	func _process(d: float) -> void:
		shake = move_toward(shake, 0.0, d * 1.6)
	func _tex(blood: bool) -> ImageTexture:
		var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 if blood else 3
		for x in 48:
			for y in 48:
				var dd := Vector2(x - 23.5, y - 23.5).length() / 24.0
				var a := 0.0
				if blood:
					var wob := 0.72 + rng.randf() * 0.34
					a = clampf(1.0 - dd / wob, 0.0, 1.0) * 0.92
					img.set_pixel(x, y, Color(0.26, 0.015, 0.015, a))
				else:
					a = pow(clampf(1.0 - dd, 0.0, 1.0), 1.5) * 0.9
					img.set_pixel(x, y, Color(0.04, 0.04, 0.04, a))
		return ImageTexture.create_from_image(img)
	func _qm(c: Color, add: bool) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		return m
	func _mk_p(add: bool) -> GPUParticles3D:
		var p := GPUParticles3D.new()
		p.amount = 16
		p.one_shot = true
		p.explosiveness = 1.0
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-14, -14, -14), Vector3(28, 28, 28))
		var mat := ParticleProcessMaterial.new()
		mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		mat.emission_sphere_radius = 0.05
		mat.direction = Vector3.UP
		mat.spread = 60.0
		mat.damping_min = 0.5
		mat.damping_max = 2.0
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		var gt := GradientTexture1D.new()
		gt.gradient = g
		mat.color_ramp = gt
		var cu := Curve.new()
		cu.add_point(Vector2(0, 1.0))
		cu.add_point(Vector2(1, 0.15))
		var ct := CurveTexture.new()
		ct.curve = cu
		mat.scale_curve = ct
		p.process_material = mat
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		q.material = _qm(Color(1, 1, 1), add)
		p.draw_pass_1 = q
		p.emitting = false
		add_child(p)
		return p
	func burst(pos: Vector3, dir: Vector3, col: Color, add: bool, life: float, vmin: float, vmax: float, grav: Vector3, smin: float, smax: float, spread := 60.0) -> void:
		var arr: Array = _p_add if add else _p_alp
		var p: GPUParticles3D
		if add:
			p = arr[_ia]; _ia = (_ia + 1) % arr.size()
		else:
			p = arr[_il]; _il = (_il + 1) % arr.size()
		var m: ParticleProcessMaterial = p.process_material
		m.color = col
		m.direction = dir
		m.spread = spread
		m.gravity = grav
		m.initial_velocity_min = vmin
		m.initial_velocity_max = vmax
		m.scale_min = smin
		m.scale_max = smax
		p.lifetime = life
		p.global_position = pos
		p.restart()
		p.emitting = true
	func _basis(dir: Vector3) -> Basis:
		var d := dir.normalized()
		if d.dot(Vector3.BACK) > 0.9999: return Basis()
		if d.dot(Vector3.BACK) < -0.9999: return Basis(Vector3.UP, PI)
		return Basis(Quaternion(Vector3.BACK, d))
	func tracer(a: Vector3, b: Vector3) -> void:
		var l := a.distance_to(b)
		if l < 0.3: return
		var m: MeshInstance3D = _tr[_it]; _it = (_it + 1) % _tr.size()
		m.global_position = (a + b) * 0.5
		m.global_basis = _basis(b - a)
		m.scale = Vector3(1, 1, l)
		m.transparency = 0.0
		m.visible = true
		if m.has_meta("t"):
			var o: Tween = m.get_meta("t")
			if o and o.is_valid(): o.kill()
		var tw := create_tween()
		tw.tween_property(m, "transparency", 1.0, 0.06)
		tw.tween_callback(func(): m.visible = false)
		m.set_meta("t", tw)
	func decal(pos: Vector3, n: Vector3, sc := 1.0) -> void:
		var m: MeshInstance3D = _dec[_id]; _id = (_id + 1) % _dec.size()
		m.material_override.albedo_texture = _hole
		m.global_position = pos + n * 0.012
		m.global_basis = _basis(n)
		m.rotate_object_local(Vector3.BACK, randf() * TAU)
		m.scale = Vector3.ONE * randf_range(0.8, 1.3) * sc
		m.transparency = 0.0
		m.visible = true
	func blood_decal(pos: Vector3, n: Vector3, sc := 1.0) -> void:
		var m: MeshInstance3D = _blood[_ib]; _ib = (_ib + 1) % _blood.size()
		m.global_position = pos + n * 0.014
		m.global_basis = _basis(n)
		m.rotate_object_local(Vector3.BACK, randf() * TAU)
		m.transparency = 0.0
		m.visible = true
		m.scale = Vector3.ONE * sc * 0.4
		if m.has_meta("t"):
			var o: Tween = m.get_meta("t")
			if o and o.is_valid(): o.kill()
		var tw := create_tween()
		tw.tween_property(m, "scale", Vector3.ONE * sc, 0.45)
		tw.tween_interval(22.0)
		tw.tween_property(m, "transparency", 1.0, 3.0)
		tw.tween_callback(func(): m.visible = false)
		m.set_meta("t", tw)
	func blood_hit(pos: Vector3, dir: Vector3, heavy: bool) -> void:
		burst(pos, -dir, Color(0.42, 0.02, 0.02), false, 0.4, 1.5, 4.5, Vector3(0, -12, 0), 0.03, 0.09, 45.0)
		burst(pos, -dir, Color(0.3, 0.03, 0.03), false, 0.7, 0.4, 1.6, Vector3(0, -3, 0), 0.1, 0.22, 90.0)
		var n: int = (3 if game.mobile else 6) if heavy else (2 if game.mobile else 3)
		for i in n:
			var d: Drop = _drops[_idr]; _idr = (_idr + 1) % _drops.size()
			var v := (-dir + Vector3(randf_range(-0.6, 0.6), randf_range(0.1, 0.9), randf_range(-0.6, 0.6))).normalized() * randf_range(2.5, 6.5)
			d.launch(pos, v, true)
		play3d(sfx.flesh, pos, randf_range(0.9, 1.15), 5.0, 45.0)
	func impact(pos: Vector3, n: Vector3, mat_kind := 0) -> void:
		burst(pos, n, Color(0.6, 0.57, 0.52), false, 0.45, 1.2, 4.0, Vector3(0, -7, 0), 0.05, 0.13, 55.0)
		if mat_kind == 1:
			burst(pos, n, Color(2.4, 1.7, 0.6), true, 0.28, 3.0, 8.0, Vector3(0, -14, 0), 0.02, 0.05, 50.0)
			play3d(sfx.ric, pos, randf_range(0.85, 1.2), 4.0, 60.0)
		decal(pos, n)
	func muzzle(pos: Vector3, dir: Vector3) -> void:
		flash(pos, Color(1, 0.8, 0.5), 2.6, 7.0, 0.055)
		burst(pos, dir, Color(2.6, 1.7, 0.7), true, 0.14, 2.0, 6.0, Vector3(0, -6, 0), 0.03, 0.08, 35.0)
		burst(pos + dir * 0.15, dir, Color(0.42, 0.4, 0.38, 0.35), false, 0.85, 0.3, 1.2, Vector3(0, 0.7, 0), 0.12, 0.3, 40.0)
	func flash(pos: Vector3, col: Color, energy: float, rng: float, dur: float) -> void:
		var l: OmniLight3D = _lit[_ili]; _ili = (_ili + 1) % _lit.size()
		l.global_position = pos
		l.light_color = col
		l.omni_range = rng
		l.light_energy = energy
		if l.has_meta("t"):
			var o: Tween = l.get_meta("t")
			if o and o.is_valid(): o.kill()
		var tw := create_tween()
		tw.tween_property(l, "light_energy", 0.0, dur)
		l.set_meta("t", tw)
	func eject(pos: Vector3, right: Vector3, up: Vector3, fwd: Vector3) -> void:
		var c: Casing = _cas[_ic]; _ic = (_ic + 1) % _cas.size()
		c.launch(pos, right * randf_range(1.8, 3.2) + up * randf_range(1.2, 2.4) + fwd * randf_range(-0.4, 0.6))
	func play3d(s: AudioStream, pos: Vector3, pitch := 1.0, unit := 9.0, maxd := 160.0) -> void:
		var v: AudioStreamPlayer3D = _voi[_iv]; _iv = (_iv + 1) % _voi.size()
		v.stop()
		v.stream = s
		v.global_position = pos
		v.pitch_scale = pitch
		v.unit_size = unit
		v.max_distance = maxd
		v.play()
	func explode(pos: Vector3, radius: float, dmg: float, source: Node = null) -> void:
		flash(pos + Vector3.UP * 0.4, Color(1, 0.6, 0.25), 16.0, radius * 2.4, 0.4)
		burst(pos, Vector3.UP, Color(1.6, 1.1, 0.5), true, 0.55, 4.0, 11.0, Vector3(0, 3, 0), 0.4, 1.0, 180.0)
		burst(pos, Vector3.UP, Color(0.28, 0.26, 0.25, 0.6), false, 2.0, 1.0, 3.5, Vector3(0, 1.4, 0), 0.6, 1.4, 70.0)
		burst(pos, Vector3.UP, Color(0.5, 0.45, 0.4), false, 0.9, 5.0, 14.0, Vector3(0, -16, 0), 0.03, 0.09, 120.0)
		play3d(sfx.boom, pos, randf_range(0.85, 1.12), 28.0, 600.0)
		if pos.y < 2.0: decal(Vector3(pos.x, 0.02, pos.z), Vector3.UP, 3.2)
		if is_instance_valid(game.player):
			var dd = game.player.global_position.distance_to(pos)
			if dd < 32.0: shake = maxf(shake, (1.0 - dd / 32.0) * 1.0)
		var space := get_world_3d().direct_space_state
		var pr := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new()
		sp.radius = radius
		pr.shape = sp
		pr.transform = Transform3D(Basis(), pos)
		pr.collision_mask = 2 | 4
		var ex: Array[RID] = []
		if source is PhysicsBody3D: ex.append((source as PhysicsBody3D).get_rid())
		pr.exclude = ex
		var st = null
		if source != null and is_instance_valid(source): st = source.get("team")
		var seen := {}
		for h in space.intersect_shape(pr, 48):
			var b = h.collider
			if b == null or seen.has(b): continue
			seen[b] = true
			var ctr: Vector3 = (b as Node3D).global_position + Vector3.UP * 0.9
			var to := ctr - pos
			var f := clampf(1.0 - to.length() / radius, 0.0, 1.0)
			if b is RigidBody3D:
				(b as RigidBody3D).apply_central_impulse(to.normalized() * 7.5 * f * (b as RigidBody3D).mass)
			if b.has_method("apply_damage"):
				var vt = b.get("team")
				if st != null and vt != null and st == vt: continue
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, ctr, 1)).is_empty(): continue
				b.apply_damage(dmg * (0.35 + 0.65 * f), to.normalized(), pos, source)
		game.noise(pos, 85.0)
		game.danger(pos, radius + 5.0)

# ============================== УРОВЕНЬ ==============================
class Level extends NavigationRegion3D:
	var game
	var cover: Array = []
	var posts: Array = []
	var start := Vector3(0, 0.2, 92)
	var reinf := [Vector3(-60, 0.2, -88), Vector3(0, 0.2, -88), Vector3(60, 0.2, -88)]
	var objs := [
		{"p": Vector3(0, 0, 0), "r": 15.0, "t": "ВПП"},
		{"p": Vector3(0, 0, -46), "r": 30.0, "t": "Ангары"},
		{"p": Vector3(72, 0, -52), "r": 12.0, "t": "Вышка"}]
	var M := {}
	func _ready() -> void:
		_mats()
		_ground()
		_buildings()
		_props()
		_grass()
	func _mats() -> void:
		_m("grass", Color(0.21, 0.25, 0.15), 1.0)
		_m("conc", Color(0.42, 0.42, 0.44), 0.95)
		_m("asph", Color(0.24, 0.24, 0.26), 0.95)
		_m("white", Color(0.85, 0.85, 0.8), 0.9)
		_m("hang", Color(0.5, 0.48, 0.45), 0.8, 0.2)
		_m("roof", Color(0.31, 0.31, 0.33), 0.85)
		_m("dark", Color(0.19, 0.2, 0.22), 0.8)
		_m("glass", Color(0.35, 0.8, 1.0), 0.3, 0.0, 2.2)
		_m("metal", Color(0.55, 0.55, 0.58), 0.5, 0.6)
		_m("fence", Color(0.3, 0.32, 0.33), 0.7, 0.4)
		_m("sand", Color(0.55, 0.5, 0.35), 1.0)
		_m("wood", Color(0.45, 0.33, 0.2), 0.9)
		_m("burnt", Color(0.29, 0.29, 0.31), 1.0)
		_m("lamp", Color(1.0, 0.85, 0.55), 0.5, 0.0, 3.0)
		_m("red", Color(3.0, 0.2, 0.2), 0.5, 0.0, 2.0)
	func _m(n: String, c: Color, r := 0.9, mt := 0.0, e := 0.0) -> void:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = r
		m.metallic = mt
		if e > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = e
		M[n] = m
	func box(p: Vector3, s: Vector3, mat: Material, solid := true, occ := false, sh := true) -> void:
		var bm := BoxMesh.new()
		bm.size = s
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if solid:
			var b := StaticBody3D.new()
			b.collision_layer = 1
			b.position = p
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = s
			cs.shape = bs
			b.add_child(cs)
			b.add_child(mi)
			add_child(b)
			if occ:
				var o := OccluderInstance3D.new()
				var bo := BoxOccluder3D.new()
				bo.size = s
				o.occluder = bo
				o.position = p
				add_child(o)
		else:
			mi.position = p
			add_child(mi)
	func _ground() -> void:
		box(Vector3(0, -0.5, 10), Vector3(430, 1, 330), M.grass)
		box(Vector3(0, 0.03, -38), Vector3(210, 0.14, 78), M.conc)
		box(Vector3(0, 0.07, 0), Vector3(172, 0.16, 16), M.asph)
		box(Vector3(0, 0.05, -17), Vector3(172, 0.12, 7), M.asph)
		for x in range(-80, 81, 8):
			box(Vector3(x, 0.16, 0), Vector3(4, 0.02, 0.35), M.white, false, false, false)
		for sd in [-78.0, 78.0]:
			for i in range(-3, 4):
				box(Vector3(sd, 0.16, i * 1.7), Vector3(6, 0.02, 0.8), M.white, false, false, false)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var sm := SphereMesh.new()
		sm.radius = 0.08
		sm.height = 0.16
		sm.radial_segments = 6
		sm.rings = 4
		mm.mesh = sm
		var ps: Array = []
		for x in range(-84, 85, 8):
			ps.append(Vector3(x, 0.2, 8.4))
			ps.append(Vector3(x, 0.2, -8.4))
		mm.instance_count = ps.size()
		for i in ps.size(): mm.set_instance_transform(i, Transform3D(Basis(), ps[i]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = M.lamp
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		for p in [Vector3(-70, 0.2, -9), Vector3(-40, 0.2, 9), Vector3(-10, 0.2, -8), Vector3(10, 0.2, 8),
				Vector3(-10, 0.2, 8), Vector3(10, 0.2, -8), Vector3(40, 0.2, -9), Vector3(70, 0.2, 9)]:
			posts.append(p)
	func _buildings() -> void:
		for x in [-45.0, -15.0, 15.0, 45.0]:
			box(Vector3(x, 3.5, -54), Vector3(16, 7, 0.5), M.hang, true, true)
			box(Vector3(x - 8, 3.5, -48), Vector3(0.5, 7, 12), M.hang, true, true)
			box(Vector3(x + 8, 3.5, -48), Vector3(0.5, 7, 12), M.hang, true, true)
			box(Vector3(x, 7.2, -48), Vector3(17, 0.5, 13), M.roof, true, true)
			box(Vector3(x, 6.4, -42), Vector3(16, 1.6, 0.5), M.hang, true, true)
			box(Vector3(x - 7.7, 3.2, -42), Vector3(0.6, 6.4, 0.5), M.hang, true, true)
			box(Vector3(x + 7.7, 3.2, -42), Vector3(0.6, 6.4, 0.5), M.hang, true, true)
			_crate(Vector3(x + 3, 0.6, -50))
			posts.append(Vector3(x, 0.2, -50))
			posts.append(Vector3(x, 0.2, -39))
			cover.append(Vector3(x - 9, 0, -41))
			cover.append(Vector3(x + 9, 0, -41))
		box(Vector3(72, 7, -52), Vector3(5, 14, 5), M.conc, true, true)
		box(Vector3(72, 15.6, -52), Vector3(8, 3.2, 8), M.dark, true, true)
		box(Vector3(72, 15.6, -52), Vector3(8.15, 1.1, 8.15), M.glass, false, false, false)
		box(Vector3(72, 17.4, -52), Vector3(8.6, 0.4, 8.6), M.roof, true, false)
		box(Vector3(72, 19.5, -52), Vector3(0.12, 4, 0.12), M.metal, false)
		box(Vector3(72, 21.6, -52), Vector3(0.3, 0.3, 0.3), M.red, false, false, false)
		for p in [Vector3(66, 0.2, -46), Vector3(78, 0.2, -46), Vector3(72, 0.2, -58),
				Vector3(64, 0.2, -58), Vector3(72, 0.2, -42), Vector3(80, 0.2, -56)]:
			posts.append(p)
			cover.append(p + Vector3(1.2, 0, 0.8))
		for p in [Vector3(-72, 3, -44), Vector3(-81, 3, -52), Vector3(-64, 3, -56)]:
			var b := StaticBody3D.new()
			b.collision_layer = 1
			b.position = p
			var cs := CollisionShape3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = 3.0
			cy.height = 6.0
			cs.shape = cy
			b.add_child(cs)
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 3.0
			cm.bottom_radius = 3.0
			cm.height = 6.0
			cm.radial_segments = 16
			mi.mesh = cm
			mi.material_override = M.metal
			b.add_child(mi)
			add_child(b)
			cover.append(Vector3(p.x, 0, p.z + 3.8))
		posts.append(Vector3(-70, 0.2, -40))
		posts.append(Vector3(-60, 0.2, -52))
		var wb := StaticBody3D.new()
		wb.collision_layer = 1
		wb.position = Vector3(-32, 2.1, 24)
		var wcs := CollisionShape3D.new()
		var ws := BoxShape3D.new()
		ws.size = Vector3(20, 4.2, 4.2)
		wcs.shape = ws
		wb.add_child(wcs)
		var wmi := MeshInstance3D.new()
		var wcm := CylinderMesh.new()
		wcm.top_radius = 2.0
		wcm.bottom_radius = 2.0
		wcm.height = 20.0
		wcm.radial_segments = 14
		wmi.mesh = wcm
		wmi.material_override = M.burnt
		wmi.rotation.z = PI / 2.0
		wb.add_child(wmi)
		add_child(wb)
		box(Vector3(-32, 2.1, 24), Vector3(3.6, 0.28, 22), M.burnt, true, false)
		box(Vector3(-42, 4.6, 24), Vector3(0.25, 2.6, 2.0), M.burnt, true, false)
		cover.append(Vector3(-32, 0, 20.5))
		cover.append(Vector3(-32, 0, 27.5))
		posts.append(Vector3(-34, 0.2, 18))
		posts.append(Vector3(-24, 0.2, 26))
	func _crate(p: Vector3) -> void:
		var b := RigidBody3D.new()
		b.mass = 22.0
		b.collision_layer = 4
		b.collision_mask = 1 | 4
		b.position = p
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(1.05, 1.05, 1.05)
		cs.shape = s
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.05, 1.05, 1.05)
		mi.mesh = bm
		mi.material_override = M.wood
		b.add_child(mi)
		add_child(b)
	func _props() -> void:
		for x in range(-100, 101, 10):
			if absf(x) >= 6.0: box(Vector3(x, 1.25, 62), Vector3(9.6, 2.5, 0.15), M.fence, true, false, false)
			box(Vector3(x, 1.25, -95), Vector3(9.6, 2.5, 0.15), M.fence, true, false, false)
		for p in [Vector3(-20, 0.5, 40), Vector3(-8, 0.5, 46), Vector3(6, 0.5, 38), Vector3(18, 0.5, 44),
				Vector3(-30, 0.5, 30), Vector3(28, 0.5, 28), Vector3(-2, 0.5, 24), Vector3(12, 0.5, 16),
				Vector3(-14, 0.5, 14), Vector3(36, 0.5, 8), Vector3(-38, 0.5, 10), Vector3(0, 0.5, 52)]:
			box(p, Vector3(2.6, 1.0, 0.7), M.sand)
			cover.append(Vector3(p.x, 0, p.z + 1.1))
			cover.append(Vector3(p.x, 0, p.z - 1.1))
		for p in [Vector3(-25, 0.6, 12), Vector3(25, 0.6, 12), Vector3(-55, 0.6, -12), Vector3(55, 0.6, -12)]:
			box(p, Vector3(3, 1.2, 0.6), M.conc)
			cover.append(Vector3(p.x, 0, p.z + 1.0))
		for p in [Vector3(-10, 0.55, -30), Vector3(10, 0.55, -30), Vector3(40, 0.55, -30), Vector3(-40, 0.55, -28)]:
			box(p, Vector3(1.1, 1.1, 1.1), M.wood)
			box(p + Vector3(0.2, 1.1, 0.1), Vector3(1.1, 1.1, 1.1), M.wood)
			cover.append(Vector3(p.x, 0, p.z + 1.3))
		for p in [Vector3(5, 0.55, -20), Vector3(-6, 0.55, -22), Vector3(30, 0.55, -44), Vector3(-30, 0.55, -44)]:
			_crate(p)
		for p in [Vector3(-68, 0.5, -40), Vector3(-66.8, 0.5, -40.5), Vector3(-69, 0.5, -41.2),
				Vector3(-58, 0.5, -48), Vector3(20, 0.5, -35), Vector3(-20, 0.5, -33),
				Vector3(50, 0.5, -40), Vector3(35, 0.5, 5)]:
			game.barrel(p)
		for p in [Vector3(-40, 0, -14), Vector3(40, 0, -14)]:
			box(Vector3(p.x, 4.5, p.z), Vector3(0.24, 9, 0.24), M.metal, true)
			box(Vector3(p.x, 9.1, p.z), Vector3(1.2, 0.4, 0.5), M.lamp, false, false, false)
			var s := SpotLight3D.new()
			s.position = Vector3(p.x, 9.0, p.z)
			s.rotation_degrees = Vector3(-65, 180, 0)
			s.light_color = Color(1.0, 0.85, 0.65)
			s.light_energy = 5.0
			s.spot_range = 38.0
			s.spot_angle = 55.0
			s.shadow_enabled = false
			add_child(s)
	func _grass() -> void:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var q := QuadMesh.new()
		q.size = Vector2(0.24, 0.42)
		mm.mesh = q
		var rng := RandomNumberGenerator.new()
		rng.seed = 12345
		var xf: Array = []
		var cl: Array = []
		var att := 0
		var n: int = 700 if game.mobile else 2200
		while xf.size() < n and att < 20000:
			att += 1
			var x := rng.randf_range(-100, 100)
			var z := rng.randf_range(-92, 60)
			if absf(x) < 88 and absf(z) < 10: continue
			if z > -78 and z < 2 and absf(x) < 106: continue
			if absf(x + 32) < 12 and absf(z - 24) < 12: continue
			var s := rng.randf_range(0.7, 1.5)
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3(s, s, s)), Vector3(x, 0.2 * s, z)))
			cl.append(Color(0.2, 0.26, 0.14).lerp(Color(0.42, 0.4, 0.2), rng.randf()))
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
			mm.set_instance_color(i, cl[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 1.0
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 55.0
		add_child(mi)
	func bake() -> void:
		var nm := NavigationMesh.new()
		nm.agent_radius = 0.4
		nm.agent_height = 1.8
		nm.agent_max_climb = 0.45
		nm.agent_max_slope = 40.0
		nm.cell_size = 0.3 if game.mobile else 0.25
		nm.cell_height = 0.25
		nm.region_min_size = 4.0
		nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nm.geometry_collision_mask = 1
		nm.filter_baking_aabb = AABB(Vector3(-112, -2, -102), Vector3(224, 25, 210))
		navigation_mesh = nm
		bake_navigation_mesh(true)
		await bake_finished

# ============================== ПРОПЫ ==============================
class Barrel extends RigidBody3D:
	var game
	var hp := 25.0
	var done := false
	func _ready() -> void:
		mass = 35.0
		collision_layer = 4
		collision_mask = 1 | 4
		var c := CollisionShape3D.new()
		var s := CylinderShape3D.new()
		s.radius = 0.36
		s.height = 0.95
		c.shape = s
		add_child(c)
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.36
		cm.bottom_radius = 0.36
		cm.height = 0.95
		cm.radial_segments = 12
		m.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.55, 0.16, 0.1)
		mat.roughness = 0.7
		mat.metallic = 0.3
		m.material_override = mat
		add_child(m)
	func apply_damage(a: float, _d: Vector3, _p: Vector3, _at: Node) -> void:
		if done: return
		hp -= a
		if hp <= 0.0:
			done = true
			game.fx.explode(global_position + Vector3.UP * 0.5, 5.5, 70.0, null)
			queue_free()

class Nade extends RigidBody3D:
	var game
	var owner_node: Node
	var fuse := 2.3
	var led: MeshInstance3D
	func _ready() -> void:
		mass = 0.4
		collision_layer = 4
		collision_mask = 1 | 4
		physics_material_override = PhysicsMaterial.new()
		physics_material_override.bounce = 0.45
		physics_material_override.friction = 0.4
		var c := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.09
		c.shape = s
		add_child(c)
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		m.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.15, 0.2, 0.12)
		m.material_override = mat
		add_child(m)
		led = MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.03
		bm.height = 0.06
		led.mesh = bm
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(3, 0.3, 0.2)
		led.material_override = lm
		led.position = Vector3(0, 0.1, 0)
		add_child(led)
		game.danger(global_position, 7.0)
	func _physics_process(d: float) -> void:
		fuse -= d
		led.visible = fmod(fuse * (4.0 + (2.3 - fuse) * 6.0), 1.0) < 0.5
		if fuse <= 0.0:
			game.fx.explode(global_position, 6.0, 95.0, owner_node)
			queue_free()

# ============================== FPV ==============================
class Drone extends CharacterBody3D:
	var game
	var cam: Camera3D
	var props: Array = []
	var batt := 45.0
	var yaw := 0.0
	var tilt := -0.15
	var piloted := false
	var dead := false
	func _ready() -> void:
		collision_layer = 2
		collision_mask = 1 | 2 | 4
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(0.55, 0.18, 0.55)
		c.shape = s
		add_child(c)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.06, 0.06, 0.07)
		dark.metallic = 0.4
		dark.roughness = 0.5
		var war := StandardMaterial3D.new()
		war.albedo_color = Color(0.3, 0.28, 0.2)
		_p(BoxMesh.new(), Vector3(0.42, 0.1, 0.42), Vector3.ZERO, dark)
		for sg in [Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]:
			var arm := _p(BoxMesh.new(), Vector3(0.36, 0.03, 0.06), sg * 0.22, dark)
			arm.rotation.y = atan2(sg.x, sg.z)
			var mo := _p(CylinderMesh.new(), Vector3.ZERO, sg * 0.36 + Vector3.UP * 0.04, dark)
			(mo.mesh as CylinderMesh).top_radius = 0.05
			(mo.mesh as CylinderMesh).bottom_radius = 0.05
			(mo.mesh as CylinderMesh).height = 0.06
			var pr := _p(BoxMesh.new(), Vector3(0.34, 0.008, 0.03), sg * 0.36 + Vector3.UP * 0.08, dark)
			props.append(pr)
		var pod := _p(SphereMesh.new(), Vector3.ZERO, Vector3(0, 0.05, -0.24), dark)
		(pod.mesh as SphereMesh).radius = 0.06
		(pod.mesh as SphereMesh).height = 0.12
		var w := _p(CylinderMesh.new(), Vector3.ZERO, Vector3(0, -0.1, -0.1), war)
		(w.mesh as CylinderMesh).top_radius = 0.07
		(w.mesh as CylinderMesh).bottom_radius = 0.07
		(w.mesh as CylinderMesh).height = 0.18
		w.rotation.x = PI / 2.0
		cam = Camera3D.new()
		cam.fov = 100.0
		cam.near = 0.03
		cam.far = 400.0
		cam.position = Vector3(0, 0.06, -0.26)
		add_child(cam)
		var bp := AudioStreamPlayer3D.new()
		bp.stream = game.sfx.buzz
		bp.unit_size = 6.0
		bp.max_distance = 90.0
		bp.autoplay = true
		bp.volume_db = -10.0
		add_child(bp)
	func _p(mesh: Mesh, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
		if mesh is BoxMesh and size != Vector3.ZERO: (mesh as BoxMesh).size = size
		if mesh is SphereMesh and size == Vector3.ZERO:
			(mesh as SphereMesh).radius = 0.04
			(mesh as SphereMesh).height = 0.08
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = mat
		m.position = pos
		add_child(m)
		return m
	func look(rel: Vector2) -> void:
		yaw -= rel.x * 0.0032
		tilt = clampf(tilt - rel.y * 0.0028, -1.2, 0.5)
	func _physics_process(d: float) -> void:
		if dead: return
		var iv := Vector2.ZERO
		var thr := 0.0
		var boost := false
		if piloted:
			if game.mobile:
				iv = game.touch_move
				var lk: Vector2 = game.touch_look
				game.touch_look = Vector2.ZERO
				look(lk)
				thr = (1.0 if game.touch_up else 0.0) - (1.0 if game.touch_down else 0.0)
				boost = game.touch_fire
			else:
				iv = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
				thr = (1.0 if Input.is_action_pressed("jump") else 0.0) - (1.0 if Input.is_action_pressed("crouch") else 0.0)
				boost = Input.is_action_pressed("sprint") or Input.is_action_pressed("fire")
			batt -= d * (2.0 if boost else 1.0)
		else:
			batt -= d * 0.25
		rotation.y = yaw
		cam.rotation.x = tilt
		var spd := 11.0 * (1.8 if boost else 1.0)
		var want := (global_transform.basis.x * iv.x + global_transform.basis.z * iv.y + Vector3.UP * thr) * spd
		if batt > 0.0:
			velocity = velocity.lerp(want, minf(1.0, 4.0 * d))
			if not piloted: velocity = velocity.lerp(Vector3.ZERO, minf(1.0, 2.0 * d))
		else:
			velocity.y -= 9.8 * d
		move_and_slide()
		for p in props: p.rotation.y += d * 45.0
		if get_slide_collision_count() > 0:
			var col = get_slide_collision(0).get_collider()
			var hostile: bool = col != null and col.has_method("apply_damage") and col.get("team") == 1
			if hostile or velocity.length() > 5.0 or batt <= 0.0:
				boom()
				return
		if batt <= 0.0 and is_on_floor():
			boom()
			return
		if piloted: game.hud.drone_batt(batt / 45.0)
	func boom() -> void:
		if dead: return
		dead = true
		game.fx.explode(global_position, 6.5, 120.0, game.player)
		game.drone_gone(self)
		queue_free()

# ============================== БОЕЦ + ИИ ==============================
class Soldier extends CharacterBody3D:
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
	var dmg := 11.0
	var acc := 0.035
	var mag_size := 30
	var burst_n := 3
	var role := "СТРЕЛОК"
	var idx := 0
	var nades := 0
	var nade_cd := 0.0
	var sup := 0.0
	var target: Node3D
	var seen := false
	var last := Vector3.ZERO
	var has_last := false
	var has_order := false
	var order := Vector3.ZERO
	var home := Vector3.ZERO
	var home_yaw := 0.0
	var phase := 0.0
	var danger := Vector3.ZERO
	var danger_t := 0.0
	var agent: NavigationAgent3D
	var muzzle: Marker3D
	var visual: Node3D
	var meshes: Array = []
	var col: CollisionShape3D
	var think_t := 0.0
	var mag := 30
	var reload_t := 0.0
	var burst := 0
	var shot_t := 0.0
	var pause_t := 0.0
	var repo_t := 0.0
	var move := false
	var walk := 0.0
	var state := "guard"
	func _ready() -> void:
		fx = game.fx
		hud = game.hud
		sfx = game.sfx
		mag = mag_size
		collision_layer = 2
		collision_mask = 1 | 4
		col = CollisionShape3D.new()
		var s := CapsuleShape3D.new()
		s.radius = 0.35
		s.height = 1.8
		col.shape = s
		col.position.y = 0.9
		add_child(col)
		_body()
		agent = NavigationAgent3D.new()
		agent.path_desired_distance = 0.6
		agent.target_desired_distance = 1.2
		add_child(agent)
		home = position
		home_yaw = rotation.y
		phase = randf() * 10.0
		think_t = randf() * 0.3
		if team == 1 and randf() < 0.3: nades = 1
	func tag(t: String) -> void:
		var l := Label3D.new()
		l.text = t
		l.font_size = 26
		l.pixel_size = 0.0035
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.outline_size = 6
		l.outline_modulate = Color(0, 0, 0, 0.7)
		l.modulate = Color(0.5, 0.85, 1.0)
		l.position.y = 2.25
		add_child(l)
	func _body() -> void:
		visual = Node3D.new()
		add_child(visual)
		var uni := Color(0.3, 0.35, 0.25) if team == 0 else Color(0.35, 0.37, 0.42)
		var band := Color(0.3, 0.8, 2.5) if team == 0 else Color(2.5, 2.0, 0.3)
		var mu := StandardMaterial3D.new()
		mu.albedo_color = uni
		mu.roughness = 0.95
		var md := StandardMaterial3D.new()
		md.albedo_color = uni.darkened(0.35)
		var ms := StandardMaterial3D.new()
		ms.albedo_color = Color(0.7, 0.55, 0.45)
		var mg := StandardMaterial3D.new()
		mg.albedo_color = Color(0.1, 0.1, 0.11)
		mg.metallic = 0.5
		mg.roughness = 0.45
		var mb := StandardMaterial3D.new()
		mb.albedo_color = band
		mb.emission_enabled = true
		mb.emission = band
		mb.emission_energy_multiplier = 1.5
		_pt(BoxMesh.new(), Vector3(0.5, 0.65, 0.28), Vector3(0, 1.15, 0), mu)
		_pt(BoxMesh.new(), Vector3(0.4, 0.75, 0.22), Vector3(0, 0.42, 0), md)
		_pt(BoxMesh.new(), Vector3(0.16, 0.6, 0.18), Vector3(-0.3, 1.2, -0.1), mu, false)
		_pt(BoxMesh.new(), Vector3(0.16, 0.6, 0.18), Vector3(0.3, 1.2, -0.1), mu, false)
		var h := SphereMesh.new()
		h.radius = 0.16
		h.height = 0.32
		_pt(h, Vector3.ZERO, Vector3(0, 1.62, 0), ms, false)
		_pt(BoxMesh.new(), Vector3(0.36, 0.14, 0.36), Vector3(0, 1.76, 0), md, false)
		_pt(BoxMesh.new(), Vector3(0.14, 0.1, 0.14), Vector3(-0.3, 1.25, 0), mb, false)
		_pt(BoxMesh.new(), Vector3(0.06, 0.08, 0.34), Vector3(0.2, 1.32, -0.3), mg, false)
		_pt(BoxMesh.new(), Vector3(0.045, 0.05, 0.16), Vector3(0.2, 1.32, -0.52), mg, false)
		_pt(BoxMesh.new(), Vector3(0.04, 0.12, 0.06), Vector3(0.2, 1.22, -0.28), mg, false)
		_pt(BoxMesh.new(), Vector3(0.04, 0.06, 0.16), Vector3(0.2, 1.31, -0.02), mg, false)
		var br := _pt(CylinderMesh.new(), Vector3.ZERO, Vector3(0.2, 1.33, -0.66), mg, false)
		(br.mesh as CylinderMesh).top_radius = 0.014
		(br.mesh as CylinderMesh).bottom_radius = 0.014
		(br.mesh as CylinderMesh).height = 0.2
		br.rotation.x = PI / 2.0
		if team == 0:
			var ind := SphereMesh.new()
			ind.radius = 0.06
			ind.height = 0.12
			var mi := StandardMaterial3D.new()
			mi.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.albedo_color = Color(0.4, 1.2, 2.5)
			_pt(ind, Vector3.ZERO, Vector3(0, 2.05, 0), mi, false)
		muzzle = Marker3D.new()
		muzzle.position = Vector3(0.2, 1.33, -0.78)
		visual.add_child(muzzle)
	func _pt(mesh: Mesh, size: Vector3, pos: Vector3, mat: Material, sh := true) -> MeshInstance3D:
		if mesh is BoxMesh and size != Vector3.ZERO: (mesh as BoxMesh).size = size
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = mat
		m.position = pos
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.add_child(m)
		meshes.append(m)
		return m
	func _physics_process(d: float) -> void:
		if dead: return
		sup = maxf(0.0, sup - d * 0.45)
		danger_t = maxf(0.0, danger_t - d)
		nade_cd = maxf(0.0, nade_cd - d)
		think_t -= d
		if think_t <= 0.0:
			think_t = (0.34 if game.mobile else 0.24) + randf() * 0.08
			think()
		if reload_t > 0.0:
			reload_t -= d
			if reload_t <= 0.0: mag = mag_size
		elif burst > 0:
			shot_t -= d
			if shot_t <= 0.0:
				if is_instance_valid(target) and not target.dead and seen:
					_fire()
					burst -= 1
					shot_t = 0.11
					if burst == 0: pause_t = randf_range(0.5, 1.4) * (1.0 + sup)
				else:
					burst = 0
					pause_t = 0.35
		else:
			pause_t -= d
		var want := Vector3.ZERO
		if move and not agent.is_navigation_finished():
			var nx := agent.get_next_path_position()
			var dd := nx - global_position
			dd.y = 0.0
			if dd.length() > 0.15: want = dd.normalized() * speed * (1.25 if state == "retreat" or danger_t > 0.0 else 1.0)
		var sep := Vector3.ZERO
		for s in squad:
			if s == self or not is_instance_valid(s) or s.dead: continue
			var aw = global_position - s.global_position
			aw.y = 0.0
			var l = aw.length()
			if l > 0.001 and l < 1.1: sep += aw / l * (1.1 - l)
		if team == 0 and is_instance_valid(game.player):
			var aw = global_position - game.player.global_position
			aw.y = 0.0
			var l = aw.length()
			if l > 0.001 and l < 1.0: sep += aw / l * (1.0 - l)
		want += sep * 3.0
		velocity.x = move_toward(velocity.x, want.x, 30.0 * d)
		velocity.z = move_toward(velocity.z, want.z, 30.0 * d)
		velocity.y -= 14.0 * d
		move_and_slide()
		var yaw := rotation.y
		if target != null and seen:
			var f := target.global_position - global_position
			yaw = atan2(-f.x, -f.z)
		elif Vector2(velocity.x, velocity.z).length() > 0.4:
			yaw = atan2(-velocity.x, -velocity.z)
		elif team == 1:
			yaw = home_yaw + sin(Time.get_ticks_msec() * 0.00035 + phase) * 0.8
		elif is_instance_valid(game.player):
			yaw = game.player.rotation.y
		rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, 8.0 * d))
		var sp := Vector2(velocity.x, velocity.z).length()
		walk += sp * d * 2.6
		visual.position.y = absf(sin(walk)) * 0.05 if sp > 0.4 else 0.0
	func think() -> void:
		_scan()
		repo_t -= 0.25
		var my := global_position
		if danger_t > 0.0:
			state = "flee"
			var away := (my - danger)
			away.y = 0.0
			_goal(my + away.normalized() * 9.0)
			return
		if is_instance_valid(target) and seen:
			var tp := target.global_position
			var dist := my.distance_to(tp)
			if hp < 38.0 or (sup > 0.85 and repo_t <= 0.0):
				state = "retreat"
				var cv = _cover(my, tp, true)
				if cv != null:
					_goal(cv)
					repo_t = randf_range(3.0, 5.0)
					if mag < mag_size * 0.5 and reload_t <= 0.0: _reload()
					return
			if mag <= 0:
				if reload_t <= 0.0:
					var cv2 = _cover(my, tp, true)
					if cv2 != null: _goal(cv2)
					_reload()
				return
			if dist > 30.0:
				state = "advance"
				_goal(tp)
			elif repo_t <= 0.0:
				state = "cover"
				repo_t = randf_range(2.0, 4.0)
				var flank: bool = phase > 5.0 and team == 0
				var cv3 = _cover(my, tp, false, flank)
				if cv3 != null: _goal(cv3)
				else: move = false
			if pause_t <= 0.0 and burst == 0 and reload_t <= 0.0:
				burst = burst_n + randi() % 2
				shot_t = 0.0
			return
		if has_last:
			if nades > 0 and nade_cd <= 0.0 and my.distance_to(last) > 9.0 and my.distance_to(last) < 28.0:
				_throw(last)
				return
			state = "seek"
			_goal(last)
			if my.distance_to(last) < 2.5 or agent.is_navigation_finished():
				has_last = false
				move = false
			return
		if team == 0:
			if has_order:
				state = "order"
				if my.distance_to(order) > 1.6: _goal(order)
				else: move = false
			elif is_instance_valid(game.player) and not game.player.dead:
				state = "follow"
				var b = game.player.global_transform.basis
				var fp: Vector3 = game.player.global_position + b.z * 2.8 + b.x * ((idx - 3) * 1.5)
				if my.distance_to(fp) > 3.2: _goal(fp)
				else: move = false
		else:
			state = "guard"
			if my.distance_to(home) > 4.0: _goal(home)
			else: move = false
	func _goal(p: Vector3) -> void:
		agent.target_position = p
		move = true
	func _reload() -> void:
		reload_t = 2.4
		fx.play3d(sfx.magout, global_position, 0.9, 4.0, 30.0)
	func _throw(at: Vector3) -> void:
		nades -= 1
		nade_cd = 14.0
		var to := at - global_position
		to.y = 0.0
		var v := to.normalized() * minf(12.0, to.length() * 0.7) + Vector3.UP * 4.5
		game.nade(global_position + Vector3.UP * 1.4 + to.normalized() * 0.5, v, self)
		if team == 0: hud.msg("СОКОЛ-%d: граната по укрытию!" % (idx + 1), Color(0.7, 1, 0.7))
	func _cover(my: Vector3, tp: Vector3, blocked: bool, flank := false):
		var best = null
		var best_s := -999.0
		var space := get_world_3d().direct_space_state
		for cp in game.level.cover:
			var d := my.distance_to(cp)
			if d < 1.5 or d > 20.0: continue
			var dt: float = cp.distance_to(tp)
			if dt < 6.0 or dt > 36.0: continue
			var hid: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(cp + Vector3.UP * 1.5, tp + Vector3.UP * 1.2, 1)).is_empty()
			var s := -d * 0.4
			s += 6.0 if hid == blocked else -4.0
			s += 4.0 if dt > 10.0 and dt < 26.0 else -3.0
			if blocked: s += dt * 0.25
			if flank:
				var side = (cp - tp).normalized()
				var fw := (my - tp).normalized()
				s += absf(side.x * fw.z - side.z * fw.x) * 8.0
			if s > best_s:
				best_s = s
				best = cp
		return best
	func _scan() -> void:
		seen = false
		var eye := global_position + Vector3(0, 1.55, 0)
		var space := get_world_3d().direct_space_state
		var fw := -global_transform.basis.z
		var best: Node3D = null
		var bd := 68.0
		for h in hostiles:
			if not is_instance_valid(h) or h.dead: continue
			var to: Vector3 = h.global_position - global_position
			var d := to.length()
			if d > bd: continue
			if not has_last and d > 6.0 and fw.dot(to / maxf(d, 0.001)) < -0.15: continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, h.global_position + Vector3(0, 1.2, 0), 1)).is_empty(): continue
			best = h
			bd = d
		var was := target != null
		target = best
		if best != null:
			seen = true
			last = best.global_position
			has_last = true
			if not was and team == 0: game.callout(idx, role)
			for s in squad:
				if is_instance_valid(s) and not s.dead and s != self and not s.has_last:
					s.has_last = true
					s.last = last
	func _fire() -> void:
		mag -= 1
		var from := muzzle.global_position
		var aim := target.global_position + Vector3(0, 1.15, 0)
		var dir := (aim - from).normalized()
		var a := acc * (1.0 + sup * 1.6) * (1.4 if Vector2(velocity.x, velocity.z).length() > 1.0 else 1.0)
		dir = (dir + Vector3(randf_range(-a, a), randf_range(-a, a) * 0.6, randf_range(-a, a))).normalized()
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 130.0, 1 | 2 | 4, [get_rid()]))
		var end := from + dir * 130.0
		if not hit.is_empty():
			end = hit.position
			var c = hit.collider
			if c.has_method("apply_damage") and c.get("team") != null and c.team != team:
				c.apply_damage(dmg * randf_range(0.85, 1.15), dir, end, self)
			elif c is RigidBody3D:
				(c as RigidBody3D).apply_impulse(dir * 2.0, end - (c as Node3D).global_position)
				fx.impact(end, hit.normal, 1)
				if c.has_method("apply_damage"): c.apply_damage(dmg, dir, end, self)
			elif c is StaticBody3D:
				fx.impact(end, hit.normal, 1 if (c as Node3D).name.contains("Metal") else 0)
		fx.tracer(from, end)
		fx.muzzle(from, dir)
		var pd: float = 0.0
		if is_instance_valid(game.player): pd = game.player.global_position.distance_to(from)
		fx.play3d(sfx.shot if pd < 45.0 else sfx.shot_far, from, randf_range(0.92, 1.08), 10.0, 220.0)
		game.noise(global_position, 42.0)
	func apply_damage(a: float, dir: Vector3, pos: Vector3, at: Node) -> void:
		if dead: return
		hp -= a
		sup = minf(1.5, sup + 0.7)
		fx.blood_hit(pos, dir, a > 25.0)
		if at != null and is_instance_valid(at):
			has_last = true
			last = (at as Node3D).global_position
		if hp <= 0.0: _die(at)
	func _die(at: Node) -> void:
		dead = true
		target = null
		col.set_deferred("disabled", true)
		set_physics_process(false)
		fx.blood_decal(global_position + Vector3.UP * 0.02, Vector3.UP, randf_range(1.4, 2.2))
		var tw := create_tween()
		tw.tween_property(self, "rotation:x", deg_to_rad(85.0 if randf() < 0.5 else -85.0), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "position:y", 0.22, 0.4)
		tw.tween_interval(8.0)
		tw.tween_method(_fade, 0.0, 1.0, 1.4)
		tw.tween_callback(queue_free)
		var kt = null
		if at != null and is_instance_valid(at): kt = at.get("team")
		if team == 1:
			if kt == 0: game.squad_kills += 1
			hud.kill_feed("Гарнизон -1", Color(1, 0.75, 0.3))
			hud.set_enemies(game.alive(game.enemies))
		else:
			hud.kill_feed("СОКОЛ-%d погиб" % (idx + 1), Color(0.5, 0.7, 1))
			hud.set_squad(game.alive(game.allies), game.allies.size())
	func _fade(v: float) -> void:
		for m in meshes: m.transparency = v

# ============================== ИГРОК ==============================
class Player extends CharacterBody3D:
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
	var drones := 2
	var yaw := 0.0
	var pitch := 0.0
	var recoil := Vector2.ZERO
	var sway := Vector2.ZERO
	var kick := 0.0
	var ads := 0.0
	var crouch := 0.0
	var sprint := 0.0
	var bob := 0.0
	var step_acc := 0.0
	var hurt_t := 99.0
	var mag := 30
	var reserve := 150
	var grenades := 3
	var fire_cd := 0.0
	var reload_t := 0.0
	var nade_cd := 0.0
	var shots_row := 0
	var cam: Camera3D
	var gun: Node3D
	var muzzle: Marker3D
	var port: Marker3D
	var flash: MeshInstance3D
	var flight: OmniLight3D
	var voice: AudioStreamPlayer
	var mag_root: Node3D
	var bolt: MeshInstance3D
	var lhand: Node3D
	var mag0 := Vector3.ZERO
	var bolt0 := Vector3.ZERO
	var lh0 := Vector3.ZERO
	func _ready() -> void:
		fx = game.fx
		hud = game.hud
		sfx = game.sfx
		collision_layer = 2
		collision_mask = 1 | 2 | 4
		var c := CollisionShape3D.new()
		var s := CapsuleShape3D.new()
		s.radius = 0.35
		s.height = 1.8
		c.shape = s
		c.position.y = 0.9
		add_child(c)
		cam = Camera3D.new()
		cam.fov = 75.0
		cam.near = 0.05
		cam.far = 500.0
		cam.position = Vector3(0, 1.62, 0)
		add_child(cam)
		cam.make_current()
		_weapon()
		voice = AudioStreamPlayer.new()
		add_child(voice)
		hud.set_ammo(mag, reserve)
		hud.set_nades(grenades)
		hud.set_drones(drones)
		hud.set_health(hp)
	func _mat(c: Color, m := 0.0, r := 0.6) -> StandardMaterial3D:
		var mm := StandardMaterial3D.new()
		mm.albedo_color = c
		mm.metallic = m
		mm.roughness = r
		return mm
	func _gp(par: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = mat
		m.position = pos
		m.rotation = rot
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		par.add_child(m)
		return m
	func _bx(s: Vector3) -> BoxMesh:
		var m := BoxMesh.new()
		m.size = s
		return m
	func _cy(r1: float, r2: float, h: float, sg := 10) -> CylinderMesh:
		var m := CylinderMesh.new()
		m.top_radius = r1
		m.bottom_radius = r2
		m.height = h
		m.radial_segments = sg
		return m
	func _weapon() -> void:
		gun = Node3D.new()
		cam.add_child(gun)
		gun.position = Vector3(0.2, -0.19, -0.42)
		var met := _mat(Color(0.085, 0.085, 0.095), 0.75, 0.32)
		var wood := _mat(Color(0.33, 0.2, 0.1), 0.0, 0.65)
		var pol := _mat(Color(0.11, 0.11, 0.12), 0.1, 0.6)
		var gl := _mat(Color(0.19, 0.21, 0.17), 0.0, 0.9)
		var sk := _mat(Color(0.66, 0.5, 0.42), 0.0, 0.8)
		var rx := Vector3(PI / 2.0, 0, 0)
		_gp(gun, _bx(Vector3(0.055, 0.075, 0.34)), Vector3(0, 0, 0.02), Vector3.ZERO, met)
		_gp(gun, _bx(Vector3(0.05, 0.022, 0.3)), Vector3(0, 0.046, 0.02), Vector3.ZERO, met)
		_gp(gun, _cy(0.016, 0.016, 0.34), Vector3(0, 0.012, -0.36), rx, met)
		_gp(gun, _cy(0.012, 0.012, 0.2), Vector3(0, 0.045, -0.28), rx, met)
		_gp(gun, _bx(Vector3(0.05, 0.05, 0.18)), Vector3(0, 0.005, -0.24), Vector3.ZERO, wood)
		for i in 3:
			_gp(gun, _bx(Vector3(0.052, 0.012, 0.02)), Vector3(0, 0.02, -0.18 - i * 0.05), Vector3.ZERO, pol)
		_gp(gun, _bx(Vector3(0.03, 0.05, 0.03)), Vector3(0, 0.03, -0.5), Vector3.ZERO, met)
		_gp(gun, _cy(0.004, 0.004, 0.035, 6), Vector3(0, 0.06, -0.5), Vector3.ZERO, met)
		_gp(gun, _bx(Vector3(0.006, 0.03, 0.02)), Vector3(-0.018, 0.055, -0.5), Vector3.ZERO, met)
		_gp(gun, _bx(Vector3(0.006, 0.03, 0.02)), Vector3(0.018, 0.055, -0.5), Vector3.ZERO, met)
		_gp(gun, _cy(0.022, 0.022, 0.06), Vector3(0, 0.012, -0.56), rx, met)
		_gp(gun, _bx(Vector3(0.04, 0.02, 0.04)), Vector3(0, 0.05, -0.05), Vector3.ZERO, met)
		_gp(gun, _bx(Vector3(0.035, 0.11, 0.05)), Vector3(0, -0.09, 0.12), Vector3(-0.35, 0, 0), pol)
		_gp(gun, _bx(Vector3(0.03, 0.008, 0.07)), Vector3(0, -0.055, 0.05), Vector3.ZERO, met)
		_gp(gun, _bx(Vector3(0.006, 0.03, 0.006)), Vector3(0, -0.04, 0.05), Vector3.ZERO, met)
		_gp(gun, _bx(Vector3(0.04, 0.06, 0.2)), Vector3(0, -0.005, 0.3), Vector3(0.08, 0, 0), wood)
		_gp(gun, _bx(Vector3(0.045, 0.09, 0.02)), Vector3(0, -0.015, 0.41), Vector3.ZERO, pol)
		mag_root = Node3D.new()
		gun.add_child(mag_root)
		mag_root.position = Vector3(0, -0.06, -0.02)
		mag0 = mag_root.position
		for i in 4:
			_gp(mag_root, _bx(Vector3(0.045, 0.085, 0.075)), Vector3(0, -i * 0.07, -i * i * 0.012), Vector3(-0.12 * i, 0, 0), pol)
		bolt = _gp(gun, _bx(Vector3(0.02, 0.015, 0.03)), Vector3(0.035, 0.03, 0.0), Vector3.ZERO, met)
		bolt0 = bolt.position
		lhand = Node3D.new()
		gun.add_child(lhand)
		lhand.position = Vector3(-0.01, -0.03, -0.24)
		lh0 = lhand.position
		var lh := _gp(lhand, SphereMesh.new(), Vector3.ZERO, Vector3.ZERO, gl)
		(lh.mesh as SphereMesh).radius = 0.045
		(lh.mesh as SphereMesh).height = 0.09
		lh.scale = Vector3(1.1, 0.8, 1.3)
		_gp(lhand, _bx(Vector3(0.05, 0.05, 0.1)), Vector3(0, -0.01, 0.09), Vector3(0.3, 0, 0), sk)
		var rh := Node3D.new()
		gun.add_child(rh)
		rh.position = Vector3(0.01, -0.1, 0.12)
		var rs := _gp(rh, SphereMesh.new(), Vector3.ZERO, Vector3.ZERO, gl)
		(rs.mesh as SphereMesh).radius = 0.045
		(rs.mesh as SphereMesh).height = 0.09
		rs.scale = Vector3(1.0, 0.9, 1.2)
		_gp(rh, _bx(Vector3(0.05, 0.05, 0.1)), Vector3(0, -0.01, 0.09), Vector3(0.5, 0, 0), sk)
		muzzle = Marker3D.new()
		muzzle.position = Vector3(0, 0.012, -0.6)
		gun.add_child(muzzle)
		port = Marker3D.new()
		port.position = Vector3(0.04, 0.03, 0.0)
		gun.add_child(port)
		flash = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.18, 0.18)
		flash.mesh = q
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
		flight = OmniLight3D.new()
		flight.light_color = Color(1, 0.8, 0.5)
		flight.omni_range = 6.0
		flight.light_energy = 0.0
		flight.shadow_enabled = false
		muzzle.add_child(flight)
	func _unhandled_input(e: InputEvent) -> void:
		if dead or game.ended or game.piloting: return
		if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var r: Vector2 = e.relative
			var m := lerpf(1.0, 0.6, ads)
			yaw -= r.x * 0.0022 * m
			pitch = clampf(pitch - r.y * 0.0022 * m, -1.5, 1.5)
			sway = (sway + r * 0.0004).clamp(Vector2(-0.03, -0.03), Vector2(0.03, 0.03))
		if e.is_action_pressed("reload"): reload()
		elif e.is_action_pressed("grenade"): throw_nade()
		elif e.is_action_pressed("command"): order_squad()
		elif e.is_action_pressed("follow"): follow_me()
	func _physics_process(d: float) -> void:
		if dead: return
		if game.piloting:
			velocity.x = move_toward(velocity.x, 0.0, 30.0 * d)
			velocity.z = move_toward(velocity.z, 0.0, 30.0 * d)
			velocity.y -= 14.0 * d
			move_and_slide()
			return
		rotation.y = yaw
		fire_cd -= d
		nade_cd -= d
		hurt_t += d
		if reload_t > 0.0:
			reload_t -= d
			if reload_t <= 0.0:
				var t := mini(30 - mag, reserve)
				mag += t
				reserve -= t
				hud.set_ammo(mag, reserve)
		if hp < 100.0 and hurt_t > 6.0:
			hp = minf(100.0, hp + 9.0 * d)
			hud.set_health(hp)
		var iv: Vector2 = game.touch_move if game.mobile else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if game.mobile:
			var lk: Vector2 = game.touch_look
			game.touch_look = Vector2.ZERO
			yaw -= lk.x * 0.004
			pitch = clampf(pitch - lk.y * 0.004, -1.5, 1.5)
		var wish := global_transform.basis.x * iv.x + global_transform.basis.z * iv.y
		if wish.length() > 1.0: wish = wish.normalized()
		var aiming = (Input.is_action_pressed("aim") or game.touch_aim) and reload_t <= 0.0
		ads = move_toward(ads, 1.0 if aiming else 0.0, d * 8.0)
		var cr = Input.is_action_pressed("crouch") or game.touch_crouch
		crouch = move_toward(crouch, 1.0 if cr else 0.0, d * 7.0)
		var spr = (Input.is_action_pressed("sprint") or (game.mobile and iv.length() > 0.85)) and iv.y < -0.3 and not aiming and not cr
		sprint = move_toward(sprint, 1.0 if spr else 0.0, d * 6.0)
		var sp := lerpf(lerpf(lerpf(4.6, 7.0, sprint), 2.2, crouch), 2.6, ads)
		var ac := 40.0 if is_on_floor() else 10.0
		velocity.x = move_toward(velocity.x, wish.x * sp, ac * d)
		velocity.z = move_toward(velocity.z, wish.z * sp, ac * d)
		velocity.y -= 14.0 * d
		var jmp = Input.is_action_just_pressed("jump") or game.touch_jump
		game.touch_jump = false
		if is_on_floor() and jmp: velocity.y = 5.3
		move_and_slide()
		for i in get_slide_collision_count():
			var cc := get_slide_collision(i)
			var b := cc.get_collider()
			if b is RigidBody3D: (b as RigidBody3D).apply_central_impulse(-cc.get_normal() * (b as RigidBody3D).mass * 0.08)
		if (Input.is_action_pressed("fire") or game.touch_fire) and fire_cd <= 0.0 and reload_t <= 0.0: shoot()
		var hs := Vector2(velocity.x, velocity.z).length()
		if is_on_floor() and hs > 0.5:
			bob += hs * d * 1.9
			step_acc += hs * d
			if step_acc > 2.3:
				step_acc = 0.0
				voice.stream = sfx.step
				voice.pitch_scale = randf_range(0.85, 1.15)
				voice.volume_db = -16.0
				voice.play()
		var ba := lerpf(1.0, 0.3, ads) * clampf(hs / 5.0, 0.0, 1.0)
		cam.position = Vector3(cos(bob) * 0.02 * ba, lerpf(1.62, 1.05, crouch) + absf(sin(bob)) * 0.035 * ba, 0.0)
		recoil = recoil.lerp(Vector2.ZERO, minf(1.0, 9.0 * d))
		sway = sway.lerp(Vector2.ZERO, minf(1.0, 8.0 * d))
		kick = move_toward(kick, 0.0, d * 0.6)
		var sh: float = fx.shake
		cam.rotation.x = pitch + recoil.x + randf_range(-1, 1) * 0.02 * sh
		cam.rotation.y = randf_range(-1, 1) * 0.02 * sh
		cam.rotation.z = -iv.x * 0.012 + sway.x * 0.4
		cam.fov = lerpf(75.0, 56.0, ads) + sprint * 4.0
		gun.position = Vector3(0.2, -0.19, -0.42).lerp(Vector3(0.0, -0.055, -0.3), ads) + Vector3(sway.x, sway.y - sprint * 0.05, kick)
		gun.rotation = Vector3(sway.y * 2.0 + sprint * 0.35, sway.x * 2.0, 0.0)
		if reload_t > 0.0: gun.rotation.x -= 0.35 * sin((2.1 - reload_t) / 2.1 * PI)
		hud.crosshair(6.0 + spread(hs) * 1400.0, ads < 0.6)
	func spread(hs: float) -> float:
		var s := lerpf(0.013, 0.0032, ads) + 0.012 * clampf(hs / 7.0, 0.0, 1.0)
		if not is_on_floor(): s += 0.02
		return lerpf(s, s * 0.6, crouch)
	func shoot() -> void:
		if mag <= 0:
			voice.stream = sfx.click
			voice.volume_db = -8.0
			voice.play()
			reload()
			return
		mag -= 1
		shots += 1
		shots_row += 1
		fire_cd = 0.095
		var b := cam.global_transform.basis
		var s := spread(Vector2(velocity.x, velocity.z).length())
		var dir := (-b.z + b.x * randf_range(-s, s) + b.y * randf_range(-s, s)).normalized()
		var from := cam.global_position
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 220.0, 1 | 2 | 4, [get_rid()]))
		var end := from + dir * 220.0
		if not hit.is_empty():
			end = hit.position
			var c = hit.collider
			if c.has_method("apply_damage") and c.get("team") != null and c.team != team:
				var head: bool = hit.position.y - (c as Node3D).global_position.y > 1.45
				hits += 1
				c.apply_damage(DMG * (2.0 if head else 1.0), dir, end, self)
				hud.hitmark(head)
				if c.get("dead") == true:
					kills += 1
					reserve = mini(reserve + 15, 270)
			elif c is RigidBody3D:
				(c as RigidBody3D).apply_impulse(dir * 3.0, end - (c as Node3D).global_position)
				fx.impact(end, hit.normal, 1)
				if c.has_method("apply_damage"): c.apply_damage(DMG, dir, end, self)
			elif c is StaticBody3D:
				fx.impact(end, hit.normal, 0)
		fx.tracer(muzzle.global_position, end)
		fx.muzzle(muzzle.global_position, -b.z)
		fx.eject(port.global_position, b.x, b.y, -b.z)
		flash.visible = true
		flash.rotate_object_local(Vector3.BACK, randf() * TAU)
		flight.light_energy = 3.0
		var tw := create_tween()
		tw.tween_property(flight, "light_energy", 0.0, 0.05)
		tw.tween_callback(func(): flash.visible = false)
		voice.stream = sfx.shot
		voice.pitch_scale = randf_range(0.96, 1.04)
		voice.volume_db = -7.0
		voice.play()
		var climb := 0.010 + minf(shots_row, 8) * 0.0016
		recoil += Vector2(climb + randf() * 0.004, randf_range(-0.005, 0.005) * (1.0 + shots_row * 0.1))
		kick = 0.07
		hud.set_ammo(mag, reserve)
		game.noise(global_position, 48.0)
	func reload() -> void:
		if game.piloting or mag >= 30 or reserve <= 0 or reload_t > 0.0: return
		reload_t = 2.1
		shots_row = 0
		voice.stream = sfx.magout
		voice.volume_db = -9.0
		voice.play()
		var tw := create_tween()
		tw.tween_property(mag_root, "position:y", mag0.y - 0.26, 0.4).set_delay(0.12)
		tw.parallel().tween_property(mag_root, "rotation:x", 0.55, 0.4).set_delay(0.12)
		tw.parallel().tween_property(lhand, "position:y", lh0.y - 0.22, 0.4).set_delay(0.12)
		tw.tween_callback(func():
			voice.stream = sfx.magin
			voice.volume_db = -8.0
			voice.play())
		tw.tween_property(mag_root, "position:y", mag0.y, 0.35).set_delay(0.3)
		tw.parallel().tween_property(mag_root, "rotation:x", 0.0, 0.35)
		tw.parallel().tween_property(lhand, "position:y", lh0.y, 0.35)
		tw.tween_callback(func():
			voice.stream = sfx.bolt
			voice.volume_db = -8.0
			voice.play())
		tw.tween_property(bolt, "position:z", bolt0.z + 0.06, 0.08)
		tw.tween_property(bolt, "position:z", bolt0.z, 0.09)
	func throw_nade() -> void:
		if game.piloting or grenades <= 0 or nade_cd > 0.0: return
		grenades -= 1
		nade_cd = 0.8
		hud.set_nades(grenades)
		var d := -cam.global_transform.basis.z
		game.nade(cam.global_position + d * 0.4, d * 13.0 + Vector3.UP * 3.5 + velocity * 0.6, self)
	func order_squad() -> void:
		if game.piloting: return
		var d := -cam.global_transform.basis.z
		var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + d * 90.0, 1))
		var p: Vector3 = h.position if not h.is_empty() else global_position + d * 25.0
		p.y = 0.2
		var i := 0
		for a in game.allies:
			if is_instance_valid(a) and not a.dead:
				a.has_order = true
				a.order = p + Vector3((i - 3) * 1.2, 0, 0)
				i += 1
		fx.burst(p + Vector3.UP * 0.3, Vector3.UP, Color(0.4, 2.5, 0.8), true, 0.6, 1.0, 3.0, Vector3(0, -2, 0), 0.05, 0.12, 90.0)
		hud.msg("Группа: занять позицию!", Color(0.5, 1, 0.6))
	func follow_me() -> void:
		if game.piloting: return
		for a in game.allies:
			if is_instance_valid(a) and not a.dead: a.has_order = false
		hud.msg("Группа: за мной!", Color(0.5, 0.8, 1))
	func apply_damage(a: float, dir: Vector3, pos: Vector3, _at: Node) -> void:
		if dead: return
		hp -= a
		hurt_t = 0.0
		hud.set_health(hp)
		hud.damage()
		fx.shake = maxf(fx.shake, 0.45)
		fx.blood_hit(pos, dir, false)
		if hp <= 0.0:
			dead = true
			hp = 0.0
			hud.set_health(0)
			set_physics_process(false)
			var tw := create_tween()
			tw.tween_property(cam, "rotation:z", 0.5, 0.6)
			tw.parallel().tween_property(cam, "position:y", 0.5, 0.6)
			game.end(false)

# ============================== ТОЧКА ==============================
class Objective extends Node3D:
	var game
	var hud
	var idx := 0
	var title := ""
	var radius := 15.0
	var active := false
	var done := false
	var prog := 0.0
	var tick := 0.0
	var beacon: MeshInstance3D
	var ring: MeshInstance3D
	var lab: Label3D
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
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mt.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		beacon.material_override = mt
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beacon)
		var tm := TorusMesh.new()
		tm.inner_radius = radius - 0.2
		tm.outer_radius = radius + 0.2
		ring = MeshInstance3D.new()
		ring.mesh = tm
		ring.position.y = 0.25
		ring.material_override = mt.duplicate()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		lab = Label3D.new()
		lab.text = title
		lab.font_size = 42
		lab.pixel_size = 0.005
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.outline_size = 8
		lab.outline_modulate = Color(0, 0, 0, 0.6)
		lab.position.y = 6.0
		add_child(lab)
		_paint()
	func activate() -> void:
		active = true
		tick = 0.0
		_paint()
		hud.msg("Задача: захватить «%s»" % title, Color(1, 0.8, 0.4))
	func _paint() -> void:
		var c := Color(0.5, 0.5, 0.5)
		if done: c = Color(0.3, 1, 0.4)
		elif active: c = Color(1, 0.55, 0.15)
		(beacon.material_override as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 0.15)
		(ring.material_override as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 0.35)
		lab.modulate = c
		lab.text = title + (" — ВЗЯТО" if done else "")
	func _process(d: float) -> void:
		tick += d
		(beacon.material_override as StandardMaterial3D).albedo_color.a = (0.12 + 0.06 * sin(Time.get_ticks_msec() * 0.003)) if active and not done else 0.05
		if tick < 0.15: return
		var st := minf(tick, 0.5)
		tick = 0.0
		if not active or done: return
		var at := 0
		var en := 0
		if is_instance_valid(game.player) and not game.player.dead and game.player.global_position.distance_to(global_position) < radius: at += 1
		for a in game.allies:
			if is_instance_valid(a) and not a.dead and a.global_position.distance_to(global_position) < radius: at += 1
		for e in game.enemies:
			if is_instance_valid(e) and not e.dead and e.global_position.distance_to(global_position) < radius: en += 1
		var txt := ""
		if en > 0: txt = "Противник в зоне: %d" % en
		elif at > 0:
			prog = minf(1.0, prog + st / 8.0)
			txt = "Захват: %d%%" % int(prog * 100.0)
		else:
			prog = maxf(0.0, prog - st / 12.0)
			txt = "Войдите в зону"
		hud.objective(title, prog, txt)
		if prog >= 1.0:
			done = true
			_paint()
			game.captured(idx)

# ============================== HUD ==============================
class Hud extends CanvasLayer:
	var game
	var root: Control
	var cross: Control
	var cr: Array = []
	var hm: Control
	var htw: Tween
	var hpbar: ProgressBar
	var hplab: Label
	var squad: Label
	var enemy: Label
	var nades: Label
	var drlab: Label
	var ammo: Label
	var ot: Label
	var ob: ProgressBar
	var os: Label
	var ml: Label
	var mtw: Tween
	var feed: VBoxContainer
	var vm: ShaderMaterial
	var fps: Label
	var brief: PanelContainer
	var pause_p: PanelContainer
	var end_p: PanelContainer
	var end_t: Label
	var end_s: Label
	var qbtn: Button
	var sbtn: Button
	var dp: VBoxContainer
	var db: ProgressBar
	var flash := 0.0
	var hpc := -1
	var ft := 0.0
	var jb: TextureRect
	var jk: TextureRect
	var ji := -1
	var li := -1
	var tbtns: Array = []
	var dbtns: Array = []
	func _ready() -> void:
		layer = 10
		process_mode = Node.PROCESS_MODE_ALWAYS
		root = Control.new()
		root.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root)
		_cross()
		_vig()
		_bottom()
		_top()
		_panels()
		if game.mobile: _touch()
	func _ps() -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.05, 0.06, 0.08, 0.8)
		s.set_corner_radius_all(6)
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 10
		s.content_margin_bottom = 10
		return s
	func _lb(p: Node, t: String, sz: int, c: Color) -> Label:
		var l := Label.new()
		l.text = t
		l.add_theme_font_size_override("font_size", sz)
		l.add_theme_color_override("font_color", c)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(l)
		return l
	func _an(c: Control, p: int, l: float, t: float, r: float, b: float) -> void:
		c.set_anchors_preset(p)
		c.offset_left = l
		c.offset_top = t
		c.offset_right = r
		c.offset_bottom = b
	func _bar(p: Node, w: float, h: float, c: Color) -> ProgressBar:
		var b := ProgressBar.new()
		b.custom_minimum_size = Vector2(w, h)
		b.show_percentage = false
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var f := StyleBoxFlat.new()
		f.bg_color = c
		b.add_theme_stylebox_override("fill", f)
		var g := StyleBoxFlat.new()
		g.bg_color = Color(0.1, 0.1, 0.1, 0.8)
		b.add_theme_stylebox_override("background", g)
		p.add_child(b)
		return b
	func _cross() -> void:
		cross = Control.new()
		cross.set_anchors_preset(Control.PRESET_CENTER)
		cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(cross)
		for i in 4:
			var r := ColorRect.new()
			r.color = Color(1, 1, 1, 0.85)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cross.add_child(r)
			cr.append(r)
		hm = Control.new()
		hm.set_anchors_preset(Control.PRESET_CENTER)
		hm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hm.modulate.a = 0.0
		root.add_child(hm)
		for i in 4:
			var r := ColorRect.new()
			r.size = Vector2(2, 9)
			r.pivot_offset = Vector2(1, 4.5)
			r.rotation_degrees = 45.0 if i % 2 == 0 else -45.0
			r.position = Vector2(6 if i < 2 else -8, 6 if i % 2 == 0 else -8)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hm.add_child(r)
	func _vig() -> void:
		var v := ColorRect.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := Shader.new()
		s.code = "shader_type canvas_item;\nuniform float strength = 0.0;\nvoid fragment(){\nfloat d = distance(UV, vec2(0.5));\nCOLOR = vec4(0.55,0.02,0.02, smoothstep(0.32,0.72,d)*strength);\n}\n"
		vm = ShaderMaterial.new()
		vm.shader = s
		v.material = vm
		root.add_child(v)
	func _bottom() -> void:
		var b := VBoxContainer.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_an(b, Control.PRESET_BOTTOM_LEFT, 24, -140, 330, -20)
		root.add_child(b)
		hplab = _lb(b, "100", 18, Color(0.5, 1, 0.5))
		hpbar = _bar(b, 240, 16, Color(0.35, 0.9, 0.4))
		squad = _lb(b, "Отряд: 7/7", 15, Color(0.5, 0.8, 1))
		nades = _lb(b, "Гранаты: 3", 15, Color(0.9, 0.9, 0.8))
		drlab = _lb(b, "FPV: 2", 15, Color(0.6, 0.95, 1))
		var r := VBoxContainer.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_an(r, Control.PRESET_BOTTOM_RIGHT, -300, -100, -24, -20)
		root.add_child(r)
		ammo = _lb(r, "30 / 150", 32, Color(0.95, 0.95, 0.9))
		ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_lb(r, "АК «Шквал» • АВ", 13, Color(0.6, 0.6, 0.6)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var h := _lb(root, "Q приказ • F за мной • V FPV • M звук • Esc пауза", 13, Color(1, 1, 1, 0.45))
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_an(h, Control.PRESET_CENTER_BOTTOM, -340, -28, 340, -8)
		if game.mobile: h.visible = false
	func _top() -> void:
		var b := VBoxContainer.new()
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_an(b, Control.PRESET_TOP_LEFT, 24, 30, 390, 140)
		root.add_child(b)
		ot = _lb(b, "Задача: —", 20, Color(1, 0.8, 0.4))
		ob = _bar(b, 260, 10, Color(1, 0.65, 0.2))
		os = _lb(b, "", 14, Color(0.8, 0.8, 0.8))
		enemy = _lb(b, "Гарнизон: 26", 14, Color(1, 0.7, 0.4))
		fps = _lb(root, "", 12, Color(1, 1, 1, 0.4))
		_an(fps, Control.PRESET_TOP_LEFT, 24, 8, 200, 26)
		dp = VBoxContainer.new()
		dp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_an(dp, Control.PRESET_CENTER_TOP, -120, 40, 120, 100)
		dp.visible = false
		root.add_child(dp)
		_lb(dp, "FPV • БАТАРЕЯ", 16, Color(0.6, 0.95, 1)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		db = _bar(dp, 220, 12, Color(0.3, 0.9, 1))
		ml = _lb(root, "", 21, Color(1, 1, 1))
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ml.modulate.a = 0.0
		_an(ml, Control.PRESET_CENTER_TOP, -420, 110, 420, 150)
		feed = VBoxContainer.new()
		feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_an(feed, Control.PRESET_TOP_RIGHT, -330, 16, -20, 220)
		root.add_child(feed)
	func _panels() -> void:
		brief = PanelContainer.new()
		brief.add_theme_stylebox_override("panel", _ps())
		_an(brief, Control.PRESET_CENTER, -330, 20, 330, 320)
		root.add_child(brief)
		var t := "ШТУРМ АЭРОДРОМА «ВИХРЬ»\n\nОтряд «Сокол», 7 бойцов. Точки: ВПП » Ангары » Вышка.\nWASD/Shift/Ctrl/Space • ЛКМ/ПКМ • R • G\nQ приказ, F за мной, V FPV-дрон\nВ дроне: Space/Ctrl высота, Shift буст, V выход\nM звук, Esc пауза"
		if game.mobile:
			t = "ШТУРМ АЭРОДРОМА «ВИХРЬ»\n\nСлева джойстик (до упора = спринт), справа обзор.\nКнопки: огонь, прицел, перезарядка, прыжок, присед, граната.\nДРОН — FPV, в дроне ▲▼ высота, ОГОНЬ буст, ВЫХОД.\nQ приказ отряду, F за мной."
		var l := _lb(brief, t, 15, Color(0.9, 0.9, 0.9))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var tw := create_tween()
		tw.tween_interval(13.0)
		tw.tween_property(brief, "modulate:a", 0.0, 1.0)
		tw.tween_callback(func(): brief.visible = false)
		pause_p = PanelContainer.new()
		pause_p.add_theme_stylebox_override("panel", _ps())
		_an(pause_p, Control.PRESET_CENTER, -150, -175, 150, 175)
		pause_p.visible = false
		root.add_child(pause_p)
		var pv := VBoxContainer.new()
		pause_p.add_child(pv)
		_lb(pv, "ПАУЗА", 26, Color(1, 1, 1)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var b1 := Button.new()
		b1.text = "Продолжить"
		b1.pressed.connect(func(): game.toggle_pause())
		pv.add_child(b1)
		sbtn = Button.new()
		sbtn.text = "Звук: Вкл"
		sbtn.pressed.connect(func(): game.toggle_sound())
		pv.add_child(sbtn)
		qbtn = Button.new()
		qbtn.text = "Графика: Высокая"
		qbtn.pressed.connect(func(): game.toggle_quality())
		pv.add_child(qbtn)
		var b2 := Button.new()
		b2.text = "Заново"
		b2.pressed.connect(func(): game.restart())
		pv.add_child(b2)
		var b3 := Button.new()
		b3.text = "Выход"
		b3.pressed.connect(func(): get_tree().quit())
		pv.add_child(b3)
		end_p = PanelContainer.new()
		end_p.add_theme_stylebox_override("panel", _ps())
		_an(end_p, Control.PRESET_CENTER, -230, -165, 230, 165)
		end_p.visible = false
		root.add_child(end_p)
		var ev := VBoxContainer.new()
		end_p.add_child(ev)
		end_t = _lb(ev, "", 30, Color(1, 1, 1))
		end_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		end_s = _lb(ev, "", 18, Color(0.85, 0.85, 0.85))
		end_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var rb := Button.new()
		rb.text = "Штурмовать снова"
		rb.pressed.connect(func(): game.restart())
		ev.add_child(rb)
	func _circle() -> ImageTexture:
		var i := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for x in 64:
			for y in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
				i.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) * 0.5))
		return ImageTexture.create_from_image(i)
	func _tb(t: String, l: float, tt: float, r: float, bt: float, don := false) -> Button:
		var b := Button.new()
		b.text = t
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.1, 0.12, 0.15, 0.55)
		s.set_corner_radius_all(18)
		s.border_color = Color(1, 1, 1, 0.25)
		s.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", s)
		b.add_theme_stylebox_override("hover", s)
		b.add_theme_stylebox_override("pressed", s)
		_an(b, Control.PRESET_BOTTOM_RIGHT, l, tt, r, bt)
		root.add_child(b)
		if don:
			b.visible = false
			dbtns.append(b)
		else: tbtns.append(b)
		return b
	func _touch() -> void:
		var tx := _circle()
		jb = TextureRect.new()
		jb.texture = tx
		jb.stretch_mode = TextureRect.STRETCH_SCALE
		jb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_an(jb, Control.PRESET_BOTTOM_LEFT, 30, -220, 210, -40)
		root.add_child(jb)
		jk = TextureRect.new()
		jk.texture = tx
		jk.stretch_mode = TextureRect.STRETCH_SCALE
		jk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		jk.size = Vector2(70, 70)
		jk.position = Vector2(55, 55)
		jb.add_child(jk)
		var f := _tb("ОГОНЬ", -170, -190, -40, -60)
		f.button_down.connect(func(): game.touch_fire = true)
		f.button_up.connect(func(): game.touch_fire = false)
		var a := _tb("ПРИЦЕЛ", -290, -150, -200, -60)
		a.pressed.connect(func():
			game.touch_aim = not game.touch_aim
			a.modulate = Color(0.6, 1, 0.7) if game.touch_aim else Color(1, 1, 1))
		var rl := _tb("ПЕР", -170, -300, -90, -220)
		rl.pressed.connect(func(): if is_instance_valid(game.player): game.player.reload())
		var jp := _tb("ПРЫЖ", -80, -300, -10, -230)
		jp.pressed.connect(func(): game.touch_jump = true)
		var cc := _tb("ПРИС", -290, -260, -210, -180)
		cc.pressed.connect(func():
			game.touch_crouch = not game.touch_crouch
			cc.modulate = Color(0.6, 1, 0.7) if game.touch_crouch else Color(1, 1, 1))
		var gr := _tb("ГРАН", -400, -150, -320, -70)
		gr.pressed.connect(func(): if is_instance_valid(game.player): game.player.throw_nade())
		var dr := _tb("ДРОН", -400, -260, -320, -180)
		dr.pressed.connect(func(): game.toggle_drone())
		var q := _tb("Q", -510, -150, -440, -80)
		q.pressed.connect(func(): if is_instance_valid(game.player): game.player.order_squad())
		var fo := _tb("F", -510, -240, -440, -170)
		fo.pressed.connect(func(): if is_instance_valid(game.player): game.player.follow_me())
		var up := _tb("▲", -280, -410, -200, -330, true)
		up.button_down.connect(func(): game.touch_up = true)
		up.button_up.connect(func(): game.touch_up = false)
		var dn := _tb("▼", -170, -410, -90, -330, true)
		dn.button_down.connect(func(): game.touch_down = true)
		dn.button_up.connect(func(): game.touch_down = false)
		var ex := _tb("ВЫХОД", -400, -410, -320, -330, true)
		ex.pressed.connect(func(): game.toggle_drone())
		var pa := Button.new()
		pa.text = "II"
		pa.focus_mode = Control.FOCUS_NONE
		_an(pa, Control.PRESET_TOP_RIGHT, -70, 10, -10, 60)
		pa.pressed.connect(func(): game.toggle_pause())
		root.add_child(pa)
	func _input(e: InputEvent) -> void:
		if not game.mobile: return
		if e is InputEventScreenTouch:
			var sz := get_viewport().get_visible_rect().size
			if e.pressed:
				if ji == -1 and jb.get_global_rect().grow(30).has_point(e.position):
					ji = e.index
					_joy(e.position)
				elif li == -1 and e.position.x > sz.x * 0.42 and e.position.y < sz.y * 0.7:
					li = e.index
			else:
				if e.index == ji:
					ji = -1
					game.touch_move = Vector2.ZERO
					jk.position = Vector2(55, 55)
				if e.index == li: li = -1
		elif e is InputEventScreenDrag:
			if e.index == ji: _joy(e.position)
			elif e.index == li: game.touch_look += e.relative
	func _joy(p: Vector2) -> void:
		var v := (p - jb.get_global_rect().get_center()) / 80.0
		if v.length() > 1.0: v = v.normalized()
		game.touch_move = v
		jk.position = Vector2(55, 55) + v * 65.0
	func _process(d: float) -> void:
		flash = move_toward(flash, 0.0, d * 2.0)
		var low := 0.0
		if hpc >= 0 and hpc < 35: low = (1.0 - hpc / 35.0) * 0.45 * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.004))
		vm.set_shader_parameter("strength", clampf(flash + low, 0.0, 1.0))
		ft += d
		if ft > 0.5:
			ft = 0.0
			fps.text = "%d FPS" % Engine.get_frames_per_second()
	func crosshair(g: float, show: bool) -> void:
		cross.visible = show
		if not show: return
		cr[0].position = Vector2(-1, -g - 10)
		cr[0].size = Vector2(2, 10)
		cr[1].position = Vector2(-1, g)
		cr[1].size = Vector2(2, 10)
		cr[2].position = Vector2(-g - 10, -1)
		cr[2].size = Vector2(10, 2)
		cr[3].position = Vector2(g, -1)
		cr[3].size = Vector2(10, 2)
	func hitmark(head: bool) -> void:
		hm.modulate = Color(1, 0.3, 0.2) if head else Color(1, 1, 1)
		hm.modulate.a = 1.0
		if htw and htw.is_valid(): htw.kill()
		htw = create_tween()
		htw.tween_property(hm, "modulate:a", 0.0, 0.25)
	func damage() -> void:
		flash = 0.85
	func set_health(v: float) -> void:
		var i := int(v)
		if i == hpc: return
		hpc = i
		hpbar.value = i
		hplab.text = str(i)
		var c := Color(0.5, 1, 0.5) if i > 60 else (Color(1, 0.85, 0.3) if i > 30 else Color(1, 0.35, 0.3))
		hplab.add_theme_color_override("font_color", c)
		(hpbar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = c
	func set_ammo(m: int, r: int) -> void:
		ammo.text = "%d / %d" % [m, r]
		ammo.add_theme_color_override("font_color", Color(1, 0.4, 0.3) if m <= 5 else Color(0.95, 0.95, 0.9))
	func set_nades(n: int) -> void:
		nades.text = "Гранаты: %d" % n
	func set_drones(n: int) -> void:
		drlab.text = "FPV: %d" % n
	func set_squad(a: int, t: int) -> void:
		squad.text = "Отряд: %d/%d" % [a, t]
	func set_enemies(n: int) -> void:
		enemy.text = "Гарнизон: %d" % n
	func objective(t: String, p: float, s: String) -> void:
		ot.text = "Задача: «%s»" % t
		ob.value = p * 100.0
		os.text = s
	func drone_batt(v: float) -> void:
		db.value = clampf(v, 0.0, 1.0) * 100.0
	func drone_mode(on: bool) -> void:
		dp.visible = on
		cross.visible = not on
		for b in tbtns: b.visible = not on
		for b in dbtns: b.visible = on
		if on:
			for b in tbtns:
				if b.text == "ОГОНЬ" or b.text == "ДРОН": b.visible = true
	func msg(t: String, c := Color(1, 1, 1)) -> void:
		ml.text = t
		ml.modulate = c
		ml.modulate.a = 1.0
		if mtw and mtw.is_valid(): mtw.kill()
		mtw = create_tween()
		mtw.tween_interval(2.2)
		mtw.tween_property(ml, "modulate:a", 0.0, 0.8)
	func kill_feed(t: String, c: Color) -> void:
		var l := _lb(feed, t, 15, c)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if feed.get_child_count() > 6: feed.get_child(0).queue_free()
		var tw := create_tween()
		tw.tween_interval(3.0)
		tw.tween_property(l, "modulate:a", 0.0, 1.0)
		tw.tween_callback(l.queue_free)
	func show_pause(v: bool) -> void:
		pause_p.visible = v
		cross.visible = not v
	func set_quality(h: bool) -> void:
		qbtn.text = "Графика: Высокая" if h else "Графика: Быстрая"
	func set_sound(on: bool) -> void:
		sbtn.text = "Звук: Вкл" if on else "Звук: Выкл"
	func end_screen(win: bool, s: Dictionary) -> void:
		cross.visible = false
		end_p.visible = true
		end_t.text = "АЭРОДРОМ ПОД КОНТРОЛЕМ" if win else "ШТУРМ ЗАХЛЕБНУЛСЯ"
		end_t.add_theme_color_override("font_color", Color(0.4, 1, 0.5) if win else Color(1, 0.35, 0.3))
		end_s.text = "Время: %02d:%02d\nЛиквидировано: %d\nТочность: %d%%\nОтряд выжил: %d/7" % [s.m, s.s, s.k, s.a, s.q]

# ============================== КОРЕНЬ ==============================
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mobile = DisplayServer.is_touchscreen_available() or OS.has_feature("android") or OS.has_feature("ios")
	_input_map()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if mobile else Input.MOUSE_MODE_CAPTURED
	RenderingServer.directional_shadow_atlas_set_size(1024 if mobile else 2048, true)
	var vp := get_viewport()
	vp.use_taa = not mobile
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	if mobile: vp.scaling_3d_scale = 0.7
	sfx = Sfx.new()
	add_child(sfx)
	fx = Fx.new()
	fx.game = self
	add_child(fx)
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	_world()
	level = Level.new()
	level.game = self
	add_child(level)
	hud.msg("Подготовка зоны...", Color(0.8, 0.8, 0.8))
	await level.bake()
	elapsed = 0.0
	player = Player.new()
	player.game = self
	player.position = level.start
	add_child(player)
	var roles := ["СТРЕЛОК", "СТРЕЛОК", "ШТУРМОВИК", "СТРЕЛОК", "ПУЛЕМЁТ", "МАРКСМАН", "ОПЕРАТОР"]
	for i in 7:
		var s := Soldier.new()
		s.game = self
		s.team = 0
		s.squad = allies
		s.hostiles = enemies
		s.idx = i
		s.role = roles[i]
		s.hp = 120.0
		s.acc = 0.03
		s.nades = 1 if i == 2 else 0
		if i == 4:
			s.dmg = 9.0
			s.acc = 0.045
			s.mag_size = 60
			s.burst_n = 5
			s.speed = 4.0
		elif i == 5:
			s.dmg = 20.0
			s.acc = 0.016
			s.mag_size = 20
			s.burst_n = 1
			s.speed = 4.2
		s.position = level.start + Vector3((i - 3) * 1.5, 0, 3.0 + absf(i - 3) * 0.7)
		allies.append(s)
		add_child(s)
		s.tag("СОКОЛ-%d • %s" % [i + 1, roles[i]])
		if i == 6:
			player.drones = 3
			hud.set_drones(3)
	var hl := allies.duplicate()
	hl.append(player)
	for p in level.posts:
		_enemy(p, hl)
	for i in level.objs.size():
		var d: Dictionary = level.objs[i]
		var o := Objective.new()
		o.game = self
		o.idx = i
		o.title = d.t
		o.radius = d.r
		o.position = d.p
		objectives.append(o)
		add_child(o)
	objectives[0].activate()
	hud.set_squad(7, 7)
	hud.set_enemies(enemies.size())
	var w := AudioStreamPlayer.new()
	w.stream = sfx.wind
	w.volume_db = -26.0
	w.autoplay = true
	w.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(w)

func _world() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.14, 0.24, 0.44)
	sm.sky_horizon_color = Color(0.92, 0.55, 0.3)
	sm.ground_horizon_color = Color(0.5, 0.4, 0.35)
	sm.ground_bottom_color = Color(0.2, 0.2, 0.22)
	var sky := Sky.new()
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = not mobile
	env.ssao_intensity = 1.3
	env.glow_enabled = not mobile
	env.glow_intensity = 0.55
	env.glow_bloom = 0.06
	env.volumetric_fog_enabled = not mobile
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.7)
	env.fog_enabled = true
	env.fog_light_color = Color(0.6, 0.55, 0.5)
	env.fog_density = 0.002 if mobile else 0.0035
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.12
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-14, 115, 0)
	sun.light_color = Color(1.0, 0.75, 0.55)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0 if mobile else 120.0
	add_child(sun)

func barrel(p: Vector3) -> void:
	var b := Barrel.new()
	b.game = self
	b.position = p
	level.add_child(b)

func nade(p: Vector3, v: Vector3, who: Node) -> void:
	var g := Nade.new()
	g.game = self
	g.owner_node = who
	g.position = p
	add_child(g)
	g.linear_velocity = v
	g.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))

func _enemy(p: Vector3, hl: Array) -> void:
	var e := Soldier.new()
	e.game = self
	e.team = 1
	e.squad = enemies
	e.hostiles = hl
	e.idx = enemies.size()
	e.position = p
	e.rotation.y = PI
	enemies.append(e)
	add_child(e)

func toggle_drone() -> void:
	if ended or not is_instance_valid(player) or player.dead: return
	if piloting:
		piloting = false
		if is_instance_valid(active_drone): active_drone.piloted = false
		player.cam.make_current()
		hud.drone_mode(false)
	elif is_instance_valid(active_drone):
		active_drone.piloted = true
		piloting = true
		active_drone.cam.make_current()
		hud.drone_mode(true)
	elif player.drones > 0:
		player.drones -= 1
		hud.set_drones(player.drones)
		var d := Drone.new()
		d.game = self
		d.position = player.global_position + Vector3.UP * 2.3 - player.global_transform.basis.z * 1.2
		d.yaw = player.rotation.y
		add_child(d)
		active_drone = d
		d.piloted = true
		piloting = true
		d.cam.make_current()
		hud.drone_mode(true)
		hud.msg("FPV в воздухе", Color(0.6, 0.9, 1))
	else:
		hud.msg("FPV-дроны закончились", Color(1, 0.5, 0.4))

func drone_gone(d) -> void:
	if active_drone == d:
		active_drone = null
		piloting = false
		if is_instance_valid(player): player.cam.make_current()
		hud.drone_mode(false)
		hud.msg("Дрон потерян", Color(1, 0.5, 0.4))

func alive(a: Array) -> int:
	var n := 0
	for s in a:
		if is_instance_valid(s) and not s.dead: n += 1
	return n

func noise(p: Vector3, r: float) -> void:
	for e in enemies:
		if is_instance_valid(e) and not e.dead:
			var d = e.global_position.distance_to(p)
			if d < r:
				if not e.has_last:
					e.has_last = true
					e.last = p
				e.sup = minf(1.5, e.sup + 0.12)
	for a in allies:
		if is_instance_valid(a) and not a.dead and a.global_position.distance_to(p) < r * 0.6:
			a.sup = minf(1.5, a.sup + 0.08)

func danger(p: Vector3, r: float) -> void:
	for s in enemies + allies:
		if is_instance_valid(s) and not s.dead and s.global_position.distance_to(p) < r:
			s.danger = p
			s.danger_t = 1.7

func callout(i: int, role: String) -> void:
	if callout_t > 0.0: return
	callout_t = 4.0
	hud.msg("СОКОЛ-%d (%s): контакт!" % [i + 1, role], Color(0.6, 0.9, 1))

func captured(i: int) -> void:
	if ended: return
	player.grenades += 1
	player.drones += 1
	hud.set_nades(player.grenades)
	hud.set_drones(player.drones)
	if i + 1 < objectives.size():
		objectives[i + 1].activate()
		hud.msg("Точка взята! +граната, +FPV. Контратака с севера!", Color(0.5, 1, 0.6))
		if alive(enemies) < 24:
			var hl := allies.duplicate()
			hl.append(player)
			for k in 6:
				var p: Vector3 = level.reinf[k % 3] + Vector3(randf_range(-3, 3), 0, randf_range(-2, 2))
				_enemy(p, hl)
				var e = enemies.back()
				e.has_last = true
				e.last = player.global_position
			hud.set_enemies(alive(enemies))
	else:
		end(true)

func end(win: bool) -> void:
	if ended: return
	ended = true
	piloting = false
	if is_instance_valid(player): player.cam.make_current()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.end_screen(win, {"m": int(elapsed / 60.0), "s": int(elapsed) % 60,
		"k": player.kills + squad_kills, "a": int(player.hits / maxf(player.shots, 1.0) * 100.0), "q": alive(allies)})

func _process(d: float) -> void:
	if ended or get_tree().paused: return
	elapsed += d
	callout_t = maxf(0.0, callout_t - d)
	rumble_t -= d
	if rumble_t <= 0.0:
		rumble_t = randf_range(8.0, 20.0)
		if is_instance_valid(player):
			var f = player.global_position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * 250.0
			fx.play3d(sfx.shot_far, f + Vector3.UP * 5.0, randf_range(0.4, 0.6), 60.0, 800.0)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("pause") and not ended: toggle_pause()
	if e.is_action_pressed("mute"): toggle_sound()
	if e.is_action_pressed("drone"): toggle_drone()
	if piloting and is_instance_valid(active_drone) and e is InputEventMouseMotion: active_drone.look(e.relative)
	if e is InputEventMouseButton and e.pressed and not mobile and not get_tree().paused and not ended:
		if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	hud.show_pause(p)
	if not mobile: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if p else Input.MOUSE_MODE_CAPTURED

func toggle_sound() -> void:
	sound_on = not sound_on
	AudioServer.set_bus_mute(0, not sound_on)
	hud.set_sound(sound_on)

func toggle_quality() -> void:
	quality_high = not quality_high
	env.volumetric_fog_enabled = quality_high and not mobile
	env.ssao_enabled = quality_high and not mobile
	env.glow_enabled = quality_high and not mobile
	var vp := get_viewport()
	vp.scaling_3d_scale = (1.0 if quality_high else 0.7) if not mobile else (0.85 if quality_high else 0.6)
	vp.use_taa = quality_high and not mobile
	hud.set_quality(quality_high)

func restart() -> void:
	get_tree().paused = false
	AudioServer.set_bus_mute(0, false)
	get_tree().reload_current_scene()

func _input_map() -> void:
	var k := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "crouch": [KEY_CTRL],
		"reload": [KEY_R], "grenade": [KEY_G], "command": [KEY_Q],
		"follow": [KEY_F], "pause": [KEY_ESCAPE], "mute": [KEY_M], "drone": [KEY_V]}
	for a in k:
		if not InputMap.has_action(a): InputMap.add_action(a)
		for kk in k[a]:
			var e := InputEventKey.new()
			e.physical_keycode = kk
			InputMap.action_add_event(a, e)
	var m := {"fire": MOUSE_BUTTON_LEFT, "aim": MOUSE_BUTTON_RIGHT}
	for a in m:
		if not InputMap.has_action(a): InputMap.add_action(a)
		var e := InputEventMouseButton.new()
		e.button_index = m[a]
		InputMap.action_add_event(a, e)
