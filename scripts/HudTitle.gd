extends Control

# The fine linework is drawn in canvas space to keep the dial and crest sharp at every DPI.
const INK := Color("#f3e9d2")
const AMBER := Color("#efb16b")
const FAINT := Color("#b2bcb1")
const INK_SHADER := preload("res://shaders/HudInk.gdshader")

var options := VBoxContainer.new()
var _serif: Font
var _type: Font
var _caption: String
var _origin: Vector2
var _unit: float
var _scale := 1.0


func setup(display_font: Font, mono_font: Font, caption: String, text_scale: float) -> void:
	_serif = display_font
	_type = mono_font
	_caption = caption
	var ink := ShaderMaterial.new()
	ink.shader = INK_SHADER
	material = ink
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	options.name = "TitleActions"
	add_child(options)
	resized.connect(_arrange)
	options.minimum_size_changed.connect(_arrange)
	set_text_scale(text_scale)


func set_text_scale(value: float) -> void:
	_scale = value
	_arrange()


func _arrange() -> void:
	_unit = minf(size.x / 1280.0, size.y / 900.0)
	_origin = Vector2(roundf(size.x * 0.085), roundf(size.y * 0.5 - 298.0 * _unit))
	options.add_theme_constant_override("separation", roundi(4.0 * _unit))
	for button: Button in options.get_children():
		button.custom_minimum_size.y = 52.0 * _unit
		button.add_theme_font_size_override("font_size", roundi(22.0 * _scale * _unit))
	options.position = _origin + Vector2(-28, 326) * _unit
	options.size = Vector2(500.0 * _unit, 0.0)
	queue_redraw()


func style_action(button: Button) -> void:
	for kind in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var clear := StyleBoxEmpty.new()
		clear.content_margin_left = 28.0 * _unit
		button.add_theme_stylebox_override(kind, clear)
	button.add_theme_color_override("font_color", Color("#cccfc2"))
	button.add_theme_color_override("font_focus_color", AMBER)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", AMBER)
	button.mouse_entered.connect(button.grab_focus)
	button.draw.connect(_draw_action.bind(button))
	_arrange()


func _draw_action(button: Button) -> void:
	if not button.has_focus() and not button.button_pressed:
		return
	var mark := Vector2(8.0 * _unit, button.size.y * 0.5)
	button.draw_colored_polygon(PackedVector2Array([mark + Vector2(-5, -6) * _unit,
		mark + Vector2(4, 0) * _unit, mark + Vector2(-5, 6) * _unit]), AMBER)
	var x := minf(button.size.x, button.get_minimum_size().x + 90.0 * _unit)
	button.draw_line(Vector2(28, button.size.y - 4), Vector2(x, button.size.y - 4),
		Color(AMBER, 0.42), 1.0)


func _draw() -> void:
	if _unit <= 0.0 or not _serif:
		return
	draw_set_transform(_origin, 0, Vector2.ONE * _unit)
	_crest()
	draw_string(_type, Vector2(70, 31), _caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, AMBER)
	_wordmark("4 NUMARALI", 131.0, 438.0)
	_wordmark("MEVZİ", 274.0, 434.0)
	var left := Vector2(0, 301)
	draw_line(left, left + Vector2(50, 0), AMBER, 2)
	draw_line(left + Vector2(57, 0), left + Vector2(437, 0), Color(INK, 0.24), 1)
	draw_set_transform(Vector2(size.x - _origin.x - 244 * _unit, size.y - 80 * _unit),
		0, Vector2.ONE * _unit)
	# Matches the tuning display on the desk radio.
	draw_string(_type, Vector2(0, -8), "47.750 MHz", HORIZONTAL_ALIGNMENT_RIGHT, 244.0, 16, FAINT)
	for i in 49:
		var y := 10.0 if i % 6 == 0 else 4.0
		draw_line(Vector2(i * 5, 15), Vector2(i * 5, 15 - y), Color(FAINT, 0.69), 1)
	draw_line(Vector2(160, 0), Vector2(160, 19), AMBER, 2)


func _wordmark(word: String, baseline: float, width: float) -> void:
	var measured := _serif.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 100)
	var font_size := roundi(100.0 * width / maxf(1.0, measured.x))
	draw_string(_serif, Vector2(-3, baseline), word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)


func _crest() -> void:
	var center := Vector2(24, 23)
	draw_arc(center, 24, 0, TAU, 72, AMBER, 1.3, true)
	draw_arc(center, 20, PI * 1.08, TAU - 0.26, 40, Color(AMBER, 0.48), 1, true)
	for x in [12.0, 36.0]:
		for y in [18, 22, 26]:
			draw_polyline(PackedVector2Array([Vector2(x - 4, y + 5), Vector2(x, y),
				Vector2(x + 4, y + 5)]), AMBER, 1.2, true)
	draw_polyline(PackedVector2Array([Vector2(18, 35), Vector2(22, 21), Vector2(26, 21),
		Vector2(30, 35)]), AMBER, 1.4, true)
	draw_rect(Rect2(19, 15, 10, 6), AMBER, false, 1.5)
	draw_polyline(PackedVector2Array([Vector2(16, 15), Vector2(24, 10),
		Vector2(32, 15)]), AMBER, 1.5, true)
	draw_line(Vector2(15, 35), Vector2(33, 35), AMBER, 1.2)
