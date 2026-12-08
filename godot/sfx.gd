class_name Sfx

const RATE := 22050

static func engine_loop() -> AudioStreamWAV:
	var loop_frames := 1200
	var samples := PackedFloat32Array()
	samples.resize(loop_frames)
	var harmonics := [1.0, 2.0, 3.0, 4.0, 5.5, 7.0]
	var amps := [0.55, 0.3, 0.22, 0.16, 0.1, 0.06]
	var base := float(RATE) / float(loop_frames)
	for i in loop_frames:
		var t := float(i) / float(RATE)
		var v := 0.0
		for k in harmonics.size():
			v += amps[k] * sin(TAU * base * harmonics[k] * t)
		var th := float(i) / float(loop_frames)
		v *= 0.85 + 0.15 * sin(TAU * th)
		samples[i] = v * 0.5
	return _to_wav(samples, true)

static func skid_loop() -> AudioStreamWAV:
	var n := RATE / 2
	var samples := PackedFloat32Array()
	samples.resize(n)
	var prev := 0.0
	for i in n:
		var white := randf() * 2.0 - 1.0
		prev = prev * 0.92 + white * 0.08
		samples[i] = prev * 6.0
	for i in n:
		samples[i] = clampf(samples[i], -0.8, 0.8)
	return _to_wav(samples, true)

static func crash() -> AudioStreamWAV:
	var n := int(RATE * 0.5)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var decay := exp(-t * 9.0)
		var white := randf() * 2.0 - 1.0
		lp = lp * 0.85 + white * 0.15
		var thump := sin(TAU * 55.0 * t) * exp(-t * 12.0) * 0.9
		var crunch := (white * 0.7 + lp * 2.2) * decay
		samples[i] = clampf(crunch * 0.7 + thump * 0.5, -1.0, 1.0)
	return _to_wav(samples, false)

static func glass() -> AudioStreamWAV:
	var n := int(RATE * 0.6)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for k in 26:
		var f := randf_range(1800.0, 6500.0)
		var start := randi() % int(RATE * 0.25)
		var dur := int(RATE * randf_range(0.04, 0.12))
		var amp := randf_range(0.1, 0.28)
		for i in dur:
			var idx := start + i
			if idx >= n:
				break
			var t := float(i) / float(RATE)
			samples[idx] += sin(TAU * f * t) * amp * exp(-t * 60.0)
	for i in int(RATE * 0.1):
		samples[i] += (randf() * 2.0 - 1.0) * 0.25 * exp(-float(i) / RATE * 40.0)
	for i in n:
		samples[i] = clampf(samples[i], -1.0, 1.0)
	return _to_wav(samples, false)

static func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
