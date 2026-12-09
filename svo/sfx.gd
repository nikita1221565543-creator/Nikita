extends Node

var pool := {}
var enabled := true

func play(name: String, volume_db := 0.0, pitch := 1.0) -> void:
	if not enabled:
		return
	var path := "res://audio/%s.wav" % name
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = "Master"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func play3d(name: String, pos: Vector3, volume_db := 0.0, pitch := 1.0, max_dist := 80.0) -> void:
	if not enabled:
		return
	var path := "res://audio/%s.wav" % name
	if not ResourceLoader.exists(path):
		return
	var tree := get_tree()
	if tree == null or tree.current_scene == null:
		return
	var stream: AudioStream = load(path)
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = max_dist
	p.unit_size = 12.0
	tree.current_scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

func make_player(name: String, loop := false, volume_db := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = get_stream(name, loop)
	p.volume_db = volume_db
	add_child(p)
	return p

func get_stream(name: String, loop := false) -> AudioStream:
	var path := "res://audio/%s.wav" % name
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path)
	if loop and stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = stream.data.size() / 2
	return stream
