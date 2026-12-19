extends "res://scripts/OutpostWorld.gd"

## Ten-night layout. All positions below are local to the watch post.
const Fauna := preload("res://scripts/ten/YardFauna.gd")
const Woods := preload("res://scripts/ten/SouthWoods.gd")
const Visitor := preload("res://scripts/ten/ForestVisitor.gd")
const TREE := Vector3(9.3, 0, -31.2)
const WIRE := Vector3(-10, 0, 18)
const PIT := Vector3(2.5, 0, 15.6)
const POST := Vector3(-3.2, 0, 11.5)
const MAST := Vector3(-7.27, 0, 19.8)
const MOUNTS := [
	Vector3(-4.42, 2.83, -5.22), Vector3(-4.02, 2.22, 8.04),
	Vector3(-8.6, 2.35, 13.25), Vector3(1.85, 3.3, 11.8),
	Vector3(-2.63, 2.91, 43.9), Vector3(-11.2, 3.1, 57.2),
	Vector3(7.7, 3.34, 62.8), Vector3(-13.9, 4.58, 76),
	Vector3(14.6, 2.99, 85.5), Vector3(-2, 2.05, 99.3),
]
const AIM := [
	Vector3(0.05, 1.04, -1.26), Vector3(-4, 1.74, 12.2),
	WIRE + Vector3.UP, PIT + Vector3.UP * 0.48,
	Vector3(0, 1, 53), Vector3(-15.7, 1.22, 66.1),
	Vector3(16.5, 1, 68), Vector3(-20.2, 6.18, 82),
	Vector3(13.1, 1.44, 94), Vector3(0, 1.14, 110),
]
const LINES := ["ÇİT", "ÇUKUR", "KIŞLA", "KULE"]
const FEEDS := [3, 4, 2, 2]
const SIGNALS := ["fence", "pit", "soldier", "birds"]

var rear_spawn := Vector3(0, 0.02, 65)
var rear_seat := Vector3(-0.16, 0.01, 64.76)
var _rear_lamp: OmniLight3D
var _rear_screen_light: OmniLight3D
var _latch: Node3D
var _hatch_stain: Node3D
var _hatch_light: MeshInstance3D
var _invasion_lights: Array[MeshInstance3D] = []
var _woods := Woods.new()
var _visitors: Dictionary[String, Visitor] = {}
var _subjects: Dictionary[String, Fauna] = {}
var _indicators: Array[MeshInstance3D] = []
var _covers: Array[Node3D] = []
var _wire_halves: Array[Node3D] = []
var _arcs: Node3D
var _flash: OmniLight3D
var _branch_light: OmniLight3D
var _annex: Node3D
var _breakage: Node3D
var _fire: OmniLight3D
var _light_before_dawn: Dictionary


func _make_materials() -> void:
	super()
	_tone("insulator", "#181c21", 0.36, 0.32)
	_tone("arc", "#99dfff", 0.18, 0, 3.2)
	_tone("void", "#010203", 1)
	_tone("shell", "#362b29", 0.28, 0.25)
	_tone("bone", "#ad9f79", 0.47)
	_tone("iris", "#eb7b36", 0.18, 0, 1.85)
	_weathered("hide", "#46342c", "#201a18", 12)
	_weathered("hazard", "#d6a343", "#8b5e2e", 9, 0.52, 0.3)
	_weathered("oxide", "#593726", "#242725", 4.2, 0.76, 0.35)
	_weathered("patina", "#3b4d46", "#191d1c", 6.4, 0.75, 0.3)
	_weathered("ivory", "#b9b293", "#877464", 6)


func _make_door() -> void:
	# Seal the old exit. The trapdoor occupies the doormat, within standing reach.
	player_spawn = Vector3(0.177, 0.01, 0.267)
	_solid(_booth, Vector3(0.45, 1.02, 1.07), Vector3(0.74, 2.04, 0.14), "plaster")
	_box(_booth, Vector3(0.455, 0.426, 0.996), Vector3(0.93, 0.83, 0.011), "enamel")
	_box(_booth, Vector3(0, 0.85, 0.981), Vector3(1.98, 0.036, 0.03), "sill")
	_hatch_cover(_booth, Vector3(0.34, 0.041, 0.627), false)


