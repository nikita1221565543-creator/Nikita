extends Node3D

const SoldierScript := preload("res://soldier.gd")
const PlayerScript := preload("res://player.gd")
const MapScript := preload("res://map_builder.gd")
const HudScript := preload("res://hud.gd")
const FxScript := preload("res://fx.gd")
const DroneScript := preload("res://drone.gd")

const TEAM_RU := 0
const TEAM_UA := 1
const ALLY_NAMES := ["Сокол", "Бык", "Лис", "Ворон", "Волк", "Медведь", "Скиф", "Витязь", "Кречет", "Тайфун"]
const ENEMY_NAMES := ["Волков", "Кобра", "Шакал", "Тайга", "Скат", "Гроза", "Клык", "Барс"]

var fx: Node3D
var hud: CanvasLayer
var map_root: Node3D
var player: CharacterBody3D
var soldiers: Array = []
var points: Array = []
var state := "menu"
var match_time := 0.0
const GRACE_TIME := 2.0
var menu_cam: Camera3D
var menu_angle := 0.0
var settings := {"sensitivity": 1.0, "shadows": true, "fx_quality": 1.0}
var menu_root: CanvasLayer
var drone: Node3D
var drone_cd := 0.0

var game_mode := ""
var respawn_enabled := false
var kills := 0
var wave := 0
var wave_t := 4.0
var respawn_t := 0.0
var shells: Array = []
var grenades: Array = []
var fpvs: Array = []
var fpv_t := 30.0
var artillery := false
var art_t := 3.0
var reinf_t := 50.0
var advance_goal := Vector3.ZERO
var m1 := {}
var m2 := {}
var vehicle: Node3D
var ride_local := Vector3.ZERO
var hold_grab := false
var hold_t := 0.0
var tanks: Array = []
var tank_cd := 0.0
var tank_ammo := 30
var tank_hp := 100.0
var player_was_alive := true

func _ready() -> void:
	randomize()
	_load_settings()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.25, 0.38, 0.60)
	mat.sky_horizon_color = Color(0.78, 0.72, 0.62)
	mat.ground_bottom_color = Color(0.30, 0.27, 0.22)
	mat.ground_horizon_color = Color(0.70, 0.65, 0.55)
	mat.sun_angle_max = 30.0
	mat.sky_energy_multiplier = 1.1
	sky.sky_material = mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.0
	e.ambient_light_sky_contribution = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.08
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46, -38, 0)
	sun.light_energy = 1.45
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = settings["shadows"]
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_blur = 1.4
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-24, 142, 0)
	fill.light_energy = 0.22
	fill.light_color = Color(0.65, 0.74, 0.92)
	fill.shadow_enabled = false
	add_child(fill)
	fx = FxScript.new()
	fx.name = "Fx"
	add_child(fx)
	map_root = MapScript.new()
	map_root.name = "Map"
	add_child(map_root)
	hud = HudScript.new()
	hud.main = self
	add_child(hud)
	_build_menu()
	_menu_camera()

func _menu_camera() -> void:
	menu_cam = Camera3D.new()
	menu_cam.fov = 70.0
	add_child(menu_cam)
	menu_cam.current = true

func _build_menu() -> void:
	menu_root = CanvasLayer.new()
	menu_root.layer = 5
	add_child(menu_root)
	hud.build_menu(menu_root)

func _process(delta: float) -> void:
	if state == "menu" and menu_cam != null:
		menu_angle += delta * 0.06
		var r := 88.0
		menu_cam.global_position = Vector3(cos(menu_angle) * r, 44.0, sin(menu_angle) * r)
		menu_cam.look_at(Vector3(0, 2, 0))
	if state == "playing":
		if drone_cd > 0.0:
			drone_cd -= delta
		if drone != null:
			if player == null or not is_instance_valid(player) or not player.alive:
				drone_detonate()
			elif hud != null:
				hud.update_drone(drone.global_position.y, drone.life)

func _physics_process(delta: float) -> void:
	if state != "playing":
		return
	match_time += delta
	for s in shells.duplicate():
		_update_shell(s, delta)
	for g in grenades.duplicate():
		_update_grenade(g, delta)
	if game_mode == "sandbox":
		_direct_sandbox(delta)
	elif game_mode == "m1":
		_direct_m1(delta)
	elif game_mode == "m2":
		_direct_m2(delta)
	_check_player_death()
	hud.update_objective(_objective_text())
	hud.update_counter(_counter_text())

func _check_player_death() -> void:
	if player == null or not is_instance_valid(player):
		return
	if player.alive:
		player_was_alive = true
		return
	if player_was_alive:
		player_was_alive = false
		respawn_t = 3.5
	respawn_t -= get_physics_process_delta_time()
	if respawn_t <= 0.0:
		if game_mode == "sandbox":
			respawn_player()
		else:
			end_match(false, "Бой проигран — командир погиб.\nУбито противника: " + str(kills))

func _alive_enemies() -> int:
	var n := 0
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_UA and s.health > 0:
			n += 1
	return n

func _alive_allies() -> int:
	var n := 0
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_RU and s.health > 0:
			n += 1
	return n

func _counter_text() -> String:
	if game_mode == "sandbox":
		return "ВОЛНА " + str(wave) + "   УБИТО " + str(kills)
	return "УБИТО " + str(kills)

