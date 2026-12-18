class_name OutpostHUD
extends CanvasLayer

const OPTICS := preload("res://shaders/Optics.gdshader")
const CRT_DISPLAY := preload("res://shaders/CRTDisplay.gdshader")
const TITLE := preload("res://scripts/HudTitle.gd")
const TITLE_SHADE := preload("res://shaders/HudTitle.gdshader")
const PAPER := Color("#ede9d7")
const MUTED := Color("#c2cac1")
const GOLD := Color("#efb16b")
const TEAL := Color("#a6d7cc")

var modal_open := false
var _screen: Control
var _hud: Control
var _top: Label
var _detail: Label
var _prompt: Label
var _crosshair: Label
var _radio: Label
var _radio_time := 0.0
var _modal: ColorRect
var _body: VBoxContainer
var _title: TITLE
var _sheet: ScrollContainer
var _sheet_width := 0
var _grid: GridContainer
var _text_scale := 1.0
var _sans: SystemFont
var _optics: ShaderMaterial
var _objective: Label
var _objective_box: PanelContainer
var _mono: SystemFont
var _serif: SystemFont
var _base: StyleBoxFlat
var _menu_theme: Theme
var _monitor: TextureRect
var _monitor_material: ShaderMaterial
var _monitor_metrics: Label
var _datestamp: Label
var _day := 1
var _clock := "00:00"
var _channel_buttons: Array[Button] = []
var _flash := 0.0
var _shock := 0.0
var _shock_side := 1.0
var reduced_intensity := false
var interact_key := "E"
var base_fov := 75.0

func _ready() -> void:
	layer = 5
	_mono = SystemFont.new()
	_mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Liberation Mono"])
	_serif = SystemFont.new()
	_serif.font_names = PackedStringArray(["Georgia", "DejaVu Serif", "Liberation Serif"])
	_sans = SystemFont.new()
	_sans.font_names = PackedStringArray(["Segoe UI", "DejaVu Sans", "Liberation Sans"])
	_base = _style(Color("#171c1c"), Color("#46514c"), 2, 17, 11)
	_menu_theme = _make_theme()
	_screen = Control.new()
	add_child(_screen)
	_screen.theme = _menu_theme
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.resized.connect(_fit_sheet)
	var vignette := ColorRect.new()
	_screen.add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_optics = ShaderMaterial.new()
	_optics.shader = OPTICS
	vignette.material = _optics
	_hud = Control.new()
	_screen.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top = _corner_text(Vector2(0, 0), Vector2(32, 25), Vector2(380, 45), 21, PAPER)
	_detail = _corner_text(Vector2(1, 0), Vector2(-371, 26), Vector2(339, 50), 17, PAPER)
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_detail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_crosshair = _corner_text(Vector2(0.5, 0.5), Vector2(-10, -13), Vector2(20, 25), 18, PAPER)
	_crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crosshair.text = "·"
	_prompt = _corner_text(Vector2(0.5, 1), Vector2(-340, -65), Vector2(680, 36), 19, PAPER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radio = _corner_text(Vector2(0.5, 0), Vector2(-445, 72), Vector2(890, 94), 19, GOLD)
	_radio.z_index = 4
	_radio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_radio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio.add_theme_font_override("font", _sans)
	_radio.add_theme_constant_override("outline_size", 5)
	_radio.add_theme_color_override("font_outline_color", Color("#09100f"))
	_radio.hide()
	_objective_box = PanelContainer.new()
	_objective_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_objective_box)
	_objective_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_objective_box.position = Vector2(25, -88) + Vector2(0, _hud.size.y)
	_objective_box.offset_left = 25.0
	_objective_box.offset_top = -88.0
	_objective_box.offset_right = 295.0
	_objective_box.offset_bottom = -24.0
	_objective_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var mission := _style(Color(0.035, 0.047, 0.046, 0.89), TEAL, 0, 15, 9)
	mission.border_width_left = 2
	_objective_box.add_theme_stylebox_override("panel", mission)
	_objective = _label("", 16, TEAL)
	_objective.custom_minimum_size.x = 254
	_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_box.add_child(_objective)
	_objective_box.hide()

