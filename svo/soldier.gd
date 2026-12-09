extends CharacterBody3D

const TEAM_RU := 0
const TEAM_UA := 1
const GRAVITY := 12.0

var main: Node3D
var team := TEAM_UA
var display_name := "Боец"
var skill := 0.7
var health := 100
var alive := true
var char_id := "character-male-a"
var model: Node3D
var anim: AnimationPlayer
var head_bone: BoneAttachment3D
var helmet: MeshInstance3D
var gun: Node3D
var muzzle := Vector3.ZERO
var target_point_pos: Vector3
var fire_cd := 0.0
var burst := 0
var think_cd := 0.0
var strafe_dir := 1.0
var strafe_cd := 0.0
var cover_pos := Vector3.ZERO
var has_cover := false
var crouching := false
var respawn_timer := 0.0
var target_enemy: Node3D = null
var marker: MeshInstance3D
var dmg_flash := 0.0
var spawn_protect := 0.0
var investigate_pos := Vector3.ZERO
var investigate_t := 0.0
const WEAPONS := {
	"rifle": {"model": "machinegun", "dmg": 12, "rate": 0.11, "spread": 0.028, "mag": 30, "range": 70.0, "engage": 45.0, "wscale": 0.5, "sound": "mg_shot", "burst": [3, 7]},
	"shotgun": {"model": "shotgunShort", "dmg": 10, "pellets": 6, "rate": 0.95, "spread": 0.06, "mag": 6, "range": 30.0, "engage": 24.0, "wscale": 0.46, "sound": "shotgun_shot", "burst": [1, 1]},
	"sniper": {"model": "sniper", "dmg": 55, "rate": 1.6, "spread": 0.006, "mag": 5, "range": 110.0, "engage": 80.0, "wscale": 0.42, "sound": "sniper_shot", "burst": [1, 1]},
}
var weapon_id := "rifle"
var ammo := 30
var reload_t := 0.0

func setup(id: String, rng: RandomNumberGenerator) -> void:
	char_id = id
	weapon_id = ["rifle", "rifle", "rifle", "shotgun", "sniper"][rng.randi() % 5]
	ammo = WEAPONS[weapon_id]["mag"]
	_build_model()
	_build_collider()
	target_point_pos = Vector3.ZERO
	fire_cd = rng.randf_range(1.0, 2.0)
	think_cd = rng.randf_range(0.0, 0.4)
	spawn_protect = 2.5
	follow_offset = Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))

func _build_model() -> void:
	var ps: PackedScene = load("res://models/characters/soldier.glb")
	model = ps.instantiate()
	add_child(model)
	model.scale = Vector3.ONE * rng_scale()
	anim = _find_anim_player(model)
	if anim != null:
		for a in ["Idle", "Walk", "Run"]:
			if anim.has_animation(a):
				anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		if anim.has_animation("Idle"):
			anim.play("Idle")
	var skel: Skeleton3D = _find_skeleton(model)
	if skel != null:
		_attach_gun(skel)
		_gear(skel)
	marker = MeshInstance3D.new()
	var mm := QuadMesh.new()
	mm.size = Vector2(0.5, 0.25)
	marker.mesh = mm
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = Color(0.93, 0.93, 0.9, 0.85) if team == TEAM_RU else Color(0.2, 0.35, 0.95, 0.85)
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mmat.no_depth_test = true
	marker.material_override = mmat
	add_child(marker)
	marker.position = Vector3(0, 2.1, 0)

func rng_scale() -> float:
	return randf_range(0.97, 1.04)

func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for ch in node.get_children():
		var r := _find_anim_player(ch)
		if r != null:
			return r
	return null

