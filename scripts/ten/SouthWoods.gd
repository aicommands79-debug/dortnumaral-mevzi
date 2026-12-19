extends Node3D
## The southern forest is a second observation sector, beyond the fenced compound.

const World := preload("res://scripts/OutpostWorld.gd")
const Figure := preload("res://scripts/OutpostFigure.gd")
const MIST := preload("res://shaders/TenGroundMist.gdshader")
const TREES := [
	preload("res://assets/runtime/exterior/PineTree_2.obj"),
	preload("res://assets/runtime/exterior/PineTree_3.obj"),
	preload("res://assets/runtime/exterior/PineTree_5.obj"),
	preload("res://assets/runtime/exterior/CommonTree_Dead_4.obj"),
]
const GROUND := [
	preload("res://assets/runtime/exterior/Bush_2.obj"),
	preload("res://assets/runtime/exterior/Rock_Moss_6.obj"),
	preload("res://assets/runtime/exterior/TreeStump_Moss.obj"),
	preload("res://assets/runtime/exterior/Grass_2.obj"),
]
var _world: World
var _patrol: Array[Figure] = []
var _clues: Array[Node3D] = []
var _mist := ShaderMaterial.new()
var _rain: MultiMeshInstance3D
var _branches: Node3D
var _pulse: OmniLight3D


func build(yard: World, mounts: Array, aim: Array) -> void:
	_world = yard
	name = "Güney korusu"
	_world._solid(self, Vector3(0, -0.225, 108.5), Vector3(135, 0.19, 116), "earth")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4710
	# Leave the optical axes and the footpath to the cabin clear of trunks.
	var paths: Array[PackedVector2Array] = []
	for i in range(4, mounts.size()):
		var start: Vector3 = mounts[i]
		var end: Vector3 = aim[i]
		paths.append(PackedVector2Array([Vector2(start.x, start.z), Vector2(end.x, end.z)]))
	paths.append(PackedVector2Array([Vector2(0, 52), Vector2(0, 68)]))
	for row in 4:
		for column in 3:
			_woodlot(rng, Vector2(-66 + column * 44, 21 + row * 35), paths)
	# Complete the narrow gap between the old front tree line and the rear perimeter.
	_woodlot(rng, Vector2(-65, -13), [])
	_mist_banks(rng)
	_rain = _world._weather._build_rain()
	_rain.position.z = 64.6
	add_child(_rain)
	_landmarks(aim)
	_patrol_and_traces()


func _woodlot(rng: RandomNumberGenerator, corner: Vector2, paths: Array[PackedVector2Array]) -> void:
	var lot := _world._anchor(self, "Koru")
	var trees := [[], [], [], []]
	var ground := [[], [], [], []]
	for row in 10:
		for column in 12:
			var at := corner + Vector2(column * 3.66 + rng.randf_range(0.2, 3.4), row * 3.5 + rng.randf_range(0.2, 3.3))
			var clear := at.distance_squared_to(Vector2(0, 110)) > 27.0
			for path in paths:
				if at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, path[0], path[1])) < 10.5:
					clear = false
					break
			if clear:
				trees[rng.randi_range(0, 3)].append(Vector3(at.x, -0.18, at.y))
			for i in 2:
				var pos := at + Vector2(rng.randf_range(-1.8, 1.8), rng.randf_range(-1.8, 1.8))
				if absf(pos.x) < 2.0 and absf(pos.y - 64.6) < 2.35:
					continue
				ground[rng.randi_range(0, 3) if clear else 3].append(Vector3(pos.x, -0.157, pos.y))
	for i in TREES.size():
		_world._forest_instances(lot, TREES[i], trees[i], rng, Vector2(6.8, 13.8), Vector2(0.54, 0.9))
		_world._forest_instances(lot, GROUND[i], ground[i], rng,
			Vector2(0.11, 0.32) if i == 3 else Vector2(0.24, 1.27), Vector2(0.73, 1.4))
	for batch: MultiMeshInstance3D in lot.get_children():
		batch.visibility_range_end = 58.0


func _mist_banks(rng: RandomNumberGenerator) -> void:
	_mist.shader = MIST
	var card := QuadMesh.new()
	card.material = _mist
	var bank := MultiMesh.new()
	bank.transform_format = MultiMesh.TRANSFORM_3D
	bank.mesh = card
	bank.instance_count = 19 * 6
	for i in bank.instance_count:
		var x := (i % 6 - 2.5) * 13.2 + rng.randf_range(-3.6, 3.6)
		var z := -44.0 + floorf(i / 6.0) * 10.0 + rng.randf_range(-3.0, 3.0)
		var tall := rng.randf_range(1.65, 3.7)
		var orientation := Basis(Vector3.UP, rng.randf_range(-1.03, 1.03))
		orientation = orientation.scaled_local(Vector3(rng.randf_range(17, 25), tall, 1.0))
		bank.set_instance_transform(i, Transform3D(orientation, Vector3(x, tall * 0.43, z)))
	_world._draw_instances(self, "Vadi sisi", bank)


