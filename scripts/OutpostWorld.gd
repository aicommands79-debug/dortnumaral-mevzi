extends Node3D

const FENCE_SHADER := preload("res://shaders/GalvanizedFence.gdshader")
const SURFACE_SHADER := preload("res://shaders/ScuffedSurface.gdshader")
const PBR := preload("res://scripts/OutpostMaterials.gd")
const BOOTH_PROPS := preload("res://scripts/BoothProps.gd")
const RADIO_HOUSING := preload("res://assets/runtime/booth/DeskRadio.glb")
const WEATHER := preload("res://scripts/WorldWeather.gd")
const STEAM := preload("res://shaders/WorldSteam.gdshader")

const BOOTH_WIDTH := 2.0
const INTERIOR_HEIGHT := 2.25
const WORLD_LAYER := 1
const FOCUS_LAYER := 2
const CAMERA_ORIGINS: Array[Vector3] = [
	Vector3(-4.1, 3.18, -4.4), Vector3(-6.1, 2.63, -4.75),
	Vector3(5.4, 2.87, 0.9), Vector3(4.1, 3.33, -14.8),
	Vector3(1.5, 2.76, 6.4), Vector3(-4.7, 2.97, -6.95),
	Vector3(10.6, 3.08, 4.45), Vector3(11.4, 4.45, -28.6),
]
const CAMERA_TARGETS: Array[Vector3] = [
	Vector3(-2.0, 1.4, -19.5), Vector3(-12.3, 1.4, -8.2),
	Vector3(11.0, 1.7, -3.2), Vector3(4.2, 1.2, -10.0),
	Vector3(0.3, 1.15, 0.72), Vector3(4.8, 0.9, -5.6),
	Vector3(14.8, 1.35, 1.50), Vector3(8.4, 2.0, -43.8),
]

var player_spawn := Vector3(0.08, 0.01, 0.49)
var seat_position := Vector3(-0.16, 0.01, 0.18)
var exit_position := Vector3(0.42, 0.01, 1.0)
var barracks_entry := Vector3(14.67, 0.01, 1.56)
var security_cameras: Array[Transform3D] = []
var clue_positions: Array[Vector3] = [
	Vector3(-8.7, 4.6, -32.0),
	Vector3(10.5, 5.4, -37.0),
	Vector3(1.1, 0.8, -49.0),
	Vector3(4.8, 3.25, -43.0),
]
var curtain_count := 3
var monitor_screens: Array[MeshInstance3D] = []
var terminal_mount: Node3D

var _colors: Dictionary[String, Material] = {}
var _booth: Node3D
var _yard: Node3D
var _ceiling_lamp: OmniLight3D
var _fixtures: Array[MeshInstance3D] = []
var _curtains: Array[Node3D] = []
var _curtain_tweens: Array[Tween] = []
var _hatch: Node3D
var _hatch_focus: StaticBody3D
var _panel_focus: Array[StaticBody3D] = []
var _panel_light: MeshInstance3D
var _door: Node3D
var _door_collision: CollisionShape3D
var _terminal_focus: StaticBody3D
var _terminal_display: Label3D
var _terminal_lamp: MeshInstance3D
var _patrols: Array[Node3D] = []
var _watch_lamps: Array[OmniLight3D] = []
var _watch_lamp_lenses: Array[MeshInstance3D] = []
var _outside_spots: Array[SpotLight3D] = []
var _outside_fixtures: Array[MeshInstance3D] = []
var _barracks_lamps: Array[OmniLight3D] = []
var _evidence_key: OmniLight3D
var _evidence_rim: OmniLight3D
var _evidence_strength := 0.0
var _apex_atmosphere := false
var _barracks_entry_focus: StaticBody3D
var _barracks_entry_sign: Node3D
var _barracks_route: Node3D
var _yard_gate_leaves: Array[Node3D] = []
var _yard_gate_collision: CollisionShape3D
var _barracks_percent := 100
var _siege_active := false
var _elapsed := 0.0
var _weather := WEATHER.new()
var _hour_hand: Node3D
var _minute_hand: Node3D
var _desk_light: OmniLight3D
var _memory_cup: Node3D
var _memory_ring: Node3D
var _memory_focus: StaticBody3D


func _ready() -> void:
	_make_materials()
	_make_environment()
	_booth = _anchor(self, "Nöbet Kulübesi")
	_yard = _anchor(self, "Orman Sınırı")
	_make_booth()
	_make_desk()
	_make_emergency_panel()
	_make_roof()
	_make_grounds()
	_make_forest()
	_make_barracks()
	_make_barracks_route()
	_make_camera_mounts()
	_make_incident_lights()
	set_curtain_defaults()
	set_hatch(false)
	set_terminal_status(false)
	set_terminal_available(false)
	set_barracks_entry(false)
	set_watch_night(1)


func set_watch_night(number: int) -> void:
	_weather.apply_night(number)
	set_watch_time(0.0)
	set_memory_stage(0)


func set_watch_time(elapsed: float) -> void:
	# A real second corresponds to one minute on the shift clock.
	_minute_hand.rotation.z = -TAU * elapsed / 60.0
	_hour_hand.rotation.z = -TAU * elapsed / 720.0


func set_memory_stage(stage: int) -> void:
	_memory_cup.visible = stage == 1
	_memory_ring.visible = stage == 2
	_memory_focus.collision_layer = FOCUS_LAYER if stage in [1, 2] else 0
	_memory_focus.set_meta("interaction_label", "İkinci bardağı incele" if stage == 1 else "Bardak izini incele")


func _process(delta: float) -> void:
	_elapsed += delta
	for index in _patrols.size():
		var patrol: Node3D = _patrols[index]
		var phase := _elapsed * (0.21 + 0.02 * index) + 2.1 * index
		patrol.position.x = sin(phase) * 1.28
		patrol.rotation.y = -PI * 0.5 if cos(phase) < 0.0 else PI * 0.5
	if _siege_active:
		for index in _watch_lamps.size():
			_watch_lamps[index].light_energy = 2.35 * pow(0.5 + 0.5 * cos(_elapsed * 3.7 + index), 2.1) + 0.2
	if _apex_atmosphere:
		for index in _outside_spots.size():
			var faint := 0.04 + 0.48 * pow(0.5 + 0.5 * sin(_elapsed * 2.15 + index * 1.8), 4.0)
			_outside_spots[index].light_energy = faint
	if _evidence_strength > 0.0:
		var envelope := 0.91 + 0.09 * sin(_elapsed * 3.25)
		_evidence_key.light_energy = 4.2 * _evidence_strength * envelope
		_evidence_rim.light_energy = 3.2 * _evidence_strength * envelope
	if is_instance_valid(_terminal_focus):
		var layer := FOCUS_LAYER if terminal_mount.visible else 0
		if _terminal_focus.collision_layer != layer:
			_terminal_focus.collision_layer = layer


func set_curtain_defaults() -> void:
	_curtain_tweens.resize(_curtains.size())
	for index in _curtains.size():
		if _curtain_tweens[index] != null:
			_curtain_tweens[index].kill()
		_curtain_tweens[index] = null
		_curtains[index].scale.x = 0.19


func set_curtain(index: int, closed: bool) -> void:
	if index < 0 or index >= _curtains.size():
		return
	if _curtain_tweens[index] != null:
		_curtain_tweens[index].kill()
	var tween := create_tween()
	_curtain_tweens[index] = tween
	tween.tween_property(_curtains[index], "scale:x", 1.0 if closed else 0.19, 0.24)


func set_interior_light(enabled: bool) -> void:
	_ceiling_lamp.visible = enabled
	_desk_light.visible = enabled
	for mesh in _fixtures:
		mesh.material_override = _colors["bulb_dim"] if enabled else _colors["glass_dark"]


func set_hatch(open: bool) -> void:
	_hatch.rotation.x = -1.69 if open else 0.0
	_hatch_focus.position.y = 1.29 if open else 1.04
	_hatch_focus.position.z = 0.58 if open else 0.70
	_hatch_focus.set_meta("interaction_label", "Panel kapağını kapat" if open else "Panel kapağını aç")
	for body in _panel_focus:
		body.set_deferred("collision_layer", FOCUS_LAYER if open else 0)
	_panel_light.material_override = _colors["green"] if open else _colors["glass_dark"]


func set_exit(open: bool) -> void:
	_door.rotation.y = 1.54 if open else 0.0
	_door_collision.set_deferred("disabled", open)


func set_terminal_available(enabled: bool) -> void:
	terminal_mount.visible = enabled
	_terminal_focus.collision_layer = FOCUS_LAYER if enabled else 0


func set_terminal_status(connected: bool) -> void:
	_terminal_display.text = "UYDU BAĞLI" if connected else "HAT YOK"
	_terminal_display.modulate = Color("#8df7bf") if connected else Color("#ca834c")
	_terminal_lamp.material_override = _colors["green"] if connected else _colors["amber"]


func set_barracks_population(percent: int) -> void:
	_barracks_percent = clampi(percent, 0, 100)
	for index in _patrols.size():
		_patrols[index].visible = (index * 33) < _barracks_percent


func set_barracks_entry(active: bool) -> void:
	_barracks_entry_focus.set_deferred("collision_layer", FOCUS_LAYER if active else 0)
	_barracks_entry_sign.visible = active
	_barracks_route.visible = active
	_yard_gate_collision.set_deferred("disabled", active)
	for side in _yard_gate_leaves.size():
		_yard_gate_leaves[side].rotation.y = float(1 - side * 2) * 1.56 if active else 0.0


func set_siege(active: bool) -> void:
	_siege_active = active
	for index in _watch_lamps.size():
		_watch_lamps[index].visible = active
		_watch_lamp_lenses[index].material_override = _colors["red"] if active else _colors["red_cap"]


func set_apex_atmosphere(active: bool) -> void:
	_apex_atmosphere = active
	_weather.still_forest(active)
	for index in _outside_spots.size():
		_outside_spots[index].light_energy = 0.18 if active else 3.7
		_outside_fixtures[index].material_override = _colors["bulb_dim"] if active else _colors["bulb"]
	for light in _barracks_lamps:
		light.light_energy = float(light.get_meta("normal_energy")) * (0.30 if active else 1.0)


