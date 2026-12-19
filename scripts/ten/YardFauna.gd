extends Node3D

## An encounter persists until the director explicitly resolves or removes it.
const World := preload("res://scripts/OutpostWorld.gd")
const Figure := preload("res://scripts/OutpostFigure.gd")
const CCTV := 16
var kind: String
var progress := 0.0
var retreat := -1.0
var base: Vector3
var _yard: World
var _limbs: Array[Node3D] = []
var _bodies: Array[Node3D] = []
var _wings: Array[Node3D] = []
var _soldiers: Array[Figure] = []
var _beam: OmniLight3D
var _badge: Node3D
var _code: Label3D


func build(world: World, id: String, at: Vector3, code: int) -> void:
	_yard = world
	name = id
	kind = id
	base = at
	position = base
	match kind:
		"tree":
			_figure(Vector3.ZERO, false, true)
		"apex":
			_figure(Vector3.ZERO)
		"swarm":
			_swarm()
		"fence", "pit":
			_spider()
		"soldier":
			_soldier(code)
		"boar":
			_boar()
		"birds":
			_flock()
	if kind not in ["tree", "swarm"]:
		for piece in find_children("*", "VisualInstance3D", true, false):
			piece.layers = CCTV


func _figure(at: Vector3, human := false, perched := false) -> Figure:
	var actor := Figure.new()
	add_child(actor)
	actor.position = at
	actor.build(human, perched, not human and not perched)
	if human:
		_soldiers.append(actor)
	else:
		_bodies.append(actor)
	return actor


func _ellipsoid(parent: Node3D, at: Vector3, dimensions: Vector3, tone: String) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 12
	shape.rings = 6
	var part := _yard._mesh(parent, at, shape, _yard._colors[tone])
	part.scale = dimensions
	return part


func _bone(parent: Node3D, a: Vector3, b: Vector3, r1: float, r2: float, tone: String) -> void:
	var shape := CylinderMesh.new()
	shape.radial_segments = 8
	shape.top_radius = r2
	shape.bottom_radius = r1
	shape.height = a.distance_to(b)
	var bone := _yard._mesh(parent, (a+b)*0.5, shape, _yard._colors[tone])
	bone.quaternion = Quaternion(Vector3.UP, (b-a).normalized())


func _spider() -> void:
	var shell := "shell" if kind == "fence" else "insulator"
	var eye := "iris" if kind == "fence" else "arc"
	var abdomen := _ellipsoid(self, Vector3(0, 0.71, 0.38), Vector3(0.88, 0.75, 1.22), shell)
	abdomen.rotation.x = -0.32
	_ellipsoid(self, Vector3(0, 0.59, -0.27), Vector3(0.74, 0.56, 0.76), shell)
	for side in [-1, 1]:
		for i in 3:
			var p := Vector3(side * (0.071 + 0.089 * i), 0.66 - 0.014 * i, -0.645 + i * 0.042)
			_ellipsoid(self, p, Vector3.ONE * (0.111 - i * 0.021), eye)
			var ridge := Vector3(side * 0.201, 1.075 - i * 0.069, 0.62 - i * 0.19)
			var mark := _ellipsoid(self, ridge, Vector3(0.264, 0.053, 0.073), "bone")
			mark.rotation = Vector3(-0.32, side * 0.49, -side * 0.51)
			_bone(self, ridge, ridge + Vector3(side * 0.117, 0.147, 0.187), 0.056, 0, shell)
		var fang := Vector3(0.156 * side, 0.48, -0.68)
		_bone(self, Vector3(side*0.13, 0.57, -0.51), fang, 0.071, 0.062, shell)
		_bone(self, fang, Vector3(0.073*side, 0.238, -0.758), 0.058, 0, "bone")
		for i in 4:
			var leg := _yard._anchor(self, "Bacak", Vector3(side * 0.231, 0.565, -0.389 + i * 0.188))
			_limbs.append(leg)
			var reach := (i - 1.5) * 0.524
			var knee := Vector3(side * (0.73 - absf(reach) * 0.28), 0.63 - absf(reach) * 0.27, reach * 0.73)
			var ankle := Vector3(side * (1.069 - absf(reach) * 0.29), -0.237, reach)
			_bone(leg, Vector3.ZERO, knee, 0.087, 0.044, shell)
			_ellipsoid(leg, knee, Vector3.ONE * 0.128, "bone")
			_bone(leg, knee, ankle, 0.069, 0.031, shell)
			_bone(leg, knee, knee + Vector3(0.083 * side, 0.122, reach * 0.07), 0.054, 0, "bone")
			_bone(leg, ankle, ankle + Vector3(0.056 * side, -0.324, -0.072), 0.041, 0.004, shell)
	if kind == "fence":
		scale = Vector3(1.11, 1.22, 1.08)