func _objective_text() -> String:
	if game_mode == "sandbox":
		return "УНИЧТОЖЬ ВСЕХ ПРОТИВНИКОВ"
	if game_mode == "m1":
		if m1.get("ph", 0) == 0 or points.is_empty():
			return "ВЫСАДКА..."
		var done := 0
		for f in points:
			if f["owner_team"] == TEAM_RU:
				done += 1
		if done >= points.size():
			return "ВСЕ ПОЗИЦИИ ЗАХВАЧЕНЫ"
		var f: Dictionary = points[0] if points[0]["owner_team"] != TEAM_RU else points[1]
		var d := int(player.global_position.distance_to(f["pos"])) if player != null else 0
		return "ПОЗИЦИЯ " + str(done + 1) + "/2 — " + str(d) + " м" + ("   ЗАХВАТ " + str(int(f["progress"] / 6.0 * 100)) + "%" if f["progress"] > 0.0 else "")
	if game_mode == "m2":
		var ph: int = m2.get("ph", 0)
		if ph == 0:
			return "ВЫБЕРИ ТРАНСПОРТ"
		if ph != 5 or points.is_empty():
			return "ВЫДВИГАЕМСЯ К АЭРОДРОМУ" if ph < 7 else "ТАНКОВЫЙ БОЙ"
		if ph == 7:
			var left := 0
			for t in tanks:
				if t["team"] == TEAM_UA and t["hp"] > 0:
					left += 1
			return "УНИЧТОЖЬ ТАНКИ: " + str(left)
		if ph < 5:
			return "ВЫДВИГАЕМСЯ К АЭРОДРОМУ"
		var done2 := 0
		for f in points:
			if f["owner_team"] == TEAM_RU:
				done2 += 1
		if done2 >= points.size():
			return "ВСЕ ОБЪЕКТЫ ЗАХВАЧЕНЫ"
		var names := ["ТЕРМИНАЛ", "ВЫШКА", "АНГАР"]
		for i in points.size():
			if points[i]["owner_team"] != TEAM_RU:
				var d2 := int(player.global_position.distance_to(points[i]["pos"])) if player != null else 0
				return names[i] + " — " + str(d2) + " м" + ("   ЗАХВАТ " + str(int(points[i]["progress"] / 6.0 * 100)) + "%" if points[i]["progress"] > 0.0 else "")
	return ""

func _direct_sandbox(delta: float) -> void:
	if _alive_enemies() == 0:
		wave_t -= delta
		if wave_t <= 0.0:
			wave += 1
			wave_t = 3.0
			_next_wave()
	else:
		wave_t = 3.0

func _next_wave() -> void:
	var n := mini(3 + wave * 2, 10)
	for i in n:
		var a := randf() * TAU
		var r := randf_range(46.0, 56.0)
		var pos := Vector3(cos(a) * r, 0, sin(a) * r)
		_make_enemy(ENEMY_NAMES[i % ENEMY_NAMES.size()] + ("-" + str(wave) if i >= ENEMY_NAMES.size() else ""), pos, true)
	if wave >= 2:
		for i in mini(wave >> 1, 3):
			spawn_fpv()
	if _alive_allies() < 6:
		var cnt := 0
		for s in soldiers:
			if is_instance_valid(s) and s.team == TEAM_RU:
				cnt += 1
		if cnt < 10:
			_make_ally(ALLY_NAMES[cnt % ALLY_NAMES.size()], player.global_position + Vector3(randf_range(-4, 4), 0, randf_range(2, 5)))
	if player != null and is_instance_valid(player):
		player.reserve = mini(player.reserve + 60, 300)
		player.grenades = mini(player.grenades + 2, 6)
		player.health = minf(100.0, player.health + 30.0)
		hud.update_ammo(player.ammo, player.reserve)
	hud.flash_msg("ВОЛНА " + str(wave))
	say("Сокол", "Волна " + str(wave) + "! Держим периметр!")

func _direct_m1(delta: float) -> void:
	var o: Vector3 = map_root.msn_origin
	var ph: int = m1.get("ph", 0)
	if ph == 0:
		m1["t"] = m1.get("t", 0.0) + delta
		if map_root.truck != null:
			map_root.truck.position.z -= 9.0 * delta
			player.cam_shake = maxf(player.cam_shake, 0.05)
			_seat_allies(map_root.truck, 8)
		if m1["t"] > 1.5 and not m1.get("s1", false):
			m1["s1"] = true
			say("Сокол", "Выдвигаемся к позиции! Держитесь!")
		if m1["t"] > 5.0 and not m1.has("cin"):
			m1["cin"] = spawn_fpv(o + Vector3(-42, 16, 74))
			say("Ворон", "FPV слева! Ложись!")
		if map_root.truck != null:
			player.global_position = map_root.truck.global_position + Vector3(0, 0.9, -2.6)
			player.velocity = Vector3.ZERO
			player.cam.rotation.z = map_root.truck.rotation.z * 0.5
	elif ph == 2:
		m1["f"] = m1.get("f", 0.0) + delta
		var e := minf(1.0, m1["f"] / 1.7)
		var s := e * e * (3.0 - 2.0 * e)
		if map_root.truck != null:
			map_root.truck.rotation.z = -PI / 2.0 * s
			map_root.truck.position.y = 1.25 * s + sin(e * PI) * 0.8
			map_root.truck.position.x = 1.1 * s
			player.global_position = map_root.truck.global_position + Vector3(0, 0.9, -2.6)
			player.velocity = Vector3.ZERO
			player.cam.rotation.z = map_root.truck.rotation.z * 0.6
		player.cam_shake = maxf(player.cam_shake, 0.06)
		if m1["f"] > 1.9:
			player.cam.rotation.z = 0.0
			_m1_fight()
	elif ph == 3:
		if m1.get("art", false):
			art_t -= delta
			if art_t <= 0.0:
				art_t = randf_range(2.0, 4.0) if points[0]["owner_team"] != TEAM_RU else randf_range(5.0, 8.0)
				_fire_shell(player.global_position)
		fpv_t -= delta
		if fpv_t <= 0.0 and points[1]["owner_team"] != TEAM_RU:
			fpv_t = randf_range(24.0, 36.0)
			spawn_fpv()
		reinf_t -= delta
		if reinf_t <= 0.0:
			reinf_t = 50.0
			if _alive_allies() < 9:
				_reinforce(3)
		_update_capture(delta)