func set_incident_lights(center: Vector3, strength: float) -> void:
	_evidence_strength = clampf(strength, 0.0, 1.0)
	_evidence_key.visible = _evidence_strength > 0.0
	_evidence_rim.visible = _evidence_strength > 0.0
	_evidence_key.global_position = center + Vector3(0.95, 1.95, 1.25)
	_evidence_rim.global_position = center + Vector3(-0.80, 1.40, -1.65)
	_evidence_key.light_energy = 4.2 * _evidence_strength
	_evidence_rim.light_energy = 3.2 * _evidence_strength


func _make_incident_lights() -> void:
	_evidence_key = _light(_yard, Vector3.ZERO, Color("#cedcc5"), 0.0, 8.2)
	_evidence_rim = _light(_yard, Vector3.ZERO, Color("#80a6ca"), 0.0, 7.2)
	_evidence_key.name = "Olay Alanı Saha Işığı"
	_evidence_rim.name = "Olay Alanı Kenar Işığı"
	_evidence_key.light_volumetric_fog_energy = 0.24
	_evidence_rim.light_volumetric_fog_energy = 0.48
	set_incident_lights(Vector3.ZERO, 0.0)


func _make_materials() -> void:
	_colors["plaster"] = PBR.surface(PBR.STONE, "#aca28a", 1.2, 0.65)
	_colors["sill"] = PBR.surface(PBR.TABLE, "#726c54", 1.5, 0.70)
	_colors["metal"] = PBR.surface(PBR.STEEL, "#6b746d", 2.6, 0.35, 0.54)
	_colors["roof"] = PBR.surface(PBR.STEEL, "#6f776d", 1.0, 0.73, 0.61)
	_colors["desk"] = PBR.surface(PBR.TABLE, "#a59276", 1.17, 0.81)
	_colors["concrete"] = PBR.surface(PBR.STONE, "#797c77", 0.88, 0.82)
	_weathered("road", "#353531", "#202a28", 16.0, 0.69)
	_weathered("earth", "#202d22", "#101b18", 7.0)
	_colors["wall_out"] = PBR.surface(PBR.STONE, "#808b82", 0.70, 0.77)
	_colors["floorboards"] = PBR.surface(PBR.BOARDS, "#776b57", 1.0, 0.66)
	_colors["enamel"] = PBR.surface(PBR.ENAMEL, "#797a65", 1.25, 0.82)
	var curtain := PBR.surface(PBR.CLOTH, "#746b4d", 1.7, 0.71, 0.0, false)
	curtain.cull_mode = BaseMaterial3D.CULL_DISABLED
	_colors["curtain"] = curtain
	_weathered("tree", "#302d24", "#191c17", 3.0)
	_tone("steel", "#434943", 0.54, 0.46)
	_tone("rubber", "#1e221d", 0.69)
	_tone("case", "#30372c", 0.62, 0.33)
	_tone("bronze", "#795e39", 0.58, 0.37)
	_tone("brass", "#beab77", 0.45, 0.55)
	_tone("ceramic", "#b6ad91", 0.33)
	_tone("enamel_blue", "#264654", 0.26, 0.18)
	_tone("tea", "#50230f", 0.12)
	_tone("tea_stain", "#341d10", 0.23)
	_tone("oxidized", "#a87244", 0.19, 0.27)
	_tone("aged_paper", "#baac83", 0.86)
	_tone("paper", "#b6ad91", 0.96)
	_tone("ink", "#323e35", 0.86)
	_tone("book", "#373d2d", 0.84)
	_tone("safe", "#424c3b", 0.64, 0.22)
	_tone("stripe", "#b7a45f", 0.69)
	_tone("gray", "#a6a793", 0.61)
	_tone("paint", "#868c60", 0.68)
	_tone("red_cap", "#822d29", 0.5)
	_tone("cloth", "#313927", 0.98)
	_tone("cloth_fold", "#475039", 0.94)
	_tone("glass_dark", "#142323", 0.29)
	_tone("soldier", "#202b25", 0.87)
	_tone("uniform", "#4b4e34", 0.94)
	_tone("skin", "#816757", 0.88)
	_tone("bulb", "#dccaa1", 0.4, 0.0, 1.25)
	_tone("bulb_dim", "#b6aa8c", 0.4, 0.0, 0.37)
	_tone("barracks_bulb", "#cda878", 0.4, 0.0, 0.74)
	_tone("red", "#c75036", 0.4, 0.0, 1.0)
	_tone("amber", "#d1a663", 0.4, 0.0, 0.95)
	_tone("green", "#61d79e", 0.4, 0.0, 1.0)
	_tone("mark", "#b3c5af", 0.4, 0.0, 0.20)
	_tone("leaves_dark", "#31533e", 0.93)
	_tone("leaves_light", "#33593f", 0.98)
	_tone("oil", "#142522", 0.19)
	_tone("cam_glass", "#2f6566", 0.21, 0.33)


func _make_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0b141d")
	env.background_energy_multiplier = 0.47
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8ca9b0")
	env.ambient_light_energy = 0.20
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("#142331")
	env.fog_light_energy = 0.55
	env.fog_density = 0.016
	if RenderingServer.get_current_rendering_method() == "forward_plus" and DisplayServer.get_name() != "headless":
		env.ssao_enabled = true
		env.ssao_radius = 0.47
		env.ssao_intensity = 1.2
		env.ssao_power = 1.35
		env.glow_enabled = true
		env.glow_bloom = 0.023
		env.glow_intensity = 0.30
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.011
		env.volumetric_fog_albedo = Color("#566c71")
		env.volumetric_fog_emission = Color("#17283a")
		env.volumetric_fog_emission_energy = 0.053
		env.volumetric_fog_length = 66.0
		env.volumetric_fog_temporal_reprojection_enabled = false
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var moon := DirectionalLight3D.new()
	moon.name = "Ay Işığı"
	moon.rotation_degrees = Vector3(-39.0, -123.0, 0.0)
	moon.light_color = Color("#93b2cb")
	moon.light_energy = 0.16
	moon.directional_shadow_max_distance = 42.0
	moon.shadow_enabled = true
	add_child(moon)
	_weather.install(self, env, moon, _colors["road"] as ShaderMaterial)


func _make_booth() -> void:
	_solid(_booth, Vector3(0, -0.09, 0), Vector3(2.16, 0.18, 2.16), "concrete")
	_box(_booth, Vector3(0, 0.006, 0.02), Vector3(1.98, 0.012, 1.98), "floorboards")
	_box(_booth, Vector3(0.38, 0.017, 0.74), Vector3(0.63, 0.008, 0.46), "cloth")
	for index in 6:
		_box(_booth, Vector3(0.38, 0.024, 0.55 + index * 0.076), Vector3(0.59, 0.007, 0.012), "cloth_fold")

	_solid(_booth, Vector3(-1.07, 1.125, 0), Vector3(0.14, INTERIOR_HEIGHT, BOOTH_WIDTH), "plaster")
	_solid(_booth, Vector3(0, 0.49, -1.07), Vector3(BOOTH_WIDTH, 0.98, 0.14), "plaster")
	_solid(_booth, Vector3(0, 2.07, -1.07), Vector3(BOOTH_WIDTH, 0.36, 0.14), "plaster")
	for x in [-0.89, 0.89]:
		_solid(_booth, Vector3(x, 1.42, -1.07), Vector3(0.22, 0.88, 0.14), "plaster")
	_solid(_booth, Vector3(1.07, 0.53, 0), Vector3(0.14, 1.06, BOOTH_WIDTH), "plaster")
	_solid(_booth, Vector3(1.07, 2.055, 0), Vector3(0.14, 0.39, BOOTH_WIDTH), "plaster")
	_solid(_booth, Vector3(1.07, 1.46, -0.84), Vector3(0.14, 0.8, 0.32), "plaster")
	_solid(_booth, Vector3(1.07, 1.46, 0.69), Vector3(0.14, 0.8, 0.62), "plaster")
	_solid(_booth, Vector3(-0.46, 1.125, 1.07), Vector3(1.08, INTERIOR_HEIGHT, 0.14), "plaster")
	_solid(_booth, Vector3(0.91, 1.125, 1.07), Vector3(0.18, INTERIOR_HEIGHT, 0.14), "plaster")
	_solid(_booth, Vector3(0.44, 2.145, 1.07), Vector3(0.76, 0.21, 0.14), "plaster")
	_box(_booth, Vector3(-0.996, 0.426, 0), Vector3(0.011, 0.83, 1.99), "enamel")
	_box(_booth, Vector3(0.996, 0.426, 0), Vector3(0.011, 0.83, 1.99), "enamel")
	_box(_booth, Vector3(0, 0.426, -0.996), Vector3(2.0, 0.83, 0.011), "enamel")
	_box(_booth, Vector3(-0.46, 0.426, 0.996), Vector3(1.07, 0.83, 0.011), "enamel")
	for x in [-0.983, 0.983]:
		_box(_booth, Vector3(x, 0.074, 0), Vector3(0.023, 0.14, 1.98), "sill")

	var north := _anchor(_booth, "Orman Penceresi", Vector3(0, 0, -0.985))
	_window_frame(north, 1.6, 1.40, 0.88, true)
	_curtain(north, -0.80, 1, 0.80, 1.42, 0.87, 0, "Sol perde")
	_curtain(north, 0.80, -1, 0.80, 1.42, 0.87, 1, "Sağ perde")
	var east := _anchor(_booth, "Kışla Penceresi", Vector3(0.985, 0, -0.15))
	east.rotation.y = -PI * 0.5
	_window_frame(east, 1.09, 1.45, 0.79, false)
	_curtain(east, 0.545, -1, 1.09, 1.48, 0.78, 2, "Yan perde")
	_make_door()
	_make_wall_details()