func _attach_gun(skel: Skeleton3D) -> void:
	var hand_idx := skel.find_bone("mixamorig_RightHand")
	if hand_idx < 0:
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = skel.get_bone_name(hand_idx)
	skel.add_child(ba)
	gun = Node3D.new()
	ba.add_child(gun)
	var rest: Transform3D = skel.get_bone_global_rest(hand_idx)
	var brot := Basis(rest.basis.get_rotation_quaternion())
	var inv := brot.inverse()
	var fwd_b: Vector3 = inv * Vector3(0, 1, 0)
	var up_b: Vector3 = inv * Vector3(0, 0, 1)
	var right_b := up_b.cross(fwd_b).normalized()
	up_b = fwd_b.cross(right_b).normalized()
	fwd_b = fwd_b.normalized()
	gun.transform = Transform3D(Basis(right_b, up_b, fwd_b), Vector3.ZERO)
	var chain_scale := 1.0
	var n: Node = skel
	while n != null and n != self:
		if n is Node3D:
			chain_scale *= (n as Node3D).transform.basis.get_scale().x
		n = n.get_parent()
	if chain_scale <= 0.0001:
		chain_scale = 0.01
	var wps: PackedScene = load("res://models/weapons/%s.glb" % WEAPONS[weapon_id]["model"])
	var gm: Node3D = wps.instantiate()
	gm.scale = Vector3.ONE * (WEAPONS[weapon_id]["wscale"] / chain_scale)
	gm.position = Vector3(0, 0, 12.0)
	gun.add_child(gm)

func _gear(skel: Skeleton3D) -> void:
	var head_idx := skel.find_bone("mixamorig_Head")
	if head_idx >= 0:
		helmet = MeshInstance3D.new()
		var hb := BoneAttachment3D.new()
		hb.bone_name = skel.get_bone_name(head_idx)
		skel.add_child(hb)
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
		stmat.albedo_color = Color(0.93, 0.93, 0.9) if team == TEAM_RU else Color(0.2, 0.35, 0.95)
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
	var band_col := Color(0.93, 0.93, 0.9) if team == TEAM_RU else Color(0.2, 0.35, 0.95)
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
		bmat.albedo_color = band_col
		bmat.roughness = 0.7
		band.material_override = bmat
		band.scale = Vector3(100, 100, 100)
		band.position = Vector3(0, -3.0, 0.0)
		ab.add_child(band)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for ch in node.get_children():
		var r := _find_skeleton(ch)
		if r != null:
			return r
	return null

func _build_collider() -> void:
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.32
	sh.height = 1.7
	cs.shape = sh
	cs.position = Vector3(0, 0.85, 0)
	add_child(cs)
	collision_layer = 2 if team == TEAM_RU else 4
	collision_mask = 1 | 2 | 4

func revive_visual() -> void:
	alive = true
	health = 100
	if model != null:
		model.visible = true
		model.rotation = Vector3.ZERO
		model.position = Vector3.ZERO
	if marker != null:
		marker.visible = true
	collision_layer = 2 if team == TEAM_RU else 4
	crouching = false
	respawn_timer = 0.0
	target_enemy = null
	spawn_protect = 2.5
	investigate_t = 0.0
	wound_state = ""
	wound_t = 0.0

func die(killer_dir: Vector3) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	collision_mask = 1
	Sfx.play3d("death", global_position, -4.0)
	if marker != null:
		marker.visible = false
	if anim != null:
		anim.stop()
	if model != null:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(model, "rotation:x", PI / 2.0, 0.35)
		tw.tween_property(model, "position:y", 0.15, 0.35)
	respawn_timer = 4.0
	if main != null and main.has_method("soldier_died"):
		main.soldier_died(self)

func take_damage(dmg: float, from_dir: Vector3, from_pos: Vector3) -> void:
	if not alive or spawn_protect > 0.0:
		return
	health -= dmg
	dmg_flash = 0.25
	last_hit_pos = from_pos
	last_hit_t = 4.0
	if main != null and "fx" in main:
		main.fx.blood(global_position + Vector3(0, 1.2, 0))
	Sfx.play3d("flesh_hit", global_position, -8.0)
	if health <= 0:
		die(from_dir)
	else:
		has_cover = false
		if wound_state == "heal":
			wound_state = "wnd"
			wound_t = 0.0
		elif wound_state == "" and health < 40.0 and heals_done < 2 and randf() < 0.85:
			wound_state = "wnd"
			wound_t = 0.0
			target_enemy = null

var last_hit_pos := Vector3.ZERO
var last_hit_t := 0.0
var follow_offset := Vector3.ZERO
var wound_state := ""
var wound_t := 0.0
var heals_done := 0
var order := "fol"
var guard := false
var home_pos := Vector3.ZERO

