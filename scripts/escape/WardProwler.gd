extends CharacterBody3D

const Layout := preload("res://scripts/escape/BarracksLayout.gd")
const Creature := preload("res://assets/runtime/characters/CreatureRig.gd")
const Face := preload("res://scripts/escape/WardFace.gd")

enum Role { SENTRY, LISTENER }
enum Mode { PATROL, SEARCH, WINDUP, CHASE, INSPECT }

var layout: Layout
var patrol: Array[Vector2i] = []
var appearance: int = 0
var role: Role = Role.SENTRY
var grace_until: float = 15.0
var mode: Mode = Mode.PATROL
var inspected_locker: Node3D
var awareness: float = 0.0
var arrival_strength: float = 0.0
var inspection_progress: float = 0.0

var _patrol_index: int = 0
var _last_signal := Vector3.ZERO
var _threat_expiry: float = 0.0
var _last_visual_contact: float = -50.0
var _sense_wait: float = 0.0
var _route_wait: float = 0.0
var _route := PackedVector3Array()
var _route_index: int = 0
var _inspection_started: float = 0.0
var _next_sweep: float
var _sweep_index: int
var _step_cycle: float
var _figure: Node3D
var _head: Node3D
var _jaw: Node3D
var _arms: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _step_audio: AudioStreamPlayer3D
var _voice_audio: AudioStreamPlayer3D
var _arrival: AudioStreamWAV
var _notice: AudioStreamWAV
var _latch: AudioStreamWAV
var _activated: bool = false
var _windup_until: float = 0.0
var _reach: float = 0.0
var _direct_blocked_until: float = 0.0
var _latch_tapped: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CapsuleShape3D.new()
	shape.radius = 0.23
	shape.height = 1.94 if role == Role.SENTRY else 1.20
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = shape.height * 0.5 + 0.011
	add_child(collision)
	_build_figure()
	_step_audio = AudioStreamPlayer3D.new()
	_step_audio.bus = &"Effects"
	_step_audio.max_distance = 11.0
	_step_audio.unit_size = 2.0
	_step_audio.volume_db = -15.0
	add_child(_step_audio)
	_voice_audio = AudioStreamPlayer3D.new()
	_voice_audio.bus = &"Effects"
	_voice_audio.max_distance = 21.0
	_voice_audio.unit_size = 3.2
	_voice_audio.volume_db = -9.0
	add_child(_voice_audio)
	_next_sweep = 31.0 + float(appearance % 4) * 4.0
	_sweep_index = appearance % layout.lockers.size()
	_step_cycle = float(appearance)


func set_audio(steps: AudioStreamWAV, arrival: AudioStreamWAV, notice: AudioStreamWAV, latch: AudioStreamWAV) -> void:
	_step_audio.stream = steps
	_arrival = arrival
	_notice = notice
	_latch = latch


func yield_to_capture() -> void:
	_figure.hide()


func _exit_tree() -> void:
	for source: AudioStreamPlayer3D in [_step_audio, _voice_audio]:
		if source != null:
			source.stop()
			source.stream = null


func step(
	delta: float, elapsed: float, player_position: Vector3, eye_height: float,
	hidden_locker: Node3D, audible_distance: float, flashlight_on: bool
) -> bool:
	_sense_wait -= delta
	_route_wait -= delta
	arrival_strength = move_toward(arrival_strength, 0.0, delta * 0.68)
	var senses_enabled := elapsed >= grace_until
	if senses_enabled and not _activated:
		_activated = true
		arrival_strength = 1.0
		_play_voice(_arrival, -9.0)
	if _sense_wait <= 0.0:
		_sense_wait = 0.09 + float(appearance % 3) * 0.018
		if senses_enabled:
			_perceive(elapsed, player_position, eye_height, hidden_locker, audible_distance, flashlight_on)
		_decide(elapsed, hidden_locker)

	var target := _target()
	var can_run_direct := mode == Mode.CHASE and elapsed >= _direct_blocked_until
	can_run_direct = can_run_direct and _clear_line(target + Vector3.UP * 0.48, 0.48)
	if mode == Mode.WINDUP:
		velocity = Vector3.ZERO
		_turn_to(target, delta * 13.0)
	elif can_run_direct:
		_route = PackedVector3Array()
		_route_wait = 0.0
		_steer(target, delta)
	else:
		if _route_wait <= 0.0:
			_route_wait = 0.44
			_route = layout.route(global_position, target)
			_route_index = 0
			if _route.size() > 1 and _flat_distance(_route[0], global_position) <= 0.56:
				_route_index = 1
		while _route_index < _route.size() and _flat_distance(_route[_route_index], global_position) <= 0.25:
			_route_index += 1
		if _route_index < _route.size():
			_steer(_route[_route_index], delta)
		else:
			velocity = Vector3.ZERO
	move_and_slide()
	if can_run_direct and velocity.length_squared() > 1.0 and get_real_velocity().length_squared() < 0.10:
		_direct_blocked_until = elapsed + 0.65
	_animate(delta)
	if not senses_enabled:
		return false
	if hidden_locker != null:
		_reach = 0.0
		return inspected_locker == hidden_locker and inspection_progress >= 1.0
	var in_reach := mode == Mode.CHASE and _flat_distance(global_position, player_position) <= 0.85
	if in_reach and _clear_line(player_position + Vector3.UP * 0.91, _eye_height()):
		_reach += delta
	else:
		_reach = 0.0
	return _reach >= (0.12 if role == Role.SENTRY else 0.25)