func _hatch_cover(parent: Node3D, location: Vector3, rear: bool) -> void:
	var hatch := _anchor(parent, "Alt geçit", location)
	hatch.rotation.y = PI
	var handle := _anchor(hatch, "Mandal", Vector3(0, 0.04, 0.162))
	_box(hatch, Vector3.ZERO, Vector3(0.73, 0.026, 0.73), "rubber")
	_box(hatch, Vector3.UP * 0.016, Vector3(0.69, 0.018, 0.69), "roof")
	_box(hatch, Vector3.UP * 0.027, Vector3(0.604, 0.009, 0.591), "metal")
	for side in [-1, 1]:
		_box(hatch, Vector3(0.19 * side, 0.044, -0.298), Vector3(0.081, 0.023, 0.079), "bronze")
		_box(handle, Vector3(0.085 * side, 0.015, 0), Vector3(0.022, 0.049, 0.025), "brass")
		for i in 9:
			var stripe := _box(hatch, Vector3(0.317 * side, 0.029, -0.27 + 0.067 * i), Vector3(0.031, 0.007, 0.038), "hazard")
			stripe.rotation.y = 0.45
	_box(handle, Vector3(0, 0.04, 0), Vector3(0.197, 0.02, 0.025), "brass")
	_box(hatch, Vector3(0, 0.035, -0.065), Vector3(0.48, 0.009, 0.115), "rubber")
	_text(hatch, Vector3(0, 0.044, -0.065), "↓   TÜNEL   %s" % ("15" if rear else "04"), Color("#f5c05a"), 0.00163).rotation.x = -PI / 2
	var lamp := _box(hatch, Vector3(0, 0.048, 0.246), Vector3(0.082, 0.014, 0.023), "amber")
	_light(hatch, Vector3(0, 0.153, 0.246), Color("#f8a353"), 0.045, 0.57)
	_focus(hatch, "rear_down" if rear else "tunnel_down", "Yeraltı tüneline in", Vector3.UP * 0.047, Vector3(0.69, 0.12, 0.68))
	if rear:
		_latch = handle
		_hatch_light = lamp
		_hatch_stain = _anchor(hatch, "Islak parmak izleri")
		_hatch_stain.hide()
		for side in [-1, 1]:
			var stamp := _anchor(_hatch_stain, "El izi", Vector3(side * 0.231, 0.037, 0.19))
			stamp.rotation.y = side * 0.41
			_cyl(stamp, Vector3.ZERO, 0.049, 0.004, "oil").scale.z = 1.13
			for i in 5:
				var finger := _cyl(stamp, Vector3((i - 2) * 0.024, 0, -0.087), 0.009, 0.003, "oil")
				finger.scale.z = 4.7 - absf(i - 2)
				finger.rotation.y = -0.094 * (i - 2)


func _make_channel_card(wall: Node3D) -> void:
	var card := _anchor(wall, "Gözetleme krokisi", Vector3(0.72, 1.46, 0.021))
	card.rotation.z = 0.036
	_box(card, Vector3.ZERO, Vector3(0.244, 0.285, 0.005), "aged_paper")
	_cyl(card, Vector3(0, 0.13, 0.004), 0.007, 0.012, "red_cap").rotation.x = PI / 2
	_text(card, Vector3(0, 0.09, 0.006), "KAMERA HATTI", Color("#752d1c"), 0.00076)
	_text(card, Vector3(-0.099, 0.003, 0.006), "01   ÖN KULÜBE\n02   KIŞLA / KULE\n03   BATI ÇİTİ\n04   TUZAK\n05–10   KORU", Color("#202827"), 0.00058).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text(card, Vector3(0, -0.104, 0.006), "ÖN HAT    •    DÜRBÜN", Color("#752d1c"), 0.0006)


func _make_emergency_panel() -> void:
	_control_panel(_booth, Vector3(-0.1, 1.38, 0.91), false)


