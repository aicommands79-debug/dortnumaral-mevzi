extends RefCounted
## Original sound bank. Render once, then play cached PCM without per-frame synthesis.

const DURATIONS := {
	"forest": 13.0, "building": 7.0, "rain": 9.0, "mist": 11.0, "title": 21.0,
	"beat": 0.30, "radio": 0.45, "switch": 0.12, "tea": 0.85, "impact": 1.65,
	"siren": 7.0, "uplink": 1.0, "footsteps": 1.65, "siege": 10.0,
	"scrape": 1.32, "breath": 1.80, "electrical": 0.59, "scare": 0.74,
	"cup": 1.30, "tape": 2.15, "knock": 1.70, "answer": 2.10, "dawn": 3.72,
	"board_a": 0.41, "board_b": 0.36, "board_c": 0.39, "creak": 1.13, "drip": 0.54
}
const LOOPED := ["forest", "building", "rain", "mist", "title"]
const BOARDS := {"board_a": 98.0, "board_b": 121.0, "board_c": 105.0}
const BELL_TIMES := [1.1, 2.16, 5.4, 11.1, 12.16, 15.4]
const BELL_NOTES := [277.18, 415.3, 261.63, 138.59, 207.65, 246.94]
static var _bank: Dictionary[String, AudioStreamWAV] = {}


static func bank() -> Dictionary[String, AudioStreamWAV]:
	if _bank.is_empty():
		for kind: String in DURATIONS:
			_bank[kind] = _make_sample(kind)
	return _bank


# A pair of close taps and a late third, heard first through the desk and later on tape.
static func _pattern(t: float, body: float, texture: float) -> float:
	var age := t
	var weight := 0.94
	if t >= 0.86:
		age -= 0.86
		weight = 0.78
	elif t >= 0.21:
		age -= 0.21
		weight = 0.58
	var thump := 0.43 * sin(TAU * body * age) + 0.21 * sin(TAU * body * 1.63 * age)
	return weight * (thump * exp(-age * 17.0) + texture * 0.8 * exp(-age * 60.0)) * smoothstep(0.0, 0.002, age)


static func _title_wave(t: float, air: float) -> float:
	# The dawn bells, stretched and detuned. The last echo turns towards the opening drone.
	var orbit := t * TAU / 21.0
	var drift := 0.38 * sin(orbit * 3.0)
	var pedal := 0.10 * sin(t * TAU * 69.286 + drift) + 0.045 * sin(t * TAU * 138.62 - drift)
	var swell := 0.61 + 0.22 * sin(orbit * 2.0) - 0.15 * cos(orbit)
	var level := pedal * swell + air * 0.085
	for i in BELL_TIMES.size():
		var age: float = t - BELL_TIMES[i]
		if age < 0.0 or age > 5.4:
			continue
		var phase: float = TAU * BELL_NOTES[i] * age
		var envelope := smoothstep(0.0, 0.29, age) * exp(-age * 0.69) * smoothstep(0.0, 0.65, 5.4 - age)
		level += (0.139 * sin(phase + drift) + 0.073 * sin(phase * 1.003 - drift) + 0.026 * sin(phase * 2.006)) * envelope
	return level