func _window_frame(window: Node3D, width: float, height: float, frame_height: float, has_center: bool) -> void:
	var aperture := Vector2(width - 0.04, frame_height - 0.038)
	var pane := _quad(window, Vector3(0, height, -0.03), aperture, _weather.pane(aperture))
	pane.name = "Buğulu cam"
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sign_x in [-1, 1]:
		_box(window, Vector3(sign_x * width * 0.5, height, 0), Vector3(0.044, frame_height, 0.17), "metal")
	for sign_y in [-1, 1]:
		_box(window, Vector3(0, height + sign_y * frame_height * 0.5, 0), Vector3(width, 0.042, 0.185), "metal")
	_box(window, Vector3(0, height - frame_height * 0.5 - 0.015, 0.02), Vector3(width + 0.10, 0.029, 0.23), "sill")
	if has_center:
		_box(window, Vector3(0, height, -0.025), Vector3(0.018, frame_height, 0.071), "metal")
		_box(window, Vector3(0, height + 0.47, -0.04), Vector3(1.6, 0.062, 0.09), "sill")
	for sign_x in [-1, 1]:
		for index in 4:
			var strip := _box(window, Vector3(sign_x * (width * 0.48 - index * 0.014), height - frame_height * 0.37, -0.003), Vector3(0.008, 0.075 + index * 0.017, 0.002), "steel")
			strip.rotation.z = float(sign_x) * -0.20


func _curtain(window: Node3D, anchor_x: float, side: int, width: float, height: float, panel_height: float, index: int, label: String) -> void:
	var bank := _anchor(window, "Perde%d" % index, Vector3(anchor_x, height, 0.125))
	_curtains.append(bank)
	_mesh(bank, Vector3(0, 0, 0.018), BOOTH_PROPS.curtain_mesh(width, panel_height, side), _colors["curtain"])
	for fold in 9:
		var track_x := side * width * float(fold) / 8.0
		_cyl(bank, Vector3(track_x, panel_height * 0.51 + 0.008, 0.002), 0.007, 0.030, "brass")
	_box(window, Vector3(anchor_x + side * width * 0.5, height + panel_height * 0.51 + 0.03, 0.11), Vector3(width + 0.015, 0.014, 0.018), "brass")
	var pull_x := anchor_x + side * 0.062
	_box(window, Vector3(pull_x, height - panel_height * 0.09, 0.22), Vector3(0.024, 0.17, 0.013), "brass")
	_focus(window, "curtain_%d" % index, label, Vector3(pull_x, height + 0.055, 0.255), Vector3(0.15, panel_height * 0.95, 0.15))


func _make_door() -> void:
	_door = _anchor(_booth, "Arka Kapı", Vector3(0.815, 0, 1.05))
	_box(_door, Vector3(-0.375, 1.014, 0), Vector3(0.75, 2.01, 0.075), "safe")
	for y in [0.16, 1.04, 1.89]:
		_box(_door, Vector3(-0.375, y, -0.048), Vector3(0.67, 0.06, 0.033), "metal")
	for x in [-0.69, -0.06]:
		_box(_door, Vector3(x, 1.01, -0.047), Vector3(0.028, 1.88, 0.027), "metal")
	_box(_door, Vector3(-0.618, 1.035, -0.094), Vector3(0.13, 0.026, 0.03), "brass")
	_box(_door, Vector3(-0.67, 1.035, -0.071), Vector3(0.02, 0.026, 0.06), "brass")
	var door_solid := _physics_box(_booth, Vector3(0.44, 1.014, 1.05), Vector3(0.75, 2.0, 0.075), WORLD_LAYER)
	_door_collision = door_solid.get_child(0) as CollisionShape3D
	_focus(_booth, "exit", "Kışla yönündeki arka kapı", Vector3(0.44, 1.08, 0.938), Vector3(0.73, 1.65, 0.045))
	var door_sign := _anchor(_door, "Kapı Levhası", Vector3(-0.375, 1.64, -0.055))
	door_sign.rotation.y = PI
	_box(door_sign, Vector3.ZERO, Vector3(0.44, 0.097, 0.017), "metal")
	_text(door_sign, Vector3(0, 0.011, 0.011), "KIŞLA", Color("#c3c1a3"), 0.00185)
	_text(door_sign, Vector3(0, -0.026, 0.011), "SERVİS ÇIKIŞI", Color("#999d86"), 0.00079)


func _make_wall_details() -> void:
	var west := _anchor(_booth, "Nöbetçi Duvarı", Vector3(-0.99, 0, 0.0))
	west.rotation.y = PI * 0.5
	_box(west, Vector3(0.25, 1.67, 0.018), Vector3(0.64, 0.29, 0.025), "metal")
	_box(west, Vector3(0.25, 1.67, 0.034), Vector3(0.615, 0.269, 0.005), "paper")
	_text(west, Vector3(0.25, 1.723, 0.05), "4 NUMARALI MEVZİ", Color("#2e362d"), 0.00164)
	_text(west, Vector3(0.25, 1.658, 0.05), "GECE GÖZETLEME NOKTASI", Color("#4e5c49"), 0.00100)
	_text(west, Vector3(0.25, 1.613, 0.05), "NÖBET TALİMATI  /  04", Color("#4e5c49"), 0.00089)
	_box(west, Vector3(0.25, 1.69, 0.043), Vector3(0.48, 0.004, 0.01), "ink")
	_make_channel_card(west)
	var wall_clock := _anchor(west, "Duvar Saati", Vector3(-0.425, 1.78, 0.042))
	_cyl(wall_clock, Vector3.ZERO, 0.12, 0.032, "metal").rotation.x = PI * 0.5
	_cyl(wall_clock, Vector3(0, 0, 0.020), 0.106, 0.009, "paper").rotation.x = PI * 0.5
	for index in 12:
		var angle := TAU * index / 12.0
		var tick := _box(wall_clock, Vector3(sin(angle) * 0.086, cos(angle) * 0.086, 0.027), Vector3(0.004, 0.014, 0.005), "ink")
		tick.rotation.z = -angle
	_minute_hand = _anchor(wall_clock, "Yelkovan", Vector3(0, 0, 0.034))
	_hour_hand = _anchor(wall_clock, "Akrep", Vector3(0, 0, 0.029))
	_box(_minute_hand, Vector3(0, 0.034, 0), Vector3(0.004, 0.081, 0.003), "ink")
	_box(_hour_hand, Vector3(0, 0.02, 0), Vector3(0.009, 0.053, 0.003), "ink")
	_cyl(wall_clock, Vector3(0, 0, 0.037), 0.007, 0.004, "red_cap").rotation.x = PI * 0.5
	for index in 8:
		_box(west, Vector3(-0.59 + index * 0.08, 0.31, 0.016), Vector3(0.06, 0.187, 0.048), "metal")
	_box(west, Vector3(-0.32, 0.31, 0.016), Vector3(0.69, 0.212, 0.041), "roof")


func _make_channel_card(wall: Node3D) -> void:
	var card := _anchor(wall, "Hat dizini", Vector3(0.723, 1.462, 0.016))
	card.rotation.z = 0.065
	var back := _box(card, Vector3(-0.008, -0.006, -0.004), Vector3(0.203, 0.273, 0.004), "aged_paper")
	back.rotation.z = 0.074
	_box(card, Vector3.ZERO, Vector3(0.196, 0.271, 0.002), "paper")
	_box(card, Vector3(0, 0.079, 0.002), Vector3(0.165, 0.003, 0.001), "red_cap")
	var pin := _cyl(card, Vector3(0, 0.121, 0.007), 0.006, 0.012, "red_cap")
	pin.rotation.x = PI * 0.5
	_text(card, Vector3(0, 0.095, 0.003), "YEREL HAT    04", Color("#5f2619"), 0.00056)
	var rows := "01   KUZEY\n02   BATI\n03   DOĞU\n04   KAPI\n05   GÜNEY\n06   İÇ HAT\n07   KIŞLA\n08   AĞAÇ HATTI"
	var channels := _text(card, Vector3(-0.078, -0.01, 0.003), rows, Color("#2a302a"), 0.00048)
	channels.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text(card, Vector3(0.038, -0.111, 0.003), "47.750", Color("#5f2619"), 0.00052)


func _make_roof() -> void:
	_solid(_booth, Vector3(0, INTERIOR_HEIGHT + 0.065, 0), Vector3(2.28, 0.15, 2.31), "roof")
	for z in [-0.77, 0.04, 0.83]:
		_box(_booth, Vector3(0, 2.207, z), Vector3(2.0, 0.073, 0.057), "sill")
	for index in 17:
		_box(_booth, Vector3(-1.18 + index * 0.147, 2.414, 0), Vector3(0.053, 0.055, 2.48), "metal")
	_box(_booth, Vector3(0, 2.367, 0), Vector3(2.50, 0.052, 2.48), "roof")
	_box(_booth, Vector3(0.0, 2.18, -0.09), Vector3(0.67, 0.04, 0.16), "metal")
	for z in [-0.13, -0.055]:
		_fixtures.append(_box(_booth, Vector3(0.0, 2.145, z), Vector3(0.56, 0.022, 0.014), "bulb_dim"))
	_ceiling_lamp = _light(_booth, Vector3(0.0, 2.0, -0.09), Color("#e3cda5"), 0.68, 2.85, true)
	_ceiling_lamp.light_volumetric_fog_energy = 0.15
	_desk_light = _light(_booth, Vector3(-0.81, 1.135, -0.786), Color("#ffc079"), 0.19, 0.82)
	_desk_light.light_volumetric_fog_energy = 0.0
	var monitor_glow := _light(_booth, Vector3(-0.45, 1.09, -0.45), Color("#80bfc8"), 0.047, 0.64)
	monitor_glow.light_volumetric_fog_energy = 0.0
	_switch(_booth, Vector3(0.96, 1.52, 0.62), -PI * 0.5)