func _control_panel(parent: Node3D, at: Vector3, rear: bool) -> void:
	var panel := _anchor(parent, "Hat kontrolü", at)
	panel.rotation.y = PI
	_box(panel, Vector3.ZERO, Vector3(0.76, 0.66, 0.152), "oxide")
	_box(panel, Vector3(0, 0, 0.078), Vector3(0.744, 0.645, 0.019), "rubber")
	_box(panel, Vector3(0, 0, 0.091), Vector3(0.719, 0.62, 0.019), "patina")
	_box(panel, Vector3(0, 0.229, 0.106), Vector3(0.568, 0.074, 0.012), "hazard")
	_text(panel, Vector3(0, 0.229, 0.115), "ARKA İSTASYON   /   15" if rear else "ÇEVRE KONTROL   /   04", Color("#151a18"), 0.00129)
	_box(panel, Vector3(0, 0.084, 0.107), Vector3(0.64, 0.137, 0.015), "glass_dark")
	for i in 4:
		var x := (i - 1.5) * 0.151
		_indicators.append(_box(panel, Vector3(x, 0.109, 0.12), Vector3(0.098, 0.029, 0.012), "green"))
		_text(panel, Vector3(x, 0.05, 0.119), "0%d  %s" % [FEEDS[i], LINES[i]], Color("#e4dec9"), 0.00071)
		for part in [["rubber", 0.054, 0.118], ["steel", 0.045, 0.126], ["red_cap" if i < 2 else "bronze", 0.034, 0.142]]:
			_cyl(panel, Vector3(x, -0.083, part[2]), part[1], 0.023, part[0]).rotation.x = PI / 2
	for side in [-1, 1]:
		_cyl(panel, Vector3(0.268 * side, -0.625, -0.023), 0.015, 0.6, "insulator")
		for y in [-0.267, 0.267]:
			_cyl(panel, Vector3(0.326 * side, y, 0.103), 0.009, 0.01, "brass").rotation.x = PI / 2
	for i in 18:
		_box(panel, Vector3(-0.269 + i * 0.0317, -0.221, 0.103), Vector3(0.014, 0.052, 0.006), "rubber")
	if rear:
		for i in 2:
			var x := -0.035 + i * 0.07
			_invasion_lights.append(_cyl(panel, Vector3(x, -0.163, 0.112), 0.019, 0.018, "glass_dark"))
			_invasion_lights[i].rotation.x = PI / 2
		_text(panel, Vector3(-0.17, -0.164, 0.109), "GİRİŞ", Color("#e4dec9"), 0.00085)
		_text(panel, Vector3(0.17, -0.164, 0.109), "SÜRGÜ", Color("#e4dec9"), 0.00085)
	_light(panel, Vector3(0, 0.147, 0.28), Color("#92d1b9"), 0.15, 0.7)
	_focus(panel, "control", "Çevre kontrol paneli", Vector3(0, 0, 0.117), Vector3(0.76, 0.66, 0.095))


# These inherited toggles refer to the removed exit and emergency-console cover.
func set_hatch(_open: bool) -> void:
	pass


func set_exit(_open: bool) -> void:
	pass


func _make_grounds() -> void:
	super()
	var rear := _anchor(_yard, "Güney emniyet sahası")
	_box(rear, Vector3(-4.5, -0.114, 12.6), Vector3(24.8, 0.041, 13.2), "road")
	for x in [-17, 8]:
		_fence_row(Vector3(x, 0, 13.8), 8.4, PI / 2)
	_fence_row(Vector3(-14.25, 0, 18), 5.5, PI)
	_fence_row(Vector3(-3.75, 0, 18), 9.5, PI)
	_fence_row(Vector3(6, 0, 18), 4, PI)
	for i in 12:
		_box(rear, Vector3(-15 + i * 1.96, -0.089, 13.32), Vector3(0.73, 0.006, 0.05), "stripe")
	_make_wire(rear)
	_make_pit(rear)
	_make_mast(rear)
	_make_annex(rear)
	_make_perch()


func _make_wire(parent: Node3D) -> void:
	var fence := _anchor(parent, "Kesici 03", WIRE)
	var mesh_mat := ShaderMaterial.new()
	mesh_mat.shader = FENCE_SHADER
	mesh_mat.set_shader_parameter("repeats", Vector2(8, 10))
	for side in [-1, 1]:
		var edge := _anchor(fence, "Tel", Vector3(1.5 * side, 0, 0))
		_wire_halves.append(edge)
		_quad(edge, Vector3(-0.75 * side, 0.97, 0), Vector2(1.502, 1.88), mesh_mat)
		for y in [0.07, 1.9, 2.18, 2.32]:
			_box(edge, Vector3(-0.75 * side, y, 0), Vector3(1.5, 0.018, 0.018), "steel")
			_cyl(edge, Vector3(0, y, 0), 0.075, 0.085, "ceramic")
		_box(edge, Vector3(0, 1, -0.065), Vector3(0.38, 0.44, 0.021), "hazard")
		_text(edge, Vector3(0, 1, -0.08), "⚡", Color("#241e18"), 0.008).rotation.y = PI
	_light(fence, Vector3(-1.9, 2.85, 1.81), Color("#aad3ef"), 4.6, 7)
	_light(fence, Vector3(0.7, 2.7, -1.7), Color("#ffca8c"), 2.3, 6)
	_arcs = _anchor(fence, "Yük boşalması")
	_flash = _light(_arcs, Vector3(0, 1, 0), Color("#74befc"), 3.2, 5)
	for row in 3:
		var a := Vector3(-1.5, 0.32 + row * 0.67, -0.04)
		for i in 12:
			var b := Vector3(a.x + 0.25, 0.32 + row * 0.67 + sin(512.6 * i + row) * 0.15, -0.04)
			var arc := _cyl(_arcs, (a+b)*0.5, 0.012, a.distance_to(b), "arc")
			arc.quaternion = Quaternion(Vector3.UP, (b-a).normalized())
			a = b
	_arcs.visible = false


