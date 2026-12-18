class_name SecurityCameraNetwork
extends Node

const CRT := preload("res://shaders/CRT.gdshader")
const BASE_SIZE := Vector2i(384, 216)
const BASE_FPS := 12.0

enum State { LIVE, TECHNICAL, OCCLUDED, INTERFERENCE }

var active := true
var archive_signal := false
var selected := 0
var reduced_intensity := false
var feeds: Array[SubViewport] = []
var cameras: Array[Camera3D] = []
var materials: Array[ShaderMaterial] = []
var states: Array[int] = []
var system_sizes: Array[Vector2i] = []
var system_fps: Array[float] = []
var shifted: Array[bool] = []
var disturbances: Array[float] = []
var _mounts: Array[Transform3D] = []
var _schedule: Array[float] = []
var _screens: Array[MeshInstance3D] = []
var _tilts: Array[Tween] = []

func setup(mounts: Array[Transform3D], screens: Array[MeshInstance3D]) -> void:
	_mounts = mounts.duplicate()
	_screens = screens
	var camera_environment: Environment
	var world_environment := get_viewport().find_world_3d().environment
	if world_environment:
		camera_environment = world_environment.duplicate() as Environment
		camera_environment.ssao_enabled = false
		camera_environment.glow_enabled = false
	for index in range(mounts.size()):
		var feed := SubViewport.new()
		feed.name = "Channel%d" % (index + 1)
		feed.size = BASE_SIZE
		feed.render_target_update_mode = SubViewport.UPDATE_DISABLED
		feed.msaa_3d = Viewport.MSAA_DISABLED
		feed.positional_shadow_atlas_size = 256
		add_child(feed)
		feed.world_3d = get_viewport().find_world_3d()
		var camera := Camera3D.new()
		camera.environment = camera_environment
		camera.fov = 55.0
		camera.far = 115.0
		camera.set_cull_mask_value(2, false)
		camera.set_cull_mask_value(3, false)
		camera.set_cull_mask_value(4, index == 4)
		feed.add_child(camera)
		camera.global_transform = mounts[index]
		camera.make_current()
		var mat := ShaderMaterial.new()
		mat.shader = CRT
		mat.set_shader_parameter("feed", feed.get_texture())
		mat.set_shader_parameter("channel_seed", float(index) * 17.0)
		materials.append(mat)
		cameras.append(camera)
		feeds.append(feed)
		states.append(State.LIVE)
		system_sizes.append(BASE_SIZE)
		system_fps.append(BASE_FPS)
		shifted.append(false)
		disturbances.append(0.0)
		_schedule.append(0.0)
		_tilts.append(null)
	for screen in _screens:
		screen.layers = 4
	select_channel(0)

func reset() -> void:
	archive_signal = false
	for index in range(feeds.size()):
		states[index] = State.LIVE
		shifted[index] = false
		disturbances[index] = 0.0
		if _tilts[index] != null:
			_tilts[index].kill()
		cameras[index].global_transform = _mounts[index]
		_schedule[index] = 0.0
	_rebalance()
	select_channel(0)

func select_channel(index: int) -> void:
	if feeds.is_empty():
		return
	feeds[selected].render_target_update_mode = SubViewport.UPDATE_DISABLED
	selected = posmod(index, feeds.size())
	_schedule[selected] = 0.0
	for screen in _screens:
		screen.material_override = materials[selected]

func shock(index: int, amount: float) -> void:
	if index >= 0 and index < disturbances.size():
		disturbances[index] = maxf(disturbances[index], amount)

func set_condition(index: int, state: int) -> void:
	if index < 0 or index >= feeds.size():
		return
	states[index] = state
	_rebalance()

func set_shift(index: int, value: bool) -> void:
	if index < 0 or index >= cameras.size():
		return
	shifted[index] = value
	if _tilts[index] != null:
		_tilts[index].kill()
	var target := _mounts[index]
	if value:
		target.basis = target.basis * Basis(Vector3.UP, deg_to_rad(-28.0 if index % 2 else 27.0))
		target.basis = target.basis * Basis(Vector3.RIGHT, deg_to_rad(-13.0))
		shock(index, 0.6)
	_tilts[index] = create_tween()
	_tilts[index].tween_property(cameras[index], "global_transform", target, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func _rebalance() -> void:
	var working := 0
	for state in states:
		working += int(state != State.TECHNICAL)
	# A live transmitter still consumes the same bandwidth when physically obstructed.
	var available := float(feeds.size()) / float(maxi(working, 1))
	var scale_factor := pow(available, 0.30)
	for index in range(feeds.size()):
		var state := states[index]
		var interference := state == State.INTERFERENCE
		system_sizes[index] = Vector2i(roundi(BASE_SIZE.x * scale_factor), roundi(BASE_SIZE.y * scale_factor))
		system_fps[index] = BASE_FPS * pow(available, 0.67) * (0.7 if interference else 1.0)
		feeds[index].size = system_sizes[index]
		materials[index].set_shader_parameter("state", state)

func drive(delta: float) -> void:
	for index in range(feeds.size()):
		disturbances[index] = move_toward(disturbances[index], 0.0, delta * 1.8)
		if index != selected:
			continue
		var intensity := 0.35 if reduced_intensity else 1.0
		materials[index].set_shader_parameter("disturbance", disturbances[index] * intensity)
		materials[index].set_shader_parameter("intensity", intensity)
		if not active or states[index] == State.TECHNICAL or states[index] == State.OCCLUDED:
			feeds[index].render_target_update_mode = SubViewport.UPDATE_DISABLED
			continue
		_schedule[index] -= delta
		if _schedule[index] <= 0.0:
			_schedule[index] = fmod(_schedule[index], 1.0 / system_fps[index]) + 1.0 / system_fps[index]
			feeds[index].render_target_update_mode = SubViewport.UPDATE_ONCE
