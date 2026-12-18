extends Node3D

signal finished(survived: bool)

const Layout := preload("res://scripts/escape/BarracksLayout.gd")
const Prowler := preload("res://scripts/escape/WardProwler.gd")
const Sound := preload("res://scripts/escape/BarracksSound.gd")
const Capture := preload("res://scripts/escape/WardCapture.gd")
const VIGNETTE_SHADER := preload("res://scripts/escape/BarracksVignette.gdshader")
const RESCUE_DURATION: float = 2.85
const CAPTURE_DURATION: float = 2.22

@export_range(1.0, 600.0, 1.0) var survival_seconds: float = 150.0
@export var night_seed: int = 1
@export_range(0.0005, 0.01, 0.0001) var look_sensitivity: float = 0.0023
@export var reduced_intensity: bool = false

var prefs := preload("res://scripts/WatchPreferences.gd").new()
var base_fov := 74.0
var elapsed: float = 0.0

var _layout: Layout
var _player: CharacterBody3D
var _head: Node3D
var _camera: Camera3D
var _spot: SpotLight3D
var _prowlers: Array[Prowler] = []
var archive_found := false
var _archive_until := -1.0
var _hidden_locker: Node3D
var _nearby_locker: Node3D
var _previous_pose: Transform3D
var _previous_pitch: float
var _locker_focus_wait: float = 0.0
var _walk_cycle: float = 0.0
var _tension: float = 0.0
var _chased: bool = false
var _poised: bool = false
var _ending: bool = false
var _result: bool = false
var _ending_wait: float = 0.0
var _capture_turn: float = 0.0
var _paused: bool = false
var _hide_requested: bool = false
var _ambient: AudioStreamPlayer
var _steps: AudioStreamPlayer
var _stinger: AudioStreamPlayer
var _creak: AudioStreamWAV
var _vignette: ShaderMaterial
var _capture: Capture
var _clock: Label
var _status: Label
var _interaction: Label
var _subtitle: Label
var _title: Label
var _reticle: Label
var _mono: SystemFont


