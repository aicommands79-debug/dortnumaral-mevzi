extends Node3D
## Concrete service gallery below post 04. North is the ladder to the booth.

const Finishes := preload("res://scripts/OutpostMaterials.gd")
const COOL := Color("#b9e2d6")
const WARM := Color("#ffb572")
const DANGER := Color("#ff5841")
const LETTERS := Color("#e3e5ca")
const HEIGHT := 2.65
const WIDTH := 2.4
const LIFT := 2.16

class Gate:
	var frame: Node3D
	var leaf: Node3D
	var barrier: StaticBody3D
	var doorway: Area3D
	var plate: StaticBody3D
	var switches: Array[StaticBody3D] = []
	var indicators: Array[MeshInstance3D] = []
	var closed := false

var gates: Dictionary[String, Gate] = {}
var lights: Array[OmniLight3D] = []
var fans: Array[Node3D] = []
var _materials: Dictionary[String, StandardMaterial3D] = {}
var _cube := BoxMesh.new()
var _pipe := CylinderMesh.new()


func build(night: int) -> void:
	_cube.size = Vector3.ONE
	_pipe.radial_segments = 12
	_pipe.height = 1.0
	_materials["wall"] = Finishes.surface(Finishes.STONE, "adafa5", 0.40, 1.0)
	_materials["floor"] = Finishes.surface(Finishes.STONE, "737976", 0.65, 0.91)
	_materials["paint"] = Finishes.surface(Finishes.ENAMEL, "607a72", 0.68, 0.72)
	_materials["iron"] = Finishes.surface(Finishes.STEEL, "787c72", 0.72, 0.83, 0.37)
	_materials["rust"] = Finishes.surface(Finishes.STEEL, "b15b3c", 0.78, 0.82, 0.36)
	_materials["ochre"] = Finishes.surface(Finishes.ENAMEL, "e6ae50", 0.86, 0.68)
	_tone("black", Color("#171f21"))
	_tone("slate", Color("#344445"))
	_tone("paper", Color("#ad9876"))
	_tone("ink", Color("#5e3026"))
	_tone("on", Color("#5ad7a7"), 1.7)
	_tone("off", DANGER, 1.65)
	_tone("tube", COOL, 2.2)
	_tone("amber", WARM, 1.9)

	# A single collision plane avoids a seam at the four-way junction.
	_solid(self, Vector3(2.5, -0.12, 10), Vector3(28, 0.24, 20), "floor")
	_solid(self, Vector3(2.5, HEIGHT + 0.12, 10), Vector3(28, 0.24, 20), "wall")
	_corridor(Vector3.ZERO, 0, 6.8)
	_corridor(Vector3(0, 0, 9.2), 0, 10.8)
	_corridor(Vector3(1.2, 0, 8), PI / 2, 14.8)
	_corridor(Vector3(-1.2, 0, 8), -PI / 2, 9.8)
	_solid(self, Vector3(0, 1.325, -0.12), Vector3(WIDTH, HEIGHT, 0.24), "wall")
	_board(self, Vector3(0, 2.32, 19.91), PI, "01  /  TECRİT • ARKA ↑" if night >= 6 else "01  /  TECRİT BLOĞU", 1.74)
	if night >= 6:
		for z: float in [9.2, 19.91]:
			_box(self, Vector3(0, 2.16, z), Vector3(1.74, 0.028, 0.04), "amber")
	_end_vent(Vector3(16, 0, 8), -PI / 2)
	_ladder()
	_terminal(Vector3(-1.07, 1.36, 2.12), PI / 2, "local_panel", "YEREL KUMANDA", "Savunma panelini aç")
	_junction()
	_west(night)
	_gate("main", Vector3(0, 0, 4.5), PI, "ANA")
	for z: float in [1.3, 6.1, 11.9, 16.9]:
		_fixture(Vector3(0, 0, z), 0, WARM if z < 2 else COOL)
	if night >= 4:
		_gate("a", Vector3(4, 0, 8), -PI / 2, "A")
		_gate("b", Vector3(8, 0, 8), -PI / 2, "B")
		_gate("c", Vector3(12, 0, 8), -PI / 2, "C")
		for x: float in [2.3, 6.0, 10.0, 14.1]:
			_fixture(Vector3(x, 0, 8), PI / 2, COOL if x != 10 else WARM)
			# Each pressure lock can be sealed independently. Leave an override
			# in every compartment so the player can finish the sequence inside.
			_terminal(Vector3(x, 1.36, 6.93), 0, "local_panel", "YEREL KUMANDA", "Savunma panelini aç")
	else:
		_seal(Vector3(2.65, 0, 8), -PI / 2, "KORİDOR")