func hear_locker(approach: Vector3, elapsed: float) -> void:
	if role != Role.LISTENER or elapsed < grace_until or mode not in [Mode.PATROL, Mode.SEARCH]:
		return
	var distance := _flat_distance(global_position, approach)
	if distance < 4.8 and _clear_line(approach + Vector3.UP * 1.0, _eye_height()):
		_last_signal = approach
		_threat_expiry = elapsed + 5.4
		_set_mode(Mode.SEARCH)


func _perceive(elapsed: float, player: Vector3, eye_height: float, locker: Node3D, audible: float, flashlight_on: bool) -> void:
	var distance := _flat_distance(global_position, player)
	if locker == null:
		var direction := player - global_position
		direction.y = 0.0
		var listening := role == Role.LISTENER
		var in_cone := (-global_transform.basis.z).dot(direction.normalized()) >= (0.54 if listening else 0.36)
		var sight_range := 5.3 if listening else 10.5
		if flashlight_on:
			sight_range += 2.9
		elif eye_height < 1.38:
			sight_range *= 0.63
		var facing_target := in_cone or distance < 1.28 or mode in [Mode.CHASE, Mode.WINDUP]
		if distance <= sight_range and facing_target:
			var eye := _eye_height()
			var sees_player := _clear_line(player + Vector3.UP * eye_height, eye)
			sees_player = sees_player or _clear_line(player + Vector3.UP * minf(eye_height - 0.17, 1.08), eye)
			if sees_player:
				_last_signal = player
				_last_visual_contact = elapsed
				_threat_expiry = elapsed + (5.0 if listening else 3.6)
				awareness = clampf(awareness + (0.36 if distance < 3.1 else 0.19), 0.0, 1.0)
				if awareness >= 0.53 and mode not in [Mode.CHASE, Mode.WINDUP]:
					_set_mode(Mode.WINDUP)
					_windup_until = elapsed + (0.45 if listening else 0.34)
					_play_voice(_notice, -8.0)
				return
		var hearing_range := audible * (1.26 if listening else 0.54)
		if distance <= hearing_range and hearing_range > 0.0:
			var clear_sound := _clear_line(player + Vector3.UP * 0.9, _eye_height())
			if clear_sound or (listening and distance <= hearing_range * 0.30):
				_last_signal = player
				_threat_expiry = elapsed + (5.9 if listening else 3.4)
				if mode not in [Mode.CHASE, Mode.WINDUP]:
					_set_mode(Mode.SEARCH)
				return
	awareness = maxf(0.0, awareness - 0.095)
	if locker != null and mode in [Mode.CHASE, Mode.WINDUP] and elapsed - _last_visual_contact < 1.15 and distance < 6.0:
		if _flat_distance(_last_signal, layout.locker_approach(locker)) <= 2.0:
			if role == Role.LISTENER:
				_inspect(locker, elapsed)
			else:
				_set_mode(Mode.SEARCH)


func _decide(elapsed: float, locker: Node3D) -> void:
	match mode:
		Mode.PATROL:
			if _flat_distance(global_position, layout.world_cell(patrol[_patrol_index])) < 0.32:
				_patrol_index = (_patrol_index + 1) % patrol.size()
				_route_wait = 0.0
			if role == Role.LISTENER and elapsed >= _next_sweep:
				_sweep_index = (_sweep_index + 3) % layout.lockers.size()
				_inspect(layout.lockers[_sweep_index], elapsed)
		Mode.WINDUP:
			if elapsed >= _windup_until:
				_set_mode(Mode.CHASE if locker == null and elapsed - _last_visual_contact <= 0.25 else Mode.SEARCH)
		Mode.CHASE:
			if elapsed - _last_visual_contact > 0.85:
				_set_mode(Mode.SEARCH)
		Mode.SEARCH:
			if elapsed >= _threat_expiry:
				_set_mode(Mode.PATROL)
			elif _flat_distance(global_position, _last_signal) < 0.39:
				rotation.y += 0.29
		Mode.INSPECT:
			if _flat_distance(global_position, layout.locker_approach(inspected_locker)) <= 0.46:
				_turn_to(inspected_locker.global_position, 1.0)
				if _inspection_started == 0.0:
					_inspection_started = elapsed
					_play_voice(_latch, -11.0)
				else:
					inspection_progress = clampf((elapsed - _inspection_started) / 3.0, 0.0, 1.0)
					if inspection_progress > 0.56 and not _latch_tapped:
						_latch_tapped = true
						_play_voice(_latch, -8.0)
					if inspection_progress >= 1.0 and locker != inspected_locker:
						_set_mode(Mode.PATROL)