func _make_pit(parent: Node3D) -> void:
	var trap := _anchor(parent, "Düşürme 04", PIT)
	_box(trap, Vector3(0, -0.075, 0), Vector3(3.01, 0.03, 3.1), "void")
	for side in [-1, 1]:
		var leaf := _anchor(trap, "Kanat", Vector3(side * 1.5, -0.045, 0))
		_covers.append(leaf)
		_box(leaf, Vector3(-side * 0.752, 0, 0), Vector3(1.488, 0.055, 3.08), "metal")
		for i in 7:
			_box(leaf, Vector3(-side * 0.75, 0.031, -1.35 + i * 0.45), Vector3(1.23, 0.03, 0.043), "steel")
		_box(trap, Vector3(side * 1.58, 0.023, 0), Vector3(0.16, 0.13, 3.2), "rubber")
		for i in 11:
			_box(trap, Vector3(side * 1.58, 0.09, -1.42 + i * 0.28), Vector3(0.17, 0.008, 0.125), "hazard").rotation.y = -0.41
		_box(trap, Vector3(side * 1.68, 0.35, 1.59), Vector3(0.18, 0.91, 0.18), "steel")
		_cyl(trap, Vector3(side * 1.68, 0.85, 1.59), 0.074, 0.11, "amber")
	_light(trap, Vector3(-1.2, 3.2, -1.91), Color("#aecfdc"), 3.4, 6)
	_light(trap, Vector3(0.55, 1.5, 2.8), Color("#f18d5d"), 3.6, 5)


func _make_mast(parent: Node3D) -> void:
	var mast := _anchor(parent, "Röle", MAST + Vector3(3.3, 0, -0.93))
	for side in [-1, 1]:
		_box(mast, Vector3(side * 0.42, 3.53, 0), Vector3(0.093, 7.24, 0.11), "metal")
		for i in 7:
			_box(mast, Vector3(0, 0.49 + i, 0), Vector3(0.053, 1.31, 0.056), "roof").rotation.z = 0.71 * side
	_box(mast, Vector3(0, 6.1, 0), Vector3(2.1, 0.089, 0.12), "steel")
	_cyl(mast, Vector3(0, 7, 0), 0.036, 2.5, "steel")
	_cyl(mast, Vector3(0, 8.31, 0), 0.073, 0.12, "red")
	_light(mast, Vector3(0, 6.72, 0), Color("#ff4432"), 2, 3)
	_light(mast, Vector3(-3.4, 3.6, 2.25), Color("#a4d7ed"), 5.8, 8.6)
	_light(mast, Vector3(-3.9, 4.2, -2.91), Color("#fad9b4"), 3.9, 7)


func _make_annex(parent: Node3D) -> void:
	var annex := _anchor(parent, "Kışla arka revak", POST + Vector3(0, 0, 3.45))
	_annex = annex
	annex.rotation.y = PI
	_box(annex, Vector3(0, 1.61, -1.25), Vector3(5.9, 3.45, 2.5), "wall_out")
	_box(annex, Vector3(0, 3.24, 0), Vector3(6.2, 0.17, 1.57), "roof")
	_box(annex, Vector3(0, -0.04, 1.29), Vector3(6.14, 0.12, 3.5), "concrete")
	_box(annex, Vector3(0, 1.13, 0.034), Vector3(1.31, 2.36, 0.083), "steel")
	_box(annex, Vector3(0, 2.61, 0.054), Vector3(2.36, 0.43, 0.091), "safe")
	_text(annex, Vector3(0, 2.59, 0.116), "KIŞLA    /    B", Color("#ddd2ac"), 0.009)
	_box(annex, Vector3(0, 2.96, 0.19), Vector3(1, 0.045, 0.108), "bulb")
	for side in [-1, 1]:
		_box(annex, Vector3(side * 1.94, 1.56, 0.06), Vector3(1.65, 1, 0.18), "glass_dark")
		for i in 7:
			_box(annex, Vector3(side * 1.94 - 0.75 + i * 0.25, 1.56, 0.16), Vector3(0.032, 1.13, 0.05), "steel")
		_box(annex, Vector3(2.72 * side, 1.52, 0.54), Vector3(0.158, 3.29, 0.16), "wall_out")
	_light(annex, Vector3(0, 2.65, 0.65), Color("#ffcd91"), 2.1, 5)
	_light(annex, Vector3(-0.75, 2.34, 4.58), Color("#afd1dc"), 1.92, 5)