func _m1_crash() -> void:
	var tp: Vector3 = map_root.truck.global_position
	fx.explosion(tp + Vector3(-2, 1, 0))
	Sfx.play3d("metal", tp, 2.0, 1.0, 200.0)
	Sfx.play3d("explosion", tp, 0.0, 1.0, 200.0)
	player.cam_shake = 1.0
	m1["ph"] = 2
	m1["f"] = 0.0
	say("Сокол", "Попадание! Грузовик подбит!")

func _m1_fight() -> void:
	m1["ph"] = 3
	m1["art"] = true
	art_t = 7.0
	fpv_t = 28.0
	reinf_t = 45.0
	var o: Vector3 = map_root.msn_origin
	player.riding = false
	player.velocity = Vector3.ZERO
	player.global_position = o + Vector3(-3.2, 0.4, map_root.truck.position.z + 0.5)
	player.rotation.y = 0.0
	player.look_yaw = 0.0
	player.health = 80.0
	player.cam_shake = 0.9
	hud.damage_flash()
	_make_flags_points(map_root.msn_flags, ["ПОЗИЦИЯ 1", "ПОЗИЦИЯ 2"])
	var placed := 0
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_RU:
			s.global_position = o + Vector3(-2.4 - (placed % 2) * 1.6, 0.1, map_root.truck.position.z + 1.8 + (placed / 2) * 2.2)
			s.guard = false
			s.wound_state = ""
			if placed < 2 and s.health > 0:
				s.health = 28.0
				s.wound_state = "wnd"
				s.last_hit_pos = s.global_position + Vector3(3, 0, -3)
				s.last_hit_t = 4.0
			placed += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in 5:
		_make_enemy(ENEMY_NAMES[i], o + Vector3(-20 + i * 6.0, 0.1, -62), true)
	for i in 6:
		_make_enemy(ENEMY_NAMES[(i + 2) % ENEMY_NAMES.size()], o + Vector3(-5 + i * 6.0, 0.1, -118), true)
	hud.flash_msg("ВСТАВАЙ!")
	say("Сокол", "Живые есть? К бою! Артиллерия по нам!")

func _direct_m2(delta: float) -> void:
	var o: Vector3 = map_root.apt_origin
	var ph: int = m2.get("ph", 0)
	if map_root.heli != null:
		var rotor: Node3D = map_root.heli.get_meta("rotor")
		if rotor != null and ph >= 1 and ph <= 3:
			rotor.rotate_y(30.0 * delta)
	match ph:
		1:
			m2["t"] = m2.get("t", 0.0) + delta
			var e := minf(1.0, m2["t"] / 3.0)
			var s := e * e * (3.0 - 2.0 * e)
			map_root.heli.position.y = 14.0 * s
			if m2["t"] > 3.0:
				map_root.heli.position.z -= 17.0 * delta
			player.global_position = map_root.heli.global_position + Vector3(0, 0.6, 1.8)
			player.velocity = Vector3.ZERO
			player.cam.rotation.z = map_root.heli.rotation.z
			_seat_allies(map_root.heli, 8)
			if m2["t"] > 1.5 and not m2.get("s1", false):
				m2["s1"] = true
				say("Сокол", "Высота пятнадцать, идём на аэродром!")
			if map_root.heli.position.z <= o.z + 52.0:
				_heli_graze()
		2:
			map_root.heli.position.z -= 17.0 * delta
			player.global_position = map_root.heli.global_position + Vector3(0, 0.6, 1.8)
			player.velocity = Vector3.ZERO
			player.cam.rotation.z = map_root.heli.rotation.z
			player.cam_shake = maxf(player.cam_shake, 0.4)
			if hold_grab:
				hold_t += delta
				map_root.heli.rotation.z = lerpf(map_root.heli.rotation.z, 0.0, minf(1.0, delta * 2.0))
				if hold_t >= 3.0:
					m2["ph"] = 3
					m2["t2"] = 0.0
					m2["z0"] = map_root.heli.position.z
					hud.set_heli_hold(false)
					say("Сокол", "Держимся! Садимся на полосу!")
			else:
				hold_t = maxf(0.0, hold_t - delta * 0.5)
				m2["q"] = m2.get("q", 3.0) - delta
				if m2["q"] <= 0.0:
					_heli_fall()
		3:
			m2["t2"] = m2.get("t2", 0.0) + delta
			var e2 := minf(1.0, m2["t2"] / 6.0)
			var s2 := e2 * e2 * (3.0 - 2.0 * e2)
			map_root.heli.position.z = m2["z0"] + (-8.0 - m2["z0"]) * s2
			map_root.heli.position.y = 14.0 * (1.0 - s2 * s2)
			player.global_position = map_root.heli.global_position + Vector3(0, 0.6, 1.8)
			player.velocity = Vector3.ZERO
			if m2["t2"] > 6.2:
				_assault(o + Vector3(0, 0.4, map_root.heli.position.z + 5.5))
		4:
			m2["t"] = m2.get("t", 0.0) + delta
			map_root.truck.position.z -= 14.0 * delta
			player.global_position = map_root.truck.global_position + Vector3(0, 0.9, -2.6)
			player.velocity = Vector3.ZERO
			_seat_allies(map_root.truck, 8)
			if map_root.truck.position.z < o.z + 100.0 and not m2.get("s1", false):
				m2["s1"] = true
				say("Ворон", "Артиллерия! Не останавливаться!")
				for i in 3:
					_fire_shell(map_root.truck.global_position + Vector3(randf_range(-8, 8), 0, -12.0 - i * 6.0))
			if map_root.truck.position.z <= o.z + 62.0:
				_assault(o + Vector3(map_root.truck.position.x - 3.0, 0.4, map_root.truck.position.z + 4.0))
		5:
			if m2.get("art", false):
				art_t -= delta
				if art_t <= 0.0:
					art_t = randf_range(2.5, 4.5) if points[0]["owner_team"] != TEAM_RU else randf_range(5.0, 8.0)
					_fire_shell(player.global_position)
			fpv_t -= delta
			if fpv_t <= 0.0:
				fpv_t = randf_range(26.0, 38.0)
				spawn_fpv()
			reinf_t -= delta
			if reinf_t <= 0.0:
				reinf_t = 50.0
				if _alive_allies() < 9:
					_reinforce(3)
			_update_capture(delta)
		7:
			_tank_battle(delta)