func _soldier(code: int) -> void:
	_figure(Vector3.ZERO, true)
	_beam = _yard._light(self, Vector3(0, 1.65, -0.29), Color("#e66b4b"), 0.12, 0.53)
	_badge = _yard._anchor(self, "Sicil", Vector3(0, 1.286, -0.231))
	_badge.rotation.y = PI
	_yard._box(_badge, Vector3.ZERO, Vector3(0.356, 0.172, 0.021), "insulator")
	_code = _yard._text(_badge, Vector3(0, 0, 0.015), "%02d" % code, Color("#ffeecc"), 0.0056)
	_code.font_size = 36
	_code.outline_size = 3
	for side in [-1, 1]:
		_yard._box(_badge, Vector3(0.157 * side, 0.009, 0.014), Vector3(0.012, 0.082, 0.006), "hazard")


func _boar() -> void:
	_ellipsoid(self, Vector3(0.02, 0.545, 0), Vector3(1.25, 0.665, 0.596), "hide")
	_ellipsoid(self, Vector3(-0.32, 0.639, 0), Vector3(0.687, 0.568, 0.57), "hide")
	_bone(self, Vector3(-0.46, 0.603, 0), Vector3(-0.921, 0.283, 0), 0.287, 0.103, "hide")
	_ellipsoid(self, Vector3(-0.918, 0.304, 0), Vector3(0.136, 0.139, 0.212), "shell")
	for side in [-1, 1]:
		_bone(self, Vector3(-0.71, 0.293, 0.099 * side), Vector3(-0.812, 0.473, 0.209 * side), 0.047, 0, "bone")
		_ellipsoid(self, Vector3(-0.63, 0.578, side * 0.204), Vector3.ONE * 0.05, "amber")
		_bone(self, Vector3(-0.473, 0.752, 0.133 * side), Vector3(-0.37, 0.952, 0.24 * side), 0.086, 0, "hide")
		for x in [-0.362, 0.34]:
			var leg := _yard._anchor(self, "Ayak", Vector3(x, 0.409, 0.138 * side))
			_limbs.append(leg)
			_bone(leg, Vector3.ZERO, Vector3(0, -0.416, 0), 0.092, 0.043, "hide")
	for i in 12:
		var x := -0.418 + i * 0.048
		_bone(self, Vector3(x, 0.819, 0), Vector3(x + 0.067, 0.974 - i * 0.009, 0), 0.038, 0, "shell")


func _flock() -> void:
	# Shared tapered wings. Hinges animate independently, tracking a flock orbit.
	var shape := PrismMesh.new()
	shape.size = Vector3(0.524, 0.193, 0.05)
	shape.left_to_right = 0.1
	for i in 21:
		var bird := _yard._anchor(self, "Karga")
		_bodies.append(bird)
		_ellipsoid(bird, Vector3.ZERO, Vector3(0.146, 0.12, 0.412), "insulator")
		_ellipsoid(bird, Vector3(0, 0.06, -0.177), Vector3.ONE * 0.104, "iris")
		for side in [-1, 1]:
			var hinge := _yard._anchor(bird, "Kanat")
			_wings.append(hinge)
			var wing := _yard._mesh(hinge, Vector3(side * 0.252, 0, 0.051), shape, _yard._colors["shell"])
			wing.rotation.x = PI / 2
			wing.rotation.y = 0 if side > 0 else PI


func _swarm() -> void:
	for i in 18:
		var x := (i % 6 - 2.5) * 1.64 + sin(i * 1.3) * 0.61
		var at := Vector3(x, -0.1, -5.1 - 2.94 * floorf(i / 6.0) - sin(i * 7.0))
		var actor := _figure(at)
		actor.rotation.y = PI + x * 0.105
		actor.scale.y = 1.096 + i * 0.018
	for at in [Vector3(5, 0, -0.76), Vector3(8, 0, -3), Vector3(-10, 0, 17),
			Vector3(2.5, 0, 15), Vector3(-3.2, 0, 12.51), Vector3(-7, 0, 17.8)]:
		_figure(at).rotation.y = PI * 0.5 if at.z < 0 else 0.0
	_beam = _yard._light(self, Vector3(0, 3.7, -4.7), Color("#baddee"), 2.4, 12)


func rescue() -> void:
	for i in 6:
		var at := Vector3((i % 2 * 2 - 1) * (3.04 + i * 0.3), -0.083, -3.3 - 0.531 * i)
		var guard := _figure(at, true)
		guard.rotation.y = signf(at.x) * 0.62
		_yard._box(guard, Vector3(0, 1.315, 0.207), Vector3(0.328, 0.056, 0.02), "bulb_dim")