func _switch(parent: Node3D, at: Vector3, yaw: float) -> void:
	var switch := _anchor(parent, "Işık Anahtarı", at)
	switch.rotation.y = yaw
	_box(switch, Vector3.ZERO, Vector3(0.129, 0.16, 0.031), "metal")
	_box(switch, Vector3(0, 0, 0.024), Vector3(0.088, 0.121, 0.019), "ceramic")
	_box(switch, Vector3(0, -0.006, 0.039), Vector3(0.028, 0.064, 0.02), "rubber")
	_text(switch, Vector3(0, 0.111, 0.031), "IŞIK", Color("#aeb59c"), 0.00092)
	_focus(switch, "lamp", "İç ışık anahtarı", Vector3(0, 0, 0.04), Vector3(0.17, 0.20, 0.054))


func _make_desk() -> void:
	var desk := _anchor(_booth, "Gözetleme Masası")
	_solid(desk, Vector3(0, 0.80, -0.71), Vector3(1.83, 0.069, 0.57), "desk")
	_box(desk, Vector3(0, 0.783, -0.418), Vector3(1.84, 0.036, 0.022), "bronze")
	for x in [-0.835, 0.835]:
		for z in [-0.915, -0.474]:
			_box(desk, Vector3(x, 0.38, z), Vector3(0.041, 0.76, 0.041), "metal")
			_box(desk, Vector3(x, 0.034, z), Vector3(0.067, 0.051, 0.065), "rubber")
		_box(desk, Vector3(x, 0.16, -0.686), Vector3(0.044, 0.032, 0.474), "metal")
	_box(desk, Vector3(0, 0.731, -0.876), Vector3(1.7, 0.075, 0.063), "metal")
	_box(desk, Vector3(0.62, 0.677, -0.708), Vector3(0.40, 0.177, 0.38), "metal")
	for y in [0.628, 0.722]:
		_box(desk, Vector3(0.625, y, -0.51), Vector3(0.375, 0.085, 0.026), "enamel")
		_box(desk, Vector3(0.625, y + 0.010, -0.483), Vector3(0.081, 0.012, 0.03), "steel")
	_box(desk, Vector3(-0.42, 0.846, -0.74), Vector3(0.79, 0.022, 0.31), "rubber")
	_make_crt(desk, Vector3(-0.414, 1.073, -0.747))
	_focus(desk, "monitor", "Güvenlik monitörü", Vector3(-0.408, 1.065, -0.563), Vector3(0.777, 0.391, 0.048))
	_make_radio(desk)
	_make_logbook(desk)
	_make_thermos(desk)
	_make_memory(desk)
	_make_terminal(desk)
	_make_seat()
	BOOTH_PROPS.dress(_booth, desk)


func _make_crt(desk: Node3D, at: Vector3) -> void:
	var crt := _anchor(desk, "Güvenlik Monitörü", at)
	var housing := BOOTH_PROPS.rounded_case(Vector3(0.765, 0.414, 0.314), 0.044, 0.019)
	var face := BOOTH_PROPS.rounded_case(Vector3(0.772, 0.414, 0.040), 0.046, 0.010)
	var bezel := BOOTH_PROPS.rounded_case(Vector3(0.654, 0.363, 0.029), 0.026, 0.007)
	_mesh(crt, Vector3(0, 0.001, -0.035), housing, _colors["case"])
	_mesh(crt, Vector3(0, 0.006, 0.126), face, _colors["steel"])
	_mesh(crt, Vector3(-0.044, 0.009, 0.151), bezel, _colors["rubber"])
	_box(crt, Vector3(-0.045, 0.010, 0.165), Vector3(0.598, 0.343, 0.009), "glass_dark")
	var screen := _crt_glass(crt, Vector3(-0.045, 0.010, 0.170), Vector2(0.590, 0.335))
	screen.name = "Kamera Görüntüsü"
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.layers = 4
	monitor_screens.append(screen)
	for index in 8:
		_box(crt, Vector3(0.329, -0.057 + 0.016 * index, 0.149), Vector3(0.048, 0.003, 0.009), "rubber")
	_cyl(crt, Vector3(0.328, -0.117, 0.159), 0.025, 0.025, "rubber").rotation.x = PI * 0.5
	_cyl(crt, Vector3(0.328, -0.117, 0.177), 0.014, 0.012, "steel").rotation.x = PI * 0.5
	_box(crt, Vector3(0.328, -0.160, 0.151), Vector3(0.019, 0.011, 0.009), "green")
	for x in [-0.363, 0.366]:
		for y in [-0.178, 0.184]:
			_cyl(crt, Vector3(x, y, 0.148), 0.0056, 0.004, "brass").rotation.x = PI * 0.5
	for index in 15:
		_box(crt, Vector3(-0.245 + index * 0.031, 0.207, -0.047), Vector3(0.008, 0.008, 0.121), "rubber")
	_text(crt, Vector3(0.328, 0.138, 0.151), "KDH–08", Color("#acb0a1"), 0.00057)
	_text(crt, Vector3(0.328, -0.188, 0.151), "HAT", Color("#9fafa7"), 0.00041)


func _crt_glass(parent: Node3D, center: Vector3, size: Vector2) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 12:
		for column in 18:
			var uvs: Array[Vector2] = [
				Vector2(column, row), Vector2(column + 1, row), Vector2(column, row + 1),
				Vector2(column + 1, row), Vector2(column + 1, row + 1), Vector2(column, row + 1),
			]
			for grid in uvs:
				var uv := grid / Vector2(18.0, 12.0)
				var p := (uv - Vector2(0.5, 0.5)) * 2.0
				var bulge := 0.016 * (1.0 - p.x * p.x) * (1.0 - p.y * p.y)
				surface.set_uv(uv)
				surface.add_vertex(Vector3(p.x * size.x * 0.5, -p.y * size.y * 0.5, bulge))
	surface.index()
	surface.generate_normals()
	return _mesh(parent, center, surface.commit(), _colors["glass_dark"])


func _make_radio(desk: Node3D) -> void:
	var radio := _anchor(desk, "Telsiz", Vector3(0.436, 0.922, -0.795))
	radio.add_child(RADIO_HOUSING.instantiate())
	_box(radio, Vector3(-0.075, 0.022, 0.128), Vector3(0.156, 0.05, 0.018), "rubber")
	_box(radio, Vector3(-0.075, 0.022, 0.139), Vector3(0.141, 0.037, 0.009), "glass_dark")
	_text(radio, Vector3(-0.074, 0.023, 0.146), "47.750", Color("#a1c79c"), 0.00113)
	for index in 5:
		_box(radio, Vector3(0.092, 0.026 - index * 0.012, 0.127), Vector3(0.091, 0.004, 0.007), "rubber")
	for x in [-0.153, -0.10, 0.149]:
		_cyl(radio, Vector3(x, -0.047, 0.134), 0.018, 0.021, "rubber").rotation.x = PI * 0.5
	_cyl(radio, Vector3(0.105, 0.221, -0.064), 0.006, 0.27, "steel").rotation.z = -0.19
	_cyl(radio, Vector3(0.079, 0.089, -0.064), 0.023, 0.031, "rubber")
	_box(radio, Vector3(-0.225, -0.037, 0.074), Vector3(0.088, 0.104, 0.052), "rubber").rotation.y = -0.33
	for index in 3:
		_box(radio, Vector3(-0.226, -0.02 + 0.011 * index, 0.105), Vector3(0.063, 0.005, 0.006), "steel").rotation.y = -0.33
	_focus(radio, "radio", "Telsiz", Vector3(-0.021, -0.011, 0.137), Vector3(0.45, 0.179, 0.061))


func _make_logbook(desk: Node3D) -> void:
	var book := _anchor(desk, "Nöbet Defteri", Vector3(0.295, 0.838, -0.528))
	book.rotation.y = 0.12
	_box(book, Vector3.ZERO, Vector3(0.303, 0.019, 0.172), "book")
	for x in [-0.072, 0.072]:
		_box(book, Vector3(x, 0.018, 0), Vector3(0.139, 0.018, 0.161), "paper")
		for index in 7:
			_box(book, Vector3(x, 0.027, -0.039 + index * 0.014), Vector3(0.104, 0.001, 0.0015), "ink")
	_box(book, Vector3(0, 0.022, 0.002), Vector3(0.006, 0.007, 0.156), "book")
	var heading := _text(book, Vector3(-0.072, 0.028, -0.061), "NÖBET DEFTERİ", Color("#394538"), 0.00059)
	heading.rotation.x = -PI * 0.5
	var pen := _cyl(book, Vector3(0.09, 0.035, 0.025), 0.004, 0.109, "metal")
	pen.rotation_degrees = Vector3(86, 29, 0)
	_focus(book, "logbook", "Nöbet defteri", Vector3(0, 0.041, 0), Vector3(0.32, 0.052, 0.18))


func _make_thermos(desk: Node3D) -> void:
	var thermos := _anchor(desk, "Termos", Vector3(0.77, 0.834, -0.643))
	_cyl(thermos, Vector3(0, 0.131, 0), 0.055, 0.25, "safe")
	_cyl(thermos, Vector3(0, 0.037, 0), 0.057, 0.044, "rubber")
	_cyl(thermos, Vector3(0, 0.19, 0), 0.056, 0.009, "brass")
	_cyl(thermos, Vector3(0, 0.27, 0), 0.051, 0.045, "steel")
	_cyl(thermos, Vector3(0, 0.296, 0), 0.048, 0.009, "rubber")
	for index in 4:
		_cyl(thermos, Vector3(0, 0.255 + 0.008 * index, 0), 0.052, 0.003, "rubber")
	_make_cup(_anchor(thermos, "Çay", Vector3(0.0, 0.001, 0.132)), 1.0)
	_focus(thermos, "thermos", "Termos · Çay iç", Vector3(0, 0.148, 0.019), Vector3(0.135, 0.31, 0.15))