func _physics_process(delta: float) -> void:
	if not alive:
		respawn_timer -= delta
		if respawn_timer <= 0.0 and main != null and main.state == "playing" and main.respawn_enabled:
			main.respawn_soldier(self)
		return
	if wound_state != "":
		_wound_update(delta)
		return
	velocity.y -= GRAVITY * delta
	if is_on_floor() and velocity.y < 0:
		velocity.y = 0
	if spawn_protect > 0.0:
		spawn_protect -= delta
	if last_hit_t > 0.0:
		last_hit_t -= delta
	if investigate_t > 0.0:
		investigate_t -= delta
	think_cd -= delta
	fire_cd -= delta
	if reload_t > 0.0:
		reload_t -= delta
		if reload_t <= 0.0:
			ammo = WEAPONS[weapon_id]["mag"]
	if think_cd <= 0.0:
		think_cd = 0.18
		_think()
	_move(delta)
	_animate(delta)

func _wound_update(delta: float) -> void:
	wound_t += delta
	velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	if wound_state == "wnd":
		health -= 0.4 * delta
		var away := global_position - last_hit_pos
		away.y = 0.0
		if away.length() > 0.5 and last_hit_t > 0.0:
			away = away.normalized()
			velocity.x = away.x * 0.6
			velocity.z = away.z * 0.6
		if wound_t > 1.8:
			wound_state = "heal"
			wound_t = 0.0
	elif wound_state == "heal" and wound_t > 3.2:
		health = maxf(health, 0.0) + 45.0
		wound_state = ""
		heals_done += 1
	if health <= 0.0:
		die(Vector3.ZERO)
		return
	velocity.y -= GRAVITY * delta
	move_and_slide()
	if anim != null:
		anim.pause()

func _think() -> void:
	if main != null and main.match_time < main.GRACE_TIME and team == TEAM_UA:
		target_enemy = null
		if target_point_pos == Vector3.ZERO or global_position.distance_to(target_point_pos) < 4.0:
			var home: Vector3 = main.map_root.pick_spawn(team)
			target_point_pos = home + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
		return
	var enemies := _visible_enemies()
	var prev_target := target_enemy
	target_enemy = null
	var best := 1e9
	var engage: float = WEAPONS[weapon_id]["engage"]
	for e in enemies:
		var d: float = global_position.distance_to(e.global_position)
		if d < best and d <= engage:
			best = d
			target_enemy = e
	if target_enemy != null and prev_target == null:
		fire_cd = maxf(fire_cd, randf_range(0.7, 1.4))
	if target_enemy != null and health < 45 and not has_cover and rng_cover_chance():
		cover_pos = _find_cover(target_enemy.global_position)
		has_cover = true
	elif has_cover and health > 70:
		has_cover = false
	if last_hit_t > 0.0 and target_enemy == null:
		investigate_pos = last_hit_pos
		investigate_t = 4.0
		last_hit_t = 0.0
	if team == TEAM_RU and main != null and main.player != null and is_instance_valid(main.player):
		var pl: CharacterBody3D = main.player
		if pl.get("last_fire_t") != null and pl.last_fire_t > 0.0 and target_enemy == null and global_position.distance_to(pl.global_position) < 45.0:
			investigate_pos = pl.last_fire_pos
			investigate_t = 4.0
	if investigate_t > 0.0:
		target_point_pos = investigate_pos + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5))
	elif team == TEAM_RU and order == "adv" and main != null and main.get("advance_goal") != null and main.advance_goal != Vector3.ZERO:
		target_point_pos = main.advance_goal + follow_offset * 0.6
	elif team == TEAM_RU and main != null and main.player != null and is_instance_valid(main.player) and main.player.health > 0:
		var pd: float = global_position.distance_to(main.player.global_position)
		if pd > 15.0:
			target_point_pos = main.player.global_position + follow_offset
		elif target_point_pos == Vector3.ZERO or global_position.distance_to(target_point_pos) < 3.0:
			target_point_pos = global_position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	elif guard and target_enemy == null:
		target_point_pos = home_pos + Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))
	elif target_point_pos == Vector3.ZERO or global_position.distance_to(target_point_pos) < 3.0:
		target_point_pos = _pick_goal()

func rng_cover_chance() -> bool:
	return randf() < 0.5

func _pick_goal() -> Vector3:
	var goals: Array = []
	for p in main.points:
		if p["owner_team"] != team or p["contested"]:
			goals.append(p["pos"])
	if goals.is_empty():
		return global_position + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
	var g: Vector3 = goals[randi() % goals.size()]
	return g + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))

