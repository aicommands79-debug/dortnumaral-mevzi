class_name ShiftAudio
extends Node

const SAMPLES := preload("res://scripts/AudioSamples.gd")
const WEATHER := preload("res://scripts/WorldWeather.gd")
const STORY_CUES := ["cup", "tape", "knock", "answer", "dawn"]
const STEPS := ["board_a", "board_b", "board_c"]

var _forest: AudioStreamPlayer
var _weather: AudioStreamPlayer
var _building: AudioStreamPlayer
var _heartbeat: AudioStreamPlayer
var _speaker: AudioStreamPlayer
var _incident: AudioStreamPlayer
var _scare: AudioStreamPlayer
var _foot: AudioStreamPlayer
var _foley: AudioStreamPlayer
var _chord: AudioStreamPlayer
var _title: AudioStreamPlayer
var _title_fade: Tween
var _eaves: AudioStreamPlayer3D
var _incidental: AudioStreamPlayer3D
var _world_sounds: Array[AudioStreamPlayer3D] = []
var _world_slot := 0
var _sound: Dictionary[String, AudioStreamWAV] = {}
var _next_beat := 0.0
var _on_shift := false
var _silent := false
var _weather_kind := "damp"
var _rng := RandomNumberGenerator.new()
var _next_detail := 0.0
var _step := 0
var _paused := false
var _return_fade: Tween


func _ready() -> void:
	_sound = SAMPLES.bank()
	_forest = _player("forest", -8.5, &"Ambience")
	_weather = _player("mist", -10.0, &"Ambience")
	_building = _player("building", -19.0, &"Ambience")
	_heartbeat = _player("beat", -24.0)
	_speaker = _player("radio", -10.0, &"Voice")
	_incident = _player("impact", -10.0)
	_scare = _player("scare", -15.0)
	_foot = _player("board_a", -18.0)
	_foley = _player("switch", -16.0)
	_chord = _player("dawn", -12.0)
	_title = _player("title", -60.0, &"Ambience")
	_eaves = _source("Eaves", &"Ambience")
	_eaves.position = Vector3(-1.3, 2.42, -0.73)
	_eaves.stream = _sound["rain"]
	_eaves.pitch_scale = 0.938
	_eaves.volume_db = -18.0
	_incidental = _source("SettlingWood", &"Ambience")
	for index in 6:
		_world_sounds.append(_source("IncidentAudio%d" % index, &"Effects"))
	set_watch_night(1)


func _source(label: String, bus: StringName) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.name = label
	source.bus = bus
	source.max_distance = 42.0
	source.unit_size = 6.0
	source.max_db = 0.0
	add_child(source)
	return source


func _player(sound: String, db: float, bus: StringName = &"Effects") -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = _sound[sound]
	player.volume_db = db
	player.bus = bus
	add_child(player)
	return player


func set_mix(master: float, ambience: float, effects: float, voice: float) -> void:
	_gain(&"Master", master)
	_gain(&"Ambience", ambience)
	_gain(&"Effects", effects)
	_gain(&"Voice", voice)


func _gain(bus: StringName, amount: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index == -1:
		push_error("Eksik ses kanalı %s" % bus)
		return
	var value := clampf(amount, 0.0, 1.0)
	AudioServer.set_bus_mute(index, value <= 0.0)
	if value > 0.0:
		AudioServer.set_bus_volume_linear(index, value * value)


func set_watch_night(number: int) -> void:
	_weather_kind = WEATHER.weather_for_night(number)
	_rng.seed = number ^ 0x45415645
	_next_detail = _rng.randf_range(7.0, 21.0)
	_forest.pitch_scale = _rng.randf_range(0.945, 1.055)
	if _on_shift and not _silent:
		_start_outside()


func _start_outside(fade_in := false) -> void:
	if _return_fade != null:
		_return_fade.kill()
	if fade_in:
		_return_fade = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	_volume(_forest, -8.5 if _weather_kind == "damp" else -14.0, fade_in)
	_forest.play(_rng.randf_range(0.1, 11.5))
	_weather.stop()
	_eaves.stop()
	if _weather_kind == "damp":
		return
	_weather.stream = _sound[_weather_kind]
	_volume(_weather, -12.0 if _weather_kind == "rain" else -10.0, fade_in)
	_weather.play()
	if _weather_kind == "rain":
		_volume(_eaves, -18.0, fade_in)
		_eaves.play(3.7)


func _volume(source: Node, target: float, fade_in: bool) -> void:
	source.set("volume_db", target - 24.0 if fade_in else target)
	if fade_in:
		_return_fade.tween_property(source, "volume_db", target, 1.45)


func set_title(active: bool) -> void:
	if _title_fade != null:
		_title_fade.kill()
	if not active and not _title.playing:
		return
	_title_fade = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP).set_trans(Tween.TRANS_SINE)
	if active:
		if not _title.playing:
			_title.volume_db = -60.0
			_title_fade.tween_callback(_title.play)
		_title_fade.tween_property(_title, "volume_db", -8.0, 1.7).set_ease(Tween.EASE_OUT)
	else:
		_title_fade.tween_property(_title, "volume_db", -60.0, 0.75).set_ease(Tween.EASE_IN)
		_title_fade.tween_callback(_title.stop)