func _make_perch() -> void:
	var snag := _anchor(_yard, "Yarık çam", TREE)
	var fork := Vector3(-0.3, 3.56, -0.24)
	_forest_limb(snag, Vector3(-0.67, -0.21, -0.24), fork, 0.25)
	_forest_limb(snag, fork, Vector3(-0.7, 7.4, -0.5), 0.15)
	_forest_limb(snag, fork, Vector3(1.35, 3.93, 0.07), 0.105)
	_forest_limb(snag, fork, Vector3(-1.8, 5.95, -0.37), 0.089)
	_forest_limb(snag, Vector3(1, 3.85, 0), Vector3(1.68, 4.57, 0.2), 0.049)
	_branch_light = _light(snag, Vector3(0.54, 5.12, 1.48), Color("#90bec1"), 3.85, 5.2)
	_branch_light.visible = false


func _forest_overlooks_clear(at: Vector2) -> bool:
	if Geometry2D.get_closest_point_to_segment(at, Vector2.ZERO, Vector2(TREE.x, TREE.z)).distance_to(at) < 2.1:
		return false
	return super(at)


func _make_forest() -> void:
	super()
	_yard.add_child(_woods)
	_woods.build(self, MOUNTS, AIM)
	_make_rear_station()


func _make_rear_station() -> void:
	var cabin := _anchor(_yard, "Arka nöbet kulübesi", Vector3(0, 0, 64.6))
	_solid(cabin, Vector3(0, -0.10, 0), Vector3(3.08, 0.20, 2.68), "concrete")
	_box(cabin, Vector3(0, 0.006, 0), Vector3(2.84, 0.012, 2.4), "floorboards")
	_solid(cabin, Vector3(-1.49, 1.20, 0), Vector3(0.14, 2.4, 2.4), "patina")
	_solid(cabin, Vector3(0, 1.20, 1.27), Vector3(3.11, 2.4, 0.14), "patina")
	var front := _anchor(cabin, "Geçit penceresi", Vector3(0, 0, -1.19))
	var side := _anchor(cabin, "Doğu penceresi", Vector3(1.41, 0, 0))
	side.rotation.y = -PI * 0.5
	for wall in [front, side]:
		var width := 3.12 if wall == front else 2.4
		var opening := 1.92 if wall == front else 1.08
		var pier := (width - opening) * 0.5
		_solid(wall, Vector3(0, 0.49, -0.08), Vector3(width, 0.98, 0.14), "patina")
		_solid(wall, Vector3(0, 2.14, -0.08), Vector3(width, 0.52, 0.14), "patina")
		for sign_x in [-1, 1]:
			_solid(wall, Vector3(sign_x * (opening + pier) * 0.5, 1.43, -0.08), Vector3(pier, 0.90, 0.14), "patina")
			_box(wall, Vector3(sign_x * (width * 0.5 - 0.15), 1.20, 0.004), Vector3(0.078, 2.40, 0.063), "oxide")
		_window_frame(wall, opening, 1.43, 0.90, wall == front)
	_curtain(front, -0.96, 1, 0.96, 1.43, 0.90, 0, "Sol perde")
	_curtain(front, 0.96, -1, 0.96, 1.43, 0.90, 1, "Sağ perde")
	_curtain(side, 0.54, -1, 1.08, 1.43, 0.90, 2, "Yan perde")
	_switch(cabin, Vector3(1.4, 1.33, 0.79), -PI * 0.5)
	_hatch_cover(cabin, Vector3(0.545, 0.02, 0.74), true)
	_control_panel(cabin, Vector3(-0.33, 1.42, 1.108), true)
	_box(cabin, Vector3(0, 2.46, 0), Vector3(3.63, 0.15, 3.18), "roof")
	for x in [-1.12, -0.4, 0.4, 1.12]:
		_box(cabin, Vector3(x, 2.32, 0), Vector3(0.086, 0.161, 2.41), "tree")
	_box(cabin, Vector3(0, 2.28, 0), Vector3(0.74, 0.085, 0.14), "steel")
	_fixtures.append(_box(cabin, Vector3(0, 2.23, 0), Vector3(0.62, 0.047, 0.086), "bulb_dim"))
	_rear_lamp = _light(cabin, Vector3(0.13, 2.08, -0.02), Color("#f8c78c"), 0.78, 3.3)
	_rear_screen_light = _light(cabin, Vector3(-0.44, 1.24, -0.39), Color("#80cfb0"), 0.14, 1.1)
	var desk := _anchor(cabin, "Masa", Vector3.FORWARD * 0.11)
	_solid(desk, Vector3(0, 0.795, -0.69), Vector3(2.15, 0.077, 0.69), "desk")
	for sign_x in [-1, 1]:
		_box(desk, Vector3(0.92 * sign_x, 0.38, -0.69), Vector3(0.075, 0.76, 0.61), "patina")
	_make_crt(desk, Vector3(-0.445, 1.062, -0.75))
	_focus(desk, "monitor", "Orman monitörü", Vector3(-0.445, 1.062, -0.565), Vector3(0.77, 0.39, 0.061))
	_make_radio(desk)
	_make_logbook(desk)
	_make_thermos(desk)
	var chair := _anchor(cabin, "Nöbetçi sandalyesi", rear_seat - cabin.position)
	BOOTH_PROPS.chair(chair)
	_focus(chair, "seat", "Nöbetçi sandalyesi", Vector3(0, 0.61, 0.123), Vector3(0.39, 0.44, 0.15))
	var board := _anchor(cabin, "Kayıp devriye", Vector3(-1.41, 1.49, 0))
	board.rotation.y = PI * 0.5
	_box(board, Vector3.ZERO, Vector3(1.17, 0.61, 0.04), "sill")
	_box(board, Vector3(0, 0, 0.023), Vector3(1.11, 0.56, 0.019), "rubber")
	_focus(board, "rear_log", "Kayıp devriye notlarını oku", Vector3(0, 0, 0.05), Vector3(1.11, 0.56, 0.045))
	for i in 3:
		var note := _anchor(board, "Saha notu", Vector3(-0.33 + 0.33 * i, 0.034 * cos(i * 3), 0.037))
		note.rotation.z = (0.062 - i * 0.057)
		_box(note, Vector3.ZERO, Vector3(0.285, 0.353, 0.004), "aged_paper")
		_cyl(note, Vector3(0, 0.157, 0.003), 0.009, 0.016, "red_cap").rotation.x = PI / 2
		var content: String = ["KAYIP  •  07\n\nSon temas\n01.43\nservis yolu", "08   /   AĞAÇLAR\n\nDallarda iz var.\nZeminde yok.", "09   /   POMPA\n\nKayıt silindi.\nYazı hâlâ orada."][i]
		_text(note, Vector3(0, 0, 0.006), content, Color("#332c24"), 0.00094)
	_box(front, Vector3(0, 2.082, 0.014), Vector3(0.84, 0.16, 0.024), "metal")
	_text(front, Vector3(0, 2.08, 0.03), "GÜNEY   /   15", Color("#dcc69b"), 0.0022)
	_light(cabin, Vector3(-1.98, 2.62, -2.32), Color("#89b1bc"), 4.6, 8)