func _visible_enemies() -> Array:
	var out := []
	var space := get_world_3d().direct_space_state
	var candidates := []
	if team == TEAM_RU and main.player != null and is_instance_valid(main.player) and main.player.health > 0:
		candidates.append(main.player)
	for s in main.soldiers:
		if is_instance_valid(s) and s != self and s.team != team and s.health > 0:
			candidates.append(s)
	var eye := global_position + Vector3(0, 1.5, 0)
	for c in candidates:
		var d: float = global_position.distance_to(c.global_position)
		if d > 50.0:
			continue
		var to: Vector3 = (c.global_position + Vector3(0, 1.0, 0)) - eye
		var q := PhysicsRayQueryParameters3D.create(eye, eye + to, 1)
		var hit = space.intersect_ray(q)
		if hit.is_empty():
			var fwd := -global_transform.basis.z
			if fwd.dot(to.normalized()) > -0.2 or d < 8.0:
				out.append(c)
	return out

func _find_cover(threat: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_d := 1e9
	for i in 14:
		var ang := randf() * PI * 2.0
		var dist := randf_range(3.0, 10.0)
		var c := global_position + Vector3(cos(ang) * dist, 0, sin(ang) * dist)
		var away := (c - threat).normalized()
		var probe := c + away * 2.5
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(probe + Vector3(0, 1.2, 0), probe + Vector3(0, 1.2, 0) + (threat - probe).normalized() * 30.0, 1)
		var hit = space.intersect_ray(q)
		var dc: float = global_position.distance_to(c)
		if not hit.is_empty() and dc < best_d:
			best_d = dc
			best = c
	if best == Vector3.ZERO:
		best = global_position + (global_position - threat).normalized() * 6.0
	return best

func _move(delta: float) -> void:
	var goal_dir := Vector3.ZERO
	var want_speed := 0.0
	if has_cover and health < 45 and (target_enemy == null or global_position.distance_to(cover_pos) > 1.2):
		goal_dir = (cover_pos - global_position)
		goal_dir.y = 0
		want_speed = 4.6
		if goal_dir.length() < 1.0:
			want_speed = 0.0
			crouching = target_enemy != null
		else:
			goal_dir = goal_dir.normalized()
			crouching = false
	elif target_enemy != null:
		var d: float = global_position.distance_to(target_enemy.global_position)
		strafe_cd -= 0.18
		if strafe_cd <= 0.0:
			strafe_cd = randf_range(0.8, 2.0)
			strafe_dir = 1.0 if randf() < 0.5 else -1.0
		var away := (global_position - target_enemy.global_position).normalized()
		var side := Vector3(-away.z, 0, away.x) * strafe_dir
		if d > 26.0:
			goal_dir = -away * 0.7 + side * 0.4
			want_speed = 5.4
		elif d < 9.0:
			goal_dir = away * 0.6 + side * 0.6
			want_speed = 3.6
		else:
			goal_dir = side
			want_speed = 3.0
		goal_dir = goal_dir.normalized()
		crouching = d < 14.0 and randf() < 0.02
		_face(target_enemy.global_position, delta)
	else:
		var to_goal := target_point_pos - global_position
		to_goal.y = 0
		if to_goal.length() > 2.0:
			goal_dir = _avoid(to_goal.normalized())
			want_speed = 4.8
			crouching = false
			_face(global_position + goal_dir, delta, 6.0)
		else:
			want_speed = 0.0
	var target_v := goal_dir * want_speed
	var accel := 10.0
	velocity.x = move_toward(velocity.x, target_v.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_v.z, accel * delta)
	move_and_slide()
	if want_speed > 0.1 and is_on_floor():
		_footstep_timer -= want_speed * delta
		if _footstep_timer <= 0.0:
			_footstep_timer = 2.2
			Sfx.play3d("footstep", global_position, -14.0, randf_range(0.85, 1.15), 20.0)
	_shoot_logic(delta)

var _footstep_timer := 0.0

func _face(pos: Vector3, delta: float, speed := 9.0) -> void:
	var to := pos - global_position
	to.y = 0
	if to.length() < 0.3:
		return
	var target_yaw := atan2(-to.x, -to.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, speed * delta))

func _avoid(dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, 1.0, 0)
	for ang in [0.0, 0.5, -0.5, 1.1, -1.1]:
		var d := dir.rotated(Vector3.UP, ang)
		var q := PhysicsRayQueryParameters3D.create(from, from + d * 3.2, 1)
		var hit = space.intersect_ray(q)
		if hit.is_empty():
			return d
	return -dir

