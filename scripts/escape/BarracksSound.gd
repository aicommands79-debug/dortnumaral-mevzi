extends RefCounted

const RATE: int = 16000
static var _streams: Dictionary[String, AudioStreamWAV] = {}


static func render(kind: String) -> AudioStreamWAV:
	if _streams.has(kind):
		return _streams[kind]
	var duration := 0.30
	match kind:
		"room":
			duration = 10.0
		"rescue":
			duration = 2.60
		"impact_sentry", "impact_listener":
			duration = 1.63
		"arrival_sentry", "arrival_listener":
			duration = 1.98
		"sentry", "listener":
			duration = 0.82
		"latch":
			duration = 0.70
		"drag":
			duration = 0.39
	var frame_count := roundi(duration * float(RATE))
	var wave := PackedByteArray()
	wave.resize(frame_count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 197307 ^ kind.hash()
	var low: float = 0.0
	var mid: float = 0.0
	for frame: int in frame_count:
		var seconds := float(frame) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.061)
		mid = lerpf(mid, white, 0.26)
		var level := 0.0
		match kind:
			"room":
				var loop_edge := smoothstep(0.0, 0.07, minf(seconds, duration - seconds))
				# Two unstable ballasts over a slowly cycling ventilation fan.
				var fan := 0.68 + 0.22 * sin(TAU * 0.1 * seconds) + 0.10 * sin(TAU * 0.3 * seconds)
				level = 0.11 * sin(TAU * 49.8 * seconds) + 0.062 * sin(TAU * 50.2 * seconds)
				level += 0.036 * sin(TAU * 118.0 * seconds + 0.36 * sin(TAU * 0.4 * seconds))
				level += (low * 0.46 + mid * 0.05) * loop_edge * fan
				level += 0.095 * fan * sin(TAU * 71.4 * seconds)
			"boot":
				var heel := exp(-seconds * 18.0)
				var sole_t := maxf(seconds - 0.043, 0.0)
				var sole := exp(-sole_t * 31.0) * smoothstep(0.043, 0.06, seconds)
				level = (0.47 * low + 0.33 * sin(TAU * 90.0 * seconds)) * heel
				level += (0.23 * low + 0.12 * white) * sole
				# Short concrete return, after the heel and sole.
				var reflection := maxf(0.0, seconds - 0.094)
				level += (mid * 0.14 + sin(TAU * 167.0 * reflection) * 0.065) * smoothstep(0.0, 0.006, reflection) * exp(-reflection * 23.0)
			"drag":
				var scrape := smoothstep(0.018, 0.090, seconds) * (1.0 - smoothstep(0.15, 0.36, seconds))
				level = (0.35 * mid + 0.24 * white + 0.14 * sin(TAU * 274.0 * seconds)) * scrape
				level += (0.32 * low + 0.22 * sin(TAU * 69.0 * seconds)) * exp(-seconds * 14.0)
			"creak":
				level = (0.37 * low + 0.14 * sin(TAU * 570.0 * seconds + 3.7 * sin(TAU * 19.0 * seconds)))
				level *= exp(-seconds * 9.2)
			"latch":
				var first := exp(-19.0 * seconds)
				var knock_t := maxf(seconds - 0.30, 0.0)
				var knock := smoothstep(0.30, 0.312, seconds) * exp(-knock_t * 23.0)
				level = (sin(TAU * 662.0 * seconds) * 0.18 + 0.42 * mid) * first
				level += (0.29 * sin(TAU * 126.0 * seconds) + 0.28 * white) * knock
			"sentry", "arrival_sentry":
				var rasp := smoothstep(0.04, 0.19, seconds) * exp(-seconds * (1.65 if kind == "sentry" else 0.68))
				var throat := sin(TAU * (243.0 - 32.0 * seconds) * seconds + sin(TAU * 27.0 * seconds) * 3.2)
				var dissonance := sin(TAU * (312.0 - 39.0 * seconds) * seconds)
				level = (throat * 0.29 + dissonance * 0.18 + mid * 0.44) * rasp
			"listener", "arrival_listener":
				var inhalation := smoothstep(0.0, 0.18, seconds) * exp(-seconds * 1.2)
				var modulation := 0.72 + 0.28 * sin(TAU * 7.4 * seconds)
				var timber := sin(TAU * (84.0 - 7.0 * seconds) * seconds + mid * 2.1)
				level = (timber * 0.21 + low * 0.42 + white * 0.26) * modulation * inhalation
			"rescue":
				var signal_window := smoothstep(0.15, 0.19, seconds) * (1.0 - smoothstep(0.36, 0.40, seconds))
				var second_pulse := smoothstep(0.67, 0.70, seconds) * (1.0 - smoothstep(0.89, 0.93, seconds))
				level = sin(TAU * 745.0 * seconds) * (signal_window + 0.75 * second_pulse) * 0.25
				level += (0.50 * low + 0.16 * white) * exp(-seconds * 1.8)
				for entry: float in [0.06, 0.36, 0.47, 0.65, 0.96, 1.19]:
					var age := seconds - entry
					if age >= 0.0 and age < 0.18:
						level += (0.35 * low + 0.28 * sin(TAU * 73.0 * age)) * smoothstep(0.0, 0.011, age) * exp(-age * 19.0)
			"impact_sentry", "impact_listener":
				var growl_t := maxf(seconds - 0.12, 0.0)
				var impact_t := maxf(seconds - 0.30, 0.0)
				var growl := smoothstep(0.12, 0.17, seconds) * exp(-growl_t * 3.2)
				var slam := smoothstep(0.296, 0.304, seconds) * exp(-impact_t * 16.0)
				var pitch := 613.0 if kind == "impact_sentry" else 268.0
				var shriek := sin(TAU * (pitch - 103.0 * growl_t) * growl_t + 3.2 * mid)
				var throat := sin(TAU * 126.0 * growl_t + sin(TAU * 39.0 * growl_t) * 1.8)
				level = (0.44 * shriek + 0.29 * throat + 0.53 * mid) * growl
				level += (0.47 * sin(TAU * 53.0 * impact_t) + white * 0.22) * slam
		if kind != "room":
			level *= smoothstep(0.0, 0.014, seconds) * smoothstep(0.0, 0.04, duration - seconds)
		wave.encode_s16(frame * 2, roundi(clampf(level, -1.0, 1.0) * 30000.0))
	var result := AudioStreamWAV.new()
	result.format = AudioStreamWAV.FORMAT_16_BITS
	result.mix_rate = RATE
	result.data = wave
	if kind == "room":
		result.loop_mode = AudioStreamWAV.LOOP_FORWARD
		result.loop_end = frame_count
	_streams[kind] = result
	return result