func set_shift(playing: bool) -> void:
	set_paused(false)
	if playing:
		set_title(false)
	if _return_fade != null:
		_return_fade.kill()
	_on_shift = playing
	_silent = false
	_next_beat = 0.0
	for source in get_children():
		if source == _title:
			continue
		if source is AudioStreamPlayer or source is AudioStreamPlayer3D:
			source.stop()
	if playing:
		_building.volume_db = -19.0
		_building.play()
		_start_outside()


func set_paused(value: bool) -> void:
	if _paused == value:
		return
	_paused = value
	for source in get_children():
		if source is AudioStreamPlayer or source is AudioStreamPlayer3D:
			source.stream_paused = value
	if _return_fade != null and _return_fade.is_valid():
		if value:
			_return_fade.pause()
		else:
			_return_fade.play()


func set_silence(value: bool) -> void:
	_silent = value
	if value:
		_forest.stop()
		_weather.stop()
		_eaves.stop()
		_incidental.stop()
		_building.volume_db = -32.0
	elif _on_shift:
		_building.volume_db = -19.0
		_next_detail = _rng.randf_range(7.0, 14.0)
		_start_outside(true)


func sfx(kind: String) -> void:
	var player := _incident
	if kind in ["radio", "uplink"]:
		player = _speaker
	elif kind in ["switch", "tea"]:
		player = _foley
	player.stream = _sound[kind]
	player.pitch_scale = _rng.randf_range(0.93, 1.07) if kind in ["switch", "radio", "footsteps", "impact"] else 1.0
	player.play()


func player_step(running: bool = false) -> void:
	if not _on_shift or _silent:
		return
	_step = (_step + _rng.randi_range(1, 2)) % STEPS.size()
	_foot.stream = _sound[STEPS[_step]]
	_foot.pitch_scale = _rng.randf_range(0.93, 1.04) * (1.09 if running else 1.0)
	_foot.volume_db = (-11.5 if running else -15.0) + _rng.randf_range(-1.5, 1.5)
	_foot.play()


func tick(delta: float, pulse: float) -> void:
	if not _on_shift or _paused:
		return
	if not _silent:
		_next_detail -= delta
		if _next_detail <= 0.0:
			var drop := _weather_kind == "rain" or (_weather_kind == "damp" and _rng.randf() < 0.5)
			_incidental.stream = _sound["drip" if drop else "creak"]
			_incidental.position = Vector3(-1.1 if _rng.randf() < 0.5 else 1.1, 2.26 if drop else 0.14, _rng.randf_range(-1.1, 1.1))
			_incidental.volume_db = _rng.randf_range(-22.0, -16.0)
			_incidental.pitch_scale = _rng.randf_range(0.73, 1.17)
			_incidental.play()
			_next_detail = _rng.randf_range(2.5, 6.1) if _weather_kind == "rain" else _rng.randf_range(12.5, 27.0)
	if pulse < 89.0:
		_next_beat = 0.0
		return
	_next_beat -= delta
	if _next_beat <= 0.0:
		_next_beat = 60.0 / pulse
		_heartbeat.volume_db = lerpf(-26.0, -10.0, clampf((pulse - 89.0) / 73.0, 0.0, 1.0))
		_heartbeat.play()


func spatial(kind: String, at: Vector3, volume := -12.0) -> void:
	var source := _world_sounds[_world_slot]
	_world_slot = (_world_slot + 1) % _world_sounds.size()
	source.stop()
	source.global_position = at
	source.stream = _sound[kind]
	source.bus = &"Voice" if kind in ["tape", "answer"] else &"Effects"
	source.pitch_scale = 1.0 if kind in STORY_CUES else _rng.randf_range(0.92, 1.08)
	source.volume_db = volume
	source.play()


func story_cue(kind: String, point: Vector3) -> void:
	if kind == "dawn":
		_chord.play()
	elif kind in STORY_CUES:
		spatial(kind, point, -12.0 if kind == "cup" else -9.0)


func scare(reduced: bool) -> void:
	_scare.volume_db = -24.0 if reduced else -13.0
	_scare.play()