func _heli_graze() -> void:
	m2["ph"] = 2
	m2["q"] = 3.0
	hold_t = 0.0
	map_root.heli.rotation.z = 0.2
	player.cam_shake = 1.2
	hud.set_heli_hold(true)
	Sfx.play3d("dive", map_root.heli.global_position, 0.0)
	Sfx.play3d("metal", map_root.heli.global_position, 0.0)
	fx.explosion(map_root.heli.global_position + Vector3(1.2, 1.9, 1.8))
	say("Ворон", "Попадание! Держись за перекладину!")

func _heli_fall() -> void:
	m2["ph"] = 9
	hud.set_heli_hold(false)
	player.riding = false
	player.global_position = map_root.heli.global_position + Vector3(1.3, 0.9, 2.7)
	player.velocity = Vector3(0, -2, 0)
	player.look_pitch = -0.4
	player.spawn_protect = 0.0
	player.take_damage(300.0, Vector3.UP, player.global_position)
	say("Сокол", "Ты выпал из вертолёта!")

func _seat_allies(veh: Node3D, count: int) -> void:
	var placed := 0
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_RU and placed < count:
			var side := 1.0 if placed % 2 == 1 else -1.0
			s.global_position = veh.global_position + Vector3(side * 1.6, 0.1, 0.5 + (placed / 2) * 1.6)
			s.velocity = Vector3.ZERO
			placed += 1