func _make_cup(parent: Node3D, handle_side: float) -> void:
	var vessel := CylinderMesh.new()
	vessel.top_radius = 0.043
	vessel.bottom_radius = 0.037
	vessel.height = 0.074
	vessel.radial_segments = 40
	vessel.rings = 1
	_mesh(parent, Vector3.UP * 0.038, vessel, _colors["ceramic"])
	var tea := CylinderMesh.new()
	tea.top_radius = 0.040
	tea.bottom_radius = 0.040
	tea.height = 0.001
	tea.radial_segments = 40
	tea.rings = 1
	_mesh(parent, Vector3.UP * 0.0755, tea, _colors["tea"])
	_rim(parent, 0.078, 0.038, 0.045, "enamel_blue")
	_rim(parent, 0.004, 0.035, 0.038, "enamel_blue")
	var handle := _rim(parent, 0.045, 0.016, 0.023, "ceramic")
	handle.rotation.x = PI * 0.5
	handle.position.x = handle_side * 0.044
	handle.scale.y = 1.6
	handle.scale.z = 1.24


func _rim(parent: Node3D, height: float, inner: float, outer: float, tone: String) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	ring.rings = 36
	ring.ring_segments = 8
	return _mesh(parent, Vector3.UP * height, ring, _colors[tone])


func _make_memory(desk: Node3D) -> void:
	var place := _anchor(desk, "Kayıp nöbetçi", Vector3(0.570, 0.835, -0.526))
	place.rotation.y = -0.42
	_memory_cup = _anchor(place, "İkinci bardak")
	_make_cup(_memory_cup, -1.0)
	var plate := _anchor(_memory_cup, "Pirinç numara", Vector3(0, 0.042, 0.040))
	plate.rotation.x = -0.09
	_box(plate, Vector3.ZERO, Vector3(0.046, 0.037, 0.007), "brass")
	_text(plate, Vector3(0, 0, 0.0045), "17", Color("#100d0a"), 0.00093)
	var steam := ShaderMaterial.new()
	steam.shader = STEAM
	var wisp := _quad(_memory_cup, Vector3(0, 0.173, 0), Vector2(0.115, 0.18), steam)
	wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_memory_ring = _anchor(place, "Çay lekesi")
	var stain := _rim(_memory_ring, 0.0002, 0.034, 0.040, "tea_stain")
	stain.scale.y = 0.13
	var glint := _rim(_memory_ring, 0.0003, 0.040, 0.043, "oxidized")
	glint.scale.y = 0.19
	glint.scale.z = 0.97
	glint.position.x = 0.0019
	for drop in [Vector3(-0.028, 0.0, 0.035), Vector3(-0.038, 0.0, 0.042), Vector3(-0.034, 0.0, 0.049)]:
		var dot := _cyl(_memory_ring, drop, 0.003, 0.001, "tea")
		dot.scale.x = 1.4 if drop.x > -0.03 else 0.67
	_memory_focus = _focus(place, "memory", "İkinci bardağı incele", Vector3(0, 0.048, 0), Vector3(0.13, 0.098, 0.12))


func _make_terminal(desk: Node3D) -> void:
	terminal_mount = _anchor(desk, "Bakanlık Acil Durum Terminali", Vector3(-0.55, 0.847, -0.466))
	_box(terminal_mount, Vector3(0, 0.035, 0), Vector3(0.449, 0.071, 0.125), "case")
	var upper := _anchor(terminal_mount, "Terminal Ekranı", Vector3(0, 0.071, -0.038))
	upper.rotation.x = -0.91
	_box(upper, Vector3(0, 0.044, 0), Vector3(0.435, 0.134, 0.042), "metal")
	_box(upper, Vector3(0, 0.039, 0.023), Vector3(0.33, 0.069, 0.013), "glass_dark")
	_text(upper, Vector3(0, 0.095, 0.027), "BAKANLIK  /  ACİL HAT", Color("#abb19a"), 0.00100)
	_terminal_display = _text(upper, Vector3(0, 0.04, 0.031), "HAT YOK", Color("#ca834c"), 0.00123)
	_terminal_lamp = _box(upper, Vector3(0.185, 0.044, 0.025), Vector3(0.022, 0.019, 0.009), "amber")
	for index in 8:
		_box(terminal_mount, Vector3(-0.118 + index * 0.035, 0.072, 0.029), Vector3(0.022, 0.008, 0.021), "rubber")
	_terminal_focus = _focus(terminal_mount, "terminal", "Bakanlık Acil Durum Terminali", Vector3(0, 0.072, 0.022), Vector3(0.45, 0.147, 0.13))


func _make_seat() -> void:
	var chair := _anchor(_booth, "Nöbetçi Sandalyesi", seat_position)
	BOOTH_PROPS.chair(chair)
	_focus(chair, "seat", "Nöbetçi sandalyesi", Vector3(0, 0.61, 0.123), Vector3(0.39, 0.44, 0.15))


func _make_emergency_panel() -> void:
	var panel := _anchor(_booth, "Gizli Acil Konsol", Vector3(-0.967, 1.04, 0.70))
	panel.rotation.y = PI * 0.5
	_box(panel, Vector3.ZERO, Vector3(0.38, 0.37, 0.051), "metal")
	_box(panel, Vector3(0, -0.026, 0.035), Vector3(0.339, 0.263, 0.021), "rubber")
	_text(panel, Vector3(0, 0.13, 0.04), "ACİL DURUM", Color("#bbaf7d"), 0.00106)
	_panel_light = _box(panel, Vector3(0.132, 0.115, 0.039), Vector3(0.02, 0.018, 0.01), "green")
	for index in 2:
		var x := -0.083 + index * 0.166
		var button_color := "amber" if index == 0 else "red_cap"
		_cyl(panel, Vector3(x, 0.018, 0.046), 0.034, 0.026, "steel").rotation.x = PI * 0.5
		_cyl(panel, Vector3(x, 0.018, 0.064), 0.024, 0.018, button_color).rotation.x = PI * 0.5
		_text(panel, Vector3(x, -0.048, 0.047), "I" if index == 0 else "II", Color("#c5c4a9"), 0.00124)
		_text(panel, Vector3(x, -0.095, 0.045), "TAKVİYE" if index == 0 else "SİREN", Color("#aaa990"), 0.00068)
		var label := "Seviye 1 · Sessiz Takviye" if index == 0 else "Seviye 2 · Tam Seferberlik"
		_panel_focus.append(_focus(panel, "panel_%d" % (index + 1), label, Vector3(x, -0.012, 0.065), Vector3(0.125, 0.201, 0.042)))
	_hatch = _anchor(panel, "Koruma Kapağı", Vector3(0, 0.18, 0.062))
	_box(_hatch, Vector3(0, -0.182, 0), Vector3(0.385, 0.36, 0.023), "safe")
	for x in [-0.135, 0.135]:
		_box(_hatch, Vector3(x, 0, 0.014), Vector3(0.054, 0.024, 0.031), "brass")
	var plate := _box(_hatch, Vector3(0, -0.147, 0.015), Vector3(0.253, 0.069, 0.01), "stripe")
	plate.rotation.z = 0.016
	_text(_hatch, Vector3(0, -0.147, 0.023), "ACİL KULLANIM", Color("#342f23"), 0.00092)
	_box(_hatch, Vector3(0, -0.293, 0.023), Vector3(0.078, 0.027, 0.024), "brass")
	_hatch_focus = _focus(_booth, "hatch", "Panel kapağını aç", Vector3(-0.879, 1.04, 0.70), Vector3(0.055, 0.36, 0.38))


func _make_grounds() -> void:
	_solid(_yard, Vector3(0, -0.225, -16), Vector3(135, 0.19, 133), "earth")
	_box(_yard, Vector3(-1.5, -0.106, -2.0), Vector3(39.0, 0.04, 3.4), "road")
	_solid(_yard, Vector3(8.9, -0.115, 2.0), Vector3(17.0, 0.032, 1.65), "concrete")
	for index in 12:
		_box(_yard, Vector3(-18 + index * 3, -0.080, -2), Vector3(0.91, 0.009, 0.052), "stripe")
	_box(_yard, Vector3(0.26, -0.067, 1.2), Vector3(1.25, 0.17, 0.5), "concrete")
	_box(_yard, Vector3(0.26, -0.108, 1.52), Vector3(1.45, 0.08, 0.24), "concrete")
	_box(_yard, Vector3(-1.32, -0.085, 0.35), Vector3(0.43, 0.035, 1.25), "concrete")
	_fence_row(Vector3(0, 0, -10.0), 34.0, 0.0, true)
	_fence_row(Vector3(-17, 0, -0.2), 19.6, PI * 0.5)
	_fence_row(Vector3(8, 0, -22.84), 47.32, PI * 0.5)
	_fence_row(Vector3(8, 0, 6.42), 6.48, PI * 0.5)
	_make_service_gate()

	var lamps := _anchor(_yard, "Sınır Projektörleri")
	for at in [
		Vector3(-9.0, 0, -7.4), Vector3(6.5, 0, -6.5), Vector3(13.8, 0, 0.1),
		Vector3(-1.42, 0, 3.93), Vector3(2.58, 0, -13.08),
	]:
		_yard_lamp(lamps, at)

	var sign_mount := _anchor(_yard, "Orman Sınır Levhası", Vector3(-3.3, 1.41, -7.15))
	_box(sign_mount, Vector3(0, -0.67, -0.02), Vector3(0.06, 1.49, 0.065), "steel")
	_box(sign_mount, Vector3.ZERO, Vector3(0.87, 0.3, 0.029), "metal")
	_box(sign_mount, Vector3(0, 0, 0.017), Vector3(0.826, 0.256, 0.008), "paper")
	_text(sign_mount, Vector3(0, 0.041, 0.024), "ÇEVRE HATTI", Color("#303c34"), 0.00152)
	_text(sign_mount, Vector3(0, -0.057, 0.024), "YETKİSİZ GİRİŞ YASAK", Color("#594039"), 0.00096)

	for index in 3:
		var at := Vector3(-1.74 - index * 0.52, 0.125, 2.76)
		_box(_yard, at, Vector3(0.44, 0.43, 0.59), "desk")
		for x in [-0.17, 0.17]:
			_box(_yard, at + Vector3(x, 0.224, 0), Vector3(0.039, 0.029, 0.629), "metal")
		_box(_yard, at + Vector3(0, 0.07, 0.303), Vector3(0.13, 0.04, 0.025), "metal")

	_make_runoff_and_utilities()


