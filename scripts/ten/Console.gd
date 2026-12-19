extends CanvasLayer
## Story equipment only. The shift controller owns all simulation and mouse capture.

signal action(id: String)
signal dismissed

const FACE := preload("res://shaders/ConsoleFace.gdshader")
const PATINA := preload("res://shaders/ConsolePatina.gdshader")
const RECEIVER := preload("res://scripts/ten/Receiver.gd")
const INTRUDER := preload("res://shaders/TenIntruder.gdshader")
const IVORY := Color("#eee9d7")
const BRASS := Color("#f4bb70")
const CYAN := Color("#9ce5d2")
const SUBTLE := Color("#b4c5bb")
const DARK := Color("#0c1617")
const STEEL := Color("#263333")
const EDGE := Color("#526262")
const TUNNEL_NAMES := {"main": "Ana kapı", "a": "Koridor A", "b": "Koridor B", "c": "Koridor C"}
const CALLS := {
	0: "Bütün birlikler emrini bekliyor.\nEmri gönderdiğinde geri alamazsın.",
	12: "ER CAN  /  Avluda yer kalmadı.\nNamluları nereye çevirelim?",
	25: "ER ALİ  /  Çatıdan da geliyorlar.\nKoğuşun kapısına dayandılar.",
	38: "ER CAN  /  Az önce Ali’yi duydun mu?\nAli üç gün önce kayboldu.",
	50: "ER ALİ  /  Kapıyı aç, Can.\nBeni soğukta bırakma.",
	62: "ER CAN  /  Hatta bir ses daha var.\nDört, sen de duyuyor musun?",
	75: "BAKANLIK  /  Dört, seni duyuyoruz.\nTalebini ilet. Birliklerimiz hazır."
}

var opened := false
var monitor_open := false
var _receiver := RECEIVER.new()
var _phone := false
var _local := false
var _rear := false
var _shade: ColorRect
var _deck: Control
var _buttons := {}
var _readouts := {}
var _digits := ""
var _rescue_wait := 0
var _sans := SystemFont.new()
var _mono := SystemFont.new()
var _scale := 1.0
var _line_level := 0
var _face: ColorRect
var _fade: Tween
var _glass: ShaderMaterial


func _ready() -> void:
	layer = 12
	_sans.font_names = PackedStringArray(["Segoe UI", "DejaVu Sans", "Liberation Sans"])
	_sans.font_weight = 600
	_mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Liberation Mono"])
	add_child(_receiver)
	_shade = ColorRect.new()
	_shade.color = Color("#030908bc")
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.hide()
	_face = ColorRect.new()
	add_child(_face)
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.material = ShaderMaterial.new()
	_face.material.shader = FACE
	_face.hide()


func _open(data: Dictionary, extent: Vector2) -> void:
	close()
	_scale = clampf(data.get("text_scale", 1.0), 1.0, 1.2)
	_deck = Control.new()
	_shade.add_child(_deck)
	_deck.set_anchors_preset(Control.PRESET_CENTER)
	_shade.color = Color("#03090826") if _phone else Color("#030908bc")
	if _phone:
		# Keep the front window visible while the line reconnects.
		_deck.anchor_left = 0.76
		_deck.anchor_right = 0.76
	_deck.offset_left = -extent.x / 2
	_deck.offset_top = -extent.y / 2
	_deck.offset_right = extent.x / 2
	_deck.offset_bottom = extent.y / 2
	_deck.draw.connect(_draw_case)
	var paint := ColorRect.new()
	_deck.add_child(paint)
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint.size = extent
	var coating := ShaderMaterial.new()
	coating.shader = PATINA
	coating.set_shader_parameter("extent", extent)
	paint.material = coating
	_shade.show()
	opened = true


func close() -> void:
	opened = false
	monitor_open = false
	_receiver.hide()
	if _deck:
		_deck.hide()
		_deck.queue_free()
		_deck = null
	_buttons.clear()
	_readouts.clear()
	_digits = ""
	_rescue_wait = 0
	_glass = null
	_shade.hide()


func show_monitor(network: SecurityCameraNetwork, channels: Array[String], data: Dictionary) -> void:
	close()
	monitor_open = true
	_receiver.tune(network, channels, _mono, _sans)
	_receiver.refresh(data)