func _ready() -> void:
	_layout = Layout.new()
	_layout.name = "BarracksLayout"
	add_child(_layout)
	_build_player()
	_build_hud()
	_build_audio()
	_spawn_prowlers()
	if OS.get_environment("MEVZI_CAPTURE").is_empty():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_camera.make_current()
	_refresh_hud(0.0, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not _ending and not _paused and DisplayServer.get_name() != "headless" and OS.get_environment("MEVZI_CAPTURE").is_empty():
		_set_paused(true)

func _exit_tree() -> void:
	for audio: AudioStreamPlayer in [_ambient, _steps, _stinger]:
		if audio != null:
			audio.stop()
			audio.stream = null


func _unhandled_input(event: InputEvent) -> void:
	if _ending:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_set_paused(not _paused)
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == prefs.keys.interact and not _paused:
			_hide_requested = true
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == prefs.keys.torch and not _paused and _hidden_locker == null:
			_spot.visible = not _spot.visible
			get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed and _paused and event.button_index == MOUSE_BUTTON_LEFT:
		_set_paused(false)
		get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion and not _paused:
		if _hidden_locker == null:
			_player.rotation.y -= event.relative.x * look_sensitivity
		else:
			_head.rotation.y = clampf(_head.rotation.y - event.relative.x * look_sensitivity, -0.10, 0.10)
		var limit := 1.37 if _hidden_locker == null else 0.16
		_head.rotation.x = clampf(_head.rotation.x - event.relative.y * look_sensitivity * (-1.0 if prefs.values.invert else 1.0), -limit, limit)


func _physics_process(delta: float) -> void:
	if _ending:
		_ending_wait -= delta
		_show_outcome()
		if _ending_wait <= 0.0:
			set_physics_process(false)
			finished.emit(_result)
		return
	if _paused:
		return
	elapsed += delta
	if elapsed >= survival_seconds:
		_begin_ending(true)
		return
	_locker_focus_wait -= delta
	if _hidden_locker == null and _locker_focus_wait <= 0.0:
		_locker_focus_wait = 0.09
		_nearby_locker = _focused_locker()
	if _hide_requested:
		_hide_requested = false
		_switch_hiding()
	var audible := _move_player(delta)
	var threat := 0.0
	var chased := false
	var poised := false
	var found_locker := false
	var disruption := 0.0
	var source := Vector3.ZERO
	var lock_movement := 0.0
	for prowler: Prowler in _prowlers:
		if prowler.step(delta, elapsed, _player.global_position, _head.position.y, _hidden_locker, audible, _spot.visible):
			_begin_ending(false, prowler)
			return
		var separation := prowler.global_position.distance_to(_player.global_position)
		var near := 1.0 - smoothstep(1.0, 8.5, separation)
		threat = maxf(threat, maxf(prowler.awareness, near * 0.72))
		chased = chased or prowler.mode == Prowler.Mode.CHASE
		poised = poised or prowler.mode == Prowler.Mode.WINDUP
		if _hidden_locker != null and prowler.inspected_locker == _hidden_locker and prowler.inspection_progress > 0.0:
			found_locker = true
			lock_movement = maxf(lock_movement, prowler.inspection_progress)
		var surge := maxf(prowler.arrival_strength, prowler.awareness * 0.67)
		if surge > disruption and separation <= 12.0:
			disruption = surge
			source = prowler.global_position
	_chased = chased
	_poised = poised
	_tension = lerpf(_tension, threat, minf(delta * 3.1, 1.0))
	_layout.animate_fixtures(elapsed, source, disruption, reduced_intensity)
	if _hidden_locker != null:
		var vibration := absf(sin(lock_movement * 39.0))
		var gap := lock_movement * (0.065 if reduced_intensity else (0.088 + 0.040 * vibration))
		_layout.set_locker_open(_hidden_locker, gap)
	_ambient.volume_db = lerpf(_ambient.volume_db, -16.0 - 9.0 * _tension - 5.0 * disruption, minf(delta * 4.0, 1.0))
	_refresh_hud(threat, found_locker)


func _build_player() -> void:
	_player = CharacterBody3D.new()
	_player.name = "EvacuationPlayer"
	_player.collision_mask = 1
	_player.collision_layer = 0
	_player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_child(_player)
	_player.global_position = _layout.world_cell(Layout.SPAWN)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.23
	shape.height = 1.66
	collision.position.y = 0.86
	collision.shape = shape
	_player.add_child(collision)
	_head = Node3D.new()
	_head.position.y = 1.60
	_player.add_child(_head)
	_camera = Camera3D.new()
	_camera.fov = base_fov
	_camera.near = 0.046
	_camera.far = 65.0
	_camera.environment = _make_environment()
	_head.add_child(_camera)
	_spot = SpotLight3D.new()
	_spot.visible = false
	_spot.position = Vector3(0.10, -0.07, -0.035)
	_spot.spot_angle = 34.0
	_spot.spot_range = 13.0
	_spot.spot_attenuation = 1.45
	_spot.light_energy = 1.75
	_spot.light_color = Color("#d6dcaf")
	_spot.shadow_enabled = true
	_head.add_child(_spot)


func _make_environment() -> Environment:
	var environment := Environment.new()
	environment.tonemap_exposure = prefs.values.brightness / 100.0
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#101414")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a4b8ae")
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.fog_enabled = true
	environment.fog_light_color = Color("#2a3430")
	environment.fog_density = 0.026
	environment.fog_sky_affect = 0.0
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 0.85
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		environment.ssao_enabled = true
		environment.ssao_radius = 1.32
		environment.ssao_intensity = 1.22
		environment.ssao_detail = 0.66
		environment.ssr_enabled = true
		environment.ssr_max_steps = 40
		environment.ssr_fade_out = 1.6
		environment.volumetric_fog_enabled = true
		environment.volumetric_fog_density = 0.014
		environment.volumetric_fog_length = 19.0
		environment.volumetric_fog_albedo = Color("#a0b0a3")
		environment.volumetric_fog_ambient_inject = 0.15
		environment.glow_enabled = true
		environment.glow_hdr_threshold = 1.2
		environment.glow_intensity = 0.45
	return environment


func _spawn_prowlers() -> void:
	var patrols: Array[Array] = [
		[Vector2i(16, 2), Vector2i(15, 6), Vector2i(9, 5), Vector2i(9, 2),
			Vector2i(4, 5), Vector2i(3, 10), Vector2i(10, 11), Vector2i(17, 10), Vector2i(17, 5)],
		[Vector2i(17, 15), Vector2i(17, 11), Vector2i(14, 9), Vector2i(14, 7),
			Vector2i(18, 6), Vector2i(11, 6), Vector2i(10, 10), Vector2i(10, 14), Vector2i(15, 11)],
	]
	match posmod(night_seed, 3):
		0:
			patrols[0] = [Vector2i(16, 2), Vector2i(17, 6), Vector2i(18, 11), Vector2i(10, 11),
				Vector2i(10, 5), Vector2i(3, 2), Vector2i(5, 6), Vector2i(15, 5)]
			patrols[1] = [Vector2i(17, 15), Vector2i(13, 11), Vector2i(7, 11), Vector2i(7, 8),
				Vector2i(7, 6), Vector2i(11, 5), Vector2i(10, 14), Vector2i(17, 11)]
		2:
			patrols[0] = [Vector2i(16, 2), Vector2i(11, 5), Vector2i(3, 5), Vector2i(2, 10),
				Vector2i(8, 11), Vector2i(14, 10), Vector2i(17, 8), Vector2i(18, 5)]
			patrols[1] = [Vector2i(17, 15), Vector2i(11, 11), Vector2i(14, 8), Vector2i(15, 6),
				Vector2i(14, 2), Vector2i(15, 6), Vector2i(9, 6), Vector2i(10, 13)]
	for index: int in patrols.size():
		var crawler := Prowler.new()
		crawler.name = "Prowler%d" % (index + 1)
		crawler.layout = _layout
		crawler.role = Prowler.Role.SENTRY if index == 0 else Prowler.Role.LISTENER
		crawler.appearance = posmod(night_seed + index * 3, 8)
		crawler.patrol.assign(patrols[index])
		crawler.grace_until = 13.0 + float(index) * 12.0
		add_child(crawler)
		crawler.global_position = _layout.world_cell(crawler.patrol[0])
		var sentry := crawler.role == Prowler.Role.SENTRY
		crawler.set_audio(Sound.render("boot" if sentry else "drag"),
			Sound.render("arrival_sentry" if sentry else "arrival_listener"),
			Sound.render("sentry" if sentry else "listener"), Sound.render("latch"))
		_prowlers.append(crawler)


func _move_player(delta: float) -> float:
	if _hidden_locker != null:
		_head.position.y = 1.49 if reduced_intensity else 1.49 + sin(elapsed * 1.8) * 0.007
		return 0.0
	var forward := float(Input.is_physical_key_pressed(prefs.keys.forward)) - float(Input.is_physical_key_pressed(prefs.keys.back))
	var strafe := float(Input.is_physical_key_pressed(prefs.keys.right)) - float(Input.is_physical_key_pressed(prefs.keys.left))
	var input_axis := Vector2(strafe, forward).limit_length()
	var crouched := Input.is_physical_key_pressed(prefs.keys.crouch) or Input.is_physical_key_pressed(prefs.keys.chair)
	var running := not crouched and Input.is_physical_key_pressed(prefs.keys.sprint)
	var speed := 2.12
	if crouched:
		speed = 1.09
	elif running:
		speed = 4.13
	var basis := _player.global_transform.basis
	var motion := (basis.x * input_axis.x - basis.z * input_axis.y) * speed
	_player.velocity = _player.velocity.move_toward(motion, delta * 15.0)
	_player.move_and_slide()
	var real_speed := _player.get_real_velocity().length()
	var previous_step := floori(_walk_cycle / PI)
	_walk_cycle += real_speed * delta * 5.3
	var bob := absf(sin(_walk_cycle)) * minf(real_speed * 0.012, 0.046)
	var head_height := 1.13 if crouched else 1.60
	_head.position.y = lerpf(_head.position.y, head_height + (0.0 if reduced_intensity else bob), minf(10.0 * delta, 1.0))
	var target_fov := base_fov + 4.0 if not reduced_intensity and running and real_speed > 2.7 else base_fov
	_camera.fov = lerpf(_camera.fov, target_fov, minf(delta * 4.0, 1.0))
	if floori(_walk_cycle / PI) != previous_step:
		_steps.volume_db = -26.0 if crouched else (-16.0 if running else -21.0)
		_steps.pitch_scale = 0.94 + 0.06 * sin(_walk_cycle * 0.31)
		if DisplayServer.get_name() != "headless":
			_steps.play()
	if real_speed < 0.22:
		return 0.0
	return 1.5 if crouched else (9.6 if running else 3.5)


func _focused_locker() -> Node3D:
	var best_range := 1.82
	var candidate: Node3D
	for locker: Node3D in _layout.lockers:
		var marker := _layout.locker_front(locker)
		var relative := marker - _camera.global_position
		var distance := relative.length()
		var front_side := locker.to_local(_player.global_position).z < -0.44
		if distance >= best_range or not front_side:
			continue
		var aim := relative.normalized().dot(-_camera.global_basis.z)
		if aim < 0.50 and distance > 0.68:
			continue
		var query := PhysicsRayQueryParameters3D.create(_camera.global_position, marker, 1)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			candidate = locker
			best_range = distance
	return candidate


func _switch_hiding() -> void:
	if _hidden_locker != null:
		_layout.set_locker_open(_hidden_locker, 0.0)
		_signal_locker_motion(_hidden_locker)
		_player.global_transform = _previous_pose
		_head.rotation = Vector3(_previous_pitch, 0.0, 0.0)
		_hidden_locker = null
		_play_effect(_creak, -11.0)
		return
	if _nearby_locker == null:
		return
	_hidden_locker = _nearby_locker
	if _hidden_locker.get_meta("archive", false) and not archive_found:
		archive_found = true
		_archive_until = elapsed + 6.5
	_previous_pose = _player.global_transform
	_previous_pitch = _head.rotation.x
	_player.velocity = Vector3.ZERO
	_player.global_rotation = Vector3(0.0, _hidden_locker.global_rotation.y, 0.0)
	_player.global_position = _hidden_locker.to_global(Vector3(0.0, 0.0, 0.17))
	_head.rotation = Vector3.ZERO
	_head.position.y = 1.49
	_camera.fov = base_fov if reduced_intensity else base_fov - 8.0
	_spot.visible = false
	_signal_locker_motion(_hidden_locker)
	_play_effect(_creak, -12.0)


func _signal_locker_motion(locker: Node3D) -> void:
	for prowler: Prowler in _prowlers:
		prowler.hear_locker(_layout.locker_approach(locker), elapsed)


func _build_audio() -> void:
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = &"Ambience"
	_ambient.stream = Sound.render("room")
	_ambient.volume_db = -16.0
	add_child(_ambient)
	if DisplayServer.get_name() != "headless":
		_ambient.play()
	_steps = AudioStreamPlayer.new()
	_steps.bus = &"Effects"
	_steps.stream = Sound.render("boot")
	_steps.volume_db = -20.0
	add_child(_steps)
	_stinger = AudioStreamPlayer.new()
	_stinger.bus = &"Effects"
	add_child(_stinger)
	_creak = Sound.render("creak")
	Sound.render("impact_sentry")
	Sound.render("impact_listener")


func _play_effect(stream: AudioStreamWAV, volume: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_stinger.stream = stream
	_stinger.volume_db = volume
	_stinger.play()


func _build_hud() -> void:
	_mono = SystemFont.new()
	_mono.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "DejaVu Sans Mono"])
	var canvas := CanvasLayer.new()
	canvas.layer = 25
	add_child(canvas)
	var hud := Control.new()
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette = ShaderMaterial.new()
	_vignette.shader = VIGNETTE_SHADER
	var veil := ColorRect.new()
	hud.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.material = _vignette
	_capture = Capture.new()
	hud.add_child(_capture)
	var top := VBoxContainer.new()
	top.position = Vector2(25.0, 22.0)
	hud.add_child(top)
	_title = _line("KIŞLA  /  İNTİKAL GİRİŞİ", 15, Color("#ced2b2"))
	top.add_child(_title)
	_clock = _line("", 24, Color("#e3e2cf"))
	top.add_child(_clock)
	_status = _line("", 15, Color("#dbbf94"))
	top.add_child(_status)
	_reticle = _line("·", 23, Color("#dedeca"))
	_reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reticle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud.add_child(_reticle)
	_reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_reticle.position -= _reticle.size * 0.5
	_interaction = _line("", 18, Color("#efe4b7"))
	_interaction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(_interaction)
	_interaction.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_interaction.anchor_left = 0.08
	_interaction.anchor_right = 0.92
	_interaction.offset_left = 0.0
	_interaction.offset_right = 0.0
	_interaction.offset_top = -105.0
	_interaction.offset_bottom = -76.0
	_subtitle = _line("", 17, Color("#e9e6cb"))
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud.add_child(_subtitle)
	_subtitle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitle.anchor_left = 0.06
	_subtitle.anchor_right = 0.94
	_subtitle.offset_left = 0.0
	_subtitle.offset_right = 0.0
	_subtitle.offset_top = -64.0
	_subtitle.offset_bottom = -15.0