func _corridor(at: Vector3, yaw: float, length: float) -> void:
	var run := _mount(self, at, yaw)
	var mid := length * 0.5
	for side: int in [-1, 1]:
		_solid(run, Vector3(side * 1.32, 1.325, mid), Vector3(0.24, HEIGHT, length), "wall")
		_box(run, Vector3(side * 1.2, 0.47, mid), Vector3(0.02, 0.94, length), "paint")
		_box(run, Vector3(side * 1.2, 1.01, mid), Vector3(0.024, 0.045, length), "ochre")
		_box(run, Vector3(side * 1.17, 0.07, mid), Vector3(0.085, 0.14, length), "iron")
		_box(run, Vector3(side * 0.77, 0.002, mid), Vector3(0.032, 0.006, length), "ochre")
		_box(run, Vector3(side * 1.08, 2.52, mid), Vector3(0.36, 0.36, length), "wall").rotation.z = PI / 4
	for i in 3:
		var diameter := 0.14 - i * 0.03
		_round(run, Vector3(-0.98 + i * 0.18, 2.27, mid), diameter, length, "rust" if i == 0 else "iron").rotation.x = PI / 2
	_round(run, Vector3(1.12, 2.15, mid), 0.065, length, "black").rotation.x = PI / 2
	# Sagging field telephone wire alongside the permanent conduit.
	var previous := Vector3(1.13, 2.15, 0.0)
	for i in 10:
		var t := (i + 1) / 10.0
		var point := Vector3(1.13, 2.15 - 0.27 * absf(sin(TAU * t)), length * t)
		var cable := _round(run, previous.lerp(point, 0.5), 0.025, previous.distance_to(point) + 0.018, "black")
		cable.rotation.x = atan2(point.z - previous.z, point.y - previous.y)
		previous = point
	for i in ceili(length / 2.6):
		var z := 0.7 + 2.6 * i
		if z > length:
			break
		_box(run, Vector3(-0.8, 2.17, z), Vector3(0.72, 0.046, 0.073), "iron")
		_round(run, Vector3(-0.98, 2.27, z), 0.184, 0.065, "iron").rotation.x = PI / 2
		_box(run, Vector3(-0.524, 2.4, z), Vector3(0.029, 0.47, 0.04), "iron")
		_box(run, Vector3(1.156, 2.15, z), Vector3(0.15, 0.12, 0.051), "iron")
		_box(run, Vector3(0, 0.002, z), Vector3(1.45, 0.005, 0.014), "black")


func _ladder() -> void:
	_box(self, Vector3(0, 2.613, 0.53), Vector3(1.18, 0.075, 1.04), "black")
	_box(self, Vector3(0, 2.566, 0.53), Vector3(1.06, 0.034, 0.94), "amber")
	for side: int in [-1, 1]:
		_round(self, Vector3(side * 0.36, 1.29, 0.198), 0.067, 2.58, "ochre")
		for y: float in [0.26, 1.16, 2.06]:
			_box(self, Vector3(side * 0.36, y, 0.105), Vector3(0.06, 0.072, 0.21), "iron")
	for i in 9:
		_round(self, Vector3(0, 0.26 + 0.28 * i, 0.198), 0.044, 0.72, "iron").rotation.z = PI / 2
	_board(self, Vector3(0, 1.79, 0.24), 0, "04   /   KULÜBE   ↑", 1.04)
	_target(self, Vector3(0, 1.28, 0.18), Vector3(1.12, 2.55, 0.31), "tunnel_up", "Merdivenden kulübeye çık")
	_collider(self, Vector3(0, 1.2, 0.13), Vector3(0.84, 2.4, 0.26))
	_prop(self, "Backpack", Vector3(0.88, 0, 0.54), Vector3(0.47, 0.56, 0.36), -0.39)
	_prop(self, "GasCan", Vector3(0.92, 0, 1.03), Vector3(0.32, 0.49, 0.22), -0.18)
	_collider(self, Vector3(0.91, 0.27, 0.77), Vector3(0.48, 0.54, 0.87))
	_board(self, Vector3(1.15, 1.6, 2.16), -PI / 2, "04  •  SERVİS  /  −1", 1.19)