func show_board(data: Dictionary, local: bool = false) -> void:
	_phone = false
	_local = local
	_rear = data.get("rear", false)
	var width := 664 if local else 1112
	_open(data, Vector2(width, 718 if local else 782))
	var caption := "04   /   ARKA KULÜBE" if _rear else "04   /   ÖN KULÜBE"
	_stamp("TÜNEL  /  04" if local else caption, Rect2(42, 22, 305, 25), 16, BRASS)
	_stamp("Kapı kumandası" if local else "Savunma paneli", Rect2(40, 45, 326, 49), 33, IVORY, false)
	_key("close", "Kapat", Rect2(width - 162, 32, 120, 52))
	if not local:
		_readouts.clock = _stamp("", Rect2(568, 36, 355, 44), 20, CYAN)
		_readouts.clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_build_field()
		_build_keypad()
		_build_power()
	_build_tunnel(40 if local else 390, width - 80 if local else 332)
	var top := 553 if local else 650
	_readouts.status = _stamp("", Rect2(59, top, width - 118, _deck.size.y - top - 32), 17, CYAN, false)
	_readouts.status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_readouts.status.clip_text = true
	var glass := ColorRect.new()
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.size = _deck.size
	_deck.add_child(glass)
	_glass = ShaderMaterial.new()
	_glass.shader = preload("res://shaders/TenPanel.gdshader")
	_glass.set_shader_parameter("extent", _deck.size)
	_glass.set_shader_parameter("reduced", data.get("reduced", false))
	glass.material = _glass
	refresh(data)


func _build_power() -> void:
	_stamp("KAMERA AKÜSÜ", Rect2(57, 557, 161, 60), 17, SUBTLE)
	_readouts.meter = _stamp("", Rect2(222, 557, 132, 60), 23, CYAN)
	_readouts.power = _stamp("", Rect2(380, 557, 208, 60), 16, CYAN)
	_key("repair", "Ölçeri düzelt", Rect2(585, 560, 197, 53))
	if _rear:
		_key("seal", "Sürgüyü çek", Rect2(839, 560, 214, 53), true)
		_readouts.seal_a = _stamp("●", Rect2(795, 557, 18, 60), 19, SUBTLE)
		_readouts.seal_b = _stamp("●", Rect2(814, 557, 18, 60), 19, SUBTLE)
	else:
		_stamp("01–10  /  KAPALI DEVRE", Rect2(806, 557, 254, 60), 15, SUBTLE)


func _build_field() -> void:
	_stamp("01   ÇEVRE HATTI", Rect2(55, 119, 307, 42), 19, BRASS)
	var commands := {
		"fence": "Çite elektrik ver",
		"pit": "Çukur tuzağını aç",
		"jam": "Sinyali kes",
		"monitor": "Kameraları aç",
		"report": "Domuzu raporla"
	}
	var y := 180
	for id: String in commands:
		var button := _key(id, commands[id], Rect2(57, y, 295, 55))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("h_separation", 12)
		var led := _stamp("", Rect2(283, y, 58, 55), 17, SUBTLE, false)
		led.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_readouts[id] = led
		y += 69


func _build_tunnel(x: int, width: int) -> void:
	_stamp("02   TÜNEL KİLİTLERİ", Rect2(x + 16, 119, width - 30, 42), 19, BRASS)
	var y := 178
	for id: String in TUNNEL_NAMES:
		_stamp(TUNNEL_NAMES[id], Rect2(x + 20, y, width - 166, 31), 20, IVORY, false)
		_readouts[id] = _stamp("", Rect2(x + 20, y + 31, width - 166, 26), 16, CYAN)
		_key("gate_" + id, "", Rect2(x + width - 147, y + 1, 128, 55))
		y += 86


func _build_keypad() -> void:
	_stamp("03   ASKER KURTARMA", Rect2(760, 119, 306, 42), 19, BRASS)
	_stamp("Üniforma no.", Rect2(772, 178, 180, 48), 19, SUBTLE, false)
	_readouts.code = _stamp("", Rect2(952, 173, 99, 56), 32, CYAN)
	_readouts.code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 12:
		var digit := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "Sil", "0", "Sıfırla"][i] as String
		_key("num_" + digit, digit, Rect2(761 + i % 3 * 100, 243 + floori(i / 3.0) * 53, 92, 43))
	_key("rescue", "Askeri kurtar", Rect2(761, 457, 292, 54), true)
	_update_code()