func _inspect(locker: Node3D, elapsed: float) -> void:
	_set_mode(Mode.INSPECT)
	inspected_locker = locker
	_inspection_started = 0.0
	_next_sweep = elapsed + 38.0 + float(appearance % 4) * 2.0


func _set_mode(next: Mode) -> void:
	if next == mode:
		return
	mode = next
	_route_wait = 0.0
	inspected_locker = null
	_inspection_started = 0.0
	inspection_progress = 0.0
	_latch_tapped = false


func _target() -> Vector3:
	match mode:
		Mode.INSPECT:
			return layout.locker_approach(inspected_locker)
		Mode.CHASE, Mode.SEARCH, Mode.WINDUP:
			return _last_signal
	return layout.world_cell(patrol[_patrol_index])


func _steer(target: Vector3, delta: float) -> void:
	var direction := target - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.016:
		velocity = Vector3.ZERO
		return
	var heading := direction.normalized()
	var speed := 1.83 if role == Role.SENTRY else 1.55
	match mode:
		Mode.SEARCH, Mode.INSPECT:
			speed = 2.17 if role == Role.SENTRY else 2.44
		Mode.CHASE:
			speed = 3.63 if role == Role.SENTRY else 2.81
	_turn_to(target, delta * 8.2)
	velocity = heading * speed


func _turn_to(target: Vector3, amount: float) -> void:
	var offset := target - global_position
	if Vector2(offset.x, offset.z).length_squared() > 0.002:
		rotation.y = lerp_angle(rotation.y, atan2(-offset.x, -offset.z), clampf(amount, 0.0, 1.0))


func _eye_height() -> float:
	return 1.89 if role == Role.SENTRY else 1.13


func _play_voice(stream: AudioStreamWAV, gain: float) -> void:
	if stream != null and DisplayServer.get_name() != "headless":
		_voice_audio.stream = stream
		_voice_audio.volume_db = gain
		_voice_audio.play()


func _flat_distance(first: Vector3, second: Vector3) -> float:
	return Vector2(first.x - second.x, first.z - second.z).length()


func _clear_line(destination: Vector3, height: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * height, destination, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _build_figure() -> void:
	var rig := Creature.new()
	add_child(rig)
	rig.build(Creature.Form.WARD if role == Role.SENTRY else Creature.Form.PERCHED)
	rig.rotation = Vector3.ZERO
	rig.scale = Vector3(0.92, 1.12, 0.96) if role == Role.SENTRY else Vector3(1.34, 0.68, 1.24)
	_figure = rig
	_head = rig.head
	_jaw = Face.fit(_head, role == Role.LISTENER)
	_arms = rig.arms
	_legs = rig.legs


func _animate(delta: float) -> void:
	var speed := velocity.length()
	var previous_cycle := floori(_step_cycle / PI)
	_step_cycle += delta * speed * 4.75
	var stride := minf(speed * 0.22, 0.68)
	var swing := sin(_step_cycle)
	var low := role == Role.LISTENER
	var poised := mode == Mode.WINDUP
	var reaching := _inspection_started > 0.0
	_arms[0].rotation.x = -swing * stride * 0.72 - (0.52 if low else 0.07) - (0.83 if poised or reaching else 0.0)
	_arms[1].rotation.x = swing * stride * 0.78 - (0.68 if low else 0.15) - (0.49 if poised else 0.0)
	_arms[0].rotation.z = -0.27 if low or poised else -0.03
	_arms[1].rotation.z = 0.31 if low or poised else 0.07
	_legs[0].rotation.x = swing * stride - (0.30 if low else 0.0)
	_legs[1].rotation.x = -swing * stride - (0.31 if low else 0.0)
	_figure.position.y = absf(swing) * stride * 0.082
	_figure.rotation.x = -0.22 if low else (-0.16 if mode == Mode.CHASE else 0.0)
	_figure.position.z = 0.05 if low else 0.0
	_figure.rotation.z = sin(_step_cycle * 0.48) * 0.042
	_head.rotation.z = -0.08 + sin(_step_cycle * 0.49) * 0.062
	_head.rotation.x = 0.17 if mode == Mode.CHASE else 0.06
	var jaw_open := -0.61 if poised else (-0.37 if mode == Mode.CHASE else -0.05)
	_jaw.rotation.x = lerpf(_jaw.rotation.x, jaw_open + sin(_step_cycle * 0.83) * 0.042, minf(delta * 14.0, 1.0))
	if floori(_step_cycle / PI) != previous_cycle and _step_audio.stream != null and DisplayServer.get_name() != "headless":
		_step_audio.pitch_scale = 0.73 + 0.15 * absf(swing) + float(appearance % 3) * 0.07
		_step_audio.play()
