extends Node3D

enum Form { CONTACT, PERCHED, WARD, APEX }

const SKIN := preload("res://assets/runtime/characters/CreatureSkin.gdshader")
const RING_POINTS := 10

static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _material: ShaderMaterial

var head: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var form: Form
var layer_mask: int

var _hide: Color
var _sinew: Color
var _plate: Color
var _socket := Color(0.011, 0.009, 0.008, 0.0)
var _eye: Color


func build(shape: Form, on_layers := 1) -> void:
	form = shape
	layer_mask = on_layers
	_hide = Color("#323c3a") if form == Form.CONTACT or form == Form.PERCHED else Color("#38322b")
	_hide.a = 0.0
	_sinew = Color(0.18, 0.13, 0.11, 0.0)
	_plate = Color(0.43, 0.38, 0.29, 0.0)
	_eye = Color(0.66, 0.43, 0.21, 0.38)
	if form == Form.PERCHED:
		_eye = Color(0.37, 0.64, 0.58, 0.46)
	elif form == Form.APEX:
		_hide = Color(0.05, 0.061, 0.061, 0.0)
		_plate = Color(0.49, 0.45, 0.35, 0.0)
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SKIN
	_mesh_part(self, "Trunk", 0, _form_body)
	head = _pivot("Head", Vector3(0.029, 1.78, -0.145))
	_mesh_part(head, "Mask", 0, _form_head)
	for side: int in [-1, 1]:
		var arm := _pivot("LeftArm" if side < 0 else "RightArm", Vector3(side * 0.218, 1.534 - side * 0.025, 0.016))
		var leg := _pivot("LeftLeg" if side < 0 else "RightLeg", Vector3(side * 0.109, 0.972, 0.051))
		_mesh_part(arm, "Arm", side, _form_arm)
		_mesh_part(leg, "Leg", side, _form_leg)
		arms.append(arm)
		legs.append(leg)
	if form == Form.PERCHED:
		rotation.y = PI * 0.69
		arms[0].rotation.x = -1.07
		arms[1].rotation.x = -0.71
		legs[0].rotation.x = -0.94
		legs[1].rotation.x = 0.37


