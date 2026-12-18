extends Control

const Creature := preload("res://assets/runtime/characters/CreatureRig.gd")
const Face := preload("res://scripts/escape/WardFace.gd")

var _viewport: SubViewport
var _subject_root: Node3D
var _subject: Creature
var _jaw: Node3D
var _fill: OmniLight3D
var _rim: OmniLight3D
var _feed: TextureRect
var _blackout: ColorRect
var _low: bool = false
var _side: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.world_3d = World3D.new()
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_subject_root = Node3D.new()
	_viewport.add_child(_subject_root)
	var lens := Camera3D.new()
	lens.position.y = 1.53
	lens.fov = 62.0
	lens.near = 0.055
	lens.far = 10.0
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#65574e")
	environment.ambient_light_energy = 0.14
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	lens.environment = environment
	_viewport.add_child(lens)
	lens.make_current()
	_fill = _light(Vector3(-0.61, 1.93, -0.075), Color("#d8bc95"), 1.5, 3.1)
	_rim = _light(Vector3(0.86, 1.70, -1.46), Color("#91b9b1"), 1.85, 2.3)
	_feed = TextureRect.new()
	_feed.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_feed.stretch_mode = TextureRect.STRETCH_SCALE
	_feed.texture = _viewport.get_texture()
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed)
	_feed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackout = ColorRect.new()
	_blackout.color = Color(0.012, 0.009, 0.009, 0.0)
	_blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blackout)
	_blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func begin(low: bool, side: float) -> void:
	_low = low
	_side = side
	var dimensions := get_viewport().get_visible_rect().size
	var scale_target := minf(1.0, 1080.0 / maxf(dimensions.x, 1.0))
	_viewport.size = Vector2i((dimensions * scale_target).max(Vector2(48.0, 48.0)))
	_subject = Creature.new()
	_subject_root.add_child(_subject)
	_subject.build(Creature.Form.PERCHED if low else Creature.Form.WARD)
	_jaw = Face.fit(_subject.head, _low)
	_subject.rotation.y = PI
	_subject.scale = Vector3(1.31, 0.77, 1.12) if low else Vector3(0.94, 1.11, 1.0)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()


func present(seconds: float, reduced: bool) -> void:
	var t := smoothstep(0.08, 0.41, seconds)
	var conceal := smoothstep(0.53 if reduced else 0.43, 0.96, seconds)
	var distance := lerpf(2.1, 0.39 if _low else 0.44, t)
	if reduced:
		distance = lerpf(1.33, 0.95, t)
	var reach := smoothstep(0.03, 0.32, seconds)
	var shift := _side * lerpf(0.42, 0.016, t)
	var lift := 0.16 if _low else -0.47
	_subject.position = Vector3(shift, lift - 0.17 * (1.0 - t), -distance)
	_subject.rotation = Vector3(lerpf(-0.16, 0.10, t), PI + _side * (0.48 - 0.39 * t), _side * (0.16 - 0.12 * t))
	_subject.head.rotation = Vector3(0.25 - 0.42 * t, 0.28 * _side * (1.0 - t), 0.10 * _side * (1.0 - t))
	_jaw.rotation.x = lerpf(-0.15, -0.68 if reduced else -1.12, reach)
	for i: int in _subject.arms.size():
		var arm := _subject.arms[i]
		var direction := -1.0 if i == 0 else 1.0
		arm.rotation = Vector3(-0.72 - 0.99 * reach, direction * 0.20, direction * lerpf(0.46, 0.28, t))
	_feed.modulate.a = smoothstep(0.038, 0.17 if reduced else 0.115, seconds)
	_blackout.color.a = conceal
	_fill.light_energy = 1.55 if reduced else 1.48 + 1.42 * exp(-pow((seconds - 0.31) * 10.0, 2.0))
	_rim.light_energy = 1.62 + 0.95 * t
	if conceal >= 1.0:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_feed.hide()


func _light(at: Vector3, tint: Color, strength: float, distance: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = strength
	lamp.omni_range = distance
	_viewport.add_child(lamp)
	return lamp