static func _make_sample(kind: String) -> AudioStreamWAV:
	var length: float = DURATIONS[kind]
	var looped := kind in LOOPED
	var rate := 12000 if looped or kind in ["siege", "siren"] else 22050
	var count := roundi(length * rate)
	var overlap := roundi(rate * 0.22) if looped else 0
	var samples := PackedByteArray()
	samples.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(kind.hash())
	var low := 0.0
	var mid := 0.0
	var previous := 0.0
	var droplet := 0.0
	var pitch := 0.0
	var board_pitch: float = BOARDS.get(kind, 100.0)
	for index in count + overlap:
		var time := float(index) / rate
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.016)
		mid = lerpf(mid, white, 0.31)
		var edge := white - previous
		previous = white
		var sample := 0.0
		match kind:
			"title":
				sample = _title_wave(time, low)
			"forest":
				var gust := 0.55 + 0.22 * sin(time * TAU / length) + 0.14 * sin(time * TAU * 3.0 / length)
				var chirp := pow(maxf(0.0, sin(time * 3.7)), 17.0) * pow(maxf(0.0, sin(time * 19.0)), 2.0)
				sample = (low * 1.36 + mid * 0.064) * gust + sin(time * 20111.0) * chirp * 0.026
			"building":
				sample = sin(time * TAU * 50.0) * 0.105 + sin(time * TAU * 100.0) * 0.035 + low * 0.39
				sample += 0.025 * sin(TAU * time * 149.0 + sin(time * 2.11))
			"rain":
				# Scattered impacts on sheet metal, over a diffuse wash.
				if white > 0.989:
					droplet = rng.randf_range(0.04, 0.21)
					pitch = rng.randf_range(430.0, 1810.0) * TAU
				droplet *= 0.983
				sample = (mid * 0.21 + white * 0.038 + low * 0.5) * (0.84 + 0.15 * sin(time * 1.43))
				sample += droplet * sin(time * pitch)
			"mist":
				var swell := 0.59 + 0.32 * sin(TAU * time / length)
				var tone := sin(TAU * time * 63.0) + 0.42 * sin(TAU * time * 63.91)
				sample = (0.085 * tone + low * 0.52 + 0.033 * sin(TAU * time * 126.0)) * swell
			"beat":
				var second := maxf(0.0, time - 0.115)
				sample = sin(time * TAU * 52.0) * exp(-time * 35.0)
				sample += sin(second * TAU * 42.0) * exp(-second * 37.0) * 0.55
			"radio":
				var squelch := smoothstep(0.04, 0.075, time) * (1.0 - smoothstep(0.22, 0.33, time))
				sample = (mid - low) * (0.10 + squelch * 0.29) + sin(time * TAU * 831.0) * 0.085 * exp(-time * 12.0)
				sample += 0.25 * edge * exp(-absf(time - 0.347) * 210.0)
			"switch":
				sample = (white * 0.32 + sin(time * TAU * 180.0) * 0.3) * exp(-time * 46.0)
				sample += mid * 0.35 * exp(-absf(time - 0.046) * 130.0)
			"tea":
				sample = low * 1.1 + sin(time * (2600.0 - time * 715.0)) * 0.085 + mid * 0.06
			"impact":
				sample = low * 1.22 * exp(-time * 2.0) + sin(time * TAU * 43.0) * exp(-time * 4.2) * 0.43
			"siren":
				var phase := time * 3050.0 - sin(time * 2.15) * 440.0
				sample = 0.35 * sin(phase) + 0.14 * sin(phase * 2.0) + 0.07 * sin(phase * 3.0)
			"uplink":
				var gate := smoothstep(0.0, 0.006, fmod(time, 0.25)) * (1.0 - smoothstep(0.18, 0.20, fmod(time, 0.25)))
				sample = sin(time * (4500.0 + floor(time * 4.0) * 920.0)) * gate * 0.23
			"footsteps":
				var step := time
				if time >= 1.04:
					step -= 1.04
				elif time >= 0.477:
					step -= 0.477
				sample = (low * 1.5 + 0.32 * sin(step * 820.0) + 0.10 * white) * exp(-step * 15.0) * smoothstep(0.0, 0.004, step)
			"board_a", "board_b", "board_c":
				var sole := maxf(0.0, time - 0.048)
				sample = (low * 1.2 + 0.36 * sin(time * TAU * (board_pitch - 45.0 * time))) * exp(-time * 21.0)
				sample += (mid * 0.31 + 0.22 * sin(TAU * board_pitch * 2.43 * sole)) * exp(-sole * 25.0) * smoothstep(0.0, 0.014, sole)
			"siege":
				var hit := fmod(time + sin(time * 0.41) * 0.5, 2.13)
				sample = sin(time * TAU * 35.0) * exp(-hit * 3.8) * 0.52 * smoothstep(0.0, 0.02, hit) + low * 1.65 + mid * 0.06
			"scrape":
				var ridge := exp(-pow((time - 0.43) * 2.8, 2.0))
				sample = (mid * 0.36 + edge * 0.05 + sin(time * 1610.0 - sin(time * 27.0) * 6.0) * 0.16) * ridge
			"breath":
				var inhale := exp(-pow((time - 0.68) * 2.7, 2.0))
				sample = (low * 1.75 + white * 0.027 + sin(time * 541.0 + sin(time * 21.0)) * 0.039) * inhale
			"electrical":
				sample = (edge * 0.21 + sin(time * TAU * 112.0) * 0.19) * pow(absf(sin(time * 114.0)), 3.0) * exp(-time * 5.9)
			"scare":
				var hit := exp(-time * 7.8)
				var voice := sin(time * (1640.0 - time * 1100.0) + sin(time * 118.0) * 2.9)
				sample = hit * (low * 1.55 + voice * 0.36 + edge * 0.11 + sin(time * TAU * 62.0) * 0.36)
			"cup":
				var clink := time if time < 0.115 else time - 0.115
				var ring := 0.19 * sin(TAU * 1108.7 * clink) + 0.085 * sin(TAU * 2548.0 * clink)
				sample = (ring * exp(-clink * 6.2) + mid * 0.26 * exp(-clink * 95.0)) * smoothstep(0.0, 0.002, clink)
				sample += 0.33 * sin(TAU * 217.0 * time) * exp(-time * 19.0)
			"tape", "answer":
				var offset := 0.36 if kind == "tape" else 0.17
				var flutter := sin(time * 32.0) * 0.0006 + 0.0025 * sin(time * 7.5)
				sample = (mid - low) * (0.065 + 0.09 * exp(-absf(time - offset) * 8.0))
				sample += (0.31 * mid + 0.16 * sin(TAU * time * 241.0)) * exp(-absf(time - 0.041) * 61.0)
				if time > offset:
					sample += _pattern(time - offset + flutter, 339.0 if kind == "tape" else 225.0, mid) * 0.62
				sample += mid * 0.34 * exp(-absf(time - length + 0.12) * 85.0)
			"knock":
				sample = _pattern(time, 142.0, mid)
			"dawn":
				for bell in 3:
					var age := time - (0.0 if bell == 0 else (0.21 if bell == 1 else 0.86))
					if age > 0.0:
						var note := 277.18 if bell == 0 else (415.30 if bell == 1 else 261.63)
						var bell_tone := 0.17 * sin(TAU * note * age) + 0.075 * sin(TAU * note * 2.003 * age)
						sample += bell_tone * smoothstep(0.0, 0.061, age) * exp(-age * 1.24)
			"creak":
				var rub := sin(TAU * time * (257.0 - time * 42.0) + 3.1 * sin(time * 71.0))
				sample = (mid * 0.12 + 0.13 * rub + 0.06 * sin(time * 455.0)) * sin(PI * time / length) * (0.65 + 0.3 * sin(time * 16.0))
			"drip":
				sample = (0.21 * sin(TAU * time * (553.0 + 1870.0 * time)) + 0.09 * mid) * exp(-time * 24.0)
		var offset := index * 2
		if not looped:
			sample *= smoothstep(0.0, 0.0035, time) * smoothstep(0.0, 0.038, length - time)
		elif index >= count:
			# Crossfade the trailing texture over the head, retaining the full loop length.
			offset = (index - count) * 2
			var first := float(samples.decode_s16(offset)) / 32767.0
			sample = lerpf(sample, first, smoothstep(0.0, overlap, index - count))
		samples.encode_s16(offset, roundi(clampf(sample, -0.94, 0.94) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = samples
	if looped:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	return wav