func set_curtain(index: int, closed: bool) -> void:
	# One set of controls, two banks of shutters.
	super(index, closed)
	super(index + 3, closed)


func set_interior_light(enabled: bool) -> void:
	super(enabled)
	_rear_lamp.visible = enabled
	_rear_screen_light.visible = enabled


func _make_camera_mounts() -> void:
	for index in MOUNTS.size():
		var at: Vector3 = MOUNTS[index]
		var mount := _anchor(_yard, "Gözetleme %02d" % (index + 1), at)
		_cyl(mount, Vector3.DOWN * (at.y * 0.5), 0.043, at.y, "steel")
		var housing := _anchor(mount, "Kamera")
		housing.look_at(AIM[index])
		_box(housing, Vector3.ZERO, Vector3(0.21, 0.151, 0.28), "metal")
		_box(housing, Vector3(0, 0.09, -0.05), Vector3(0.24, 0.025, 0.41), "roof")
		_cyl(housing, Vector3(0, 0, -0.16), 0.061, 0.054, "cam_glass").rotation.x = PI / 2
		security_cameras.append(housing.global_transform.translated_local(Vector3.FORWARD * 0.24))


func set_forest(kind: String, channel: int, progress: float) -> void:
	if progress < 0 or channel < 0 or channel >= MOUNTS.size():
		if _visitors.has(kind):
			_visitors[kind].hide()
		return
	var actor := _visitor(kind)
	actor.place(MOUNTS[channel], AIM[channel], clampf(progress, 0, 1))


func set_trap(trapped: bool, warning: bool) -> void:
	_hatch_stain.visible = trapped or warning
	_hatch_light.material_override = _colors["red" if trapped else "amber"]