func _junction() -> void:
	# The returning player sees the green exit strip from either wing.
	_board(self, Vector3(0, 2.29, 6.8), 0, "↑   ÇIKIŞ   /   04", 1.4)
	_box(self, Vector3(0, 2.145, 6.8), Vector3(1.4, 0.022, 0.053), "on")
	_board(self, Vector3(0, 2.31, 9.2), PI, "← KAPILAR   ↑ TECRİT   ARŞİV →", 2.25)
	_board(self, Vector3(1.24, 2.32, 8), -PI / 2, "A  •  B  •  C", 1.31)
	_board(self, Vector3(-1.24, 2.32, 8), PI / 2, "ARŞİV    /    RÖLE", 1.61)
	for z: float in [6.8, 9.2]:
		for side: int in [-1, 1]:
			_box(self, Vector3(0.52 * side, 2.51, z), Vector3(0.02, 0.28, 0.02), "iron")
	_box(self, Vector3(0, 0.001, 8), Vector3(1.2, 0.009, 1.2), "black")
	for i in 14:
		_box(self, Vector3(-0.55 + i * 0.085, 0.009, 8), Vector3(0.047, 0.012, 1.2), "iron")
	_light(Vector3(0, 0.35, 8), DANGER, 0.52, 2.6)


func _seal(at: Vector3, yaw: float, section: String) -> void:
	var seal := _mount(self, at, yaw)
	_solid(seal, Vector3(0, 1.32, 0), Vector3(WIDTH, HEIGHT, 0.18), "iron")
	for height: float in [0.2, 0.92, 2.09]:
		_box(seal, Vector3(0, height, 0.104), Vector3(WIDTH, 0.12, 0.05), "rust")
	_board(seal, Vector3(0, 1.52, 0.125), 0, section + "   /   MÜHÜRLÜ", 1.65)
	_box(seal, Vector3(0, 1.32, 0.13), Vector3(0.32, 0.037, 0.052), "off")
	_light(at + seal.basis.z * 0.8 + Vector3.UP * 1.62, DANGER, 0.6, 2.4)


