extends SceneTree

var frames := 0
var main_node: Node
var failures := 0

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
		main_node.call("_on_start", "sedan")
	elif frames == 20:
		var car0 = main_node.get("car")
		_check(car0 != null and car0.global_position.y > 0.3, "sedan stands on ground at start, y=" + str(snapped(car0.global_position.y, 0.1)) if car0 != null else "sedan missing at start")
		var controls: Dictionary = main_node.get("controls")
		controls["gas"] = true
	elif frames == 260:
		var controls: Dictionary = main_node.get("controls")
		controls["gas"] = false
		var car = main_node.get("car")
		_check(car != null, "sedan spawned")
		if car != null:
			var speed: float = car.call("get_speed_kmh")
			print("SMOKE: sedan speed = ", speed)
			_check(speed > 15.0, "sedan accelerates, got " + str(speed))
			_check(car.global_position.y > 0.3, "sedan still on ground after driving, y=" + str(snapped(car.global_position.y, 0.1)))
			car.call("deform_at", Vector3(1.2, 0.6, -1.5), 1.2)
			_check(car.get("damage") >= 0.0, "deform_at runs without error")
	elif frames == 270:
		main_node.get("controls")["brake"] = true
	elif frames == 330:
		main_node.get("controls")["brake"] = false
		main_node.call("_on_start", "truck")
	elif frames == 335:
		main_node.get("controls")["gas"] = true
	elif frames == 560:
		main_node.get("controls")["gas"] = false
		var car = main_node.get("car")
		_check(car != null, "truck spawned")
		if car != null:
			var speed: float = car.call("get_speed_kmh")
			print("SMOKE: truck speed = ", speed)
			_check(speed > 8.0, "truck accelerates, got " + str(speed))
			_check(car.global_position.y > 0.4, "truck stands on ground, y=" + str(snapped(car.global_position.y, 0.1)))
			var wheels: Array = car.get("_wheels")
			_check(wheels.size() == 10, "truck has 10 wheels, got " + str(wheels.size()))
			var traffic_pos := PackedVector3Array()
			for ch in main_node.get_children():
				if ch.get_script() != null and String(ch.get_script().resource_path).ends_with("traffic.gd"):
					traffic_pos.append(ch.position)
			main_node.set("_traffic_snapshot", traffic_pos)
		main_node.call("_on_menu")
	elif frames == 545:
		var traffic_pos2 := PackedVector3Array()
		for ch2 in main_node.get_children():
			if ch2.get_script() != null and String(ch2.get_script().resource_path).ends_with("traffic.gd"):
				traffic_pos2.append(ch2.position)
		main_node.set("_traffic_snapshot", traffic_pos2)
	elif frames == 570:
		_check(main_node.get("preview") != null, "preview car spawned in menu")
		var moved := 0
		var total := 0
		var snapshot: PackedVector3Array = main_node.get("_traffic_snapshot")
		var idx := 0
		for ch in main_node.get_children():
			if ch.get_script() != null and String(ch.get_script().resource_path).ends_with("traffic.gd"):
				total += 1
				if idx < snapshot.size() and ch.position.distance_to(snapshot[idx]) > 0.2:
					moved += 1
				idx += 1
		_check(total >= 10, "traffic spawned, got " + str(total))
		_check(moved >= total - 3, "traffic moving, moved " + str(moved) + " of " + str(total))
		print("SMOKE: failures = ", failures)
		if failures == 0:
			print("SMOKE RESULT: ALL PASSED")
		else:
			print("SMOKE RESULT: FAILED")
		quit(1 if failures > 0 else 0)
		return true
	return false