func pose(t: float) -> void:
	var r := maxf(retreat, 0.0)
	var p := progress
	position = base
	match kind:
		"tree":
			position += Vector3(0.178 + p * 0.269, 1.82 + 1.85 * smoothstep(0, 0.68, p) - 8 * r * r, 0.01)
			_bodies[0].rotation.y = 0.61 + 0.256 * sin(t * 1.38)
			_bodies[0].sway(t * 3.1, 0.72)
		"apex":
			position += Vector3(sin(p * TAU) * 0.69, 0.04, 2.7 - 6.38 * p + 10 * r)
			_bodies[0].sway(t, 0.39)
			_bodies[0].scale = Vector3(1.48, 2.24, 1.36)
		"swarm":
			_siege_pose(t, r)
		"fence", "pit":
			_spider_pose(t, p, r)
		"soldier":
			position += Vector3(-3.6 * r * r, -0.045, (1.0 - p) * 0.72 + r * 1.7)
			rotation.y = smoothstep(0, 0.42, r) * 1.9
			_badge.position.y = 1.286 + sin(t * 4) * 0.009
			_beam.light_energy = 0.07 + 0.18 * pow(0.5 + 0.5 * sin(t * 4.8), 3.0)
			_soldiers[0].sway(t, 1)
		"boar":
			position.x += 1.41 - p * 2.63 - r * 4.9
			position.y += 0.021 + 0.031 * absf(sin(t * 5))
			position.z += 0.615
			for i in 4:
				_limbs[i].rotation.z = sin(t * (5.0 + 6 * r) + PI * float(i in [0, 3])) * 0.38
		"birds":
			for i in _bodies.size():
				var theta := i * 2.399 + t * 0.81
				var radius := 2.4 + sin(i * 1.91) + r * (9.8 + i * 0.15)
				_bodies[i].position = Vector3(cos(theta) * radius, 4.73 + cos(theta * 2.1) - p * 1.8 + 7 * r, sin(theta) * radius - p * 1.1)
				_bodies[i].rotation.y = PI - theta
				_wings[2*i].rotation.z = sin(i + t * 13.3) * 0.85
				_wings[2*i+1].rotation.z = -_wings[2*i].rotation.z


func _spider_pose(t: float, p: float, r: float) -> void:
	if kind == "pit":
		position.z += 3.72 - minf(p / 0.3, 1) * 3.08 - maxf(p - 0.3, 0) * 1.94
		var fall := maxf(r - 0.19, 0)
		position.y -= 4.905 * fall * fall
		rotation.z = -fall * 1.13
		rotation.x = fall * 0.72
	else:
		position.z += 2.57 - minf(p / 0.48, 1) * 1.59 - smoothstep(0.83, 1, p) * 3.12 + 9.5 * r * r
		position.y += 0.273 * smoothstep(0.4, 0.64, p) + sin(minf(r, 1.0) * PI) * 0.59
		rotation.x = 0.29 * smoothstep(0.56, 0.71, p)
		rotation.y = 0.08 * sin(t * 3) + smoothstep(0, 0.69, r) * PI
	position.x += sin(t * 1.82) * 0.104
	position.y += sin(t * 7.2) * 0.03
	for i in _limbs.size():
		var phase := t * 9.0 + i * 2.83
		_limbs[i].rotation.z = maxf(0, sin(phase)) * (0.21 if i >= 4 else -0.21)
		_limbs[i].rotation.y = cos(phase) * 0.115


func _siege_pose(t: float, r: float) -> void:
	for i in _bodies.size():
		var actor := _bodies[i] as Figure
		actor.sway(t + i * 0.36, 0.67)
		if i < 18:
			actor.position.z = -5.1 - 2.94 * floorf(i / 6.0) - sin(i * 7.0) + progress * 1.7
		if retreat >= 0:
			var struck := smoothstep(i * 0.045, i * 0.045 + 0.71, r)
			actor.position.y = -0.1 - 5.4 * struck
			actor.rotation.z = sin(i * 7.13) * struck
			actor.visible = struck < 1
	if retreat < 0:
		return
	_beam.position.x = -3.7 + minf(r * 3.56, 7.4)
	_beam.light_energy = 4.2 + 15.6 * sin(smoothstep(0, 2.53, r) * PI)
	for i in _soldiers.size():
		var guard := _soldiers[i]
		guard.position.x = (i % 2 * 2 - 1) * (3.04 + i * 0.3 - 2.56 * smoothstep(0, 2.8, r))
		guard.sway(t, 1)