func _west(night: int) -> void:
	_solid(self, Vector3(-11.12, 1.325, 8), Vector3(0.24, HEIGHT, WIDTH), "wall")
	if night < 7:
		_seal(Vector3(-2.65 if night < 4 else -7, 0, 8), PI / 2, "ARŞİV" if night < 4 else "RÖLE")
	if night < 4:
		return
	_fixture(Vector3(-4.73, 0, 8), PI / 2, WARM)
	_solid(self, Vector3(-5.12, 0.39, 7.19), Vector3(1.95, 0.78, 0.7), "paint")
	_box(self, Vector3(-5.12, 0.8, 7.19), Vector3(2.02, 0.055, 0.76), "iron")
	_prop(self, "Radio", Vector3(-5.77, 0.83, 7.11), Vector3(0.45, 0.31, 0.34), 0.25)
	for i in 5:
		_box(self, Vector3(-4.9, 0.848 + 0.039 * i, 7.18), Vector3(0.48, 0.036, 0.32), "paper").rotation.y = 0.09 * sin(i * 5)
	var record := _mount(self, Vector3(-4.91, 1.026, 7.17), -0.072)
	_box(record, Vector3.ZERO, Vector3(0.33, 0.003, 0.26), "paper")
	_box(record, Vector3(0.01, 0.002, -0.081), Vector3(0.26, 0.002, 0.012), "ink")
	for i in 5:
		_box(record, Vector3(-0.065, 0.002, i * 0.024 - 0.037), Vector3(0.122, 0.002, 0.004), "slate")
	var number := Label3D.new()
	number.text = "17"
	number.font_size = 64
	number.outline_size = 0
	number.modulate = Color("#793026")
	number.pixel_size = 0.00155
	number.position = Vector3(0.088, 0.004, 0.024)
	number.rotation.x = -PI / 2
	record.add_child(number)
	for i in 3:
		var x := -5.74 + i * 0.63
		_box(self, Vector3(x, 0.414, 7.551), Vector3(0.604, 0.636, 0.029), "iron")
		_box(self, Vector3(x, 0.579, 7.583), Vector3(0.192, 0.038, 0.045), "slate")
		_box(self, Vector3(x, 0.431, 7.578), Vector3(0.137, 0.061, 0.013), "paper")
	_board(self, Vector3(-4.92, 1.43, 6.85), 0, "ARŞİV   /   04", 1.34)
	_target(self, Vector3(-5.12, 1.21, 7.21), Vector3(1.86, 0.94, 0.77), "archive", "Nöbet kayıtlarını incele")
	if night >= 7:
		_fixture(Vector3(-9.18, 0, 8), PI / 2, COOL)
		_terminal(Vector3(-10.86, 1.36, 8.0), PI / 2, "relay", "HAT RÖLESİ", "Röle kaydını dinle")
		for side: int in [-1, 1]:
			_solid(self, Vector3(-10.69, 1.04, 8.0 + side * 0.84), Vector3(0.52, 2.08, 0.49), "slate")
			for y in 9:
				_box(self, Vector3(-10.409, 0.29 + y * 0.19, 8.0 + side * 0.84), Vector3(0.046, 0.138, 0.39), "iron")
				_box(self, Vector3(-10.38, 0.29 + y * 0.19, 8.1 + side * 0.84), Vector3(0.022, 0.028, 0.08), "amber" if y % 3 else "on")


func _gate(id: String, at: Vector3, yaw: float, title: String) -> void:
	var gate := Gate.new()
	gates[id] = gate
	var frame := _mount(self, at, yaw)
	frame.name = "Gate_" + id
	gate.frame = frame
	gate.leaf = _mount(frame, Vector3.UP * LIFT)
	_box(gate.leaf, Vector3(0, 1.08, 0), Vector3(1.75, LIFT, 0.126), "paint")
	_box(gate.leaf, Vector3(0, 0.074, 0), Vector3(1.75, 0.148, 0.179), "ochre")
	for i in 7:
		_box(gate.leaf, Vector3(0, 0.32 + i * 0.28, 0), Vector3(1.75, 0.059, 0.155), "iron")
	for side: int in [-1, 1]:
		_solid(frame, Vector3(1.01 * side, 1.3, 0), Vector3(0.36, 2.6, 0.36), "iron")
		_box(frame, Vector3(0.86 * side, 1.1, 0), Vector3(0.056, 2.2, 0.38), "ochre")
		var face := _mount(frame, Vector3.ZERO, 0.0 if side > 0 else PI)
		_board(face, Vector3(0, 2.326, 0.236), 0, "ANA KAPI" if id == "main" else title + "   /   KAPI", 1.23)
		_box(face, Vector3(0.996, 1.38, 0.221), Vector3(0.3, 0.51, 0.112), "black")
		_round(face, Vector3(0.996, 1.33, 0.292), 0.166, 0.08, "ochre").rotation.x = PI / 2
		gate.indicators.append(_box(face, Vector3(0.996, 1.55, 0.289), Vector3(0.222, 0.046, 0.034), "on"))
		gate.indicators.append(_box(face, Vector3(0, 2.182, 0.237), Vector3(1.12, 0.026, 0.021), "on"))
		gate.switches.append(_target(face, Vector3(0.949, 1.36, 0.27), Vector3(0.42, 0.86, 0.19),
			"gate_" + id, _gate_prompt(id, false)))
	_box(frame, Vector3(0, 2.395, 0), Vector3(2.36, 0.47, 0.424), "slate")
	var center := Vector3(0, 1.08, 0)
	gate.barrier = _collider(frame, center, Vector3(1.72, LIFT, 0.17))
	gate.barrier.collision_layer = 0
	gate.plate = _target(frame, center, Vector3(1.68, LIFT, 0.236), "gate_" + id, _gate_prompt(id, true))
	gate.plate.collision_layer = 0
	gate.doorway = Area3D.new()
	gate.doorway.collision_layer = 0
	gate.doorway.collision_mask = 4
	gate.doorway.position = center
	_shape(gate.doorway, Vector3(1.72, LIFT, 0.48))
	frame.add_child(gate.doorway)