func _corner_text(at: Vector2, offset: Vector2, extent: Vector2, font_size: int, color: Color) -> Label:
	var label := _label("", font_size, color)
	_hud.add_child(label)
	label.anchor_left = at.x
	label.anchor_right = at.x
	label.anchor_top = at.y
	label.anchor_bottom = at.y
	label.offset_left = offset.x
	label.offset_top = offset.y
	label.offset_right = offset.x + extent.x
	label.offset_bottom = offset.y + extent.y
	return label

func _label(value: String, font_size: int, color: Color, serif := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", _serif if serif else _mono)
	label.set_meta("base_size", font_size)
	label.add_theme_font_size_override("font_size", roundi(font_size * _text_scale))
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.90))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _style(bg: Color, line: Color, border: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = line
	style.set_border_width_all(border)
	style.set_corner_radius_all(1)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style

func _make_theme() -> Theme:
	var skin := Theme.new()
	skin.default_font = _sans
	skin.default_font_size = 19
	skin.set_color("font_color", "Button", PAPER)
	skin.set_color("font_hover_color", "Button", Color("#ffead1"))
	skin.set_color("font_focus_color", "Button", Color("#ffead1"))
	var normal := _style(Color("#222c2b"), Color("#3e4e46"), 0, 17, 9)
	normal.border_width_bottom = 1
	var focus := _style(Color(0.9, 0.72, 0.46, 0.08), GOLD, 0, 17, 9)
	focus.border_width_left = 3
	var pressed := _style(Color("#514331"), GOLD, 1, 17, 9)
	skin.set_stylebox("normal", "Button", normal)
	skin.set_stylebox("hover", "Button", _style(Color("#39392f"), Color("#ad8857"), 1, 17, 9))
	skin.set_stylebox("pressed", "Button", pressed)
	skin.set_stylebox("hover_pressed", "Button", pressed)
	skin.set_stylebox("focus", "Button", focus)
	skin.set_stylebox("scroll", "VScrollBar", _style(Color("#212b28"), Color.TRANSPARENT, 0, 6, 1))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		skin.set_stylebox(state, "VScrollBar", _style(Color("#89998b") if state == "grabber" else GOLD, Color.TRANSPARENT, 0, 4, 6))
	skin.set_stylebox("slider", "HSlider", _style(Color("#40524f"), Color.TRANSPARENT, 0, 1, 3))
	for state in ["grabber_area", "grabber_area_highlight"]:
		skin.set_stylebox(state, "HSlider", _style(GOLD, Color.TRANSPARENT, 0, 1, 3))
	skin.set_stylebox("focus", "HSlider", _style(Color.TRANSPARENT, GOLD, 1, 0, 0))
	skin.set_stylebox("panel", "PanelContainer", _base)
	return skin

func set_text_scale(value: float) -> void:
	_text_scale = clampf(value, 1.0, 1.2)
	_menu_theme.default_font_size = roundi(19 * _text_scale)
	for label: Label in _screen.find_children("*", "Label", true, false):
		if label.has_meta("base_size"):
			label.add_theme_font_size_override("font_size", roundi(label.get_meta("base_size") * _text_scale))
	if is_instance_valid(_title):
		_title.set_text_scale(_text_scale)
	_fit_sheet()

func set_hud_visible(value: bool) -> void:
	_hud.visible = value

func telemetry(night_num: int, time: String, pulse: float, zooming: bool, zoom: float, focus_label: String, seated: bool, delta: float) -> void:
	_day = night_num
	_clock = time
	_top.text = "GECE %02d  /  %s" % [night_num, time]
	_detail.text = "%03d BPM%s" % [roundi(pulse), "   ·   OTURUYOR" if seated else ""]
	_detail.modulate = Color("#ffb19d") if pulse >= 112.0 else Color.WHITE
	_crosshair.text = "+" if zooming else "·"
	_prompt.visible = not modal_open
	if zooming:
		_prompt.text = "DÜRBÜN  ×%.1f" % (base_fov / zoom)
	elif not focus_label.is_empty():
		_prompt.text = interact_key + "  /  " + focus_label
	else:
		_prompt.text = ""
	var panic := clampf((pulse - 75.0) / 88.0, 0.0, 1.0)
	_optics.set_shader_parameter("panic", 0.0 if reduced_intensity else panic)
	_optics.set_shader_parameter("binoculars", float(zooming and not modal_open))
	_flash = move_toward(_flash, 0.0, delta * 1.6)
	_optics.set_shader_parameter("flash", 0.0 if reduced_intensity else _flash)
	_shock = move_toward(_shock, 0.0, delta * 1.65)
	_optics.set_shader_parameter("shock", 0.0 if reduced_intensity else _shock)
	_optics.set_shader_parameter("shock_side", _shock_side)
	if _radio_time > 0.0:
		_radio_time -= delta
		_radio.visible = _radio_time > 0.0

func message(value: String, seconds := 6.0) -> void:
	_radio.text = value
	_radio_time = seconds
	_radio.show()

func clear_message() -> void:
	_radio_time = 0.0
	_radio.hide()

func objective(value: String) -> void:
	_objective.text = value
	_objective_box.visible = not modal_open and not value.is_empty()

func flash() -> void:
	_flash = 0.0 if reduced_intensity else 0.72

func jolt(strength: float, direction: float) -> void:
	_shock = 0.0 if reduced_intensity else maxf(_shock, strength)
	_shock_side = -1.0 if direction < 0 else 1.0

func reset_effects() -> void:
	_shock = 0.0
	_flash = 0.0

func open(caption: String, title: String, body: String, width := 580) -> void:
	close()
	modal_open = true
	_crosshair.hide()
	_prompt.hide()
	_top.hide()
	_detail.hide()
	_objective_box.hide()
	_radio.offset_top = 0
	_radio.offset_bottom = 86
	_modal = ColorRect.new()
	_modal.color = Color(0.016, 0.03, 0.032, 0.74)
	_screen.add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if title == "4 NUMARALI\nMEVZİ":
		var shade := ShaderMaterial.new()
		shade.shader = TITLE_SHADE
		_modal.material = shade
		_title = TITLE.new()
		_modal.add_child(_title)
		_title.setup(_serif, _mono, caption, _text_scale)
		_body = _title.options
		return
	_sheet_width = width
	var frame := PanelContainer.new()
	frame.name = "FieldRecord"
	var page := _style(Color("#111a19"), Color("#54655d"), 1, 24, 20)
	page.shadow_size = 18
	page.shadow_color = Color(0, 0, 0, 0.32)
	frame.add_theme_stylebox_override("panel", page)
	_modal.add_child(frame)
	_sheet = ScrollContainer.new()
	_sheet.name = "RecordScroll"
	_sheet.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.follow_focus = true
	frame.add_child(_sheet)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 9)
	_sheet.add_child(_body)
	_body.minimum_size_changed.connect(_fit_sheet)
	if not caption.is_empty():
		var label := _label(caption, 15, GOLD)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(label)
	var heading := _label(title, 35 if width < 900 else 27, PAPER, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(heading)
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1.0
	rule.color = Color("#536254")
	_body.add_child(rule)
	if not body.is_empty():
		var paragraph := _label(body, 19, MUTED)
		paragraph.add_theme_font_override("font", _sans)
		paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		paragraph.add_theme_constant_override("line_spacing", 4)
		_body.add_child(paragraph)
	if caption.begins_with("TELSİZ FORMU") and title == "Konum":
		_grid = GridContainer.new()
		_grid.columns = 2
		_grid.add_theme_constant_override("h_separation", 9)
		_grid.add_theme_constant_override("v_separation", 9)
		_body.add_child(_grid)
	_fit_sheet()

# Reserve the top strip for the live radio. Follow focus even in very long forms.
func _fit_sheet() -> void:
	if not is_instance_valid(_sheet) or not is_instance_valid(_body):
		return
	var frame := _sheet.get_parent() as PanelContainer
	var extent := _screen.size
	var width := minf(_sheet_width, extent.x - 48.0)
	if is_instance_valid(_monitor):
		var margins := 335.0 + (_text_scale - 1.0) * 158.0
		_monitor.custom_minimum_size.y = clampf(extent.y - margins - 100.0, 160.0, (width - 66.0) * 9.0 / 16.0)
	var content_height := _body.get_combined_minimum_size().y + 40.0
	frame.size = Vector2(width, minf(content_height, extent.y - 116.0))
	frame.position = ((extent - frame.size) * 0.5 + Vector2(0, 28)).round()

func add_content(control: Control) -> void:
	_body.add_child(control)

func add_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if _grid != null and _grid.get_child_count() < 10:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_grid.add_child(button)
	else:
		_body.add_child(button)
	if _title:
		_title.style_action(button)
	else:
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = 44
	button.pressed.connect(callback)
	if get_viewport().gui_get_focus_owner() == null:
		button.grab_focus()
	return button

func add_slider(label_text: String, current: float, minimum: float, maximum: float, step: float, changed: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.custom_minimum_size.y = 44.0
	add_content(row)
	var title := _label(label_text, 18, PAPER)
	title.add_theme_font_override("font", _sans)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(title)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = current
	slider.scrollable = false
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(125, 26)
	slider.tooltip_text = label_text
	row.add_child(slider)
	var amount := _label("", 17, GOLD)
	amount.custom_minimum_size.x = 68
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(amount)
	var display := func(value: float) -> void:
		amount.text = String.num(value, step_decimals(step))
	display.call(slider.value)
	slider.value_changed.connect(display)
	slider.value_changed.connect(changed)
	if get_viewport().gui_get_focus_owner() == null:
		slider.grab_focus()
	return slider

func add_scroll_text(value: String, height: int) -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = height
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, GOLD, 1, 0, 0))
	scroll.gui_input.connect(_read_notes.bind(scroll))
	_body.add_child(scroll)
	var notes := VBoxContainer.new()
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes.add_theme_constant_override("separation", 14)
	scroll.add_child(notes)
	for entry in value.split("\n\n", false):
		var tone := MUTED
		if entry.contains("TEYİT EDİLDİ"):
			tone = TEAL
		elif entry.contains("TEYİTSİZ") or entry.contains("BİLDİRİM EKSİK"):
			tone = GOLD
		var paragraph := _label(entry, 18, tone)
		paragraph.add_theme_font_override("font", _sans)
		paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		paragraph.add_theme_constant_override("line_spacing", 5)
		notes.add_child(paragraph)

