extends RefCounted

const Creature := preload("res://assets/runtime/characters/CreatureRig.gd")
const SKIN_SHADER := preload("res://assets/runtime/characters/CreatureSkin.gdshader")

static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _material: ShaderMaterial


static func fit(head: Node3D, low: bool) -> Node3D:
	for child: Node in head.get_children():
		if child is MeshInstance3D:
			child.hide()
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SKIN_SHADER
	var key := "listener" if low else "sentry"
	if not _meshes.has(key):
		_sculpt(key, low)
	_mount(head, _meshes[key])
	var jaw := Node3D.new()
	jaw.position = Vector3(0.002, -0.076, -0.038)
	head.add_child(jaw)
	_mount(jaw, _meshes[key + "_jaw"])
	return jaw


static func _sculpt(key: String, low: bool) -> void:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hide := Color(0.126, 0.151, 0.129, 0.0) if low else Color(0.16, 0.139, 0.105, 0.0)
	var shell := Color(0.22, 0.208, 0.16, 0.0) if low else Color(0.275, 0.213, 0.146, 0.0)
	var hollow := Color(0.008, 0.007, 0.007, 0.0)
	var width := 1.17 if low else 1.0
	Creature.append_loft(shape, [
		Vector3(-0.025, -0.13, 0.029), Vector3(-0.004, -0.093, 0.009),
		Vector3(-0.002, -0.054, 0.006), Vector3(-0.005, -0.008, 0.013),
		Vector3(0.009, 0.046, 0.015), Vector3(0.018, 0.106, 0.024),
		Vector3(0.031, 0.153, 0.047), Vector3(0.043, 0.184, 0.053),
	], [
		Vector2(0.020, 0.026), Vector2(0.067 * width, 0.047), Vector2(0.090 * width, 0.072),
		Vector2(0.098 * width, 0.077), Vector2(0.108 * width, 0.082),
		Vector2(0.096 * width, 0.080), Vector2(0.071 * width, 0.071), Vector2(0.008, 0.011),
	], hide, 1.72)
	Creature.append_loft(shape, [Vector3(-0.020, -0.117, -0.070), Vector3(-0.011, -0.081, -0.100),
		Vector3(0.002, -0.052, -0.106), Vector3(0.014, -0.036, -0.079)],
		[Vector2(0.020, 0.006), Vector2(0.040, 0.027), Vector2(0.038, 0.023), Vector2(0.008, 0.003)], hollow, 4.9)
	for side: int in [-1, 1]:
		var bias := 0.008 if side > 0 else -0.008
		Creature.append_loft(shape, [
			Vector3(side * 0.024, 0.050 + bias, -0.086), Vector3(side * 0.051, 0.053 + bias, -0.079),
			Vector3(side * 0.078 * width, 0.069 + bias, -0.062), Vector3(side * 0.105 * width, 0.068, -0.026),
		], [Vector2(0.010, 0.008), Vector2(0.026, 0.016), Vector2(0.019, 0.013), Vector2(0.004, 0.004)], shell, side + 3.41)
		Creature.append_loft(shape, [
			Vector3(side * 0.023, 0.028 + bias, -0.082), Vector3(side * 0.051, 0.029 + bias, -0.082),
			Vector3(side * 0.074 * width, 0.038 + bias, -0.064),
		], [Vector2(0.008, 0.005), Vector2(0.015, 0.008), Vector2(0.004, 0.002)], hollow, side + 3.72)
		var glint := Color(0.38, 0.52, 0.39, 0.24) if low else Color(0.59, 0.50, 0.34, 0.34)
		if not low or side > 0:
			Creature.append_loft(shape, [
				Vector3(side * 0.040, 0.029 + bias, -0.089), Vector3(side * 0.051, 0.031 + bias, -0.091),
				Vector3(side * 0.059, 0.032 + bias, -0.082),
			], [Vector2(0.001, 0.0015), Vector2(0.0034, 0.0028), Vector2(0.001, 0.0015)], glint, side + 8.1)
		Creature.append_loft(shape, [
			Vector3(side * 0.093 * width, 0.031, -0.013), Vector3(side * 0.075 * width, -0.018, -0.062),
			Vector3(side * 0.055 * width, -0.057, -0.094), Vector3(side * 0.047, -0.087, -0.065),
		], [Vector2(0.010, 0.012), Vector2(0.015, 0.014), Vector2(0.016, 0.010), Vector2(0.002, 0.003)],
			shell.darkened(0.18 + absf(bias)), side + 5.84)
	for tooth: int in range(7):
		var x := (tooth - 3) * 0.011
		var depth := -0.126 + absf(x) * 0.54
		var start := Vector3(x - 0.005, -0.063 - 0.004 * sin(tooth * 1.45), depth)
		_tooth(shape, start, -1.0, tooth, shell.lightened(0.20))
	shape.index()
	_meshes[key] = shape.commit()

	var lower := SurfaceTool.new()
	lower.begin(Mesh.PRIMITIVE_TRIANGLES)
	Creature.append_loft(lower, [
		Vector3(-0.065 * width, 0.009, 0.022), Vector3(-0.057 * width, -0.038, -0.036),
		Vector3(-0.031 * width, -0.063, -0.061), Vector3(0.003, -0.073, -0.074),
		Vector3(0.034 * width, -0.061, -0.053), Vector3(0.057 * width, -0.024, -0.025),
		Vector3(0.068 * width, 0.012, 0.016),
	], [Vector2(0.010, 0.010), Vector2(0.023, 0.020), Vector2(0.024, 0.019),
		Vector2(0.025, 0.021), Vector2(0.024, 0.021), Vector2(0.019, 0.017), Vector2(0.006, 0.009)], hide, 3.65)
	for tooth: int in range(5):
		var x := (tooth - 2) * 0.013
		var start := Vector3(x, -0.055 + absf(x) * 0.5, -0.085 + absf(x) * 0.63)
		_tooth(lower, start, 1.0, tooth, shell.lightened(0.13))
	lower.index()
	_meshes[key + "_jaw"] = lower.commit()


static func _tooth(shape: SurfaceTool, point: Vector3, direction: float, index: int, color: Color) -> void:
	var length := (0.014 + 0.011 * absf(sin(index * 2.2))) * direction
	Creature.append_loft(shape, [point, point + Vector3(0.001, length * 0.49, -0.002),
		point + Vector3(sin(index) * 0.004, length, 0.001)],
		[Vector2(0.0048, 0.0038), Vector2(0.0035, 0.0032), Vector2(0.0008, 0.0012)], color, index + 1.31)


static func _mount(parent: Node3D, geometry: ArrayMesh) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = geometry
	piece.material_override = _material
	parent.add_child(piece)