func _line(value: String, size: int, tint: Color) -> Label:
	var line := Label.new()
	line.text = value
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_override("font", _mono)
	line.add_theme_font_size_override("font_size", roundi(size * prefs.values.text * 0.01))
	line.add_theme_color_override("font_color", tint)
	line.add_theme_color_override("font_shadow_color", Color(0.01, 0.01, 0.01, 0.96))
	line.add_theme_constant_override("shadow_offset_x", 2)
	line.add_theme_constant_override("shadow_offset_y", 2)
	return line


func _set_paused(value: bool) -> void:
	_paused = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED
	_ambient.stream_paused = value
	_steps.stream_paused = value
	_stinger.stream_paused = value
	for prowler: Prowler in _prowlers:
		for child: Node in prowler.get_children():
			if child is AudioStreamPlayer3D:
				child.stream_paused = value
	if value:
		_subtitle.text = "Duraklatıldı · Devam etmek için sol tıklayın veya Esc"
		_interaction.text = ""


func _refresh_hud(threat: float, found_locker: bool) -> void:
	var seconds := ceili(maxf(survival_seconds - elapsed, 0.0))
	_clock.text = "TAKVİYE  %02d:%02d" % [seconds / 60, seconds % 60]
	var hidden := _hidden_locker != null
	_vignette.set_shader_parameter("tension", _tension)
	_vignette.set_shader_parameter("inside_locker", float(hidden))
	_vignette.set_shader_parameter("motion_strength", 0.0 if reduced_intensity else 1.0)
	_reticle.visible = not hidden
	_status.text = ""
	if found_locker:
		_status.text = "DOLAP KONTROL EDİLİYOR"
	elif _chased:
		_status.text = "TAKİP ALTINDASIN"
	elif _poised:
		_status.text = "TEMAS"
	elif threat > 0.27:
		_status.text = "YAKINDA AYAK SESLERİ"
	if hidden:
		_interaction.text = "[%s] Dolaptan çık" % prefs.key_name("interact")
	elif _nearby_locker != null:
		_interaction.text = "[%s] Dolaba saklan" % prefs.key_name("interact")
	else:
		_interaction.text = ""
	if found_locker:
		_subtitle.text = "Mandala dokunuyor. Çıkmak için son fırsat."
	elif elapsed < _archive_until:
		_subtitle.text = "Dolap 17 · Mahir Kaya’nın künyesini aldın. Arka yüzünde senin adın var."
	elif elapsed < 6.4:
		_subtitle.text = "Takviye gelene kadar hayatta kal. Sağdaki 17 numaralı dolaba bak."
	elif elapsed < 19.0 and prefs.values.hints:
		_subtitle.text = "%s hareket  ·  %s koş  ·  %s eğil  ·  %s fener  ·  %s saklan" % [
			prefs.movement_text(), prefs.key_name("sprint"), prefs.key_name("crouch"), prefs.key_name("torch"), prefs.key_name("interact")]
	else:
		_subtitle.text = ""


