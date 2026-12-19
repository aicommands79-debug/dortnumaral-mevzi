extends Control
## Full-screen glass, with a single active feed and steady on-screen legends.

const TUBE := preload("res://shaders/TenReceiver.gdshader")
const PHOSPHOR := Color("#cfefdc")
const DIM := Color("#92b7a9")
const AMBER := Color("#ffc57a")
const ALERT := Color("#ff9474")
const INK := Color("#020a09dc")

var _network: SecurityCameraNetwork
var _channels: Array[String] = []
var _feed := TextureRect.new()
var _tube := ShaderMaterial.new()
var _mono: Font
var _sans: Font
var _hand := SystemFont.new()
var _data := {}
var _scale := 1.0
var _writing := ""
var _started := 0
var _index := -1


func _ready() -> void:
	name = "Receiver"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hand.font_names = PackedStringArray(["Segoe Print", "Bradley Hand", "DejaVu Serif"])
	_hand.font_weight = 400
	_tube.shader = TUBE
	_feed.name = "MonitorFeed"
	_feed.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_feed.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_feed.mouse_filter = MOUSE_FILTER_IGNORE
	_feed.material = _tube
	_feed.show_behind_parent = true
	add_child(_feed)
	_feed.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func tune(network: SecurityCameraNetwork, channels: Array[String], mono: Font, sans: Font) -> void:
	_network = network
	_channels = channels
	_mono = mono
	_sans = sans
	show()


func refresh(data: Dictionary) -> void:
	_data = data
	_scale = clampf(data.get("text_scale", 1.0), 1.0, 1.2)
	var ch := _network.selected
	if _index != ch or _feed.texture == null:
		_index = ch
		_feed.texture = _network.feeds[ch].get_texture()
	_tube.set_shader_parameter("state", _network.states[ch])
	_tube.set_shader_parameter("reduced", data.get("reduced", false))
	_tube.set_shader_parameter("fault", data.get("fault", false))
	_tube.set_shader_parameter("energy", data.get("energy", 1.0))
	_tube.set_shader_parameter("surge", data.get("surge", 0.0))
	_tube.set_shader_parameter("instability", _network.disturbances[ch])
	var message: String = data.get("inscription", "")
	if message != _writing:
		_writing = message
		_started = Time.get_ticks_msec()
	queue_redraw()


func _text(at: Vector2, value: String, px: int, color: Color, right := false, sans := false) -> void:
	var font := _sans if sans else _mono
	var pixels := roundi(px * _scale)
	if right:
		at.x -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	draw_string_outline(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 4, INK)
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