func _update_code() -> void:
	_readouts.code.text = _digits.rpad(2, "–").insert(1, " ")
	_buttons.rescue.disabled = _digits.length() != 2 or _rescue_wait > 0
	_buttons.rescue.text = "Teyit  /  %d sn" % _rescue_wait if _rescue_wait > 0 else "Askeri kurtar"


func show_phone(data: Dictionary) -> void:
	_phone = true
	_local = false
	_open(data, Vector2(544, 704))
	_stamp("SAHRA TELEFONU     /     04", Rect2(55, 86, 430, 33), 19, BRASS)
	_stamp("Komuta sende", Rect2(64, 149, 410, 52), 32, IVORY, false)
	_readouts.call = _stamp("", Rect2(65, 205, 417, 79), 18, SUBTLE, false)
	_readouts.line = _stamp("", Rect2(65, 296, 308, 42), 18, CYAN)
	_key("fight", "Askerleri savaştır", Rect2(45, 389, 454, 65))
	_key("escape", "Kaçış emri yolla", Rect2(45, 473, 454, 65))
	_key("help", "Bakanlıktan yardım iste", Rect2(45, 557, 454, 65), true)
	_readouts.link = _stamp("", Rect2(45, 628, 454, 38), 16, SUBTLE)
	_readouts.link.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	refresh(data)


func refresh(data: Dictionary) -> void:
	if monitor_open:
		_receiver.refresh(data)
		return
	if not opened:
		return
	if _phone:
		var online: bool = data.get("online", false)
		_buttons.help.disabled = not online
		_readouts.line.text = "BAKANLIK  /  BAĞLI" if online else "BAKANLIK  /  HAT YOK"
		_readouts.line.modulate = CYAN if online else BRASS
		_readouts.link.text = "Bağlantı kuruldu" if online else "Dış hat kilitli  ·  Sinyal aranıyor"
		var bars := -1
		var message := 0
		var elapsed := 75.0 if online else clampf(75.0 * data.get("signal", 0.0), 0, 74.99)
		for second: int in CALLS:
			if elapsed < second:
				break
			bars += 1
			message = second
		_readouts.call.text = CALLS[message]
		if bars != _line_level:
			_line_level = bars
			_deck.queue_redraw()
		return
	var gates: Dictionary = data.get("gates", {})
	var locked: Array = data.get("locked", [])
	var cooldowns: Dictionary = data.get("cooldowns", {})
	for id: String in TUNNEL_NAMES:
		var shut: bool = gates.get(id, false)
		var unavailable := locked.has(id)
		var wait := ceili(cooldowns.get("gate_" + id, 0.0))
		var button: Button = _buttons["gate_" + id]
		button.disabled = unavailable or wait > 0
		button.text = "Aç" if shut else "Kapat"
		if unavailable:
			button.text = "Kilitli"
		elif wait > 0:
			button.text = "%d sn" % wait
		var lamp: Label = _readouts[id]
		lamp.text = "■  KAPALI" if shut else "□  AÇIK"
		lamp.modulate = BRASS if shut else CYAN
		if unavailable:
			lamp.text = "—  DEVRE DIŞI"
			lamp.modulate = SUBTLE
	var danger: String = data.get("danger", "")
	var message: String = data.get("status", "")
	if not danger.is_empty() and danger not in message:
		message = danger + ("\n" + message if not message.is_empty() else "")
	_readouts.status.text = message
	_readouts.status.modulate = CYAN if danger.is_empty() else BRASS
	if _readouts.status.text.is_empty():
		_readouts.status.text = "Sürgüleri tek tek yönet." if _local else "01–02  Devriye     /     03–04  Teller ve tuzaklar     /     05–10  Orman"
	_glass.set_shader_parameter("surge", data.get("surge", 0.0))
	if _local:
		return
	var fault: bool = data.get("fault", false)
	var low: bool = data.get("energy", 1.0) < .20
	_readouts.meter.text = "%%%d" % roundi(data.get("charge", 1.0) * 100.0)
	_readouts.power.text = "●  ÖLÇÜM HATASI" if fault else ("●  GERİLİM AZ" if low else "●  HAT AÇIK")
	_readouts.power.modulate = BRASS if fault or low else CYAN
	_buttons.repair.disabled = cooldowns.get("repair", 0.0) > 0
	if _rear:
		var invasion: float = data.get("invasion", -1.0)
		_readouts.seal_a.modulate = BRASS if invasion >= 0 else EDGE
		_readouts.seal_b.modulate = BRASS if invasion >= .35 else EDGE
	_glass.set_shader_parameter("fault", fault)
	_glass.set_shader_parameter("voltage", data.get("energy", 1.0))
	var rescue_wait := ceili(cooldowns.get("rescue", 0.0))
	if _rescue_wait != rescue_wait:
		_rescue_wait = rescue_wait
		_update_code()
	_readouts.clock.text = "GECE %02d   /   %s" % [data.get("night", 1), data.get("time", "00:00")]
	var active: Array = data.get("active", [])
	var alerts := {"fence": "fence", "pit": "pit", "jam": "birds", "monitor": "soldier", "report": "boar"}
	for id: String in alerts:
		var waiting: bool = cooldowns.get(id, 0.0) > 0
		_buttons[id].disabled = waiting
		var alert := active.has(alerts[id])
		_readouts[id].text = "%d sn" % ceili(cooldowns[id]) if waiting else ("●" if alert else "○")
		_readouts[id].modulate = BRASS if alert else SUBTLE