func _read_notes(event: InputEvent, scroll: ScrollContainer) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var step := roundi(scroll.size.y * 0.86)
	match event.keycode:
		KEY_PAGEUP:
			scroll.scroll_vertical -= step
		KEY_PAGEDOWN:
			scroll.scroll_vertical += step
		KEY_HOME:
			scroll.scroll_vertical = 0
		KEY_END:
			scroll.scroll_vertical = ceili(scroll.get_v_scroll_bar().max_value)
		_:
			return
	scroll.accept_event()

func add_monitor(network: SecurityCameraNetwork, names: Array[String], change_channel: Callable) -> void:
	_monitor_metrics = _label("", 18, TEAL)
	_body.add_child(_monitor_metrics)
	var bezel := PanelContainer.new()
	bezel.add_theme_stylebox_override("panel", _style(Color("#090d0d"), Color("#384743"), 2, 7, 7))
	_body.add_child(bezel)
	_monitor = TextureRect.new()
	_monitor.name = "MonitorFeed"
	_monitor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monitor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_monitor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_monitor_material = ShaderMaterial.new()
	_monitor_material.shader = CRT_DISPLAY
	_monitor.material = _monitor_material
	bezel.add_child(_monitor)
	_datestamp = _label("", 15, Color("#c0d9cf"))
	_datestamp.add_theme_constant_override("outline_size", 3)
	_datestamp.add_theme_color_override("font_outline_color", Color("#04110e"))
	_monitor.add_child(_datestamp)
	_datestamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_datestamp.offset_top = -42.0
	_datestamp.offset_left = 30.0
	_datestamp.offset_right = 384.0
	_datestamp.offset_bottom = -15.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	_body.add_child(row)
	_monitor_button(row, "‹", change_channel.bind(-1, true))
	for index in range(network.feeds.size()):
		var button := _monitor_button(row, "%02d" % (index + 1), change_channel.bind(index, false))
		button.toggle_mode = true
		button.tooltip_text = names[index]
		_channel_buttons.append(button)
	_monitor_button(row, "›", change_channel.bind(1, true))
	_body.add_child(_label("1–%d  Kanal seç    ← / →  Önceki / Sonraki    Esc  Ayrıl" % network.feeds.size(), 14, MUTED))
	_fit_sheet()
	update_monitor(network, names)
	focus_monitor_channel(network.selected)

