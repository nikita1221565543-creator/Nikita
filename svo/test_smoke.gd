extends SceneTree

var frames := 0
var step := 0
var step_frames := 0
var main_node: Node
var failures := 0
var steps: Array = []
var truck_z0 := 0.0
var ammo0 := 0

func _initialize() -> void:
	Engine.time_scale = 5.0
	var ps: PackedScene = load("res://main.tscn")
	main_node = ps.instantiate()
	root.add_child(main_node)
	_add_step(_st_menu_ready, 300, "menu ready")
	_add_step(_st_sandbox_spawn, 600, "sandbox spawn")
	_add_step(_st_sandbox_wave, 1800, "sandbox wave")
	_add_step(_st_sandbox_actions, 60, "sandbox actions")
	_add_step(_st_sandbox_fx, 900, "sandbox fx")
	_add_step(_st_back_menu1, 120, "back to menu 1")
	_add_step(_st_m1_start, 120, "m1 start")
	_add_step(_st_m1_ride, 240, "m1 ride")
	_add_step(_st_m1_wait_fight, 900, "m1 fight phase")
	_add_step(_st_m1_prep_capture, 60, "m1 prep capture")
	_add_step(_st_m1_cap1, 1800, "m1 capture 1")
	_add_step(_st_m1_prep_cap2, 60, "m1 prep capture 2")
	_add_step(_st_m1_cap2, 1800, "m1 capture 2 / win")
	_add_step(_st_back_menu2, 120, "back to menu 2")
	_add_step(_st_m2_start, 120, "m2 start")
	_add_step(_st_m2_tank, 300, "m2 tank battle")
	_add_step(_st_back_menu3, 120, "back to menu 3")
	_add_step(_st_m2_heli_start, 120, "m2 heli start")
	_add_step(_st_m2_heli_graze, 2400, "m2 heli graze")
	_add_step(_st_m2_heli_hold, 900, "m2 heli hold")
	_add_step(_st_m2_assault, 900, "m2 assault")
	_add_step(_st_m2_prep_capture, 60, "m2 prep capture")
	_add_step(_st_m2_capture, 3600, "m2 capture all / win")
	_add_step(_st_back_menu4, 120, "back to menu 4")
	print("SMOKE: scene loaded, steps = ", steps.size())

func _add_step(fn: Callable, max_frames: int, label: String) -> void:
	steps.append({"fn": fn, "max": max_frames, "label": label})

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("SMOKE OK: ", msg)
	else:
		failures += 1
		push_error("SMOKE FAIL: " + msg)

func _kill_ua() -> void:
	var soldiers: Array = main_node.get("soldiers")
	for s in soldiers:
		if is_instance_valid(s) and s.team == 1 and s.health > 0:
			s.spawn_protect = 0.0
			s.take_damage(1000.0, Vector3.UP, s.global_position)

func _process(_delta: float) -> bool:
	frames += 1
	if step >= steps.size():
		print("SMOKE: failures = ", failures)
		print("SMOKE RESULT: ALL PASSED" if failures == 0 else "SMOKE RESULT: FAILED")
		quit(1 if failures > 0 else 0)
		return true
	var st: Dictionary = steps[step]
	step_frames += 1
	var done: bool = st["fn"].call()
	if done:
		step += 1
		step_frames = 0
	elif step_frames > int(st["max"]):
		_check(false, "timeout at step '" + str(st["label"]) + "'")
		step += 1
		step_frames = 0
	return false

func _st_menu_ready() -> bool:
	if frames < 15 or main_node.get("menu_root") == null:
		return false
	_check(main_node.get("map_root") != null, "map built")
	_check(main_node.get("state") == "menu", "state menu")
	main_node.call("start_match", "sandbox")
	return true

func _st_sandbox_spawn() -> bool:
	var player = main_node.get("player")
	if player == null:
		return false
	var soldiers: Array = main_node.get("soldiers")
	if soldiers.size() < 5:
		return false
	_check(main_node.get("menu_root") == null, "menu closed")
	_check(main_node.get("game_mode") == "sandbox", "mode sandbox")
	_check(player.alive and player.health > 0, "player alive")
	_check(player.body_model != null, "player has first-person body")
	_check(player.body_gun != null, "player weapon attached to hand")
	var ru := 0
	for s in soldiers:
		if s.team == 0:
			ru += 1
			_check(s.collision_layer == 2, "RU bot on layer 2")
	_check(ru >= 5, "allies spawned: " + str(ru))
	var s0 = soldiers[0]
	_check(s0.gun != null, "soldier has weapon in hands")
	_check(s0.anim != null and s0.anim.current_animation != "", "soldier animated")
	return true

