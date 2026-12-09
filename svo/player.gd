extends CharacterBody3D

const GRAVITY := 13.0
const TEAM_RU := 0

var main: Node3D
var health := 100
var alive := true
var look_yaw := 0.0
var look_pitch := 0.0
var cam: Camera3D
var body_model: Node3D
var body_anim: AnimationPlayer
var body_skel: Skeleton3D
var body_mount: BoneAttachment3D
var body_gun: Node3D
var muzzle := Node3D.new()
var flash_light: OmniLight3D
var move_vec := Vector2.ZERO
var look_delta := Vector2.ZERO
var firing := false
var ads := false
var crouching := false
var weapon_idx := 0
var fire_cd := 0.0
var ammo := 30
var reserve := 120
var reload_t := 0.0
var cam_shake := 0.0
var regen_t := 0.0
var footstep_t := 0.0
var death_timer := 0.0
var lens: ColorRect
var hitmarker_t := 0.0
var spawn_protect := 0.0
var last_fire_pos := Vector3.ZERO
var last_fire_t := 0.0
var piloting := false
var riding := false
var grenades := 4
var gren_cd := 0.0

const WEAPONS := [
	{"id": "mg", "name": "АВТОМАТ", "model": "machinegun", "dmg": 16, "rate": 0.095, "spread": 0.02, "mag": 30, "reserve_max": 150, "range": 90.0, "auto": true, "sound": "mg_shot", "ads_fov": 58.0, "kick": 0.035, "scale": 0.5},
	{"id": "sg", "name": "ДРОБОВИК", "model": "shotgunShort", "dmg": 10, "pellets": 7, "rate": 0.9, "spread": 0.055, "mag": 6, "reserve_max": 40, "range": 34.0, "auto": false, "sound": "shotgun_shot", "ads_fov": 65.0, "kick": 0.09, "scale": 0.46},
	{"id": "sn", "name": "СНАЙПЕРКА", "model": "sniper", "dmg": 90, "rate": 1.5, "spread": 0.004, "mag": 5, "reserve_max": 25, "range": 140.0, "auto": false, "sound": "sniper_shot", "ads_fov": 24.0, "kick": 0.12, "scale": 0.42},
]

func setup() -> void:
	collision_layer = 2
	collision_mask = 1 | 2
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.35
	sh.height = 1.75
	cs.shape = sh
	cs.position = Vector3(0, 0.875, 0)
	add_child(cs)
	collision_mask = 1 | 2 | 4
	global_position = main.map_root.pick_spawn(TEAM_RU)
	cam = Camera3D.new()
	cam.fov = 95.0
	cam.near = 0.05
	add_child(cam)
	cam.position = Vector3(0, 1.6, -0.15)
	cam.current = true
	_build_body()
	_build_weapon()
	_build_lens()
	Sfx.play("respawn", -8.0)

func _build_body() -> void:
	var ps: PackedScene = load("res://models/characters/soldier.glb")
	body_model = ps.instantiate()
	add_child(body_model)
	body_anim = _find_anim_player(body_model)
	if body_anim != null:
		for a in ["Idle", "Walk", "Run"]:
			if body_anim.has_animation(a):
				body_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		if body_anim.has_animation("Idle"):
			body_anim.play("Idle")
	body_skel = _find_skeleton(body_model)
	if body_skel != null:
		_build_gear(body_skel)

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for ch in node.get_children():
		var r := _find_anim_player(ch)
		if r != null:
			return r
	return null

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for ch in node.get_children():
		var r := _find_skeleton(ch)
		if r != null:
			return r
	return null