func _make_runoff_and_utilities() -> void:
	var service := _anchor(_yard, "Çevre Elektrik Hattı")
	for x in [-7.1, -2.45, 5.5, 11.8]:
		var post := _anchor(service, "Yol Kenarı Babası", Vector3(x, -0.13, -4.06))
		_cyl(post, Vector3(0, 0.18, 0), 0.063, 0.36, "concrete")
		_cyl(post, Vector3(0, 0.29, 0), 0.065, 0.06, "paint")
		_box(post, Vector3(0, 0.32, 0.061), Vector3(0.063, 0.028, 0.008), "mark")
	var switchgear := _anchor(service, "Saha Dağıtım Dolabı", Vector3(-2.45, -0.11, -5.6))
	switchgear.rotation.y = -0.18
	_box(switchgear, Vector3(0, 0.37, 0), Vector3(0.83, 0.77, 0.45), "safe")
	_box(switchgear, Vector3(0, 0.79, 0), Vector3(0.95, 0.105, 0.56), "metal")
	for position_x in [-0.25, 0.25]:
		_box(switchgear, Vector3(position_x, 0.411, 0.239), Vector3(0.34, 0.61, 0.04), "sill")
		_box(switchgear, Vector3(position_x + 0.08, 0.43, 0.267), Vector3(0.025, 0.09, 0.024), "steel")
	_text(switchgear, Vector3(0, 0.639, 0.266), "SAHA BESLEMESİ", Color("#b6b996"), 0.00102)
	var drain := _anchor(_yard, "Yağmur Suyu Izgarası", Vector3(2.25, -0.079, -0.65))
	_box(drain, Vector3.ZERO, Vector3(1.32, 0.015, 0.38), "rubber")
	for blade in 17:
		_box(drain, Vector3(-0.6 + blade * 0.075, 0.012, 0), Vector3(0.037, 0.014, 0.37), "steel")
	for offset in [-0.19, 0.19]:
		_box(drain, Vector3(0, 0.014, offset), Vector3(1.35, 0.017, 0.044), "metal")


func _make_service_gate() -> void:
	var portal := _anchor(_yard, "Kışla Tel Örgü Geçidi", Vector3(8, 0, 2.0))
	portal.rotation.y = -PI * 0.5
	var fabric := ShaderMaterial.new()
	fabric.shader = FENCE_SHADER
	fabric.set_shader_parameter("repeats", Vector2(6.2, 9.5))
	for side in 2:
		var inward := 1.0 - side * 2.0
		var hinge := _anchor(portal, "Geçit Kanadı%d" % side, Vector3(-1.18 * inward, 0, 0))
		_yard_gate_leaves.append(hinge)
		var panel := _quad(hinge, Vector3(0.578 * inward, 0.99, 0), Vector2(1.13, 1.84), fabric)
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for end in [0.025, 1.135]:
			_box(hinge, Vector3(end * inward, 0.99, 0), Vector3(0.041, 1.89, 0.052), "steel")
		for y in [0.053, 0.93, 1.92]:
			_box(hinge, Vector3(0.58 * inward, y, 0), Vector3(1.142, 0.038, 0.047), "steel")
		_box(hinge, Vector3(1.045 * inward, 1.04, 0.046), Vector3(0.119, 0.058, 0.07), "brass")
	var barricade := _physics_box(portal, Vector3(0, 0.96, 0), Vector3(2.37, 1.92, 0.12), WORLD_LAYER)
	_yard_gate_collision = barricade.get_child(0) as CollisionShape3D


func _fence_row(at: Vector3, width: float, yaw: float, has_gate: bool = false) -> void:
	var row := _anchor(_yard, "Tel Örgü", at)
	row.rotation.y = yaw
	var segments := ceili(width / 3.0)
	var segment_width := width / segments
	var fence_material := ShaderMaterial.new()
	fence_material.shader = FENCE_SHADER
	fence_material.set_shader_parameter("repeats", Vector2(segment_width / 0.19, 1.87 / 0.19))
	for index in segments + 1:
		var x := -width * 0.5 + index * segment_width
		_cyl(row, Vector3(x, 0.99, 0.012), 0.045, 2.27, "steel")
		_box(row, Vector3(x, 0.043, 0.012), Vector3(0.19, 0.26, 0.19), "concrete")
		var crown := _box(row, Vector3(x, 2.19, -0.065), Vector3(0.044, 0.31, 0.045), "steel")
		crown.rotation.x = -0.48
		if index == segments:
			continue
		var segment_center := x + segment_width * 0.5
		var mesh := _quad(row, Vector3(segment_center, 0.972, -0.016), Vector2(segment_width, 1.87), fence_material)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for height in [0.071, 1.9, 2.18, 2.32]:
			_box(row, Vector3(segment_center, height, -0.037), Vector3(segment_width, 0.013, 0.013), "steel")
	if has_gate:
		var gate := _anchor(row, "Perimetre Kapısı", Vector3(4.2, 0.0, 0.048))
		for x in [-1.25, 0.0, 1.25]:
			_box(gate, Vector3(x, 0.98, 0), Vector3(0.056, 1.87, 0.038), "steel")
		for height in [0.06, 1.02, 1.9]:
			_box(gate, Vector3(0, height, 0), Vector3(2.5, 0.042, 0.044), "steel")
		_box(gate, Vector3(0.09, 1.11, 0.033), Vector3(0.18, 0.07, 0.04), "brass")


func _yard_lamp(parent: Node3D, at: Vector3) -> void:
	var lamp := _anchor(parent, "Saha Lambası", at)
	_cyl(lamp, Vector3(0, 1.84, 0), 0.047, 3.88, "metal")
	_cyl(lamp, Vector3(0, 0.12, 0), 0.14, 0.21, "concrete")
	_box(lamp, Vector3(0, 3.75, 0.16), Vector3(0.08, 0.06, 0.43), "steel")
	_box(lamp, Vector3(0, 3.7, 0.36), Vector3(0.24, 0.12, 0.28), "metal")
	_outside_fixtures.append(_box(lamp, Vector3(0, 3.633, 0.366), Vector3(0.191, 0.017, 0.238), "bulb"))
	var light := SpotLight3D.new()
	light.position = Vector3(0, 3.607, 0.368)
	light.rotation_degrees = Vector3(-91.0, 0.0, 0.0)
	light.light_color = Color("#c3cda2")
	light.light_energy = 3.7
	light.spot_range = 10.6
	light.spot_angle = 51.0
	light.spot_attenuation = 1.25
	light.light_volumetric_fog_energy = 0.72
	lamp.add_child(light)
	_outside_spots.append(light)
	var beacon := _light(lamp, Vector3(0.05, 3.83, 0.12), Color("#ff4837"), 0.5, 11.0)
	beacon.light_volumetric_fog_energy = 0.85
	beacon.visible = false
	_watch_lamps.append(beacon)
	_cyl(lamp, Vector3(0.00, 3.799, 0.24), 0.057, 0.029, "metal")
	_watch_lamp_lenses.append(_cyl(lamp, Vector3(0.0, 3.843, 0.24), 0.040, 0.064, "red_cap"))


func _make_forest() -> void:
	var forest := _anchor(_yard, "Çamlık")
	var rng := RandomNumberGenerator.new()
	rng.seed = 404153
	var tree_meshes: Array[Mesh] = [
	preload("res://assets/runtime/exterior/PineTree_1.obj"),
	preload("res://assets/runtime/exterior/PineTree_2.obj"),
	preload("res://assets/runtime/exterior/PineTree_3.obj"),
	preload("res://assets/runtime/exterior/PineTree_4.obj"),
	preload("res://assets/runtime/exterior/PineTree_5.obj"),
	preload("res://assets/runtime/exterior/CommonTree_Dead_2.obj"),
	preload("res://assets/runtime/exterior/CommonTree_Dead_4.obj"),
	]
	var tree_positions: Array[Array] = []
	for mesh in tree_meshes:
		tree_positions.append([])
	for row in 15:
		for column in 22:
			var x := -44.0 + column * 4.15 + rng.randf_range(-1.5, 1.5)
			var z := -13.1 - row * 4.12 + rng.randf_range(-1.3, 1.3)
			if x > 8.5 and x < 26.0 and z > -22.0:
				continue
			if not _forest_overlooks_clear(Vector2(x, z)):
				continue
			var variant := rng.randi_range(0, 4) if rng.randf() > 0.13 else rng.randi_range(5, 6)
			var at := Vector3(x, rng.randf_range(-0.25, -0.13), z)
			tree_positions[variant].append(at)
	for row in 7:
		for column in 8:
			var x := 22.25 + column * 3.96 + rng.randf_range(-1.3, 1.3)
			var z := -10.0 + row * 4.35 + rng.randf_range(-1.45, 1.45)
			var variant := rng.randi_range(0, tree_meshes.size() - 1)
			tree_positions[variant].append(Vector3(x, -0.15, z))
	for index in tree_meshes.size():
		_forest_instances(forest, tree_meshes[index], tree_positions[index], rng, Vector2(4.25, 9.6), Vector2(0.56, 0.83))

	var cover_meshes: Array[Mesh] = [
	preload("res://assets/runtime/exterior/Bush_1.obj"),
	preload("res://assets/runtime/exterior/Bush_2.obj"),
	preload("res://assets/runtime/exterior/Grass.obj"),
	preload("res://assets/runtime/exterior/Grass_2.obj"),
	preload("res://assets/runtime/exterior/Grass_Short.obj"),
	preload("res://assets/runtime/exterior/Rock_Moss_2.obj"),
	preload("res://assets/runtime/exterior/Rock_Moss_6.obj"),
	preload("res://assets/runtime/exterior/TreeStump_Moss.obj"),
	]
	var cover_positions: Array[Array] = []
	for mesh in cover_meshes:
		cover_positions.append([])
	for index in 690:
		var x := rng.randf_range(-29.0, 13.0)
		var z := rng.randf_range(-43.0, -3.5)
		if x > 5.0 and z > -8.3 or absf(x - 4.2) < 1.25 and absf(z + 10.0) < 2.4:
			continue
		var variant := rng.randi_range(0, cover_meshes.size() - 1)
		cover_positions[variant].append(Vector3(x, -0.14, z))
	for index in cover_meshes.size():
		var grass := index >= 2 and index <= 4
		var target_height := Vector2(0.08, 0.39) if grass else Vector2(0.12, 0.54)
		_forest_instances(forest, cover_meshes[index], cover_positions[index], rng, target_height, Vector2(0.83, 1.28))
	var snag := _anchor(forest, "Ağaç hattındaki kuru gövde")
	var stem := Vector3(5.70, 3.55, -38.75)
	var perch := Vector3(6.83, 4.06, -38.98)
	_forest_limb(snag, Vector3(5.34, -0.12, -38.40), stem, 0.105)
	_forest_limb(snag, stem, Vector3(5.96, 5.23, -39.06), 0.072)
	_forest_limb(snag, stem, perch, 0.070)
	_forest_limb(snag, perch, Vector3(7.24, 4.53, -39.11), 0.036)
	_forest_limb(snag, stem + Vector3.DOWN * 0.35, Vector3(4.98, 3.81, -38.92), 0.055)