func _press(id: String) -> void:
	if not opened or _buttons[id].disabled:
		return
	if id == "close":
		dismissed.emit()
	elif id.begins_with("num_"):
		var digit := id.trim_prefix("num_")
		if digit == "Sil":
			_digits = _digits.left(-1)
		elif digit == "Sıfırla":
			_digits = ""
		elif _digits.length() < 2:
			_digits += digit
		_update_code()
	elif id == "rescue":
		var code := _digits
		_digits = ""
		_update_code()
		action.emit("soldier_" + code)
	else:
		action.emit(id)


func _input(event: InputEvent) -> void:
	if not opened or _local or _phone or not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	var code: int = event.keycode
	if code >= KEY_0 and code <= KEY_9:
		_press("num_" + str(code - KEY_0))
	elif code >= KEY_KP_0 and code <= KEY_KP_9:
		_press("num_" + str(code - KEY_KP_0))
	elif code == KEY_BACKSPACE:
		_press("num_Sil")
	elif code in [KEY_ENTER, KEY_KP_ENTER] and _digits.length() == 2:
		_press("rescue")
	else:
		return
	get_viewport().set_input_as_handled()


func _stamp(value: String, rect: Rect2, pixels: int, tint: Color, mono: bool = true) -> Label:
	var label := Label.new()
	_deck.add_child(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = value
	label.add_theme_font_override("font", _mono if mono else _sans)
	label.add_theme_font_size_override("font_size", roundi(pixels * _scale))
	label.modulate = tint
	return label


func _key(id: String, caption: String, rect: Rect2, accent: bool = false) -> Button:
	var key := Button.new()
	_deck.add_child(key)
	_buttons[id] = key
	key.name = id
	key.position = rect.position
	key.size = rect.size
	key.text = caption
	key.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	key.add_theme_font_override("font", _sans)
	var pixels := 22 if _phone else (16 if id.begins_with("num_S") else 19)
	key.add_theme_font_size_override("font_size", roundi(pixels * _scale))
	key.add_theme_color_override("font_color", CYAN if accent else IVORY)
	key.add_theme_color_override("font_hover_color", IVORY)
	key.add_theme_color_override("font_pressed_color", BRASS)
	key.add_theme_color_override("font_disabled_color", Color("#8c9890"))
	key.add_theme_stylebox_override("normal", _bevel(Color("#184440") if accent else Color("#334140"), CYAN if accent else Color("#71827c")))
	key.add_theme_stylebox_override("hover", _bevel(Color("#505445"), BRASS))
	key.add_theme_stylebox_override("pressed", _bevel(DARK, BRASS, true))
	key.add_theme_stylebox_override("disabled", _bevel(Color("#1a2424"), Color("#414b48"), true))
	var outline := _bevel(Color.TRANSPARENT, BRASS)
	outline.draw_center = false
	outline.set_border_width_all(2)
	outline.border_color = BRASS
	key.add_theme_stylebox_override("focus", outline)
	key.pressed.connect(_press.bind(id))
	return key


func _bevel(fill: Color, rim: Color, sunken: bool = false) -> StyleBoxFlat:
	var face := StyleBoxFlat.new()
	face.bg_color = fill
	face.border_color = rim
	face.set_border_width_all(1)
	face.set_corner_radius_all(4)
	face.content_margin_left = 11
	face.content_margin_right = 11
	if not sunken:
		face.shadow_color = Color("#020504bb")
		face.shadow_size = 2
		face.shadow_offset = Vector2(0, 3)
	return face


func _draw_case() -> void:
	var size := _deck.size
	var frame := _bevel(STEEL, EDGE)
	frame.set_corner_radius_all(21 if _phone else 10)
	frame.set_border_width_all(3)
	frame.shadow_size = 33
	frame.shadow_offset = Vector2(0, 17)
	_deck.draw_style_box(frame, Rect2(Vector2.ZERO, size))
	for x in [19, size.x - 19]:
		for y in [19, size.y - 19]:
			var at := Vector2(x, y)
			_deck.draw_circle(at, 6, DARK, true, -1, true)
			_deck.draw_circle(at, 4, EDGE, true, -1, true)
			_deck.draw_line(at - Vector2(2, 2), at + Vector2(2, 2), DARK, 2, true)
	if _phone:
		for i in 16:
			_deck.draw_style_box(_bevel(DARK, EDGE, true), Rect2(149 + i * 16, 28, 7, 36))
		_deck.draw_style_box(_bevel(DARK, EDGE, true), Rect2(45, 134, 454, 224))
		_deck.draw_line(Vector2(65, 290), Vector2(474, 290), EDGE)
		for i in 6:
			var height := 6 + i * 5
			_deck.draw_rect(Rect2(383 + i * 16, 334 - height, 10, height), CYAN if i < _line_level else STEEL)
		return
	var inset := _bevel(Color("#152122"), EDGE, true)
	for i in (1 if _local else 3):
		var x := 40 + 350 * i
		var width := size.x - 80.0 if _local else 332.0
		_deck.draw_style_box(inset, Rect2(x, 111, width, 420))
		_deck.draw_line(Vector2(x + 1, 162), Vector2(x + width - 1, 162), EDGE)
	if not _local:
		_deck.draw_style_box(_bevel(DARK, EDGE, true), Rect2(761, 174, 292, 54))
		for i in 6:
			var x := 401 + 14 * i
			_deck.draw_line(Vector2(x, 76), Vector2(x + 14, 47), Color("#937445"), 7, true)
		_deck.draw_style_box(_bevel(DARK, EDGE, true), Rect2(40, 548, size.x - 80, 77))
		_deck.draw_line(Vector2(350, 558), Vector2(350, 615), EDGE)
	var top := 548 if _local else 642
	_deck.draw_style_box(_bevel(DARK, EDGE, true), Rect2(40, top, size.x - 80, size.y - top - 25))
	_deck.draw_rect(Rect2(40, top + 3, 4, size.y - top - 31), CYAN)


func reset_fright() -> void:
	if _fade:
		_fade.kill()
		_fade = null
	_face.hide()


func scare(kind: String, reduced: bool) -> void:
	if _fade:
		_fade.kill()
	var material := _face.material as ShaderMaterial
	material.shader = FACE
	material.set_shader_parameter("spider", kind in ["pit", "fence"])
	material.set_shader_parameter("seed", float(absi(kind.hash()) % 997))
	material.set_shader_parameter("reduced", reduced)
	material.set_shader_parameter("age", 0.0)
	_face.show()
	_face.modulate.a = 0.0 if reduced else 1.0
	_fade = create_tween()
	if reduced:
		_fade.tween_property(_face, "modulate:a", 0.78, 0.26)
	else:
		_fade.tween_method(func(t: float) -> void: material.set_shader_parameter("age", t), 0.0, 1.0, 0.55)
	_fade.tween_property(_face, "modulate:a", 0.0, 0.38)
	_fade.tween_callback(_face.hide)


func fright(kind: String, reduced: bool) -> void:
	# A nonlethal glimpse never captures input or dismisses the open instrument.
	if _fade:
		_fade.kill()
	var material := _face.material as ShaderMaterial
	material.shader = INTRUDER
	material.set_shader_parameter("locker", kind in ["locker", "dolap"])
	material.set_shader_parameter("scribe", kind in ["scribe", "katip"])
	material.set_shader_parameter("reduced", reduced)
	material.set_shader_parameter("age", 0.0)
	_face.modulate.a = 0.0 if reduced else 1.0
	_face.show()
	_fade = create_tween()
	if reduced:
		_fade.tween_property(_face, "modulate:a", 0.5, 0.22)
	else:
		_fade.tween_method(func(t: float) -> void: material.set_shader_parameter("age", t), 0.0, 1.0, 0.43)
	_fade.tween_property(_face, "modulate:a", 0.0, 0.28)
	_fade.tween_callback(_face.hide)