func _gate_prompt(id: String, closed: bool) -> String:
	var title := "Ana kapıyı" if id == "main" else id.to_upper() + " kapısını"
	return title + (" aç" if closed else " kapat")


func request_gate(id: String, closed: bool) -> void:
	var gate := gates[id]
	gate.closed = closed
	for indicator in gate.indicators:
		indicator.material_override = _materials["off" if closed else "on"]
	for switch in gate.switches:
		switch.set_meta("interaction_label", _gate_prompt(id, closed))


func animate_gates(delta: float) -> void:
	for gate in gates.values():
		# A remote command can arrive with the sentry standing under the blade.
		# Keep the threshold unobstructed until the capsule clears it.
		var blocking: bool = gate.barrier.collision_layer != 0
		var close: bool = gate.closed and (blocking or not gate.doorway.has_overlapping_bodies())
		if close != blocking:
			gate.barrier.collision_layer = 1 if close else 0
			gate.plate.collision_layer = 2 if close else 0
		gate.leaf.position.y = move_toward(gate.leaf.position.y, 0.0 if close else LIFT, delta * 4.8)


func _terminal(at: Vector3, yaw: float, id: String, caption: String, prompt: String) -> void:
	var unit := _mount(self, at, yaw)
	_solid(unit, Vector3.ZERO, Vector3(0.79, 0.68, 0.234), "iron")
	_box(unit, Vector3(0, 0.086, 0.124), Vector3(0.65, 0.36, 0.035), "black")
	_board(unit, Vector3(0, 0.136, 0.147), 0, caption, 0.60)
	for i in 4:
		var x := -0.224 + 0.15 * i
		_box(unit, Vector3(x, -0.022, 0.153), Vector3(0.109, 0.029, 0.028), "on" if i < 3 else "amber")
		_round(unit, Vector3(x, -0.19, 0.139), 0.081, 0.079, "black").rotation.x = PI / 2
		_box(unit, Vector3(x, -0.19, 0.192), Vector3(0.02, 0.058, 0.024), "ochre").rotation.z = -0.18 + i * 0.25
	_round(unit, Vector3(-0.18, 0.8, -0.04), 0.051, 0.95, "black")
	_target(unit, Vector3(0, 0, 0.129), Vector3(0.88, 0.76, 0.23), id, prompt)


func _end_vent(at: Vector3, yaw: float) -> void:
	var wall := _mount(self, at, yaw)
	_solid(wall, Vector3(0, 1.325, -0.12), Vector3(WIDTH, HEIGHT, 0.24), "iron")
	_round(wall, Vector3(0, 1.26, 0.004), 2.01, 0.024, "black").rotation.x = PI / 2
	var fan := _mount(wall, Vector3(0, 1.26, 0.064))
	fans.append(fan)
	for i in 6:
		var blade := _mount(fan, Vector3.ZERO)
		blade.rotation.z = i * TAU / 6.0
		_box(blade, Vector3(0, 0.57, 0), Vector3(0.23, 0.73, 0.031), "rust").rotation.z = 0.21
	_round(wall, Vector3(0, 1.26, 0.082), 0.46, 0.085, "iron").rotation.x = PI / 2
	for i in 9:
		_round(wall, Vector3((i - 4) * 0.247, 1.325, 0.168), 0.041, HEIGHT, "iron")
	_box(wall, Vector3(0, 2.43, 0.252), Vector3(1.04, 0.063, 0.09), "off")
	_light(at + wall.basis.z * 0.86 + Vector3.UP * 1.89, DANGER, 1.82, 3.56)