func _build_gear(skel: Skeleton3D) -> void:
	var head_idx := skel.find_bone("mixamorig_Head")
	if head_idx >= 0:
		var hb := BoneAttachment3D.new()
		hb.bone_name = skel.get_bone_name(head_idx)
		skel.add_child(hb)
		var helmet := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.135
		hm.height = 0.17
		helmet.mesh = hm
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(0.13, 0.14, 0.11)
		hmat.roughness = 0.75
		helmet.material_override = hmat
		helmet.scale = Vector3(100.0, 72.0, 110.0)
		helmet.position = Vector3(0, 7.0, 0.0)
		hb.add_child(helmet)
		var stripe := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.16, 0.03, 0.24)
		stripe.mesh = sm
		var stmat := StandardMaterial3D.new()
		stmat.albedo_color = Color(0.93, 0.93, 0.9)
		stmat.roughness = 0.6
		stripe.material_override = stmat
		stripe.position = Vector3(0, 11.5, 0.0)
		hb.add_child(stripe)
	var chest_idx := skel.find_bone("mixamorig_Spine2")
	if chest_idx >= 0:
		var cb := BoneAttachment3D.new()
		cb.bone_name = skel.get_bone_name(chest_idx)
		skel.add_child(cb)
		var vest := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.36, 0.42, 0.22)
		vest.mesh = vm
		var vmat := StandardMaterial3D.new()
		vmat.albedo_color = Color(0.12, 0.13, 0.11)
		vmat.roughness = 0.85
		vest.material_override = vmat
		vest.scale = Vector3(100, 100, 100)
		vest.position = Vector3(0, 3.0, 5.0)
		cb.add_child(vest)
		var pack := MeshInstance3D.new()
		pack.mesh = vm
		pack.material_override = vmat
		pack.scale = Vector3(90.0, 100.0, 80.0)
		pack.position = Vector3(0, -2.0, -16.0)
		cb.add_child(pack)
	for arm_bone in ["mixamorig_LeftArm", "mixamorig_RightArm"]:
		var arm_idx := skel.find_bone(arm_bone)
		if arm_idx < 0:
			continue
		var ab := BoneAttachment3D.new()
		ab.bone_name = skel.get_bone_name(arm_idx)
		skel.add_child(ab)
		var band := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.15, 0.1, 0.15)
		band.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.93, 0.93, 0.9)
		bmat.roughness = 0.7
		band.material_override = bmat
		band.scale = Vector3(100, 100, 100)
		band.position = Vector3(0, -3.0, 0.0)
		ab.add_child(band)

func _build_weapon() -> void:
	if body_mount != null:
		body_mount.queue_free()
		body_mount = null
	body_gun = null
	var w: Dictionary = WEAPONS[weapon_idx]
	ammo = w["mag"]
	reserve = w["reserve_max"]
	if body_skel == null:
		return
	var hand_idx := body_skel.find_bone("mixamorig_RightHand")
	if hand_idx < 0:
		return
	body_mount = BoneAttachment3D.new()
	body_mount.bone_name = body_skel.get_bone_name(hand_idx)
	body_skel.add_child(body_mount)
	body_gun = Node3D.new()
	body_mount.add_child(body_gun)
	var rest: Transform3D = body_skel.get_bone_global_rest(hand_idx)
	var brot := Basis(rest.basis.get_rotation_quaternion())
	var inv := brot.inverse()
	var fwd_b: Vector3 = inv * Vector3(0, 1, 0)
	var up_b: Vector3 = inv * Vector3(0, 0, 1)
	var right_b := up_b.cross(fwd_b).normalized()
	up_b = fwd_b.cross(right_b).normalized()
	fwd_b = fwd_b.normalized()
	body_gun.transform = Transform3D(Basis(right_b, up_b, fwd_b), Vector3.ZERO)
	var chain_scale := 1.0
	var n: Node = body_skel
	while n != null and n != self:
		if n is Node3D:
			chain_scale *= (n as Node3D).transform.basis.get_scale().x
		n = n.get_parent()
	if chain_scale <= 0.0001:
		chain_scale = 0.01
	var ps: PackedScene = load("res://models/weapons/%s.glb" % w["model"])
	var gm: Node3D = ps.instantiate()
	gm.scale = Vector3.ONE * (w["scale"] / chain_scale)
	gm.position = Vector3(0, 0, 12.0)
	body_gun.add_child(gm)
	muzzle = Node3D.new()
	body_gun.add_child(muzzle)
	muzzle.position = Vector3(0, 0, 30.0)
	reload_t = 0.0
	if main.hud != null:
		main.hud.update_ammo(ammo, reserve)