func _assault(spos: Vector3) -> void:
	m2["ph"] = 5
	m2["art"] = true
	art_t = 6.0
	fpv_t = 22.0
	reinf_t = 40.0
	player.riding = false
	player.global_position = spos
	player.look_yaw = PI
	player.rotation.y = PI
	_make_flags_points(map_root.apt_flags, ["ТЕРМИНАЛ", "ВЫШКА", "АНГАР"])
	var garrisons := [[36.0, -22.0, 5], [22.0, -56.0, 3], [-38.0, -40.0, 4], [0.0, -72.0, 8]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var ei := 0
	for g in garrisons:
		for i in int(g[2]):
			var x: float = g[0] - g[2] / 2.0 * 3.0 + i * 3.0
			_make_enemy(ENEMY_NAMES[ei % ENEMY_NAMES.size()], map_root.apt_origin + Vector3(x, 0.1, g[1]), true)
			ei += 1
	var placed := 0
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_RU:
			s.global_position = spos + Vector3((placed % 2) * 2.2 - 1.1, 0.1, 1.5 + (placed / 2) * 1.6)
			placed += 1
	hud.flash_msg("ШТУРМ")
	say("Сокол", "Высаживаемся! Штурм, вперёд!")

func choose_transport(kind: String) -> void:
	if state != "playing" or game_mode != "m2" or m2.get("ph", 0) != 0:
		return
	hud.show_transport_choice(false)
	var o: Vector3 = map_root.apt_origin
	if kind == "heli":
		m2["ph"] = 1
		m2["t"] = 0.0
		player.riding = true
		vehicle = map_root.heli
		say("Сокол", "Взлетаем! Идём на аэродром!")
	elif kind == "truck":
		m2["ph"] = 4
		m2["t"] = 0.0
		player.riding = true
		vehicle = map_root.truck
		map_root.truck.rotation = Vector3.ZERO
		map_root.truck.position = o + Vector3(0, 0, 214.0)
		player.global_position = map_root.truck.global_position + Vector3(0, 0.5, 2.0)
		say("Сокол", "Колонна тронулась, держись!")
	elif kind == "tank":
		_start_tank_battle()
	hud.flash_msg("ВЫДВИГАЕМСЯ К АЭРОДРОМУ")

func _start_tank_battle() -> void:
	m2["ph"] = 7
	tanks.clear()
	tank_ammo = 30
	tank_cd = 0.0
	tank_hp = 100.0
	var o: Vector3 = map_root.apt_origin
	var own: Node3D = map_root.make_tank(TEAM_RU)
	own.position = o + Vector3(0, 0, 205)
	add_child(own)
	tanks.append({"g": own, "team": TEAM_RU, "hp": 100.0, "cd": 0.0, "own": true})
	var fpos := [[-30.0, 205.0], [-15.0, 203.0], [15.0, 203.0], [30.0, 205.0], [0.0, 214.0]]
	for p in fpos:
		var t: Node3D = map_root.make_tank(TEAM_RU)
		t.position = o + Vector3(p[0], 0, p[1])
		add_child(t)
		tanks.append({"g": t, "team": TEAM_RU, "hp": 100.0, "cd": randf_range(2, 5), "own": false})
	var epos := [[-30.0, 95.0], [22.0, 80.0], [-12.0, 62.0], [35.0, 45.0], [-28.0, 28.0], [10.0, 12.0]]
	for p in epos:
		var t2: Node3D = map_root.make_tank(TEAM_UA)
		t2.position = o + Vector3(p[0], 0, p[1])
		t2.rotation.y = PI
		add_child(t2)
		tanks.append({"g": t2, "team": TEAM_UA, "hp": 100.0, "cd": randf_range(3, 7), "own": false})
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_RU:
			s.global_position = o + Vector3(randf_range(-10, 10), 0.1, 220.0)
	player.riding = true
	say("Сокол", "Танковый бой! Уничтожь их всех!")
	hud.flash_msg("ТАНКОВЫЙ БОЙ")
	hud.update_ammo(tank_ammo, 0)

func _tank_battle(delta: float) -> void:
	tank_cd -= delta
	var own_tank: Dictionary = {}
	for t in tanks:
		if t["own"]:
			own_tank = t
	if own_tank.is_empty() or not is_instance_valid(own_tank["g"]):
		return
	var tg: Node3D = own_tank["g"]
	var turret: Node3D = tg.get_meta("turret")
	player.global_position = tg.global_position + Vector3(0, 2.3, 0.3)
	player.velocity = Vector3.ZERO
	if player.look_delta.x != 0.0:
		var turn: float = player.look_delta.x * 0.003 * settings["sensitivity"]
		turret.rotation.y -= turn
		player.cam.rotation.y -= turn
		player.rotation.y -= turn
		player.look_delta.x = 0.0
	if player.look_delta.y != 0.0:
		player.cam.rotation.x = clampf(player.cam.rotation.x - player.look_delta.y * 0.003 * settings["sensitivity"], -0.5, 0.4)
		player.look_delta.y = 0.0
	var e_left := 0
	var nearest_e: Dictionary = {}
	var ne_d := 1e9
	for t in tanks:
		if not is_instance_valid(t["g"]):
			continue
		var gpos: Vector3 = t["g"].global_position
		if t["team"] == TEAM_UA and t["hp"] > 0:
			e_left += 1
			var d: float = gpos.distance_to(tg.global_position)
			if d < ne_d:
				ne_d = d
				nearest_e = t
			t["cd"] -= delta
			if t["cd"] <= 0.0 and d < 120.0:
				t["cd"] = randf_range(3.0, 7.0)
				_tank_fire(t, tg.global_position + Vector3(0, 1.2, 0), true)
		elif t["team"] == TEAM_RU and not t["own"] and t["hp"] > 0 and nearest_e.get("g") != null:
			var d2: float = gpos.distance_to(nearest_e["g"].global_position)
			if d2 > 55.0:
				t["g"].position.z -= 2.2 * delta
			t["cd"] -= delta
			if t["cd"] <= 0.0:
				t["cd"] = randf_range(4.0, 8.0)
				_tank_fire(t, nearest_e["g"].global_position + Vector3(0, 1.2, 0), false)
	if e_left > 0 and ne_d > 70.0:
		tg.position.z -= 2.6 * delta
	if player.firing and tank_cd <= 0.0 and tank_ammo > 0:
		tank_cd = 2.6
		tank_ammo -= 1
		hud.update_ammo(tank_ammo, 0)
		var fwd: Vector3 = -turret.global_transform.basis.z
		var from: Vector3 = turret.global_position + fwd * 3.5 + Vector3(0, 0.3, 0)
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, from + fwd * 300.0, 1)
		var hit = space.intersect_ray(q)
		var end: Vector3 = from + fwd * 300.0
		if not hit.is_empty():
			end = hit["position"]
		fx.tracer(from, end)
		fx.explosion(end)
		Sfx.play3d("explosion", end, -2.0, 1.2, 220.0)
		for t in tanks:
			if t["team"] == TEAM_UA and t["hp"] > 0 and is_instance_valid(t["g"]):
				var d3: float = end.distance_to(t["g"].global_position + Vector3(0, 1.2, 0))
				if d3 < 4.0:
					t["hp"] -= 70.0
				elif d3 < 7.0:
					t["hp"] -= 25.0
				if t["hp"] <= 0:
					_tank_destroyed(t)
		player.cam_shake = maxf(player.cam_shake, 0.7)
	if e_left == 0 and m2.get("ph", 0) == 7:
		say("Сокол", "Танки подбиты! Высаживаемся!")
		_assault(tg.global_position + Vector3(3.0, 0.4, 2.0))

func _tank_fire(t: Dictionary, target: Vector3, at_player: bool) -> void:
	var g: Node3D = t["g"]
	var turret: Node3D = g.get_meta("turret")
	var fwd: Vector3 = (target - (g.global_position + Vector3(0, 1.9, 0))).normalized()
	var from: Vector3 = g.global_position + Vector3(0, 1.9, 0) + fwd * 3.5
	fx.tracer(from, target)
	fx.explosion(target)
	Sfx.play3d("explosion", g.global_position, -4.0, 1.2, 220.0)
	if at_player:
		tank_hp -= randf_range(10.0, 16.0)
		player.cam_shake = maxf(player.cam_shake, 0.8)
		hud.damage_flash()
		if tank_hp <= 0:
			fx.explosion(player.global_position)
			end_match(false, "Танк уничтожен")
	else:
		for t2 in tanks:
			if t2["team"] == TEAM_UA and t2["hp"] > 0 and is_instance_valid(t2["g"]) and target.distance_to(t2["g"].global_position + Vector3(0, 1.2, 0)) < 5.0:
				t2["hp"] -= 34.0
				if t2["hp"] <= 0:
					_tank_destroyed(t2)

func _tank_destroyed(t: Dictionary) -> void:
	if not is_instance_valid(t["g"]):
		return
	fx.explosion(t["g"].global_position + Vector3(0, 1.5, 0))
	Sfx.play3d("explosion", t["g"].global_position, 0.0, 1.0, 220.0)
	t["g"].rotation.z = 0.12
	t["g"].position.y = -0.25
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.09, 0.08)
	for c in t["g"].get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_override = mat