func _pivot(label: String, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.name = label
	joint.position = at
	add_child(joint)
	return joint


func _mesh_part(parent: Node3D, part: String, side: int, sculpt: Callable) -> void:
	var key := "%d/%s/%d" % [form, part, side]
	if not _meshes.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		sculpt.call(surface, side)
		surface.index()
		_meshes[key] = surface.commit()
	var mesh_ := MeshInstance3D.new()
	mesh_.name = part
	mesh_.mesh = _meshes[key]
	mesh_.material_override = _material
	mesh_.layers = layer_mask
	parent.add_child(mesh_)


func _form_body(surface: SurfaceTool, _side: int) -> void:
	append_loft(surface, [
		Vector3(0.020, 0.84, 0.045), Vector3(0.018, 0.94, 0.060),
		Vector3(-0.015, 1.084, 0.078), Vector3(-0.009, 1.23, 0.094),
		Vector3(0.015, 1.365, 0.058), Vector3(0.005, 1.50, 0.014),
		Vector3(0.009, 1.61, -0.012), Vector3(0.021, 1.675, -0.068)
	], [
		Vector2(0.02, 0.02), Vector2(0.148, 0.084), Vector2(0.127, 0.093), Vector2(0.097, 0.072),
		Vector2(0.164, 0.125), Vector2(0.215, 0.129), Vector2(0.149, 0.114), Vector2(0.025, 0.031)
	], _hide, 0.15)
	append_loft(surface, [Vector3(0, 1.49, 0.036), Vector3(0.018, 1.64, 0.028),
		Vector3(0.031, 1.78, -0.135), Vector3(0.033, 1.85, -0.141)],
		[Vector2(0.047, 0.064), Vector2(0.081, 0.086), Vector2(0.062, 0.059), Vector2(0.017, 0.022)], _sinew, 0.5)
	for side: int in [-1, 1]:
		for index in range(4):
			var height := 1.47 - index * 0.067 - side * 0.022
			var reach := (0.169 - index * 0.019) * side
			append_loft(surface, [Vector3(side * 0.014, height - 0.020, -0.096), Vector3(reach * 0.58, height, -0.126),
				Vector3(reach, height + 0.034, -0.087)],
				[Vector2(0.007, 0.007), Vector2(0.017 - index * 0.002, 0.011), Vector2(0.002, 0.002)],
				_sinew.lerp(_plate, 0.32 if form == Form.WARD else 0.16), index + side * 0.6)
		append_loft(surface, [Vector3(side * 0.047, 1.49, -0.083), Vector3(side * 0.138, 1.566, -0.085),
			Vector3(side * 0.244, 1.543, -0.023)], [Vector2(0.012, 0.01), Vector2(0.023, 0.016), Vector2(0.004, 0.003)],
			_plate.lerp(_sinew, 0.44), side + 1.7)
		if form == Form.APEX:
			for branch in range(3):
				var base := Vector3(side * (0.158 - branch * 0.032), 1.41 + branch * 0.063, 0.092 + branch * 0.016)
				var reach := side * (0.155 + branch * 0.031)
				append_loft(surface, [base, base + Vector3(reach * 0.55, 0.113, 0.03),
					base + Vector3(reach, 0.195 + branch * 0.02, 0.108)],
					[Vector2(0.059, 0.032), Vector2(0.029, 0.022), Vector2(0.001, 0.002)],
					_hide.lerp(_plate, 0.22), branch + side * 0.1)


func _form_head(surface: SurfaceTool, _side: int) -> void:
	append_loft(surface, [
		Vector3(0.010, -0.174, -0.048), Vector3(-0.011, -0.106, -0.023),
		Vector3(-0.022, -0.028, 0.004), Vector3(-0.014, 0.055, 0.009),
		Vector3(0.002, 0.138, 0.031), Vector3(0.033, 0.198, 0.045)
	], [Vector2(0.008, 0.010), Vector2(0.074, 0.053), Vector2(0.092, 0.081),
		Vector2(0.106, 0.098), Vector2(0.078, 0.077), Vector2(0.01, 0.016)], _hide, 1.1)
	for side: int in [-1, 1]:
		if form == Form.APEX:
			var mask := _plate
			mask.a = 0.038
			append_loft(surface, [Vector3(side * 0.014, -0.133, -0.051), Vector3(side * 0.032, -0.061, -0.071),
				Vector3(side * 0.058, 0.050, -0.080), Vector3(side * 0.055, 0.137, -0.041),
				Vector3(side * 0.037, 0.19 + side * 0.018, 0.013)],
				[Vector2(0.006, 0.012), Vector2(0.039, 0.023), Vector2(0.049, 0.032), Vector2(0.041, 0.029), Vector2(0.006, 0.008)],
				mask, 2.0 - side)
			continue
		append_loft(surface, [Vector3(side * 0.013, 0.087, -0.089), Vector3(side * 0.057, 0.103, -0.082),
			Vector3(side * 0.093, 0.071, -0.045)], [Vector2(0.007, 0.009), Vector2(0.022, 0.015), Vector2(0.003, 0.006)], _plate, side + 2.9)
		append_loft(surface, [Vector3(side * 0.030, 0.048, -0.089), Vector3(side * 0.060, 0.055, -0.090), Vector3(side * 0.083, 0.049, -0.073)],
			[Vector2(0.004, 0.006), Vector2(0.023, 0.012), Vector2(0.002, 0.002)], _socket, side)
		append_loft(surface, [Vector3(side * 0.051, 0.057, -0.101), Vector3(side * 0.061, 0.054, -0.105), Vector3(side * 0.067, 0.055, -0.098)],
			[Vector2(0.002, 0.002), Vector2(0.006, 0.004), Vector2(0.002, 0.002)], _eye, side)
	append_loft(surface, [Vector3(-0.036, -0.093, -0.059), Vector3(-0.005, -0.081, -0.088), Vector3(0.030, -0.108, -0.064)],
		[Vector2(0.003, 0.004), Vector2(0.018, 0.010), Vector2(0.003, 0.004)], _socket, 0.9)
	if form != Form.APEX:
		append_loft(surface, [Vector3(-0.041, -0.123, -0.053), Vector3(-0.002, -0.139, -0.072), Vector3(0.031, -0.121, -0.058)],
			[Vector2(0.004, 0.003), Vector2(0.013, 0.013), Vector2(0.004, 0.003)], _plate.lerp(_sinew, 0.45), 3.9)


func _form_arm(surface: SurfaceTool, side: int) -> void:
	var long_arm := 0.10 if side < 0 else 0.0
	var extender := 0.16 if form == Form.APEX else long_arm
	var palm := Vector3(side * 0.181, -0.721 - extender, -0.154)
	append_loft(surface, [Vector3(side * -0.040, 0.039, 0.004), Vector3(side * 0.063, -0.081, 0.019),
		Vector3(side * 0.119, -0.22, -0.008), Vector3(side * 0.153, -0.361, -0.046),
		Vector3(side * 0.166, -0.49, -0.067), Vector3(side * 0.183, -0.638 - extender * 0.65, -0.116), palm],
		[Vector2(0.029, 0.034), Vector2(0.074, 0.074), Vector2(0.054, 0.045), Vector2(0.041, 0.039),
			Vector2(0.043, 0.038), Vector2(0.031, 0.032), Vector2(0.025, 0.021)], _hide, 2.7 + side)
	append_loft(surface, [Vector3(side * 0.096, -0.164, -0.028), Vector3(side * 0.141, -0.36, -0.079),
		Vector3(side * 0.164, -0.51, -0.101), palm + Vector3(-side * 0.013, -0.012, -0.012)],
		[Vector2(0.012, 0.01), Vector2(0.014, 0.012), Vector2(0.018, 0.011), Vector2(0.006, 0.005)], _sinew, side + 5.1)
	for finger in range(4):
		var from := palm + Vector3(side * (finger - 1.5) * 0.015, -0.019, 0.006)
		var length := 0.15 - absf(finger - 1.6) * 0.031
		append_loft(surface, [from, from + Vector3(side * 0.012, -length * 0.48, -0.034), from + Vector3(side * -0.003, -length, -0.062)],
			[Vector2(0.014, 0.012), Vector2(0.009, 0.009), Vector2(0.001, 0.002)],
			_sinew.lerp(_plate, 0.35), finger + side * 0.7)


func _form_leg(surface: SurfaceTool, side: int) -> void:
	append_loft(surface, [Vector3(0, 0.057, 0.005), Vector3(side * 0.043, -0.15, 0.004),
		Vector3(side * 0.051, -0.391, -0.141), Vector3(side * 0.067, -0.526, -0.103),
		Vector3(side * 0.097, -0.69, 0.052), Vector3(side * 0.100, -0.793, 0.071),
		Vector3(side * 0.103, -0.950, -0.039)],
		[Vector2(0.068, 0.070), Vector2(0.085, 0.084), Vector2(0.057, 0.051), Vector2(0.047, 0.050),
			Vector2(0.041, 0.043), Vector2(0.038, 0.037), Vector2(0.032, 0.024)], _hide, side + 0.4)
	append_loft(surface, [Vector3(side * 0.096, -0.924, 0.040), Vector3(side * 0.097, -0.947, -0.066),
		Vector3(side * 0.101, -0.949, -0.167), Vector3(side * 0.106, -0.955, -0.216)],
		[Vector2(0.010, 0.013), Vector2(0.064, 0.026), Vector2(0.046, 0.021), Vector2(0.005, 0.005)], _sinew, side + 2.2)
	for toe in range(3):
		var from := Vector3(side * 0.102 + (toe - 1) * 0.031, -0.953, -0.161)
		append_loft(surface, [from, from + Vector3(0.006, -0.003, -0.039), from + Vector3(0.007, -0.009, -0.079)],
			[Vector2(0.015, 0.012), Vector2(0.009, 0.011), Vector2(0.002, 0.001)], _plate.lerp(_sinew, 0.5), side + toe)


static func append_loft(surface: SurfaceTool, centers: Array[Vector3], radius: Array[Vector2], color: Color, seed: float) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var radial_x := Vector3.ZERO
	for ring in centers.size():
		var axis := (centers[mini(centers.size() - 1, ring + 1)] - centers[maxi(0, ring - 1)]).normalized()
		radial_x = radial_x.slide(axis).normalized()
		if radial_x.length_squared() < 0.5:
			radial_x = axis.cross(Vector3.RIGHT if absf(axis.z) > 0.85 else Vector3.FORWARD).normalized()
		var radial_y := radial_x.cross(axis)
		for point in RING_POINTS:
			var angle := TAU * point / RING_POINTS
			var ripple := 1.0 + 0.09 * sin(angle * 3.0 + ring * 1.6 + seed) + 0.07 * cos(angle * 5.0 - ring + seed)
			var x := cos(angle) * radius[ring].x
			var y := sin(angle) * radius[ring].y
			vertices.append(centers[ring] + (radial_x * x + radial_y * y) * ripple)
			normals.append((radial_x * cos(angle) + radial_y * sin(angle)).normalized())
	for ring in range(centers.size() - 1):
		for point in RING_POINTS:
			var a := ring * RING_POINTS + point
			var b := ring * RING_POINTS + (point + 1) % RING_POINTS
			var c := b + RING_POINTS
			var d := a + RING_POINTS
			for index in [a, b, c, a, c, d]:
				surface.set_normal(normals[index])
				surface.set_color(color)
				surface.add_vertex(vertices[index])
	_cap_ring(surface, vertices, 0, centers.front(), (centers[0] - centers[1]).normalized(), color, false)
	var last := centers.size() - 1
	_cap_ring(surface, vertices, last, centers.back(), (centers[last] - centers[last - 1]).normalized(), color, true)


static func _cap_ring(surface: SurfaceTool, vertices: PackedVector3Array, ring: int, center: Vector3,
	normal: Vector3, color: Color, reverse: bool) -> void:
	var first := ring * RING_POINTS
	for point in RING_POINTS:
		var a := vertices[first + point]
		var b := vertices[first + (point + 1) % RING_POINTS]
		for vertex in [center, b if reverse else a, a if reverse else b]:
			surface.set_normal(normal)
			surface.set_color(color)
			surface.add_vertex(vertex)