func weather(night: int) -> void:
	var mood := _world._weather.weather_for_night(night)
	_mist.set_shader_parameter("density", 0.33 if mood == "mist" else 0.21)
	_mist.set_shader_parameter("speed", 0.47 if mood == "rain" else 0.24)
	_rain.visible = mood == "rain"


func _landmarks(aim: Array) -> void:
	var gate := _world._anchor(self, "Güney geçidi", Vector3(0, -0.13, 53))
	gate.rotation.y = PI
	_world._box(gate, Vector3(0, 0.011, -3.6), Vector3(2.43, 0.017, 12.4), "road")
	for side in [-1, 1]:
		_world._box(gate, Vector3(1.85 * side, 1.755, 0), Vector3(0.22, 3.52, 0.22), "tree")
		for i in 2:
			_world._box(gate, Vector3(4.2 * side, 0.56 + i * 0.62, 0), Vector3(4.85, 0.13, 0.098), "sill").rotation.z = 0.072 * side
	_world._box(gate, Vector3(0, 3.15, 0), Vector3(4.66, 0.43, 0.17), "oxide")
	_world._text(gate, Vector3(0, 3.14, 0.091), "GÜNEY   •   GİRİŞ YASAK", Color("#e8d7a4"), 0.0086)
	_world._light(gate, Vector3(1.67, 2.94, 0.98), Color("#deb370"), 4.4, 7.2)
	_world._light(gate, Vector3(0, 2.45, -6.5), Color("#87b6d4"), 5.2, 8.7)
	var snag := _world._anchor(self, "Kararmış çam", aim[5] + Vector3(-1.6, -1.35, -0.3))
	var fork := Vector3(0.28, 3.77, 0.2)
	_world._forest_limb(snag, Vector3.ZERO, fork, 0.29)
	for side in [-1, 1]:
		_world._forest_limb(snag, fork, fork + Vector3(side * 1.47, 2.45, -0.22), 0.113)
		for i in 3:
			var root := Vector3(0.0, 0.3, 0.0)
			_world._forest_limb(snag, root, Vector3(1.16 * side, -0.093, 0.84 * (i - 1)), 0.105)
	for i in 5:
		_world._box(snag, Vector3(0.092, 1.09 + i * 0.114, -0.19), Vector3(0.33, 0.064, 0.073), "ivory").rotation.z = -0.12
	_world._light(snag, Vector3(2.56, 2.04, 3.55), Color("#85c2bc"), 6.3, 9.5)
	var path := _world._anchor(self, "Servis yolu", Vector3(16.5, -0.13, 68))
	path.rotation.y = -2.12
	for side in [-1, 1]:
		_world._box(path, Vector3(0.76 * side, 0.012, 0), Vector3(0.58, 0.02, 21.0), "road")
		for i in 6:
			var post := _world._anchor(path, "Baba", Vector3(1.68 * side, 0, 6.6 - i * 3.6))
			_world._cyl(post, Vector3.UP * 0.4, 0.074, 0.8, "oxide")
			_world._cyl(post, Vector3.UP * 0.71, 0.078, 0.073, "mark")
	_world._box(path, Vector3(1.65, 1.41, -1.22), Vector3(0.12, 2.82, 0.12), "steel")
	_world._box(path, Vector3(1.65, 2.37, -1.22), Vector3(1.4, 0.38, 0.15), "patina")
	_world._text(path, Vector3(1.65, 2.37, -1.14), "POMPA   120 m", Color("#e2dbc8"), 0.0051)
	_world._light(path, Vector3(1.97, 2.45, 0.58), Color("#cc734d"), 5.3, 8.6)
	var crown := _world._anchor(self, "Yuva", aim[7])
	_world._forest_limb(crown, Vector3(-1.7, -6.45, 0), Vector3(-1.07, 5.21, 0), 0.37)
	for i in 5:
		var stem := Vector3(-1.4, 0.44 + i * 0.89, 0)
		var tip := stem + Vector3(2.34 * cos(i * 2.41), 1.9, 2.28 * sin(i * 2.41))
		_world._forest_limb(crown, stem, tip, 0.084)
		_world._forest_limb(crown, (stem + tip) * 0.5, tip + Vector3(0.89, -1.0, 0.16), 0.04)
	_branches = _world._anchor(crown, "Dallar", Vector3(-1.33, -0.94, 0))
	for i in 13:
		var tip := Vector3(1.58 + 1.43 * sin(i * 0.17), 0.18 * cos(i * 5.1), 1.44 * sin(i * 2.62))
		_world._forest_limb(_branches, Vector3.ZERO, tip, 0.048 + 0.03 * sin(i))
		_world._forest_limb(_branches, tip, tip + Vector3(0.43, 0.28 + 0.34 * cos(i), 0.32), 0.021)
	_world._light(crown, Vector3(2.4, -1.4, -2.53), Color("#a1b9da"), 3.7, 8.6)
	_pump()
	_shrine()


