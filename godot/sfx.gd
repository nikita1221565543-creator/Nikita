class_name Sfx

const RATE := 22050

static func engine_loop() -> AudioStreamWAV:
	var loop_frames := 1600
	var samples := PackedFloat32Array()
	samples.resize(loop_frames)
	var harmonics := [0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0]
	var amps := [0.4, 0.5, 0.32, 0.2, 0.14, 0.08, 0.05]
	var base := float(RATE) / float(loop_frames)
	var lp := 0.0
	for i in loop_frames:
		var t := float(i) / float(RATE)
		var v := 0.0
		for k in harmonics.size():
			v += amps[k] * sin(TAU * base * harmonics[k] * t)
		var th := float(i) / float(loop_frames)
		var fire := pow(maxf(sin(TAU * th), 0.0), 2.0)
		v += fire * 0.45
		var white := randf() * 2.0 - 1.0
		lp = lp * 0.965 + white * 0.035
		v += lp * 2.4
		v *= 0.82 + 0.18 * sin(TAU * th * 2.0)
		samples[i] = v * 0.42
	return _to_wav(samples, true)

static func wind_loop() -> AudioStreamWAV:
	var n := RATE
	var samples := PackedFloat32Array()
	samples.resize(n)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in n:
		var white := randf() * 2.0 - 1.0
		lp1 = lp1 * 0.985 + white * 0.015
		lp2 = lp2 * 0.93 + lp1 * 0.07
		var th := float(i) / float(n)
		samples[i] = (lp2 * 5.0 + lp1 * 1.5) * (0.85 + 0.15 * sin(TAU * th))
	for i in n:
		samples[i] = clampf(samples[i], -0.6, 0.6)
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