func _build_lens() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	lens = ColorRect.new()
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float distortion = 0.11;
uniform float vignette_strength = 0.42;
uniform float aberration = 0.0035;
uniform float grain_strength = 0.045;
uniform float zoom_center = 1.0;
uniform float saturation = 1.16;
uniform float contrast = 1.08;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c);
	float rd = r * (1.0 + distortion * r * r / zoom_center);
	vec2 duv = 0.5 + c * (rd / max(r, 0.0001));
	float ab = aberration * r * r;
	float rr = texture(screen_tex, mix(uv, duv, 1.0) + normalize(c + vec2(0.0001)) * ab).r;
	float gg = texture(screen_tex, mix(uv, duv, 1.0)).g;
	float bb = texture(screen_tex, mix(uv, duv, 1.0) - normalize(c + vec2(0.0001)) * ab).b;
	vec3 col = vec3(rr, gg, bb);
	col = (col - 0.5) * contrast + 0.5;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);
	col += vec3(-0.006, 0.002, 0.012) * (1.0 - smoothstep(0.0, 0.6, luma));
	col += vec3(0.03, 0.018, -0.012) * smoothstep(0.55, 1.0, luma);
	float vig = 1.0 - vignette_strength * smoothstep(0.35, 0.95, r);
	col *= vig;
	float g = (hash(uv * vec2(1920.0, 1080.0) + vec2(TIME * 61.7, TIME * 12.9)) - 0.5) * grain_strength;
	col += vec3(g);
	float edge = smoothstep(0.92, 1.0, r);
	col = mix(col, vec3(0.02, 0.02, 0.02), edge * 0.7);
	COLOR = vec4(col, 1.0);
}
"""
	lens.material = ShaderMaterial.new()
	lens.material.shader = sh
	lens.material.set_shader_parameter("distortion", 0.11)
	lens.material.set_shader_parameter("vignette_strength", 0.42)
	lens.material.set_shader_parameter("aberration", 0.0035)
	lens.material.set_shader_parameter("grain_strength", 0.045)
	lens.material.set_shader_parameter("zoom_center", 1.0)
	lens.material.set_shader_parameter("saturation", 1.16)
	lens.material.set_shader_parameter("contrast", 1.08)
	layer.add_child(lens)

func _physics_process(delta: float) -> void:
	if not alive:
		death_timer -= delta
		if main.hud != null:
			main.hud.update_death(ceilf(maxf(death_timer, 0.0)))
		return
	regen_t -= delta
	if spawn_protect > 0.0:
		spawn_protect -= delta
	if last_fire_t > 0.0:
		last_fire_t -= delta
	if regen_t <= 0.0 and health < 100:
		health = minf(100.0, health + 9.0 * delta)
	fire_cd -= delta
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0:
			var need: int = WEAPONS[weapon_idx]["mag"] - ammo
			var take: int = mini(need, reserve)
			ammo += take
			reserve -= take
			if main.hud != null:
				main.hud.update_ammo(ammo, reserve)
	if gren_cd > 0.0:
		gren_cd -= delta
	if piloting or riding:
		velocity = Vector3.ZERO
		move_and_slide()
		return
	_look(delta)
	_move(delta)
	_animate_body(delta)
	if firing:
		_try_fire()
	_update_lens()
	if cam_shake > 0.0:
		cam_shake = maxf(0.0, cam_shake - delta * 3.0)
		cam.h_offset = randf_range(-1, 1) * cam_shake * 0.05
		cam.v_offset = randf_range(-1, 1) * cam_shake * 0.05
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0
	if main.hud != null:
		main.hud.update_health(health)
		main.hud.update_protect(spawn_protect)

func try_throw_grenade() -> void:
	if not alive or riding or piloting or gren_cd > 0.0 or grenades <= 0:
		return
	grenades -= 1
	gren_cd = 1.2
	var from := cam.global_position - cam.global_transform.basis.z * 0.4
	var vel: Vector3 = -cam.global_transform.basis.z * 11.0 + Vector3(0, 3.5, 0)
	main.spawn_grenade(from, vel)
	Sfx.play("click", -10.0, 0.7)

func last_heard_shot(from_pos: Vector3) -> void:
	last_fire_pos = from_pos
	last_fire_t = 4.0

func _look(delta: float) -> void:
	var sens: float = 0.0042 * main.settings["sensitivity"]
	look_yaw -= look_delta.x * sens
	look_pitch -= look_delta.y * sens
	look_pitch = clampf(look_pitch, -1.4, 1.4)
	look_delta = Vector2.ZERO
	rotation.y = look_yaw
	cam.rotation.x = look_pitch

func _move(delta: float) -> void:
	var wish := (transform.basis * Vector3(move_vec.x, 0, move_vec.y))
	var sprinting := move_vec.y < -0.7 and not ads and not crouching
	var speed := 2.3 if crouching else (6.6 if sprinting else 4.6)
	if ads:
		speed *= 0.55
	wish = wish * speed
	velocity.x = move_toward(velocity.x, wish.x, 14.0 * delta)
	velocity.z = move_toward(velocity.z, wish.z, 14.0 * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	var hv := Vector2(velocity.x, velocity.z).length()
	if hv > 1.0 and is_on_floor():
		footstep_t -= hv * delta
		if footstep_t <= 0.0:
			footstep_t = 2.6
			Sfx.play("footstep", -16.0, randf_range(0.9, 1.1))
	cam.position.y = lerp(cam.position.y, 1.05 if crouching else 1.6, minf(1.0, 10.0 * delta))

func _animate_body(delta: float) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	var next := "Idle"
	if hv > 4.4:
		next = "Run"
	elif hv > 0.6:
		next = "Walk"
	if body_anim != null:
		if body_anim.current_animation != next and body_anim.has_animation(next):
			body_anim.play(next, 0.22)
		body_anim.speed_scale = clampf(hv / 4.2, 0.75, 1.5) if next != "Idle" else 1.0
	if body_model != null:
		var sy := 0.62 if crouching else 1.0
		body_model.scale.y = lerpf(body_model.scale.y, sy, minf(1.0, 10.0 * delta))
	var w: Dictionary = WEAPONS[weapon_idx]
	var target_fov: float = w["ads_fov"] if ads else 95.0
	cam.fov = lerp(cam.fov, target_fov, minf(1.0, 9.0 * delta))

func _try_fire() -> void:
	var w: Dictionary = WEAPONS[weapon_idx]
	if fire_cd > 0.0 or reload_t > 0.0:
		return
	if spawn_protect > 0.0:
		spawn_protect = 0.0
	if ammo <= 0:
		Sfx.play("click", -8.0)
		fire_cd = 0.35
		if reserve > 0:
			start_reload()
		return
	
	if not w["auto"]:
		firing = false
	fire_cd = w["rate"]
	ammo -= 1
	if main.hud != null:
		main.hud.update_ammo(ammo, reserve)
	Sfx.play(w["sound"], -3.0, randf_range(0.92, 1.08))
	look_pitch += w["kick"] * 0.55
	cam_shake = maxf(cam_shake, w["kick"] * 6.0)
	var from := cam.global_position
	var fwd := -cam.global_transform.basis.z
	last_fire_pos = from + fwd * 25.0
	last_fire_t = 3.0
	var muzzle_pos := muzzle.global_position if muzzle.is_inside_tree() else from
	main.fx.muzzle_flash(muzzle_pos, self)
	var pellets: int = w.get("pellets", 1)
	for i in pellets:
		var dir := fwd
		var sp: float = w["spread"] * (0.35 if ads else 1.0)
		dir = dir.rotated(Vector3.UP, randf_range(-sp, sp))
		dir = dir.rotated(cam.global_transform.basis.x, randf_range(-sp, sp))
		_hitscan(from, dir, w["dmg"], w["range"])

func _hitscan(from: Vector3, dir: Vector3, dmg: float, max_range: float) -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * max_range, 1 | 2 | 4)
	q.exclude = [get_rid()]
	var hit = space.intersect_ray(q)
	var end := from + dir * max_range
	if not hit.is_empty():
		end = hit["position"]
		var col: Node = hit["collider"]
		if col != self and not col.has_method("take_damage") and col.get_parent() != null and col.get_parent().has_method("take_damage"):
			col = col.get_parent()
		if col != self and col.has_method("take_damage") and (col.get("team") == null or col.get("team") != TEAM_RU):
			var d := dmg
			var dist := from.distance_to(end)
			if WEAPONS[weapon_idx]["id"] == "sg":
				d *= clampf(1.0 - dist / 36.0, 0.25, 1.0)
			var headshot: bool = col.get("team") != null and (end.y - col.global_position.y) > 1.5
			if headshot:
				d *= 2.0
			col.take_damage(d, dir, from)
			if main.hud != null:
				main.hud.show_hitmarker(headshot)
			if col.get("team") != null:
				main.fx.blood(end)
			else:
				main.fx.impact(end, hit["normal"])
		elif col != self and col.has_method("take_damage"):
			main.fx.blood(end)
		else:
			main.fx.impact(end, hit["normal"])
	main.fx.tracer(muzzle.global_position if muzzle.is_inside_tree() else from + dir, end)

func start_reload() -> void:
	var w: Dictionary = WEAPONS[weapon_idx]
	if reload_t > 0.0 or ammo >= w["mag"] or reserve <= 0:
		return
	reload_t = 1.9
	Sfx.play("reload", -4.0)

func cycle_weapon() -> void:
	if reload_t > 0.0:
		reload_t = 0.0
	weapon_idx = (weapon_idx + 1) % WEAPONS.size()
	_build_weapon()
	Sfx.play("click", -6.0)

func take_damage(dmg: float, from_dir: Vector3, from_pos: Vector3) -> void:
	if not alive or spawn_protect > 0.0:
		return
	health -= dmg
	regen_t = 5.0
	cam_shake = maxf(cam_shake, 0.5)
	if main.hud != null:
		main.hud.damage_flash()
	Sfx.play("hurt", -6.0, randf_range(0.9, 1.1))
	if health <= 0:
		health = 0
		alive = false
		death_timer = 3.5
		firing = false
		if body_model != null:
			body_model.visible = false
		Sfx.play("death", -2.0)
		if main.hud != null:
			main.hud.show_death()

func revive_visual() -> void:
	alive = true
	look_pitch = 0.0
	if body_model != null:
		body_model.visible = true
		body_model.scale = Vector3.ONE
	ammo = WEAPONS[weapon_idx]["mag"]
	reserve = WEAPONS[weapon_idx]["reserve_max"]
	if main.hud != null:
		main.hud.update_ammo(ammo, reserve)
		main.hud.hide_death()

func _update_lens() -> void:
	if lens == null or lens.material == null:
		return
	var mat: ShaderMaterial = lens.material
	var target_d := 0.035 if ads else 0.11
	var target_ab := 0.0012 if ads else 0.0035
	var cur_d = mat.get_shader_parameter("distortion")
	var cur_ab = mat.get_shader_parameter("aberration")
	if cur_d == null or cur_ab == null:
		return
	mat.set_shader_parameter("distortion", lerpf(cur_d, target_d, 0.1))
	mat.set_shader_parameter("aberration", lerpf(cur_ab, target_ab, 0.1))