func _make_flags_points(flags: Array, names: Array) -> void:
	points.clear()
	for i in flags.size():
		var f: Dictionary = flags[i]
		(f["flag"] as MeshInstance3D).material_override.albedo_color = Color(0.15, 0.34, 0.72)
		points.append({
			"name": names[i],
			"pos": f["pos"],
			"progress": 0.0,
			"radius": 8.0,
			"contested": false,
			"owner_team": TEAM_UA,
			"flag": f["flag"],
			"ring": f["ring"],
		})

func _update_capture(delta: float) -> void:
	for p in points:
		if p["owner_team"] == TEAM_RU:
			continue
		var enemy_near := false
		for s in soldiers:
			if is_instance_valid(s) and s.team == TEAM_UA and s.health > 0 and s.global_position.distance_to(p["pos"]) < 26.0:
				enemy_near = true
				break
		if player != null and is_instance_valid(player) and player.alive and player.global_position.distance_to(p["pos"]) < p["radius"] and not enemy_near:
			p["progress"] += delta
		else:
			p["progress"] = maxf(0.0, p["progress"] - delta * 0.5)
		if p["progress"] >= 6.0:
			p["owner_team"] = TEAM_RU
			p["progress"] = 0.0
			(p["flag"] as MeshInstance3D).material_override.albedo_color = Color(0.92, 0.92, 0.88)
			hud.flash_msg("ПОЗИЦИЯ ЗАХВАЧЕНА: " + p["name"])
			say("Сокол", "Позиция наша!")
			Sfx.play("captured", -4.0)
			if game_mode == "m1" and p == points[0]:
				m1["art"] = false
				_reinforce(2)
			var all_done := true
			for p2 in points:
				if p2["owner_team"] != TEAM_RU:
					all_done = false
			if all_done:
				if game_mode == "m1":
					end_match(true, "Миссия выполнена — обе позиции захвачены.\nУбито противника: " + str(kills))
				else:
					end_match(true, "Аэродром взят!\nУбито противника: " + str(kills))
				return
	advance_goal = Vector3.ZERO
	var best := 1e9
	for p in points:
		if p["owner_team"] != TEAM_RU and player != null:
			var d: float = player.global_position.distance_to(p["pos"])
			if d < best:
				best = d
				advance_goal = p["pos"]

func _fire_shell(near: Vector3) -> void:
	var a := randf() * TAU
	var r := randf_range(7.0, 22.0)
	var pos := near + Vector3(cos(a) * r, 0, sin(a) * r)
	pos.y = 0.05
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 2.4
	tor.outer_radius = 2.8
	ring.mesh = tor
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 0.25, 0.15, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	ring.position = pos + Vector3(0, 0.05, 0)
	add_child(ring)
	shells.append({"pos": pos, "t": 1.3, "ring": ring})
	Sfx.play3d("whistle", pos, -2.0, 1.0, 160.0)

func _update_shell(s: Dictionary, delta: float) -> void:
	s["t"] -= delta
	if s["ring"] != null and is_instance_valid(s["ring"]):
		var pulse := 1.0 + sin(match_time * 10.0) * 0.12
		s["ring"].scale = Vector3(pulse, 1, pulse)
	if s["t"] <= 0.0:
		var pos: Vector3 = s["pos"]
		if s["ring"] != null and is_instance_valid(s["ring"]):
			s["ring"].queue_free()
		shells.erase(s)
		fx.explosion(pos)
		Sfx.play3d("explosion", pos, 2.0, 1.0, 220.0)
		_boom_damage(pos, 9.0, 90.0, true, false)

func spawn_grenade(from: Vector3, vel: Vector3) -> void:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.07
	mesh.height = 0.14
	node.mesh = mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.15, 0.2, 0.12)
	node.material_override = m
	add_child(node)
	node.global_position = from
	grenades.append({"node": node, "vel": vel, "fuse": 2.2})

func _update_grenade(g: Dictionary, delta: float) -> void:
	g["vel"].y -= 16.0 * delta
	var node: Node3D = g["node"]
	node.global_position += g["vel"] * delta
	node.rotate_x(6.0 * delta)
	if node.global_position.y < 0.1:
		node.global_position.y = 0.1
		g["vel"].y *= -0.35
		g["vel"].x *= 0.65
		g["vel"].z *= 0.65
		if absf(g["vel"].y) < 0.5:
			g["vel"].y = 0.0
	g["fuse"] -= delta
	if g["fuse"] <= 0.0:
		var pos: Vector3 = node.global_position
		grenades.erase(g)
		node.queue_free()
		fx.explosion(pos)
		Sfx.play3d("explosion", pos, 2.0, 1.0, 200.0)
		_boom_damage(pos, 9.0, 80.0, false, true)

func _boom_damage(pos: Vector3, radius: float, dmg: float, hurt_ru: bool, hurt_ua: bool) -> void:
	for s in soldiers:
		if not is_instance_valid(s) or s.health <= 0:
			continue
		if s.team == TEAM_RU and not hurt_ru:
			continue
		if s.team == TEAM_UA and not hurt_ua:
			continue
		var d: float = pos.distance_to(s.global_position + Vector3(0, 1.0, 0))
		if d < radius:
			s.take_damage(dmg * (1.0 - d / radius) + 10.0, (s.global_position - pos).normalized(), pos)
	if player != null and is_instance_valid(player) and player.alive and not player.riding and not player.piloting:
		var dp: float = pos.distance_to(player.global_position + Vector3(0, 1.0, 0))
		if dp < radius:
			player.take_damage(dmg * 0.6 * (1.0 - dp / radius) + 8.0, (player.global_position - pos).normalized(), pos)