func _forest_limb(parent: Node3D, a: Vector3, b: Vector3, radius: float) -> void:
	var limb := _cyl(parent, (a + b) * 0.5, radius, a.distance_to(b), "tree")
	limb.quaternion = Quaternion(Vector3.UP, (b - a).normalized())


func _forest_overlooks_clear(at: Vector2) -> bool:
	var window := Vector2(0.0, -1.1)
	for clue in clue_positions:
		var line := Vector2(clue.x, clue.z) - window
		var along := (at - window).dot(line) / line.length_squared()
		if along > 0.0 and along < 1.04 and at.distance_to(window + along * line) < 2.42:
			return false
	for index in [3, 7]:
		var origin := Vector2(CAMERA_ORIGINS[index].x, CAMERA_ORIGINS[index].z)
		var target := Vector2(CAMERA_TARGETS[index].x, CAMERA_TARGETS[index].z)
		var corridor := Geometry2D.get_closest_point_to_segment(at, origin, target.lerp(origin, 0.15))
		if at.distance_to(corridor) < 2.25:
			return false
	return true


func _forest_instances(parent: Node3D, source: Mesh, positions: Array, rng: RandomNumberGenerator, heights: Vector2, widths: Vector2) -> void:
	var model: Mesh = source.duplicate()
	var bounds := source.get_aabb()
	for surface in model.get_surface_count():
		var original := source.surface_get_material(surface) as StandardMaterial3D
		if original.resource_name == "Green":
			model.surface_set_material(surface, _weather.leaves)
			continue
		var tone := "#435444"
		if original.resource_name == "Wood":
			tone = "#493e34"
		elif original.resource_name == "Rock":
			tone = "#666c66"
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(tone)
		material.roughness = 0.95
		material.vertex_color_use_as_albedo = true
		model.surface_set_material(surface, material)

	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = model
	instances.instance_count = positions.size()
	for index in positions.size():
		var at: Vector3 = positions[index]
		var height := rng.randf_range(heights.x, heights.y) / bounds.size.y
		var width := height * rng.randf_range(widths.x, widths.y)
		var orientation := Basis.from_euler(Vector3(rng.randf_range(-0.055, 0.055), rng.randf_range(0.0, TAU), rng.randf_range(-0.048, 0.048)))
		var scaled := orientation.scaled(Vector3(width, height, width))
		instances.set_instance_transform(index, Transform3D(scaled, at - Vector3.UP * bounds.position.y * height))
		var tint := rng.randf_range(0.58, 1.0)
		instances.set_instance_color(index, Color(tint * rng.randf_range(0.81, 1.0), tint, tint * rng.randf_range(0.78, 1.0)))
	_draw_instances(parent, source.resource_path.get_file().get_basename(), instances)


func _draw_instances(parent: Node3D, label: String, data: MultiMesh) -> void:
	var instances := MultiMeshInstance3D.new()
	instances.name = label
	instances.multimesh = data
	instances.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instances)


func _make_barracks() -> void:
	var barracks := _anchor(_yard, "Kışla", Vector3(15.4, -0.04, -2.4))
	barracks.rotation.y = -PI * 0.5
	_solid(barracks, Vector3(0, 2.27, -4.4), Vector3(10.4, 4.55, 0.23), "wall_out")
	for x in [-5.14, 5.14]:
		_solid(barracks, Vector3(x, 2.27, -2.1), Vector3(0.28, 4.55, 4.43), "wall_out")
	_physics_box(barracks, Vector3(0.0, 1.0, -0.08), Vector3(10.4, 2.0, 0.22), WORLD_LAYER)
	for y in [0.0, 2.23, 4.45]:
		_box(barracks, Vector3(0, y, -2.1), Vector3(10.64, 0.18, 4.62), "concrete")
		_box(barracks, Vector3(0, y + 0.11, 0.12), Vector3(10.68, 0.10, 0.23), "roof")
	_box(barracks, Vector3(0, 4.62, -2.10), Vector3(10.89, 0.16, 4.79), "roof")
	_box(barracks, Vector3(0, 3.99, -0.01), Vector3(10.22, 0.83, 0.18), "wall_out")
	_box(barracks, Vector3(0, 2.57, -0.01), Vector3(10.22, 0.57, 0.18), "wall_out")
	_box(barracks, Vector3(0, 1.93, -0.01), Vector3(10.22, 0.56, 0.18), "wall_out")
	_box(barracks, Vector3(-1.04, 0.319, -0.01), Vector3(8.14, 0.63, 0.18), "wall_out")
	for x in [-4.97, -1.67, 1.65, 4.97]:
		_box(barracks, Vector3(x, 1.12, -0.025), Vector3(0.287, 2.04, 0.26), "wall_out")
		_box(barracks, Vector3(x, 3.23, -0.025), Vector3(0.29, 2.06, 0.26), "wall_out")

	for bay in 3:
		var x := -3.32 + bay * 3.32
		_barracks_window(barracks, x, 3.20)
		_barracks_window(barracks, x, 1.14)
		var lit_bay := _anchor(barracks, "Koridor Bölümü%d" % bay, Vector3(x, 0, -0.71))
		_box(lit_bay, Vector3(0, 2.0, 0.012), Vector3(1.23, 0.043, 0.124), "barracks_bulb")
		_barracks_light(lit_bay, Vector3(0.13, 1.88, 0.0), Color("#edbb8b"), 1.85, 3.81)
		_box(lit_bay, Vector3(0, 3.99, 0.02), Vector3(1.23, 0.041, 0.11), "barracks_bulb")
		_barracks_light(lit_bay, Vector3(-0.04, 3.89, -0.03), Color("#d7a879"), 1.32, 3.61)
		_box(lit_bay, Vector3(0, 1.1, -1.12), Vector3(0.83, 1.91, 0.077), "safe")
		_box(lit_bay, Vector3(0, 3.27, -1.13), Vector3(0.81, 1.86, 0.077), "safe")
		_patrols.append(_barracks_soldier(lit_bay, bay == 1))
	_box(barracks, Vector3(3.96, 0.94, 0.05), Vector3(1.93, 1.85, 0.096), "metal")
	for x in [3.51, 4.42]:
		_box(barracks, Vector3(x, 1.04, 0.115), Vector3(0.77, 1.58, 0.02), "safe")
		_box(barracks, Vector3(x, 1.29, 0.132), Vector3(0.53, 0.33, 0.024), "glass_dark")
		_box(barracks, Vector3(x + 0.13, 0.95, 0.15), Vector3(0.21, 0.031, 0.048), "brass")
	_box(barracks, Vector3(3.96, 2.02, 0.08), Vector3(1.64, 0.12, 0.036), "rubber")
	_text(barracks, Vector3(3.96, 2.027, 0.11), "PERSONEL GİRİŞİ", Color("#d2c59e"), 0.00136)
	_box(barracks, Vector3(3.96, 2.20, 0.31), Vector3(2.1, 0.091, 0.65), "roof")
	_box(barracks, Vector3(3.96, 2.121, 0.40), Vector3(0.56, 0.045, 0.107), "barracks_bulb")
	_barracks_light(barracks, Vector3(3.96, 1.99, 0.46), Color("#f4c8a0"), 1.5, 3.8)
	for index in 2:
		_box(barracks, Vector3(3.96, 0.01 - 0.015 * index, 0.21 + index * 0.21), Vector3(2.06 + index * 0.17, 0.11, 0.28), "concrete")
	_box(barracks, Vector3(-0.78, 4.71, -1.75), Vector3(2.9, 0.064, 1.26), "roof")
	_cyl(barracks, Vector3(-0.78, 5.71, -1.75), 0.027, 2.06, "steel")
	for y in [5.6, 6.21]:
		_box(barracks, Vector3(-0.78, y, -1.75), Vector3(0.97, 0.018, 0.027), "steel")

	_barracks_entry_focus = _focus(_yard, "barracks_entry", "Kışla personel girişi", barracks_entry + Vector3(0.19, 1.08, 0), Vector3(0.1, 1.64, 1.74))
	_barracks_entry_sign = _anchor(barracks, "Tahliye Giriş İşareti", Vector3(3.96, 2.43, 0.37))
	_box(_barracks_entry_sign, Vector3.ZERO, Vector3(1.58, 0.197, 0.027), "safe")
	_box(_barracks_entry_sign, Vector3(0, -0.082, 0.02), Vector3(1.49, 0.012, 0.021), "green")
	_text(_barracks_entry_sign, Vector3(0, 0.012, 0.019), "KIŞLA GİRİŞİ", Color("#b3ecc5"), 0.00224)
	_light(_barracks_entry_sign, Vector3(0, -0.27, 0.11), Color("#82d8a0"), 1.24, 3.3)
	_make_barracks_utilities(barracks)