func _st_sandbox_wave() -> bool:
	if main_node.get("_alive_enemies").call() == 0:
		return false
	var enemies: int = main_node.get("_alive_enemies").call()
	_check(enemies >= 3, "wave enemies spawned: " + str(enemies))
	var wave: int = main_node.get("wave")
	_check(wave >= 1, "wave counter = " + str(wave))
	var ua_layer_ok := true
	var soldiers: Array = main_node.get("soldiers")
	for s in soldiers:
		if is_instance_valid(s) and s.team == 1 and s.collision_layer != 4:
			ua_layer_ok = false
	_check(ua_layer_ok, "UA bots on layer 4")
	var player = main_node.get("player")
	main_node.call("cmd_order", "adv")
	_check(soldiers[0].order == "adv", "advance order given")
	main_node.call("cmd_order", "fol")
	return true

func _st_sandbox_actions() -> bool:
	var player = main_node.get("player")
	main_node.call("spawn_grenade", player.global_position + Vector3(0, 1.4, 0), Vector3(6, 4, -6))
	main_node.call("_fire_shell", player.global_position + Vector3(12, 0, -12))
	main_node.call("spawn_fpv")
	var fpvs: Array = main_node.get("fpvs")
	_check(fpvs.size() == 1, "enemy FPV spawned")
	main_node.call("try_spawn_drone")
	_check(main_node.get("drone") != null, "player FPV drone spawned")
	_check(player.piloting, "player piloting drone")
	return true

func _st_sandbox_fx() -> bool:
	if step_frames < 200:
		return false
	var shells: Array = main_node.get("shells")
	_check(shells.is_empty(), "artillery shell exploded")
	var grenades: Array = main_node.get("grenades")
	_check(grenades.is_empty(), "grenade detonated")
	var fx: Node3D = main_node.get("fx")
	_check(fx.get_child_count() > 0, "fx created: " + str(fx.get_child_count()))
	var fpvs: Array = main_node.get("fpvs")
	if fpvs.size() > 0:
		var k = fpvs[0]
		main_node.call("fpv_detonated", k, k.global_position)
	_check(main_node.get("fpvs").is_empty(), "enemy FPV detonated")
	main_node.call("drone_detonate")
	_check(main_node.get("drone") == null, "player drone detonated")
	var player = main_node.get("player")
	_check(not player.piloting, "player back on foot")
	main_node.call("back_to_menu")
	return true

func _st_back_menu1() -> bool:
	_check(main_node.get("state") == "menu", "state menu after sandbox")
	_check(main_node.get("soldiers").is_empty(), "soldiers cleared")
	_check(main_node.get("points").is_empty(), "points cleared")
	main_node.call("start_match", "m1")
	return true

func _st_m1_start() -> bool:
	var player = main_node.get("player")
	if player == null or step_frames < 10:
		return false
	_check(main_node.get("game_mode") == "m1", "mode m1")
	_check(player.riding, "player riding truck")
	var truck: Node3D = main_node.get("map_root").truck
	_check(truck != null, "truck exists")
	truck_z0 = truck.position.z
	_check(main_node.get("m1").get("ph", -1) == 0, "m1 phase 0")
	return true

func _st_m1_ride() -> bool:
	var truck: Node3D = main_node.get("map_root").truck
	if truck == null:
		return false
	if truck.position.z > truck_z0 - 5.0:
		return false
	_check(true, "truck driving, dz=" + str(snapped(truck_z0 - truck.position.z, 0.1)))
	main_node.call("_m1_crash")
	return true

func _st_m1_wait_fight() -> bool:
	var m1: Dictionary = main_node.get("m1")
	if m1.get("ph", 0) < 3:
		return false
	var player = main_node.get("player")
	var points: Array = main_node.get("points")
	_check(not player.riding, "player dismounted")
	_check(points.size() == 2, "two m1 capture points")
	var wounded := 0
	var soldiers: Array = main_node.get("soldiers")
	for s in soldiers:
		if is_instance_valid(s) and s.team == 0 and s.wound_state != "":
			wounded += 1
	_check(wounded >= 1, "wounded allies: " + str(wounded))
	main_node.call("heal_ally")
	return true

func _st_m1_prep_capture() -> bool:
	var points: Array = main_node.get("points")
	_kill_ua()
	var player = main_node.get("player")
	player.spawn_protect = 9999.0
	main_node.get("m1")["art"] = false
	player.velocity = Vector3.ZERO
	player.global_position = points[0]["pos"] + Vector3(0, 0.3, 0)
	return true