func spawn_fpv(from: Vector3 = Vector3.INF) -> Node3D:
	var k := DroneScript.new()
	k.main = self
	k.enemy = true
	add_child(k)
	var pos := from
	if pos == Vector3.INF:
		pos = player.global_position + Vector3(randf_range(-50, 50), 16.0, -95.0)
	k.global_position = pos
	k.setup()
	fpvs.append(k)
	say("Сокол", "FPV! В укрытие!")
	Sfx.play("click", -6.0)
	return k

func pick_fpv_target(pos: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := 1e9
	if player != null and is_instance_valid(player) and player.alive and not player.riding:
		bd = pos.distance_to(player.global_position) * 0.8
		best = player
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_RU and s.health > 0:
			var d: float = pos.distance_to(s.global_position)
			if d < bd:
				bd = d
				best = s
	return best

func fpv_detonated(k: Node3D, pos: Vector3) -> void:
	fpvs.erase(k)
	if k != null and is_instance_valid(k):
		k.queue_free()
	fx.explosion(pos)
	Sfx.play3d("explosion", pos, 2.0, 1.0, 200.0)
	if game_mode == "m1" and m1.get("ph", 0) < 2:
		_m1_crash()
		return
	_boom_damage(pos, 6.0, 100.0, true, false)

func _reinforce(n: int) -> void:
	var z := player.global_position.z + 55.0
	for i in n:
		_make_ally(ALLY_NAMES[randi() % ALLY_NAMES.size()], player.global_position + Vector3(randf_range(-10, 10), 0.1, 45.0))
	hud.flash_msg("ПОДКРЕПЛЕНИЕ ПРИБЫЛО")
	say("Сокол", "Подкрепление прибыло!")

func _make_soldier(team: int, char_id: String, sname: String, rng: RandomNumberGenerator) -> CharacterBody3D:
	var s := SoldierScript.new()
	s.main = self
	s.team = team
	s.display_name = sname
	s.skill = rng.randf_range(0.35, 1.0)
	add_child(s)
	s.setup(char_id, rng)
	return s

func _make_ally(sname: String, pos: Vector3) -> CharacterBody3D:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var s := _make_soldier(TEAM_RU, "vanguard", sname, rng)
	soldiers.append(s)
	s.global_position = pos
	s.order = "fol"
	s.follow_offset = Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
	return s

func _make_enemy(sname: String, pos: Vector3, guard: bool) -> CharacterBody3D:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var s := _make_soldier(TEAM_UA, "vanguard", sname, rng)
	soldiers.append(s)
	s.global_position = pos
	s.guard = guard
	s.home_pos = pos
	return s

func cmd_order(mode: String) -> void:
	if state != "playing":
		return
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_RU:
			s.order = mode
	if mode == "adv":
		hud.flash_msg("ВПЕРЁД")
		say("Сокол", "Вперёд! Пошли, пошли!")
	else:
		hud.flash_msg("КО МНЕ")
		say("Сокол", "Иду к тебе! Прикрой!")

func heal_ally() -> void:
	if state != "playing":
		return
	var best: CharacterBody3D = null
	var bd := 6.0
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_RU and s.health > 0:
			var d: float = player.global_position.distance_to(s.global_position)
			if d < bd and s.wound_state != "":
				bd = d
				best = s
	if best != null:
		best.wound_state = ""
		best.health = maxf(best.health, 0.0) + 40.0
		hud.flash_msg("ПЕРЕВЯЗАЛ: " + best.display_name)
		say(best.display_name, "Спасибо, командир!")
		return
	for s in soldiers:
		if is_instance_valid(s) and s.team == TEAM_RU and s.health > 0 and s.health < 80 and player.global_position.distance_to(s.global_position) < 6.0:
			s.health = minf(100.0, s.health + 40.0)
			hud.flash_msg("ЛЕЧУ: " + s.display_name)
			return
	hud.flash_msg("НЕТ РАНЕНЫХ РЯДОМ")

func try_spawn_drone() -> void:
	if state != "playing" or drone != null or drone_cd > 0.0:
		return
	if player == null or not is_instance_valid(player) or not player.alive:
		return
	if player.riding:
		return
	drone = DroneScript.new()
	drone.main = self
	add_child(drone)
	drone.global_position = player.global_position + Vector3(0, 2.0, 0) + (-player.transform.basis.z) * 0.9
	drone.setup()
	player.piloting = true
	player.move_vec = Vector2.ZERO
	player.velocity.x = 0.0
	player.velocity.z = 0.0
	if hud != null:
		hud.set_drone_mode(true)
	Sfx.play("click", -4.0)
	drone_cd = 40.0

func drone_detonate() -> void:
	if drone == null:
		return
	var pos: Vector3 = drone.global_position
	drone.queue_free()
	drone = null
	fx.explosion(pos)
	Sfx.play3d("explosion", pos, 2.0, 1.0, 180.0)
	for s in soldiers:
		if is_instance_valid(s) and s.health > 0 and s.team != TEAM_RU:
			var d: float = pos.distance_to(s.global_position + Vector3(0, 1.0, 0))
			if d < 7.0:
				s.take_damage(130.0 * (1.0 - d / 7.0), (s.global_position - pos).normalized(), pos)
	if player != null and is_instance_valid(player):
		player.piloting = false
		var dp: float = pos.distance_to(player.global_position + Vector3(0, 1.0, 0))
		if player.alive and dp < 12.0:
			player.cam_shake = maxf(player.cam_shake, clampf(1.6 - dp * 0.12, 0.3, 1.6))
		if player.cam != null:
			player.cam.current = true
	if hud != null:
		hud.set_drone_mode(false)

func start_match(mode: String) -> void:
	if state != "menu":
		return
	state = "playing"
	game_mode = mode
	match_time = 0.0
	kills = 0
	wave = 0
	wave_t = 4.0
	respawn_t = 0.0
	artillery = false
	art_t = 3.0
	reinf_t = 50.0
	fpv_t = 30.0
	hold_grab = false
	hold_t = 0.0
	vehicle = null
	m1 = {"ph": 0}
	m2 = {"ph": 0}
	respawn_enabled = false
	for s in soldiers:
		if is_instance_valid(s):
			s.queue_free()
	soldiers.clear()
	for k in fpvs:
		if is_instance_valid(k):
			k.queue_free()
	fpvs.clear()
	for sh in shells:
		if sh["ring"] != null and is_instance_valid(sh["ring"]):
			sh["ring"].queue_free()
	shells.clear()
	for g in grenades:
		if is_instance_valid(g["node"]):
			g["node"].queue_free()
	grenades.clear()
	if drone != null:
		drone.queue_free()
		drone = null
	if menu_root != null:
		menu_root.queue_free()
		menu_root = null
	if menu_cam != null:
		menu_cam.current = false
	hud.enter_match()
	_spawn_units()
	_ambience_start()

func _spawn_units() -> void:
	player = PlayerScript.new()
	player.name = "Player"
	player.main = self
	add_child(player)
	player.setup()
	player.spawn_protect = 4.0
	if game_mode == "sandbox":
		_spawn_sandbox()
	elif game_mode == "m1":
		_spawn_m1()
	elif game_mode == "m2":
		_spawn_m2()

func _spawn_sandbox() -> void:
	respawn_enabled = false
	player.global_position = Vector3(0, 0.4, 8)
	player.look_yaw = PI
	player.rotation.y = PI
	for i in 5:
		_make_ally(ALLY_NAMES[i], Vector3((i - 2) * 2.0, 0.1, 12.0))
	hud.flash_msg("ПЕСОЧНИЦА")

func _spawn_m1() -> void:
	var o: Vector3 = map_root.msn_origin
	player.global_position = o + Vector3(0.5, 0.4, 79.5)
	player.look_yaw = PI
	player.rotation.y = PI
	player.riding = true
	for i in 8:
		_make_ally(ALLY_NAMES[i], o + Vector3((2.2 if i % 2 == 1 else -2.2), 0.1, 79.0 + (i / 2) * 1.5))
	hud.flash_msg("МИССИЯ 1: ВЫСАДКА")
	say("Сокол", "Подъезжаем! Готовьтесь к высадке!")

func _spawn_m2() -> void:
	var o: Vector3 = map_root.apt_origin
	player.global_position = o + Vector3(0, 0.4, 214.0)
	player.look_yaw = PI
	player.rotation.y = PI
	for i in 8:
		_make_ally(ALLY_NAMES[i], o + Vector3(-8 + i * 2.2, 0.1, 218.0))
	hud.show_transport_choice(true)
	hud.flash_msg("ПЛОЩАДКА СБОРА")
	say("Сокол", "Выбирай транспорт, командир!")

func alive_of_team(team: int) -> int:
	var n := 0
	for s in soldiers:
		if is_instance_valid(s) and s.team == team and s.health > 0:
			n += 1
	if team == TEAM_RU and player != null and is_instance_valid(player) and player.health > 0:
		n += 1
	return n

func soldier_died(s: CharacterBody3D) -> void:
	if s.team == TEAM_UA:
		kills += 1
	hud.push_feed(s.display_name, s.team)

func end_match(win: bool, reason: String) -> void:
	if state != "playing":
		return
	state = "ended"
	player.riding = false
	Sfx.play("victory" if win else "defeat", -2.0)
	hud.show_end(win, reason)

func back_to_menu() -> void:
	state = "menu"
	game_mode = ""
	hud.set_heli_hold(false)
	hud.show_transport_choice(false)
	for s in soldiers:
		if is_instance_valid(s):
			s.queue_free()
	soldiers.clear()
	if player != null and is_instance_valid(player):
		player.queue_free()
	player = null
	for k in fpvs:
		if is_instance_valid(k):
			k.queue_free()
	fpvs.clear()
	for sh in shells:
		if sh["ring"] != null and is_instance_valid(sh["ring"]):
			sh["ring"].queue_free()
	shells.clear()
	for g in grenades:
		if is_instance_valid(g["node"]):
			g["node"].queue_free()
	grenades.clear()
	for t in tanks:
		if is_instance_valid(t["g"]):
			t["g"].queue_free()
	tanks.clear()
	points.clear()
	if drone != null:
		drone.queue_free()
		drone = null
	if map_root.truck != null:
		map_root.truck.rotation = Vector3.ZERO
		map_root.truck.position = map_root.msn_origin + Vector3(0, 0, 74)
	if map_root.heli != null:
		map_root.heli.position = map_root.apt_origin + Vector3(-14, 0, 196)
		map_root.heli.rotation = Vector3.ZERO
	_build_menu()
	_menu_camera()
	if menu_cam != null:
		menu_cam.current = true

func respawn_player() -> void:
	if state != "playing" or player == null or not is_instance_valid(player):
		return
	player.global_position = Vector3(randf_range(-5, 5), 0.4, randf_range(5, 10))
	player.velocity = Vector3.ZERO
	player.health = 100
	player.alive = true
	player.spawn_protect = 4.0
	respawn_t = 0.0
	player.revive_visual()
	Sfx.play("respawn", -6.0)

func _update_hud_points() -> void:
	pass

func _ambience_start() -> void:
	if get_node_or_null("Ambience") != null:
		return
	var amb := Sfx.make_player("ambience", true, -14.0)
	amb.name = "Ambience"
	amb.play()

func say(nm: String, text: String) -> void:
	hud.say(nm, text)

func save_settings() -> void:
	var f := FileAccess.open("user://settings.cfg", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))

func _load_settings() -> void:
	if FileAccess.file_exists("user://settings.cfg"):
		var f := FileAccess.open("user://settings.cfg", FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			if data is Dictionary:
				for k in data:
					settings[k] = data[k]