func _pump() -> void:
	var pump := _world._anchor(self, "Yıkık pompa istasyonu", Vector3(13.1, -0.13, 96.31))
	pump.rotation.y = PI - 0.16
	_world._box(pump, Vector3(0, 1.82, -0.11), Vector3(6.45, 3.77, 0.24), "wall_out")
	_world._box(pump, Vector3(0, 1.23, 0.02), Vector3(1.63, 2.51, 0.053), "void")
	_world._box(pump, Vector3(0.295, 1.22, 0.24), Vector3(1.07, 2.52, 0.097), "oxide").rotation.y = 0.48
	_world._box(pump, Vector3(-0.56, 3.62, 0.67), Vector3(6.21, 0.16, 2.51), "roof").rotation.z = 0.073
	for side in [-1, 1]:
		_world._box(pump, Vector3(1.95 * side, 1.69, 0.02), Vector3(1.57, 1.3, 0.11), "glass_dark")
		for i in 5:
			_world._box(pump, Vector3(1.95 * side - 0.72 + i * 0.36, 1.69, 0.107), Vector3(0.039, 1.38, 0.034), "oxide")
	for i in 2:
		_world._cyl(pump, Vector3(-2.87 + i * 0.31, 1.3, 0.63), 0.145, 2.66, "oxide")
		_world._cyl(pump, Vector3(-2.87 + i * 0.31, 0.99, 0.63), 0.18, 0.1, "steel")
	_world._box(pump, Vector3(0, 2.86, 0.041), Vector3(2.35, 0.38, 0.063), "patina")
	_world._text(pump, Vector3(0, 2.86, 0.079), "POMPA   •   09", Color("#e7dbbb"), 0.0073)
	_world._cyl(pump, Vector3(1.05, 2.82, 0.28), 0.089, 0.21, "red")
	_pulse = _world._light(pump, Vector3(1.06, 2.8, 0.59), Color("#f7523b"), 3.6, 5.5)
	_world._light(pump, Vector3(-2, 2.83, 4.2), Color("#a2b4c4"), 3.2, 7)


func _shrine() -> void:
	var ring := _world._anchor(self, "Taş çember", Vector3(0, -0.13, 110))
	for i in 13:
		var angle := i * 0.36 - 2.15
		var stone := _world._anchor(ring, "Dikili taş", Vector3(3.62 * sin(angle), 0, 3.62 * cos(angle)))
		stone.rotation.y = angle + PI
		stone.rotation.z = 0.18 * sin(9 * angle)
		var h := 1.71 + 0.4 * cos(7 * angle)
		_world._box(stone, Vector3.UP * (h * 0.46), Vector3(0.38, h, 0.41), "concrete")
		for side in [-1, 1]:
			_world._box(stone, Vector3(0, h * 0.76, 0.211), Vector3(0.076, 0.26, 0.014), "oxide").rotation.z = 0.58 * side
	_world._light(ring, Vector3(-0.72, 1.07, 1.88), Color("#aec9a6"), 3.34, 7.8)
	_world._light(ring, Vector3(0.85, 3.8, -3.92), Color("#6488ac"), 3.6, 9)


func _patrol_and_traces() -> void:
	for i in 2:
		var guard := Figure.new()
		add_child(guard)
		guard.name = "Çevre devriyesi"
		guard.build(true)
		_patrol.append(guard)
		_world._light(guard, Vector3(0, 1.14, 0.28), Color("#f4d898"), 0.36, 1.5)
	for i in 2:
		var mark := _world._anchor(self, "Çamurlu izler")
		_clues.append(mark)
		mark.visible = false
		for j in 6:
			var pos := Vector3((j % 2 - 0.5) * 0.28, 0, 0.36 * j)
			if i == 0:
				pos += Vector3(0.06, -0.071, -3.11)
			else:
				pos += Vector3(-0.37, -0.1, 61.6)
			_world._box(mark, pos, Vector3(0.13, 0.006, 0.23), "void").rotation.y = sin(j * 7) * 0.32
			for toe in 3:
				_world._cyl(mark, pos + Vector3((toe - 1) * 0.045, 0, 0.163), 0.023, 0.007, "void")


func breach(progress: float) -> void:
	_clues[0].visible = progress >= 0.12
	_clues[1].visible = progress >= 0.57


func animate(t: float) -> void:
	_branches.rotation.z = 0.026 * sin(t * 1.12) + 0.018 * cos(t * 3.17)
	_pulse.light_energy = 2.64 + 1.32 * sin(t * 3.57)
	for i in _patrol.size():
		var guard := _patrol[i]
		var phase := t * (0.27 + 0.053 * i) + 1.25 * i
		var stride := sin(phase)
		guard.position = Vector3(3.72 * stride, -0.083, -2.21) if i == 0 else Vector3(-5.06 + 2.78 * stride, -0.082, 13.42)
		guard.rotation.y = atan2(cos(phase) * 7.0, -stride)
		guard.sway(t, 1.0)
