extends Node3D

const SoldierScript := preload("res://soldier.gd")
const PlayerScript := preload("res://player.gd")
const MapScript := preload("res://map_builder.gd")
const HudScript := preload("res://hud.gd")
const FxScript := preload("res://fx.gd")
const DroneScript := preload("res://drone.gd")

const TEAM_RU := 0
const TEAM_UA := 1
const ALLY_NAMES := ["Медведь", "Скиф", "Витязь", "Кречет", "Тайфун"]
const ENEMY_NAMES := ["Волков", "Кобра", "Шакал", "Ворон", "Тайга", "Скат"]

var fx: Node3D
var hud: CanvasLayer
var map_root: Node3D
var player: CharacterBody3D
var soldiers: Array = []
var points: Array = []
var tickets := [40, 40]
var state := "menu"
var match_time := 0.0
const GRACE_TIME := 5.0
var menu_cam: Camera3D
var menu_angle := 0.0
var settings := {"sensitivity": 1.0, "shadows": true, "fx_quality": 1.0}
var menu_root: CanvasLayer
var drone: Node3D
var drone_cd := 0.0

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
	points = map_root.points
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

func try_spawn_drone() -> void:
	if state != "playing" or drone != null or drone_cd > 0.0:
		return
	if player == null or not is_instance_valid(player) or not player.alive:
		return
	drone = DroneScript.new()
	drone.main = self
	add_child(drone)
	drone.global_position = player.global_position + Vector3(0, 1.3, 0) + (-player.transform.basis.z) * 1.2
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

func start_match() -> void:
	if state != "menu":
		return
	state = "playing"
	match_time = 0.0
	tickets = [40, 40]
	for p in points:
		p.owner_team = -1
		p.progress = 0.5
		p.hold_blue = 0.0
		p.hold_red = 0.0
	if menu_root != null:
		menu_root.queue_free()
		menu_root = null
	if menu_cam != null:
		menu_cam.current = false
	_spawn_units()
	hud.enter_match()
	_ambience_start()

func _spawn_units() -> void:
	player = PlayerScript.new()
	player.name = "Player"
	player.main = self
	add_child(player)
	player.setup()
	player.spawn_protect = 5.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261208
	var blue_spawns: Array = map_root.blue_spawns
	var red_spawns: Array = map_root.red_spawns
	for i in 5:
		var s := _make_soldier(TEAM_RU, "vanguard", ALLY_NAMES[i], rng)
		s.global_position = blue_spawns[i % blue_spawns.size()]
		soldiers.append(s)
	for i in 6:
		var s := _make_soldier(TEAM_UA, "vanguard", ENEMY_NAMES[i], rng)
		s.global_position = red_spawns[i % red_spawns.size()]
		soldiers.append(s)

func _make_soldier(team: int, char_id: String, sname: String, rng: RandomNumberGenerator) -> CharacterBody3D:
	var s := SoldierScript.new()
	s.main = self
	s.team = team
	s.display_name = sname
	s.skill = rng.randf_range(0.35, 1.0)
	add_child(s)
	s.setup(char_id, rng)
	return s

func alive_of_team(team: int) -> int:
	var n := 0
	for s in soldiers:
		if is_instance_valid(s) and s.team == team and s.health > 0:
			n += 1
	if team == TEAM_RU and player != null and is_instance_valid(player) and player.health > 0:
		n += 1
	return n

func soldier_died(s: CharacterBody3D) -> void:
	tickets[s.team] = maxi(0, tickets[s.team] - 1)
	hud.push_feed(s.display_name, s.team)
	_check_win()

func _physics_process(delta: float) -> void:
	if state != "playing":
		return
	match_time += delta
	for p in points:
		var blue := 0
		var red := 0
		if player != null and is_instance_valid(player) and player.health > 0 and player.global_position.distance_to(p.pos) < p.radius:
			blue += 1
		for s in soldiers:
			if is_instance_valid(s) and s.health > 0 and s.global_position.distance_to(p.pos) < p.radius:
				if s.team == TEAM_RU:
					blue += 1
				else:
					red += 1
		var prev_owner: int = p.owner_team
		if blue > 0 and red == 0:
			p.progress += delta * 0.28 * minf(blue, 3.0)
		elif red > 0 and blue == 0:
			p.progress -= delta * 0.28 * minf(red, 3.0)
		p.progress = clampf(p.progress, 0.0, 1.0)
		p.contested = blue > 0 and red > 0
		if p.progress >= 1.0:
			p.owner_team = TEAM_RU
			p.hold_blue += delta
			p.hold_red = 0.0
		elif p.progress <= 0.0:
			p.owner_team = TEAM_UA
			p.hold_red += delta
			p.hold_blue = 0.0
		else:
			p.hold_blue = 0.0
			p.hold_red = 0.0
		if prev_owner != p.owner_team and p.owner_team != -1:
			var idx := points.find(p)
			hud.point_flash(idx, p.owner_team)
			Sfx.play("captured", -4.0)
			_check_win()
	_update_hud_points()

func owns_both(team: int) -> bool:
	for p in points:
		if p.owner_team != team:
			return false
	return true

func _check_win() -> void:
	if state != "playing":
		return
	if owns_both(TEAM_RU):
		end_match(true, "Точки A и B захвачены")
	elif owns_both(TEAM_UA):
		end_match(false, "Противник удерживает A и B")
	elif tickets[TEAM_RU] <= 0:
		end_match(false, "Отряд уничтожен")
	elif tickets[TEAM_UA] <= 0:
		end_match(true, "Противник потерял все резервы")

func end_match(win: bool, reason: String) -> void:
	state = "ended"
	Sfx.play("victory" if win else "defeat", -2.0)
	hud.show_end(win, reason)

func back_to_menu() -> void:
	state = "menu"
	for s in soldiers:
		if is_instance_valid(s):
			s.queue_free()
	soldiers.clear()
	if player != null and is_instance_valid(player):
		player.queue_free()
	player = null
	for p in points:
		p.owner_team = -1
		p.progress = 0.5
		p.hold_blue = 0.0
		p.hold_red = 0.0
	tickets = [40, 40]
	hud.exit_match()
	_build_menu()
	_menu_camera()
	if menu_cam != null:
		menu_cam.current = true

func respawn_player() -> void:
	if state != "playing" or player == null or not is_instance_valid(player):
		return
	var sp: Vector3 = map_root.pick_spawn(TEAM_RU)
	player.global_position = sp
	player.velocity = Vector3.ZERO
	player.health = 100
	player.alive = true
	player.spawn_protect = 4.0
	player.revive_visual()
	Sfx.play("respawn", -6.0)

func respawn_soldier(s: CharacterBody3D) -> void:
	if state != "playing" or not is_instance_valid(s):
		return
	var sp: Vector3 = map_root.pick_spawn(s.team)
	s.global_position = sp
	s.velocity = Vector3.ZERO
	s.health = 100
	s.alive = true
	s.spawn_protect = 2.5
	s.revive_visual()

func _update_hud_points() -> void:
	hud.update_points(points, tickets, player)

func _ambience_start() -> void:
	if get_node_or_null("Ambience") != null:
		return
	var amb := Sfx.make_player("ambience", true, -14.0)
	amb.name = "Ambience"
	amb.play()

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
