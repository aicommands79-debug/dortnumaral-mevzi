class_name OutpostPlayer
extends CharacterBody3D

signal interacted(id: String)
signal posture_changed(seated: bool)
signal stepped(running: bool)

var keys := preload("res://scripts/WatchPreferences.gd").DEFAULT_KEYS.duplicate()
var look_scale := 1.0
var zoom_scale := 1.0
var base_fov := 75.0
var invert_y := false
var reduce_motion := false
var _step_distance := 0.0
var _gait := 0.0

const WALK_SPEED := 1.45
const INTERACTION_DIST := 1.65
const EYE_STANDING := 1.58
const EYE_SEATED := 1.19

var seat_position: Vector3
var enabled := false
var seated := false
var binoculars := false
var sprint_allowed := false
var motion := false
var pulse := 74.0
var zoom := 22.0
var camera: Camera3D
var focus_id := ""
var focus_label := ""
var _stand_position: Vector3
var _ray: RayCast3D
var _pitch := -0.10
var _mouse_motion := false
var _shift_time := 0.0
var _tea_until := 0.0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var shape := CapsuleShape3D.new()
	shape.radius = 0.19
	shape.height = 1.38
	var hitbox := CollisionShape3D.new()
	hitbox.shape = shape
	hitbox.position.y = 0.7
	add_child(hitbox)
	camera = Camera3D.new()
	camera.fov = base_fov
	camera.near = 0.035
	camera.far = 220.0
	camera.position.y = EYE_STANDING
	camera.set_cull_mask_value(2, false)
	camera.set_cull_mask_value(4, false)
	add_child(camera)
	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0.0, 0.0, -INTERACTION_DIST)
	_ray.collision_mask = 3
	_ray.collide_with_areas = true
	_ray.add_exception(self)
	camera.add_child(_ray)
	camera.make_current()

func reset(spawn: Vector3) -> void:
	global_position = spawn
	_stand_position = spawn
	_step_distance = 0.0
	_gait = 0.0
	camera.fov = base_fov
	rotation.y = 0.0
	_pitch = -0.31
	velocity = Vector3.ZERO
	motion = false
	_mouse_motion = false
	seated = false
	binoculars = false
	sprint_allowed = false
	focus_id = ""
	focus_label = ""
	pulse = 74.0
	zoom = 22.0
	_shift_time = 0.0
	_tea_until = 0.0
	camera.position.y = EYE_STANDING
	camera.rotation.x = _pitch
	camera.make_current()

func _unhandled_input(event: InputEvent) -> void:
	if not enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var sensitivity := 0.00085 * zoom_scale if binoculars else 0.00235 * look_scale
		rotate_y(-event.relative.x * sensitivity)
		_pitch = clampf(_pitch - event.relative.y * sensitivity * (-1.0 if invert_y else 1.0), -1.42, 1.42)
		_mouse_motion = _mouse_motion or event.relative.length_squared() > 2.5
	elif event is InputEventMouseButton and event.pressed and binoculars:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(zoom - 3.0, 7.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(zoom + 3.0, 29.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == keys.interact:
			_update_focus()
			if not focus_id.is_empty() and not binoculars:
				interacted.emit(focus_id)
				get_viewport().set_input_as_handled()
		elif event.physical_keycode == keys.chair:
			if seated or global_position.distance_to(seat_position) < 0.83:
				toggle_seat()
				get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	var active := enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var axis := Vector2.ZERO
	if active and not seated:
		axis.x = float(Input.is_physical_key_pressed(keys.right)) - float(Input.is_physical_key_pressed(keys.left))
		axis.y = float(Input.is_physical_key_pressed(keys.back)) - float(Input.is_physical_key_pressed(keys.forward))
		axis = axis.limit_length()
	var direction := basis * Vector3(axis.x, 0.0, axis.y)
	binoculars = active and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var running := sprint_allowed and Input.is_physical_key_pressed(keys.sprint)
	var speed := WALK_SPEED * (0.48 if binoculars else (1.74 if running else 1.0))
	var acceleration := 12.0 if axis.is_zero_approx() else 9.0
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta) if active else 0.0
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta) if active else 0.0
	if active and not seated:
		velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
		move_and_slide()
		var stride := Vector2(get_position_delta().x, get_position_delta().z).length()
		_step_distance += stride
		_gait += stride * PI / 0.72
		if _step_distance >= 0.72:
			_step_distance = fmod(_step_distance, 0.72)
			stepped.emit(running)
	motion = active and (axis.length_squared() > 0.01 or _mouse_motion)
	_mouse_motion = false
	_shift_time += delta
	var stable_breath := active and Input.is_physical_key_pressed(keys.breathe) and not motion
	var recovery := 1.0
	if stable_breath:
		recovery = 13.0
	if _shift_time < _tea_until:
		recovery += 6.5
	pulse = move_toward(pulse, 65.0 if stable_breath else 74.0, recovery * delta)
	var tremor := 0.0 if reduce_motion else clampf((pulse - 83.0) / 84.0, 0.0, 1.0)
	var bob := 0.0 if reduce_motion or binoculars or axis.is_zero_approx() else sin(_gait * 2.0) * 0.009
	camera.position.y = lerpf(camera.position.y, EYE_SEATED if seated else EYE_STANDING + bob, minf(delta * 10.0, 1.0))
	camera.rotation = Vector3(
		_pitch + sin(_shift_time * 28.0) * 0.018 * tremor * float(binoculars),
		sin(_shift_time * 20.0) * 0.014 * tremor * float(binoculars),
		cos(_shift_time * 19.0) * 0.013 * tremor * float(binoculars))
	camera.fov = lerpf(camera.fov, zoom if binoculars else base_fov, minf(13.0 * delta, 1.0))
	camera.set_cull_mask_value(2, binoculars)
	_update_focus()

func _update_focus() -> void:
	focus_id = ""
	focus_label = ""
	if not enabled or binoculars:
		return
	_ray.force_raycast_update()
	var target := _ray.get_collider()
	if target != null and target.has_meta("interaction_id"):
		focus_id = String(target.get_meta("interaction_id"))
		focus_label = String(target.get_meta("interaction_label", focus_id))

func toggle_seat() -> void:
	velocity = Vector3.ZERO
	if seated:
		seated = false
		global_position = _stand_position
	else:
		_stand_position = global_position
		seated = true
		global_position = seat_position
		rotation.y = 0.0
		_pitch = -0.18
	motion = true
	posture_changed.emit(seated)

func look_toward(point: Vector3) -> void:
	var direction := point - camera.global_position
	rotation.y = atan2(-direction.x, -direction.z)
	_pitch = atan2(direction.y, Vector2(direction.x, direction.z).length())
	camera.rotation.x = _pitch

func drink_tea() -> bool:
	if _shift_time + 0.01 < _tea_until:
		return false
	pulse = maxf(69.0, pulse - 17.0)
	_tea_until = _shift_time + 8.0
	return true

func spike(amount: float) -> void:
	pulse = minf(pulse + amount, 174.0)

func sightline_clear(point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
