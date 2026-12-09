extends SceneTree

var frames := 0
var main_node: Node
var failures := 0
var mid_snapshot := PackedVector3Array()

func _initialize() -> void:
	var ps: PackedScene = load("res://main.tscn")
	main_node = ps.instantiate()
	root.add_child(main_node)
	print("SMOKE: scene loaded")

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("SMOKE OK: ", msg)
	else:
		failures += 1
		push_error("SMOKE FAIL: " + msg)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 15:
		_check(main_node.get("map_root") != null, "map built")
		var pts = main_node.get("points")
		_check(pts != null and pts.size() == 2, "two capture points")
		main_node.call("start_match")
	elif frames == 40:
		var player = main_node.get("player")
		_check(player != null, "player spawned")
		if player != null:
			_check(player.health > 0, "player alive")
			_check(main_node.get("menu_root") == null, "menu closed")
		var soldiers: Array = main_node.get("soldiers")
		_check(soldiers.size() == 11, "11 bots spawned, got " + str(soldiers.size()))
		var ru := 0
		var ua := 0
		for s in soldiers:
			if s.team == 0:
				ru += 1
			else:
				ua += 1
		_check(ru == 5 and ua == 6, "teams 5 vs 6")
		var s0 = soldiers[0]
		_check(s0.gun != null, "soldier has weapon in hands")
		_check(s0.anim != null and s0.anim.current_animation != "", "soldier animated: " + str(s0.anim.current_animation if s0.anim != null else "null"))
		_check(s0.spawn_protect > 0.0, "bot spawn protect active")
		_check(s0.collision_layer == 2, "RU bot on layer 2")
		_check(soldiers[10].collision_layer == 4, "UA bot on layer 4")
		var gp: Vector3 = s0.gun.global_position - s0.global_position
		_check(gp.y > 0.5 and gp.y < 1.6, "gun at hand height, y=" + str(snapped(gp.y, 0.1)))
		if s0.helmet != null:
			var hs: AABB = s0.helmet.global_transform * s0.helmet.get_aabb()
			_check(hs.size.y > 0.08 and hs.size.y < 0.3, "helmet real size, h=" + str(snapped(hs.size.y, 0.01)))
		else:
			_check(false, "soldier has helmet")
		if player != null:
			_check(player.body_model != null, "player has first-person body")
			_check(player.body_anim != null and player.body_anim.current_animation != "", "player body animated")
			_check(player.body_gun != null, "player weapon attached to hand")
			_check(player.muzzle != null and player.muzzle.is_inside_tree(), "player muzzle in tree")
	elif frames == 80:
		var player = main_node.get("player")
		if player != null:
			var y: float = player.global_position.y
			_check(y > 0.0 and y < 3.0, "player on ground, y=" + str(snapped(y, 0.1)))
			_check(player.spawn_protect > 0.0, "player spawn protect active")
			player.firing = true
	elif frames == 130:
		var player = main_node.get("player")
		if player != null:
			_check(player.ammo < player.WEAPONS[0]["mag"], "player fired, ammo " + str(player.ammo))
			var fx: Node3D = main_node.get("fx")
			_check(fx.get_child_count() > 0, "fx created " + str(fx.get_child_count()))
			player.firing = false
			player.health = 100.0
			player.alive = true
			player.take_damage(30.0, Vector3.FORWARD, player.global_position + Vector3(5, 1, 5))
			_check(player.health == 70.0, "player took damage, hp " + str(player.health))
	elif frames == 200:
		var soldiers: Array = main_node.get("soldiers")
		mid_snapshot = PackedVector3Array()
		for s in soldiers:
			mid_snapshot.append(s.global_position)
	elif frames == 260:
		var player = main_node.get("player")
		var soldiers: Array = main_node.get("soldiers")
		if player != null and soldiers.size() >= 11:
			var s0 = soldiers[0]
			player.spawn_protect = 0.0
			player.health = 100.0
			player.alive = true
			player.velocity = Vector3.ZERO
			player.global_position = s0.global_position + (-s0.global_transform.basis.z) * 3.0 + Vector3(0, 0.1, 0)
	elif frames == 280:
		var player = main_node.get("player")
		var soldiers: Array = main_node.get("soldiers")
		if player != null and soldiers.size() >= 11:
			var s0 = soldiers[0]
			var eye: Vector3 = s0.global_position + Vector3(0, 1.45, 0)
			var dir: Vector3 = (player.global_position + Vector3(0, 1.2, 0) - eye).normalized()
			s0._hitscan(eye, dir, 25.0, 10.0, s0)
			_check(player.health == 100.0, "RU bot cannot hurt RU player, hp " + str(player.health))
			var s10 = soldiers[10]
			s10.global_position = Vector3(0, 0.3, 20)
			s10.rotation = Vector3.ZERO
			player.velocity = Vector3.ZERO
			player.global_position = Vector3(0, 0.4, 17)
	elif frames == 320:
		var player = main_node.get("player")
		var soldiers: Array = main_node.get("soldiers")
		if player != null and soldiers.size() >= 11:
			var s10 = soldiers[10]
			var eye2: Vector3 = Vector3(0, 1.75, 20)
			var dir2: Vector3 = (player.global_position + Vector3(0, 1.2, 0) - eye2).normalized()
			s10._hitscan(eye2, dir2, 25.0, 10.0, s10)
			_check(player.health < 100.0, "UA bot can hurt player, hp " + str(player.health))
			player.health = 100.0
			main_node.call("try_spawn_drone")
			var drone = main_node.get("drone")
			_check(drone != null, "FPV drone spawned")
			_check(player.piloting, "player piloting drone")
			_check(player.cam.current == false, "drone camera active")
	elif frames == 360:
		var player = main_node.get("player")
		main_node.call("drone_detonate")
		_check(main_node.get("drone") == null, "drone detonated")
		if player != null:
			_check(not player.piloting, "player back on foot")
			_check(player.cam.current, "player camera restored")
			player.global_position = Vector3(-30, 0.5, 0)
			player.velocity = Vector3.ZERO
			player.health = 100.0
			player.alive = true
	elif frames == 440:
		var soldiers: Array = main_node.get("soldiers")
		var moved := 0
		var alive := 0
		for i in soldiers.size():
			var s = soldiers[i]
			if s.health > 0:
				alive += 1
			if i < mid_snapshot.size() and s.global_position.distance_to(mid_snapshot[i]) > 1.5:
				moved += 1
		_check(alive >= 6, "bots alive after combat: " + str(alive))
		_check(moved >= 5, "bots moving: " + str(moved) + " of " + str(soldiers.size()))
	elif frames == 640:
		var pts = main_node.get("points")
		var prog: float = pts[0]["progress"]
		_check(prog > 0.55, "point A capture progress by player, got " + str(snapped(prog, 0.01)))
		print("SMOKE: failures = ", failures)
		if failures == 0:
			print("SMOKE RESULT: ALL PASSED")
		else:
			print("SMOKE RESULT: FAILED")
		quit(1 if failures > 0 else 0)
		return true
	return false