func _fixture(at: Vector3, yaw: float, hue: Color) -> void:
	var mount := _mount(self, at + Vector3.UP * 2.52, yaw)
	_box(mount, Vector3.ZERO, Vector3(0.35, 0.14, 1.06), "iron")
	_box(mount, Vector3(0, -0.083, 0), Vector3(0.21, 0.063, 0.91), "tube" if hue == COOL else "amber")
	for z: float in [-0.29, 0.0, 0.29]:
		_box(mount, Vector3(0, -0.121, z), Vector3(0.25, 0.029, 0.025), "black")
	var energy := 1.62 if hue == WARM else 1.26
	if at.z > 10.0 or at.x >= 10.0:
		energy *= 0.66
	_light(at + Vector3.UP * 2.16, hue, energy, 4.55)


func _light(at: Vector3, hue: Color, energy: float, radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = hue
	lamp.light_energy = energy
	lamp.omni_range = radius
	lamp.light_volumetric_fog_energy = 0.26
	lamp.position = at
	lamp.set_meta("base", energy)
	add_child(lamp)
	lights.append(lamp)


func _board(parent: Node3D, at: Vector3, yaw: float, content: String, width: float) -> void:
	var mount := _mount(parent, at, yaw)
	var height := minf(0.245, width * 0.23)
	_box(mount, Vector3.ZERO, Vector3(width, height, 0.031), "black")
	var label := Label3D.new()
	label.font_size = 48
	label.outline_size = 0
	label.modulate = LETTERS
	label.pixel_size = minf(height / 80.0, width / (content.length() * 34.0))
	label.text = content
	label.position.z = 0.018
	mount.add_child(label)


func _prop(parent: Node3D, asset: String, at: Vector3, size: Vector3, yaw: float) -> void:
	var model := MeshInstance3D.new()
	model.mesh = load("res://assets/runtime/barracks/" + asset + ".obj")
	var bounds := model.mesh.get_aabb()
	model.scale = size / bounds.size
	model.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * model.scale
	_mount(parent, at, yaw).add_child(model)


func _tone(key: String, tint: Color, glow := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = glow > 0.0
	mat.emission = tint
	mat.emission_energy_multiplier = glow
	_materials[key] = mat


func _mount(parent: Node3D, at: Vector3, yaw := 0.0) -> Node3D:
	var mount := Node3D.new()
	mount.position = at
	mount.rotation.y = yaw
	parent.add_child(mount)
	return mount


func _round(parent: Node3D, at: Vector3, diameter: float, length: float, tone: String) -> MeshInstance3D:
	var rod := _box(parent, at, Vector3(diameter, length, diameter), tone)
	rod.mesh = _pipe
	return rod


func _box(parent: Node3D, at: Vector3, size: Vector3, tone: String) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = _cube
	instance.position = at
	instance.scale = size
	instance.material_override = _materials[tone]
	parent.add_child(instance)
	return instance


func _solid(parent: Node3D, at: Vector3, size: Vector3, tone: String) -> void:
	_box(parent, at, size, tone)
	_collider(parent, at, size)


func _target(parent: Node3D, at: Vector3, size: Vector3, id: String, caption: String) -> StaticBody3D:
	var body := _collider(parent, at, size)
	body.collision_layer = 2
	body.set_meta("interaction_id", id)
	body.set_meta("interaction_label", caption)
	return body


func _collider(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	body.position = at
	_shape(body, size)
	parent.add_child(body)
	return body


func _shape(body: CollisionObject3D, size: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