func set_apparition(active: bool, rear: bool) -> void:
	if not active:
		if _visitors.has("glass"):
			_visitors.glass.hide()
		return
	var ghost := _visitor("glass")
	ghost.position = Vector3(0.24, -0.12, 62.34 if rear else -2.13)
	ghost.rotation.y = PI + 0.16
	ghost.show()


func set_breach(progress: float) -> void:
	_latch.rotation.x = -1.12 * smoothstep(0.78, 0.97, progress)
	for index in _invasion_lights.size():
		var lit := progress >= index * 0.35
		_invasion_lights[index].material_override = _colors[("amber" if index == 0 else "red") if lit else "glass_dark"]
	if progress < 0:
		if _visitors.has("intruder"):
			_visitors.intruder.hide()
		_woods.breach(-1.0)
		return
	_visitor("intruder").breach(progress)
	_woods.breach(progress)


func _visitor(kind: String) -> Visitor:
	if not _visitors.has(kind):
		var actor := Visitor.new()
		_yard.add_child(actor)
		actor.build(self, kind)
		_visitors[kind] = actor
	return _visitors[kind]


func tree_point() -> Vector3:
	if _subjects.has("tree"):
		return _subjects.tree.global_position + Vector3.UP * 1.65
	return to_global(TREE + Vector3(0.415, 5.32, 0))


func surround_post(rear: bool) -> void:
	set_contact("swarm", 1.0)
	if rear:
		_subjects.swarm.base = Vector3(0.0, 0.0, rear_spawn.z - 0.4)
		_subjects.swarm.pose(_elapsed)


func set_contact(kind: String, progress: float, code: int = 0) -> void:
	if progress < 0:
		_remove_contact(kind)
		return
	if _subjects.has(kind) and _subjects[kind].retreat >= 0:
		_remove_contact(kind)
	if not _subjects.has(kind):
		var locations := {"tree": TREE, "fence": WIRE, "pit": PIT, "soldier": POST, "boar": POST,
			"apex": MAST, "birds": MAST, "swarm": Vector3.ZERO}
		if not locations.has(kind):
			return
		var actor := Fauna.new()
		_yard.add_child(actor)
		actor.build(self, kind, locations[kind], code)
		actor.progress = clampf(progress, 0, 1)
		actor.pose(_elapsed)
		_subjects[kind] = actor
		_update_indicators()
	else:
		_subjects[kind].progress = clampf(progress, 0, 1)


func resolve_contact(kind: String) -> void:
	if not _subjects.has(kind) or _subjects[kind].retreat >= 0:
		return
	_subjects[kind].retreat = 0
	if kind == "swarm":
		_subjects[kind].rescue()
	_update_indicators()


func clear_contacts() -> void:
	for actor in _visitors.values():
		actor.hide()
	set_breach(-1)
	set_trap(false, false)
	for kind in _subjects.keys():
		_remove_contact(kind)
	if is_instance_valid(_breakage):
		_breakage.queue_free()
		_breakage = null
		_annex.rotation.z = 0
		_annex.position.y = 0
		_yard.get_node("Kışla").visible = true


func set_watch_night(number: int) -> void:
	super(number)
	voltage(0.0)
	var env := get_world_3d().environment
	var sun := get_node("Ay Işığı") as DirectionalLight3D
	env.ambient_light_energy = 0.20
	env.background_energy_multiplier = 0.47
	# All cameras share the depth cutoff, including the binocular view at 33 m.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 6.0
	env.fog_depth_end = 50.0 if env.fog_density < 0.02 else 45.0
	env.fog_depth_curve = 2.3
	env.fog_density = 1.0
	_woods.weather(number)
	_light_before_dawn = {"fog":env.fog_light_color, "ambient":env.ambient_light_color,
		"sky":env.background_color, "moon":sun.light_color, "energy":sun.light_energy}

func voltage(loss: float) -> void:
	_ceiling_lamp.light_energy = 0.68 * (1.0 - loss)
	_desk_light.light_energy = 0.19 * (1.0 - loss * 0.78)
	_rear_lamp.light_energy = 0.78 * (1.0 - loss)
	_rear_screen_light.light_energy = 0.14 * (1.0 - loss * 0.78)


