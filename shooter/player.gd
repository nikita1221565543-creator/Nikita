extends CharacterBody3D

const GRAVITY := 13.0
const TEAM_BLUE := 0

var main: Node3D
var health := 100
var alive := true
var look_yaw := 0.0
var look_pitch := 0.0
var cam: Camera3D
var rig: Node3D
var gun_model: Node3D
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
var recoil := Vector3.ZERO
var sway := Vector2.ZERO
var bob_t := 0.0
var cam_shake := 0.0
var regen_t := 0.0
var footstep_t := 0.0
var death_timer := 0.0
var lens: ColorRect
var hitmarker_t := 0.0
var spawn_protect := 0.0
var last_fire_pos := Vector3.ZERO
var last_fire_t := 0.0

const WEAPONS := [
	{"id": "mg", "name": "АВТОМАТ", "model": "machinegun", "dmg": 16, "rate": 0.095, "spread": 0.02, "mag": 30, "reserve_max": 150, "range": 90.0, "auto": true, "sound": "mg_shot", "ads_fov": 58.0, "kick": 0.035, "scale": 0.42},
	{"id": "sg", "name": "ДРОБОВИК", "model": "shotgunShort", "dmg": 10, "pellets": 7, "rate": 0.9, "spread": 0.055, "mag": 6, "reserve_max": 40, "range": 34.0, "auto": false, "sound": "shotgun_shot", "ads_fov": 65.0, "kick": 0.09, "scale": 0.5},
	{"id": "sn", "name": "СНАЙПЕРКА", "model": "sniper", "dmg": 90, "rate": 1.5, "spread": 0.004, "mag": 5, "reserve_max": 25, "range": 140.0, "auto": false, "sound": "sniper_shot", "ads_fov": 24.0, "kick": 0.12, "scale": 0.45},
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
	global_position = main.map_root.pick_spawn(TEAM_BLUE)
	cam = Camera3D.new()
	cam.fov = 95.0
	cam.near = 0.05
	add_child(cam)
	cam.position = Vector3(0, 1.62, 0)
	cam.current = true
	rig = Node3D.new()
	cam.add_child(rig)
	rig.position = Vector3(0.26, -0.25, -0.52)
	_build_weapon()
	_build_lens()
	Sfx.play("respawn", -8.0)

func _build_weapon() -> void:
	if gun_model != null:
		gun_model.queue_free()
	var w: Dictionary = WEAPONS[weapon_idx]
	ammo = w["mag"]
	reserve = w["reserve_max"]
	var ps: PackedScene = load("res://models/weapons/%s.glb" % w["model"])
	var holder := Node3D.new()
	gun_model = holder
	rig.add_child(holder)
	var gm: Node3D = ps.instantiate()
	gm.scale = Vector3.ONE * w["scale"]
	gm.rotation_degrees = Vector3(-90, 0, 0)
	holder.add_child(gm)
	muzzle = Node3D.new()
	holder.add_child(muzzle)
	muzzle.position = Vector3(0, 0.1, -0.75)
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
	_look(delta)
	_move(delta)
	_weapon_rig(delta)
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
	cam.position.y = lerp(cam.position.y, 1.05 if crouching else 1.62, minf(1.0, 10.0 * delta))

func _weapon_rig(delta: float) -> void:
	sway = sway.lerp(-look_delta * 40.0, minf(1.0, 8.0 * delta))
	sway = sway.lerp(Vector2.ZERO, minf(1.0, 5.0 * delta))
	var hv := Vector2(velocity.x, velocity.z).length()
	bob_t += delta * (2.0 + hv * 1.4)
	var bob := Vector3(sin(bob_t * 2.0) * 0.006 * minf(hv, 6.0), absf(sin(bob_t * 4.0)) * 0.005 * minf(hv, 6.0), 0)
	recoil = recoil.lerp(Vector3.ZERO, minf(1.0, 10.0 * delta))
	var w: Dictionary = WEAPONS[weapon_idx]
	var base_pos := Vector3(0.26, -0.25, -0.52)
	var ads_pos := Vector3(0.0, -0.185, -0.38)
	var target_pos := (ads_pos if ads else base_pos) + Vector3(sway.x * 0.002, sway.y * 0.002, 0) + bob - Vector3(0, 0, recoil.z * 0.35)
	rig.position = rig.position.lerp(target_pos, minf(1.0, 12.0 * delta))
	var target_rot := Vector3(recoil.x, sway.x * 0.0004, sway.y * 0.0004)
	rig.rotation = rig.rotation.lerp(target_rot, minf(1.0, 10.0 * delta))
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
	recoil += Vector3(w["kick"], 0, w["kick"] * 2.0)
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
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * max_range, 1 | 2)
	q.exclude = [get_rid()]
	var hit = space.intersect_ray(q)
	var end := from + dir * max_range
	if not hit.is_empty():
		end = hit["position"]
		var col: Node = hit["collider"]
		if col != self and col.has_method("take_damage") and col.get("team") != null:
			if col.get("team") != TEAM_BLUE:
				var d := dmg
				var dist := from.distance_to(end)
				if WEAPONS[weapon_idx]["id"] == "sg":
					d *= clampf(1.0 - dist / 36.0, 0.25, 1.0)
				var headshot: bool = (end.y - col.global_position.y) > 1.5
				if headshot:
					d *= 2.0
				col.take_damage(d, dir, from)
				if main.hud != null:
					main.hud.show_hitmarker(headshot)
				main.fx.blood(end)
			else:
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
		Sfx.play("death", -2.0)
		if main.hud != null:
			main.hud.show_death()

func revive_visual() -> void:
	alive = true
	look_pitch = 0.0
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