func _draw() -> void:
	if _index < 0:
		return
	var w := size.x
	var h := size.y
	var inset := 68.0
	var far := w - inset
	var rear: bool = _data.get("rear", false)
	var reduced: bool = _data.get("reduced", false)
	var pulse := roundi(_data.get("pulse", 74))
	var state := _network.states[_index]
	var normal := state == 0 or state == 3
	var channel := _channels[_index]
	var area := channel.get_slice("/", 1).strip_edges() if "/" in channel else channel
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var sign_vector: Vector2 = Vector2.ONE - corner * 2.0
		var anchor: Vector2 = size * corner + sign_vector * 37.0
		draw_line(anchor, anchor + sign_vector * Vector2(38, 0), DIM, 2.0)
		draw_line(anchor, anchor + sign_vector * Vector2(0, 38), DIM, 2.0)
	# Pairs of ticks on the bezel mark the horizontal optical axis.
	for x: float in [37.0, w - 37.0]:
		var direction := 1.0 if x < w * .5 else -1.0
		for i in range(-2, 3):
			var p := Vector2(x, h * .5 + i * 14)
			draw_line(p, p + Vector2(18 if i == 0 else 7, 0) * direction, Color(DIM, .66), 1.5)
	draw_circle(Vector2(inset + 6, 70), 6, ALERT if normal else DIM, true, -1, true)
	_text(Vector2(inset + 24, 77), "KAYIT    /    %s KULÜBE" % ("ARKA" if rear else "ÖN"), 17, DIM)
	_text(Vector2(inset, 121), "%02d   %s" % [_index + 1, area], 30, PHOSPHOR, false, true)
	_text(Vector2(far, 80), "GECE %02d    %s" % [_data.get("night", 1), _data.get("time", "00:00")], 24, PHOSPHOR, true)
	_text(Vector2(far, 117), "%03d BPM" % pulse, 18, ALERT if pulse >= 112 else DIM, true)
	if _data.get("trapped", false):
		_text(Vector2(far, 156), "GEÇİT KAPALI", 18, AMBER, true)
	if not normal:
		_text(size * .5 - Vector2(100, 0), "GÖRÜNTÜ YOK", 28, PHOSPHOR)
	elif not _writing.is_empty():
		_write_on_glass(reduced)
	_battery(Vector2(inset, h - 140))
	_text(Vector2(inset, h - 65), "1–9, 0  Kanal     ← →  Geçiş     %s  Panel     Esc  Ayrıl" % _data.get("command_key", "R"), 18, PHOSPHOR)
	# A stable row of numbers makes ten feeds navigable in the dark.
	var gap := 41.0 * _scale
	for i in _channels.size():
		var x := far - (_channels.size() - i - 1) * gap
		var selected := i == _index
		_text(Vector2(x, h - 65), "%02d" % (i + 1), 20, AMBER if selected else DIM, true)
		if selected:
			draw_rect(Rect2(x - gap * .57, h - 54, gap * .57, 3), AMBER)
	var danger: String = _data.get("danger", "")
	var message: String = _data.get("status", "")
	if not danger.is_empty():
		message = danger
	if not message.is_empty():
		var pixels := roundi(18 * _scale)
		var span := minf(w - 2.0 * inset, 1030.0)
		var at := Vector2((w - span) * .5, h - 216)
		var tone := AMBER if not danger.is_empty() else PHOSPHOR
		draw_multiline_string_outline(_sans, at, message, HORIZONTAL_ALIGNMENT_CENTER, span, pixels, 3, 5, INK)
		draw_multiline_string(_sans, at, message, HORIZONTAL_ALIGNMENT_CENTER, span, pixels, 3, tone)


func _battery(at: Vector2) -> void:
	# Only the meter can lie. Voltage sag and the red lamp use the real voltage.
	var charge := clampf(_data.get("charge", 1.0), 0.0, 1.0)
	var low: bool = _data.get("energy", 1.0) < .20
	var tint := AMBER if charge < .2 else PHOSPHOR
	draw_rect(Rect2(at, Vector2(88, 27)), INK)
	draw_rect(Rect2(at, Vector2(88, 27)), tint, false, 2.0)
	draw_rect(Rect2(at + Vector2(90, 8), Vector2(4, 11)), tint)
	for i in 10:
		draw_rect(Rect2(at + Vector2(5 + i * 8, 5), Vector2(6, 17)), tint if charge > i * .1 else Color(tint, .16))
	_text(at + Vector2(111, 22), "%%%d" % roundi(charge * 100), 20, tint)
	# The receiver only gives an occasional service light. Diagnosis is on the board.
	if low or _data.get("fault", false):
		var fault_text := "DÜŞÜK GERİLİM" if low else "BAKIM"
		draw_circle(at + Vector2(202, 14), 5, ALERT, true, -1, true)
		_text(at + Vector2(218, 21), fault_text, 16, ALERT)


func _write_on_glass(reduced: bool) -> void:
	var age := (Time.get_ticks_msec() - _started) / 1000.0
	var pixels := 72
	var span := _hand.get_string_size(_writing, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var fit := minf(.80 * size.x / maxf(span, 1.0), 1.0)
	pixels = roundi(pixels * fit)
	var x := (size.x - span * fit * .82) * .5
	var count := _writing.length() if reduced else mini(_writing.length(), 1 + floori(age * 39))
	for i in count:
		var ch := _writing[i]
		var wobble := sin(i * 3.81)
		var p := Vector2(x, size.y * .327 + wobble * 6.0 - (x - size.x * .5) * .051)
		if not reduced:
			p.x += sin(age * 12.0 + i)
		draw_set_transform(p, wobble * .086, Vector2(.82, 1.14 + .09 * wobble))
		draw_string_outline(_hand, Vector2.ZERO, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 6, Color("#140d0bc8"))
		draw_string(_hand, Vector2(-2, 5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color("#85200eae"))
		draw_string(_hand, Vector2.ZERO, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, Color("#e5ccb2ef"))
		x += _hand.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x * .82
	draw_set_transform(Vector2.ZERO)