func sunrise(amount: float) -> void:
	var env := get_world_3d().environment
	var sun := get_node("Ay Işığı") as DirectionalLight3D
	var t := smoothstep(0.0, 1.0, amount)
	env.ambient_light_energy = lerpf(0.20, 0.74, t)
	env.background_energy_multiplier = lerpf(0.47, 1.2, t)
	env.ambient_light_color = _light_before_dawn.ambient.lerp(Color("#c0c9d3"), t)
	env.fog_light_color = _light_before_dawn.fog.lerp(Color("#ebb495"), t)
	env.background_color = _light_before_dawn.sky.lerp(Color("#e6b494"), t)
	sun.light_energy = lerpf(_light_before_dawn.energy, 1.7, t)
	sun.light_color = _light_before_dawn.moon.lerp(Color("#ffcd93"), t)


func collapse(seconds: float, reduced: bool) -> void:
	if not is_instance_valid(_breakage):
		_breakage = _anchor(_yard, "Yıkım", POST + Vector3(0, 0, 3.05))
		_fire = _light(_breakage, Vector3(0,1.2,-0.25), Color("#ff8b4c"), 0.0, 7.4)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1717
		for i in 68:
			var extent := rng.randf_range(0.05,0.41)
			var piece := _box(_breakage, Vector3.ZERO, Vector3(extent,extent * 0.58,extent * 1.6),
				["concrete","steel","wall_out","roof"][i%4])
			piece.set_meta("point", Vector3(rng.randf_range(-2.7,2.7),rng.randf_range(1.3,3.3),0))
			piece.set_meta("speed", Vector3(rng.randf_range(-1.6,1.6),rng.randf_range(0.4,2.7),rng.randf_range(-2.8,-0.25)))
	var t := clampf(seconds,0,3)
	_fire.light_energy = (4.0 if reduced else 10.0) * smoothstep(0.0,0.14,t) * (1.0 - 0.87 * smoothstep(0.44,1.85,t))
	_annex.position.y = -3.52 * smoothstep(0.29,1.86,t)
	_annex.rotation.z = 0.16 * smoothstep(0.22,1.45,t)
	_yard.get_node("Kışla").visible = t < 1.5
	for i in range(1,_breakage.get_child_count()):
		var piece := _breakage.get_child(i) as Node3D
		var at := t - (i % 14) * 0.037
		piece.visible = at > 0.0
		if not piece.visible:
			continue
		var speed: Vector3 = piece.get_meta("speed")
		var point: Vector3 = piece.get_meta("point")
		var land := (speed.y + sqrt(speed.y * speed.y + 19.62 * point.y)) / 9.81
		at = minf(at, land)
		piece.position = point + speed * at + Vector3.DOWN * (4.905 * at * at)
		piece.rotation = Vector3(speed.z, speed.y, speed.x) * at * 2.0


func _remove_contact(kind: String) -> void:
	if not _subjects.has(kind):
		return
	_subjects[kind].hide()
	_subjects[kind].queue_free()
	_subjects.erase(kind)
	if kind == "fence":
		_arcs.visible = false
		for edge in _wire_halves:
			edge.rotation.y = 0
	elif kind == "pit":
		for leaf in _covers:
			leaf.scale.x = 1
	_update_indicators()


func _update_indicators() -> void:
	for i in _indicators.size():
		var kind: String = SIGNALS[i % SIGNALS.size()]
		var live := _subjects.has(kind) and _subjects[kind].retreat < 0
		if kind == "soldier" and _subjects.has("boar"):
			live = live or _subjects.boar.retreat < 0
		_indicators[i].material_override = _colors["amber" if live else "green"]
	_branch_light.visible = _subjects.has("tree")


func _process(delta: float) -> void:
	super(delta)
	_woods.animate(_elapsed)
	for visitor in _visitors.values():
		if visitor.visible:
			visitor.pose(_elapsed)
	for kind in _subjects.keys():
		var actor := _subjects[kind]
		if actor.retreat >= 0:
			actor.retreat += delta
			if actor.retreat > (3.3 if kind == "swarm" else 1.34):
				_remove_contact(kind)
				continue
		actor.pose(_elapsed)
		if kind == "pit":
			var r := actor.retreat
			# Telescoping slats retract into both striped rails before the fall.
			var opening := smoothstep(0.05, 0.39, r) - smoothstep(0.88, 1.32, r)
			for leaf in _covers:
				leaf.scale.x = 1.0 - opening * 0.999
		elif kind == "fence":
			var tear := smoothstep(0.78, 0.96, actor.progress) * 1.39
			_wire_halves[0].rotation.y = tear
			_wire_halves[1].rotation.y = -tear
			_arcs.visible = actor.retreat >= 0 and actor.retreat < 0.55
			_arcs.position.y = sin(_elapsed * 52.0) * 0.105 if _arcs.visible else 0.0
			_flash.light_energy = 4.6 * (1.0 - smoothstep(0, 0.55, actor.retreat))