func _barracks_light(parent: Node3D, at: Vector3, color: Color, power: float, reach: float) -> void:
	var light := _light(parent, at, color, power, reach)
	light.light_volumetric_fog_energy = 0.34
	light.set_meta("normal_energy", power)
	_barracks_lamps.append(light)


func _make_barracks_utilities(barracks: Node3D) -> void:
	var annex_source: Mesh = preload("res://assets/runtime/exterior/1Story_RoundRoof_Mat.obj")
	var annex := _mesh(barracks, Vector3(-7.14, 0.01, -2.4), annex_source, null)
	annex.scale = Vector3(1.89, 1.48, 1.66)
	var annex_materials := {"Bricks": "concrete", "Main": "wall_out", "Dark": "metal", "White": "roof", "DarkWood": "safe"}
	for surface in annex_source.get_surface_count():
		var original := annex_source.surface_get_material(surface)
		annex.set_surface_override_material(surface, _colors[annex_materials[original.resource_name]])
	_physics_box(barracks, Vector3(-7.1, 1.42, -2.4), Vector3(3.76, 3.0, 3.46), WORLD_LAYER)
	_text(barracks, Vector3(-7.14, 1.87, -0.56), "BAKIM · B BLOK", Color("#9caa91"), 0.00155)

	var single_unit: Mesh = preload("res://assets/runtime/exterior/AC_Unit.obj")
	var roof_units: Mesh = preload("res://assets/runtime/exterior/AC_Unitx4.obj")
	for x in [-3.77, -0.17, 2.97]:
		var exhaust := _mesh(barracks, Vector3(x, 2.308, 0.27), single_unit, _colors["steel"])
		exhaust.scale = Vector3(2.3, 2.30, 2.3)
		_box(barracks, Vector3(x, 2.3, 0.302), Vector3(0.74, 0.042, 0.50), "metal")
	for x in [-3.17, 2.08]:
		var rooftop := _mesh(barracks, Vector3(x, 4.71, -1.1), roof_units, _colors["steel"])
		rooftop.scale = Vector3(2.65, 2.65, 2.65)
		_box(barracks, Vector3(x, 4.732, -1.12), Vector3(1.66, 0.044, 1.16), "concrete")

	var elbow: Mesh = preload("res://assets/runtime/exterior/Pipe_L.obj")
	var coupling: Mesh = preload("res://assets/runtime/exterior/Pipe_Straight_Short.obj")
	for x in [-4.89, 4.89]:
		_cyl(barracks, Vector3(x, 2.08, 0.203), 0.047, 4.19, "metal")
		var bend := _mesh(barracks, Vector3(x, 4.24, 0.208), elbow, _colors["metal"])
		bend.rotation = Vector3(PI * 0.5, PI * 0.5, 0)
		for y in [0.64, 1.45, 2.28, 3.11, 3.96]:
			var joint := _mesh(barracks, Vector3(x, y, 0.203), coupling, _colors["steel"])
			joint.rotation.z = PI * 0.5
			joint.scale = Vector3(0.25, 1.1, 1.9)

	var service_step := _mesh(barracks, Vector3(-4.48, -0.03, -4.7), preload("res://assets/runtime/exterior/Stairs_Roof.obj"), _colors["steel"])
	service_step.scale = Vector3(1.4, 1.65, 1.45)
	service_step.rotation.y = PI
	var masonry: Mesh = preload("res://assets/runtime/exterior/Bricks_Small.obj")
	for at in [Vector3(-5.03, 0.42, 0.12), Vector3(-2.8, 2.58, 0.11), Vector3(-1.72, 1.92, 0.11), Vector3(4.87, 3.8, 0.1)]:
		var exposed_brick := _mesh(barracks, at, masonry, _colors["concrete"])
		exposed_brick.scale = Vector3(1.03, 0.8, 0.34)


func _make_barracks_route() -> void:
	_barracks_route = _anchor(_yard, "Tahliye Yol İşaretleri")
	var direction := _anchor(_barracks_route, "Kışla Yön Levhası", Vector3(1.84, 1.25, 2.78))
	direction.rotation.y = PI
	_box(direction, Vector3.ZERO, Vector3(1.52, 0.33, 0.043), "safe")
	_box(direction, Vector3(0, -0.141, 0.028), Vector3(1.45, 0.012, 0.019), "green")
	_text(direction, Vector3(0, 0.01, 0.031), "←  KIŞLA", Color("#b3ecc5"), 0.0046)
	for index in 7:
		var x := 0.83 + index * 2.15
		for z in [1.19, 2.74]:
			var post := _anchor(_barracks_route, "Kenar Lambası", Vector3(x, 0.025, z))
			_cyl(post, Vector3(0, 0.123, 0), 0.043, 0.36, "steel")
			_cyl(post, Vector3(0, 0.311, 0), 0.045, 0.041, "green")
			_cyl(post, Vector3(0, 0.339, 0), 0.058, 0.02, "metal")
		var chevron := _anchor(_barracks_route, "Güzergâh Oku", Vector3(x + 0.20, -0.091, 1.96))
		for side in [-1, 1]:
			var stroke := _box(chevron, Vector3(0, 0, side * 0.074), Vector3(0.22, 0.009, 0.025), "mark")
			stroke.rotation.y = side * 0.79


func _barracks_window(parent: Node3D, x: float, y: float) -> void:
	for offset in [-1.57, -0.54, 0.54, 1.57]:
		_box(parent, Vector3(x + offset, y, 0.01), Vector3(0.041, 0.91, 0.153), "metal")
	for offset in [-0.46, 0.0, 0.46]:
		_box(parent, Vector3(x, y + offset, 0.02), Vector3(3.2, 0.027, 0.19), "sill")
	_box(parent, Vector3(x, y - 0.48, 0.055), Vector3(3.21, 0.034, 0.26), "concrete")


func _barracks_soldier(parent: Node3D, second_floor: bool) -> Node3D:
	var patrol := _anchor(parent, "Koridordaki Nöbetçi", Vector3(0, 2.29 if second_floor else 0.047, -0.387))
	var guard := preload("res://assets/runtime/characters/Guard.glb").instantiate() as Node3D
	patrol.add_child(guard)
	var animation := guard.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation != null and animation.has_animation("Walk"):
		animation.get_animation("Walk").loop_mode = Animation.LOOP_LINEAR
		animation.play("Walk", -1, 0.63)
	return patrol


func _make_camera_mounts() -> void:
	for index in CAMERA_ORIGINS.size():
		var at := CAMERA_ORIGINS[index]
		var target := CAMERA_TARGETS[index]
		var mount := _anchor(_yard, "Çevre Kamerası %02d" % (index + 1), at)
		var camera_origin := at + (target - at).normalized() * 0.20
		security_cameras.append(Transform3D(Basis.IDENTITY, camera_origin).looking_at(target, Vector3.UP))
		_cyl(mount, Vector3(0, -at.y * 0.5, 0), 0.036, at.y + 0.04, "steel")
		_cyl(mount, Vector3(0, -at.y + 0.023, 0), 0.12, 0.24, "concrete")
		var housing := _anchor(mount, "Kamera Gövdesi")
		housing.look_at(target)
		_box(housing, Vector3(0, 0.022, 0.065), Vector3(0.24, 0.133, 0.301), "metal")
		_box(housing, Vector3(0, 0.093, 0.017), Vector3(0.267, 0.028, 0.391), "steel")
		_cyl(housing, Vector3(0, 0.026, -0.095), 0.059, 0.076, "rubber").rotation.x = PI * 0.5
		_cyl(housing, Vector3(0, 0.026, -0.139), 0.039, 0.022, "cam_glass").rotation.x = PI * 0.5
		_box(housing, Vector3(0.086, 0.007, -0.093), Vector3(0.015, 0.013, 0.021), "green")


func _anchor(parent: Node3D, label: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var anchor := Node3D.new()
	anchor.name = label
	anchor.position = at
	parent.add_child(anchor)
	return anchor


func _tone(key: String, hex: String, roughness: float, metallic: float = 0.0, emission: float = 0.0) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = roughness
	material.metallic = metallic
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = Color(hex)
		material.emission_energy_multiplier = emission
	_colors[key] = material


func _weathered(key: String, finish: String, exposed: String, grain: float, roughness: float = 0.84, metallic: float = 0.0) -> void:
	var material := ShaderMaterial.new()
	material.shader = SURFACE_SHADER
	material.set_shader_parameter("finish", Color(finish))
	material.set_shader_parameter("exposed", Color(exposed))
	material.set_shader_parameter("scale_grain", grain)
	material.set_shader_parameter("roughness", roughness)
	material.set_shader_parameter("metallic", metallic)
	_colors[key] = material


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, tone: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _mesh(parent, at, mesh, _colors[tone])


func _quad(parent: Node3D, at: Vector3, dimensions: Vector2, material: Material) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = dimensions
	return _mesh(parent, at, mesh, material)


func _cyl(parent: Node3D, at: Vector3, radius: float, height: float, tone: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	return _mesh(parent, at, mesh, _colors[tone])


func _mesh(parent: Node3D, at: Vector3, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


func _solid(parent: Node3D, at: Vector3, dimensions: Vector3, tone: String) -> void:
	_box(parent, at, dimensions, tone)
	_physics_box(parent, at, dimensions, WORLD_LAYER)


func _focus(parent: Node3D, id: String, label: String, at: Vector3, dimensions: Vector3) -> StaticBody3D:
	var body := _physics_box(parent, at, dimensions, FOCUS_LAYER)
	body.name = "Etkileşim_" + id
	body.set_meta("interaction_id", id)
	body.set_meta("interaction_label", label)
	return body


func _physics_box(parent: Node3D, at: Vector3, dimensions: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = at
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return body


func _light(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float, shadows: bool = false) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = shadows
	parent.add_child(light)
	return light


func _text(parent: Node3D, at: Vector3, content: String, color: Color, pixel_size: float) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = content
	label.modulate = color
	label.font_size = 32
	label.outline_size = 0
	label.pixel_size = pixel_size
	parent.add_child(label)
	return label