func _begin_ending(survived: bool, attacker: Prowler = null) -> void:
	_ending = true
	_result = survived
	_ending_wait = RESCUE_DURATION if survived else CAPTURE_DURATION
	_ambient.volume_db = -26.0
	_interaction.text = ""
	_reticle.visible = false
	_player.velocity = Vector3.ZERO
	_status.text = ""
	if survived:
		_layout.show_reinforcements()
		_clock.text = "TAKVİYE ULAŞTI"
		_subtitle.text = "«İntikal ekibi içeride. İç kapıyı tuttuk. Biz gelene kadar yerinde kal.»"
		_vignette.set_shader_parameter("tension", 0.08)
		_play_effect(Sound.render("rescue"), -7.0)
	else:
		_title.hide()
		_clock.text = ""
		_subtitle.text = ""
		_vignette.set_shader_parameter("tension", 1.0)
		var off_axis := _head.global_basis.inverse() * (attacker.global_position - _head.global_position)
		_capture_turn = atan2(-off_axis.x, -off_axis.z) if _hidden_locker == null else 0.0
		var low := attacker.role == Prowler.Role.LISTENER
		attacker.yield_to_capture()
		_capture.begin(low, -1.0 if off_axis.x < 0.0 else 1.0)
		_capture.present(0.0, reduced_intensity)
		_camera.fov = base_fov if reduced_intensity else base_fov - 4.0
		_spot.visible = false
		_play_effect(Sound.render("impact_listener" if low else "impact_sentry"), -12.0 if reduced_intensity else -4.0)


func _show_outcome() -> void:
	if _result:
		var seconds := RESCUE_DURATION - _ending_wait
		_layout.animate_reinforcements(seconds, reduced_intensity)
		_camera.environment.ambient_light_energy = lerpf(0.55, 0.81, smoothstep(0.32, 1.18, seconds))
		return
	var seconds := CAPTURE_DURATION - _ending_wait
	_capture.present(seconds, reduced_intensity)
	if _hidden_locker != null:
		var swing := smoothstep(0.05, 0.24, seconds)
		_layout.set_locker_open(_hidden_locker, swing * 1.12)
		_vignette.set_shader_parameter("inside_locker", 1.0 - swing)
	if not reduced_intensity:
		var impact := sin(TAU * 11.0 * seconds) * exp(-pow((seconds - 0.31) * 8.0, 2.0))
		_camera.rotation.y = _capture_turn * 0.63 * smoothstep(0.04, 0.27, seconds)
		_camera.rotation.z = impact * 0.056
		_camera.v_offset = impact * 0.023
	if seconds > 1.10:
		_clock.text = "TEMAS KESİLDİ"
		_subtitle.text = "Kışla iç hattından yanıt alınamadı."