func _shoot_logic(delta: float) -> void:
	if target_enemy == null or reload_t > 0.0:
		return
	var w: Dictionary = WEAPONS[weapon_id]
	if burst <= 0 and fire_cd <= 0.0:
		burst = randi_range(w["burst"][0], w["burst"][1])
		if ammo <= 0:
			reload_t = 2.2
			Sfx.play3d("reload", global_position, -10.0, 1.0, 25.0)
			return
	if burst > 0 and fire_cd <= 0.0:
		burst -= 1
		fire_cd = w["rate"] * randf_range(0.95, 1.15)
		if burst <= 0:
			fire_cd = randf_range(0.5, 1.4) * (1.4 - skill * 0.5)
		_fire_at(target_enemy, w)

func _fire_at(enemy: Node3D, w: Dictionary) -> void:
	ammo -= 1
	var from := global_position + Vector3(0, 1.45, 0)
	var aim: Vector3 = enemy.global_position + Vector3(0, 1.1, 0)
	var d: float = from.distance_to(aim)
	var err := (1.0 - skill) * 0.06 + d * 0.0017
	if crouching:
		err *= 0.6
	var falloff := 1.0
	if weapon_id != "shotgun":
		falloff = clampf(1.0 - d / 140.0, 0.45, 1.0)
	var pellets: int = w.get("pellets", 1)
	for i in pellets:
		var dir := (aim - from).normalized()
		dir = dir.rotated(Vector3.UP, randf_range(-w["spread"] - err, w["spread"] + err))
		dir = dir.rotated(Vector3(1, 0, 0), randf_range(-(w["spread"] + err), w["spread"] + err))
		_hitscan(from, dir, w["dmg"] * falloff, w["range"], self)
	Sfx.play3d(w["sound"], from, -6.0, randf_range(0.9, 1.1), 90.0)
	if main != null and "fx" in main:
		var gmuzzle := from + (-global_transform.basis.z) * 0.8 + Vector3(0, -0.1, 0)
		main.fx.muzzle_flash(gmuzzle, self)
	_alert_allies(enemy)

func _alert_allies(enemy: Node3D) -> void:
	if main == null:
		return
	for s in main.soldiers:
		if is_instance_valid(s) and s != self and s.team == team and s.health > 0 and s.target_enemy == null:
			if global_position.distance_to(s.global_position) < 40.0:
				s.last_hit_pos = enemy.global_position
				s.last_hit_t = 3.0
	if team == TEAM_UA and main.player != null and is_instance_valid(main.player) and main.player.alive:
		if global_position.distance_to(main.player.global_position) < 40.0:
			main.player.last_heard_shot(global_position)

func _hitscan(from: Vector3, dir: Vector3, dmg: float, max_range: float, shooter: Node3D) -> void:
	var space := get_world_3d().direct_space_state
	var enemy_layer := 4 if shooter.get("team") == TEAM_RU else 2
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * max_range, 1 | enemy_layer)
	q.exclude = [shooter.get_rid()]
	var hit = space.intersect_ray(q)
	var end := from + dir * max_range
	if not hit.is_empty():
		end = hit["position"]
		var col: Node = hit["collider"]
		if col.has_method("take_damage") and (col.get("team") == null or col.get("team") != shooter.get("team")):
			var falloff := 1.0
			var dist: float = from.distance_to(end)
			if weapon_id == "shotgun":
				falloff = clampf(1.0 - dist / 34.0, 0.25, 1.0)
			var headshot := false
			if col is CharacterBody3D and not (col is StaticBody3D):
				var h_local: float = end.y - col.global_position.y
				headshot = h_local > 1.45
			col.take_damage(dmg * falloff * (2.2 if headshot else 1.0), dir, from)
		else:
			if main != null and "fx" in main:
				main.fx.impact(end, hit["normal"])
	if main != null and "fx" in main:
		main.fx.tracer(from + dir * 1.2, end)

func _animate(_delta: float) -> void:
	if anim == null:
		return
	var hv := Vector2(velocity.x, velocity.z).length()
	var next := "Idle"
	if hv > 4.4:
		next = "Run"
	elif hv > 0.6:
		next = "Walk"
	if anim.current_animation != next and anim.has_animation(next):
		anim.play(next, 0.22)
	if next == "Walk" or next == "Run":
		anim.speed_scale = clampf(hv / 4.2, 0.75, 1.5)
	else:
		anim.speed_scale = 1.0
