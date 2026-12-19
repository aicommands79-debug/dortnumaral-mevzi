extends "res://scripts/PlayerController.gd"
## The story guard shares the booth's interaction, seating and optics controls.

const CROUCH_EYE := 1.03
const CROUCH_HEIGHT := 1.03
const HATCH_REACH := 1.90

var torch_on := false
var hiding := false
var fright := 0.0
var crouched := false
var _beam: SpotLight3D
var _capsule: CollisionShape3D
var _full_height := 0.0
var _sway := 0.0
var _run := 0.0
var _steady := 0.0


func _ready() -> void:
	super._ready()
	camera.set_cull_mask_value(5, false)
	_ray.target_position.z = -HATCH_REACH
	_capsule = find_children("*", "CollisionShape3D", false, false).front() as CollisionShape3D
	_full_height = (_capsule.shape as CapsuleShape3D).height
	floor_snap_length = 0.16
	_beam = SpotLight3D.new()
	_beam.name = "ElFeneri"
	_beam.position = Vector3(0.09, -0.1, -0.055)
	_beam.rotation_degrees.x = 1.8
	_beam.light_color = Color("#ffefd3")
	_beam.light_energy = 5.2
	_beam.spot_range = 15.0
	_beam.spot_angle = 29.0
	_beam.spot_angle_attenuation = 2.8
	_beam.spot_attenuation = 0.84
	_beam.shadow_enabled = true
	_beam.light_cull_mask = 1
	camera.add_child(_beam)
	set_torch(false)


func reset(spawn: Vector3) -> void:
	super.reset(spawn)
	fright = 0.0
	set_torch(false)
	arrive(spawn, false)


func arrive(point: Vector3, underground: bool, returning: bool = false) -> void:
	# Change floors without cancelling a drink or resetting the guard's pulse.
	hiding = false
	global_position = point
	_stand_position = point
	velocity = Vector3.ZERO
	rotation.y = PI if underground and returning else 0.0
	_pitch = -0.07
	_step_distance = 0.0
	_gait = 0.0
	_run = 0.0
	_sway = 0.0
	_steady = 0.0
	motion = false
	_mouse_motion = false
	binoculars = false
	sprint_allowed = true
	focus_id = ""
	focus_label = ""
	_set_crouch(false)
	camera.position = Vector3.UP * EYE_STANDING
	camera.rotation = Vector3(_pitch, 0.0, 0.0)
	camera.fov = base_fov
	camera.set_cull_mask_value(2, false)
	camera.make_current()
	if seated:
		seated = false
		posture_changed.emit(false)
	reset_physics_interpolation()


func set_torch(active: bool) -> void:
	torch_on = active
	_beam.visible = active


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == keys.torch:
		set_torch(not torch_on)
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)


func _set_crouch(down: bool) -> void:
	if down == crouched:
		return
	crouched = down
	var height := CROUCH_HEIGHT if down else _full_height
	(_capsule.shape as CapsuleShape3D).height = height
	_capsule.position.y = height * 0.5 + 0.01


func _update_focus() -> void:
	if hiding:
		focus_id = "hide_exit"
		focus_label = "Saklandığın yerden çık"
	else:
		super._update_focus()


func _physics_process(delta: float) -> void:
	var active := enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	binoculars = active and not hiding and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var axis := Vector2.ZERO
	if active and not seated and not hiding:
		axis = Vector2(
			float(Input.is_physical_key_pressed(keys.right)) - float(Input.is_physical_key_pressed(keys.left)),
			float(Input.is_physical_key_pressed(keys.back)) - float(Input.is_physical_key_pressed(keys.forward))
		).limit_length()
		var duck := Input.is_physical_key_pressed(keys.crouch)
		if crouched and not duck:
			duck = test_move(global_transform, Vector3.UP * (_full_height - CROUCH_HEIGHT))
		_set_crouch(duck)
		_walk(axis, delta)
	else:
		velocity = Vector3.ZERO
		_run = 0.0
		_sway = 0.0
	motion = active and (not axis.is_zero_approx() or _mouse_motion or velocity.length_squared() > 0.04)
	_mouse_motion = false
	_shift_time += delta
	var breathing := active and not motion and Input.is_physical_key_pressed(keys.breathe)
	_steady = move_toward(_steady, float(breathing), delta * 2.5)
	var recovery := 13.0 if breathing else 1.0
	if _shift_time < _tea_until:
		recovery += 6.5
	if _run > 0.65 and pulse < 104.0:
		pulse = move_toward(pulse, 104.0, 5.5 * delta)
	else:
		pulse = move_toward(pulse, 65.0 if breathing else 74.0, recovery * delta)
	_eye(delta)
	_update_focus()


func _walk(axis: Vector2, delta: float) -> void:
	var running := sprint_allowed and not crouched and not binoculars and Input.is_physical_key_pressed(keys.sprint)
	var speed := 3.25 if running else 1.76
	if crouched:
		speed = 0.89
	if binoculars:
		speed *= 0.45
	if axis.y > 0.0:
		speed *= 0.8
	var direction := basis * Vector3(axis.x, 0.0, axis.y)
	var acceleration := 19.0 if axis.is_zero_approx() else 13.0
	var horizontal := Vector2(velocity.x, velocity.z).move_toward(
		Vector2(direction.x, direction.z) * speed, acceleration * delta)
	velocity = Vector3(horizontal.x, 0.0 if is_on_floor() else velocity.y - 9.8 * delta, horizontal.y)
	move_and_slide()
	var travel := get_position_delta()
	var distance := Vector2(travel.x, travel.z).length() if is_on_floor() else 0.0
	var moving := distance > delta * 0.1
	_run = move_toward(_run, float(running and moving), delta * 4.0)
	_sway = move_toward(_sway, float(moving), delta * 6.0)
	var stride := 0.92 if running else (0.54 if crouched else 0.73)
	_gait += PI * distance / stride
	_step_distance += distance
	if moving and _step_distance >= stride:
		_step_distance = fmod(_step_distance, stride)
		stepped.emit(running)


func _eye(delta: float) -> void:
	var level := EYE_SEATED if seated else (CROUCH_EYE if crouched else EYE_STANDING)
	var stride := 0.0 if reduce_motion or binoculars else _sway * (1.0 + _run)
	var tremor := 0.0
	if binoculars and not reduce_motion:
		tremor = clampf((pulse - 83.0) / 84.0, 0.0, 1.0) * (1.0 - _steady * 0.94)
	var roll := cos(_gait) * stride
	var at := Vector3(0.012 * roll, level + sin(2.0 * _gait) * stride * 0.013, 0.0)
	camera.position = camera.position.lerp(at, 1.0 - exp(-13.0 * delta))
	camera.rotation = Vector3(
		_pitch + sin(_shift_time * 22.0) * 0.013 * tremor,
		sin(_shift_time * 16.0) * 0.011 * tremor,
		cos(_shift_time * 15.0) * 0.008 * tremor - 0.003 * roll)
	fright = move_toward(fright, 0.0, delta * 0.74)
	if fright > 0 and not reduce_motion:
		camera.rotation += Vector3(sin(_shift_time * 29.0), cos(_shift_time * 20.0), sin(_shift_time * 17.0)) * 0.038 * fright * fright
	var lens := base_fov if reduce_motion else base_fov + 3.5 * _run
	camera.fov = lerpf(camera.fov, zoom if binoculars else lens, 1.0 - exp(-14.0 * delta))
	camera.set_cull_mask_value(2, binoculars)