func focus_monitor_channel(index: int) -> void:
	if index >= 0 and index < _channel_buttons.size():
		_channel_buttons[index].grab_focus()

func _monitor_button(row: HBoxContainer, label: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.add_theme_font_override("font", _mono)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	row.add_child(button)
	return button

func update_monitor(network: SecurityCameraNetwork, names: Array[String]) -> void:
	if not is_instance_valid(_monitor):
		return
	var index := network.selected
	var state := network.states[index]
	var archive := index == 4 and network.archive_signal
	var stamp := ""
	if _day <= 3:
		stamp = "%02d.11.2026" % (17 + _day - int(archive))
	else:
		stamp = "N%03d" % _day
	_datestamp.text = "● REC   %s   %s" % [stamp, _clock] if state in [0, 3] else ""
	_datestamp.offset_left = 30.0 + maxf(0.0, (_monitor.size.x - _monitor.size.y * 16.0 / 9.0) * 0.5)
	var source := network.feeds[index].get_texture()
	if _monitor.texture != source:
		_monitor.texture = source
	for channel in range(_channel_buttons.size()):
		_channel_buttons[channel].set_pressed_no_signal(channel == index)
	var intensity := 0.0 if reduced_intensity else 1.0
	_monitor_material.set_shader_parameter("state", state)
	_monitor_material.set_shader_parameter("disturbance", network.disturbances[index] * intensity)
	_monitor_material.set_shader_parameter("intensity", intensity)
	_monitor_metrics.text = "%s     %s" % [names[index],
		"%d×%d  /  %d FPS" % [network.system_sizes[index].x, network.system_sizes[index].y,
		roundi(network.system_fps[index])] if state in [0, 3] else "GÖRÜNTÜ YOK"]

func close() -> void:
	if is_instance_valid(_modal):
		_modal.hide()
		_modal.queue_free()
	_modal = null
	_body = null
	_title = null
	_grid = null
	_sheet = null
	modal_open = false
	_monitor = null
	_monitor_material = null
	_monitor_metrics = null
	_channel_buttons.clear()
	if is_instance_valid(_radio):
		_radio.offset_top = 72.0
		_radio.offset_bottom = 166.0
	if is_instance_valid(_crosshair):
		_crosshair.show()
		_top.show()
		_detail.show()
		_objective_box.visible = not _objective.text.is_empty()