func _st_m1_cap1() -> bool:
	var points: Array = main_node.get("points")
	if points[0]["owner_team"] != 0:
		return false
	_check(true, "m1 point 1 captured")
	var player = main_node.get("player")
	player.velocity = Vector3.ZERO
	player.global_position = points[1]["pos"] + Vector3(0, 0.3, 0)
	return true

func _st_m1_prep_cap2() -> bool:
	return step_frames >= 10

func _st_m1_cap2() -> bool:
	var points: Array = main_node.get("points")
	for p in points:
		if p["owner_team"] != 0:
			return false
	_check(main_node.get("state") == "ended", "m1 victory, state ended")
	main_node.call("back_to_menu")
	return true

func _st_back_menu2() -> bool:
	_check(main_node.get("state") == "menu", "menu after m1")
	_check(main_node.get("points").is_empty(), "points cleared after m1")
	main_node.call("start_match", "m2")
	return true

func _st_m2_start() -> bool:
	var player = main_node.get("player")
	if player == null or step_frames < 10:
		return false
	_check(main_node.get("game_mode") == "m2", "mode m2")
	_check(main_node.get("m2").get("ph", -1) == 0, "transport choice phase")
	main_node.call("choose_transport", "tank")
	var m2: Dictionary = main_node.get("m2")
	_check(m2.get("ph", -1) == 7, "tank battle phase")
	var tanks: Array = main_node.get("tanks")
	_check(tanks.size() == 12, "12 tanks, got " + str(tanks.size()))
	var player2 = main_node.get("player")
	_check(player2.riding, "player riding own tank")
	ammo0 = main_node.get("tank_ammo")
	player2.firing = true
	return true

func _st_m2_tank() -> bool:
	if step_frames < 15:
		return false
	var player = main_node.get("player")
	player.firing = false
	var ammo: int = main_node.get("tank_ammo")
	_check(ammo == ammo0 - 1, "tank fired once, ammo " + str(ammo0) + " -> " + str(ammo))
	main_node.call("back_to_menu")
	return true

func _st_back_menu3() -> bool:
	_check(main_node.get("state") == "menu", "menu after tank test")
	_check(main_node.get("tanks").is_empty(), "tanks cleared")
	main_node.call("start_match", "m2")
	return true

func _st_m2_heli_start() -> bool:
	var player = main_node.get("player")
	if player == null or step_frames < 10:
		return false
	main_node.call("choose_transport", "heli")
	var m2: Dictionary = main_node.get("m2")
	_check(m2.get("ph", -1) == 1, "heli phase 1")
	_check(player.riding, "player riding heli")
	return true

func _st_m2_heli_graze() -> bool:
	var m2: Dictionary = main_node.get("m2")
	if m2.get("ph", 0) < 2:
		return false
	_check(m2.get("ph", -1) == 2, "heli graze phase 2")
	var heli: Node3D = main_node.get("map_root").heli
	_check(heli.position.y > 5.0, "heli airborne, y=" + str(snapped(heli.position.y, 0.1)))
	main_node.set("hold_grab", true)
	return true

func _st_m2_heli_hold() -> bool:
	var m2: Dictionary = main_node.get("m2")
	if m2.get("ph", 0) < 3:
		return false
	_check(true, "heli hold accepted, landing")
	return true

func _st_m2_assault() -> bool:
	var m2: Dictionary = main_node.get("m2")
	if m2.get("ph", 0) < 5:
		return false
	var player = main_node.get("player")
	var points: Array = main_node.get("points")
	_check(not player.riding, "player landed on foot")
	_check(points.size() == 3, "three m2 objectives")
	return true

func _st_m2_prep_capture() -> bool:
	var points: Array = main_node.get("points")
	_kill_ua()
	var player = main_node.get("player")
	player.spawn_protect = 9999.0
	main_node.get("m2")["art"] = false
	player.velocity = Vector3.ZERO
	player.global_position = points[0]["pos"] + Vector3(0, 0.3, 0)
	return true

func _st_m2_capture() -> bool:
	var points: Array = main_node.get("points")
	for p in points:
		if p["owner_team"] != 0:
			var player = main_node.get("player")
			player.velocity = Vector3.ZERO
			player.global_position = p["pos"] + Vector3(0, 0.3, 0)
			return false
	_check(main_node.get("state") == "ended", "m2 victory, state ended")
	main_node.call("back_to_menu")
	return true

func _st_back_menu4() -> bool:
	_check(main_node.get("state") == "menu", "final menu")
	return true
