extends Node3D

const SURFACE_SHADER := preload("res://scripts/escape/BarracksSurface.gdshader")
const ASSET_PATH: String = "res://assets/runtime/barracks/"
const CANVAS_ALBEDO := preload("res://assets/runtime/materials/hessian_230_albedo.jpg")
const CANVAS_NORMAL := preload("res://assets/runtime/materials/hessian_230_normal.jpg")
const CANVAS_ROUGHNESS := preload("res://assets/runtime/materials/hessian_230_roughness.jpg")
const CELL: float = 1.62
const SPAWN := Vector2i(2, 14)
const MAP: Array[String] = [
	"#####################",
	"#.....#.....#.......#",
	"#.....#.....#.......#",
	"#.....#.....#.......#",
	"###.#####.#####.#####",
	"#...................#",
	"#...................#",
	"##..###.##..##.##..##",
	"##..#....#..#...#..##",
	"##..##.###..##.##..##",
	"#...................#",
	"#...................#",
	"##.#######.######.###",
	"#.....##.....##.....#",
	"#.....##.....##.....#",
	"#.....##.....##.....#",
	"#####################",
]

var navigation := AStarGrid2D.new()
var lockers: Array[Node3D] = []
var alarm_lights: Array[OmniLight3D] = []
var _fixtures: Array[Light3D] = []
var _fixture_power: Array[float] = []
var _bulbs: Array[StandardMaterial3D] = []
var _curtain_folds: Array[Node3D] = []
var _rescue_lights: Array[SpotLight3D] = []
var _rescue_members: Array[Node3D] = []
var _rescue_entries: Array[Vector3] = []
var _rescue_directions: Array[float] = []
var _metal: StandardMaterial3D
var _black: StandardMaterial3D
var _locker_metal: ShaderMaterial
var _door_metal: ShaderMaterial
var _skirting: StandardMaterial3D
var _canvas: StandardMaterial3D
var _mattress: StandardMaterial3D
var _wood: ShaderMaterial
var _frosted_glass: StandardMaterial3D
var _red_glass: StandardMaterial3D
var _green_glass: StandardMaterial3D
var _enamel: StandardMaterial3D
var _brass: StandardMaterial3D
var _paper: StandardMaterial3D
var _hard_rubber: StandardMaterial3D


func _ready() -> void:
	_metal = _material(Color("#333f44"), 0.5, 0.54)
	_black = _material(Color("#1e2322"), 0.14, 0.72)
	_locker_metal = _surface("metal", 2, Color("#7a8f81"), Vector2(0.92, 1.49), 0.69, 0.74)
	_door_metal = _surface("metal", 2, Color("#67706a"), Vector2(1.57, 1.83), 0.50, 0.91)
	_skirting = _material(Color("#36403a"), 0.20, 0.50)
	_canvas = _fabric(Color("#a2ad85"), CANVAS_ALBEDO)
	_mattress = _fabric(Color("#b9b39b"))
	_wood = _surface("wood", 3, Color("#d9c1a0"), Vector2(1.16, 0.72), 0.48, 0.93)
	_frosted_glass = _emissive_material(Color("#ccd1b8"), 2.0)
	_red_glass = _emissive_material(Color("#eb441c"), 2.25)
	_green_glass = _emissive_material(Color("#a1cba1"), 1.45)
	_enamel = _material(Color("#847a55"), 0.25, 0.52)
	_brass = _material(Color("#a78d59"), 0.56, 0.52)
	_paper = _material(Color("#c5bda2"), 0.0, 0.97)
	_hard_rubber = _material(Color("#34382d"), 0.02, 0.91)
	_build_structure()
	_build_furniture()
	_build_fixtures()
	_build_fittings()
	_build_room_details()


func world_cell(cell: Vector2i) -> Vector3:
	return to_global(_local_cell(cell))


func route(origin: Vector3, destination: Vector3) -> PackedVector3Array:
	var start := _closest_walkable(origin)
	var finish := _closest_walkable(destination)
	var points := PackedVector3Array()
	if start == finish:
		points.append(world_cell(finish))
		return points
	# Stay on the start cell's centerline before taking a corner.
	for point: Vector2i in navigation.get_id_path(start, finish):
		points.append(world_cell(point))
	return points


func locker_front(locker: Node3D) -> Vector3:
	return locker.to_global(Vector3(0.0, 1.22, -0.47))


func locker_approach(locker: Node3D) -> Vector3:
	return locker.to_global(Vector3(0.0, 0.0, -CELL))


func set_locker_open(locker: Node3D, angle: float) -> void:
	var left := locker.get_node(^"LeftLeaf") as Node3D
	var right := locker.get_node(^"RightLeaf") as Node3D
	left.rotation.y = angle
	right.rotation.y = -angle * 0.87


func animate_fixtures(elapsed: float, from: Vector3, strength: float, reduced: bool) -> void:
	var flicker := 0.5 + 0.5 * sin(elapsed * 5.2)
	for i: int in _fixtures.size():
		var fixture := _fixtures[i]
		var proximity := 0.0
		if strength > 0.01:
			var distance := Vector2(fixture.global_position.x - from.x, fixture.global_position.z - from.z).length()
			proximity = 1.0 - smoothstep(0.9, 5.3, distance)
		var loss := proximity * strength * (0.22 if reduced else (0.43 + 0.21 * flicker))
		var energy := _fixture_power[i] * (1.0 - loss)
		if absf(fixture.light_energy - energy) > 0.014:
			fixture.light_energy = energy
			if i % 2 == 0:
				_bulbs[i / 2].emission_energy_multiplier = maxf(0.12, 2.0 * (1.0 - loss * 1.21))
	for i: int in alarm_lights.size():
		alarm_lights[i].light_energy = 0.87 if reduced else 0.73 + 0.36 * sin(elapsed * 2.2 + float(i) * 0.8)
	for i: int in _curtain_folds.size():
		var curtain := _curtain_folds[i]
		var proximity := 1.0 - smoothstep(1.3, 5.2, curtain.global_position.distance_to(from))
		var gust := strength * proximity * (0.13 if reduced else 0.24)
		curtain.rotation.x = sin(elapsed * 2.1 - float(i) * 0.32) * (0.014 + gust)


func show_reinforcements() -> void:
	for alarm: OmniLight3D in alarm_lights:
		alarm.light_energy = 0.13
	var uniform := _material(Color("#3a4839"), 0.02, 0.95)
	var skin := _material(Color("#8b7662"), 0.0, 0.87)
	for checkpoint: Vector2i in [Vector2i(3, 11), Vector2i(17, 11), Vector2i(3, 5), Vector2i(17, 5)]:
		var center := _local_cell(checkpoint)
		var forward := 1.0 if checkpoint.x < 10 else -1.0
		_omni(center + Vector3(0.0, 2.13, 0.0), Color("#e1ebce"), 2.0, 7.0)
		var searchlight := SpotLight3D.new()
		searchlight.position = center + Vector3(0.0, 1.50, -0.35)
		searchlight.rotation.y = -PI * 0.5 * forward
		searchlight.spot_range = 15.0
		searchlight.spot_angle = 23.0
		searchlight.light_color = Color("#d9e8d5")
		searchlight.light_volumetric_fog_energy = 1.3
		searchlight.light_energy = 0.0
		add_child(searchlight)
		_rescue_lights.append(searchlight)
		for offset: float in [-0.39, 0.39]:
			var member := center + Vector3(offset, 0.0, offset * 0.63)
			var standing := offset < 0.0
			var pose := "Male_Standing_Hips" if standing else "Male_Walking"
			var proportions := Vector3(0.87, 1.76, 0.35) if standing else Vector3(0.55, 1.81, 0.65)
			var soldier := _prop(pose, self, member, proportions, PI * 0.5 * forward, {
				"Pants": _canvas, "Shirt": uniform, "Shoes": _black, "Skin": skin,
			})
			_cylinder(Vector3(-0.005, proportions.y - 0.014, 0.0), 0.118, 0.082, uniform, soldier)
			var hand_light := _emissive_material(Color("#cbd3b5"), 2.8)
			_box(soldier, Vector3(0.20, 1.15, 0.17), Vector3(0.047, 0.054, 0.096), hand_light)
			_rescue_members.append(soldier)
			_rescue_entries.append(member)
			_rescue_directions.append(forward)


func animate_reinforcements(seconds: float, reduced: bool) -> void:
	for i: int in _rescue_lights.size():
		var lamp := _rescue_lights[i]
		var power := smoothstep(0.12, 0.58, seconds)
		lamp.light_energy = (2.4 if reduced else 4.1) * power
		lamp.rotation.x = lerpf(0.27, -0.13, smoothstep(0.13, 1.22, seconds))
	for i: int in _rescue_members.size():
		var member := _rescue_members[i]
		var start := _rescue_entries[i]
		var moving := i % 2 != 0
		var t := smoothstep(0.14, 1.19 if moving else 0.79, seconds)
		var travel := (1.27 if moving else 0.23) * _rescue_directions[i] * t
		var bob := sin(t * TAU * 3.0) * 0.022 if moving and not reduced else 0.0
		member.position = start + Vector3(travel, bob, 0.0)
		member.rotation.y = PI * 0.5 * _rescue_directions[i] + (0.22 * smoothstep(0.7, 1.6, seconds) if not moving else 0.0)


func _local_cell(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x) * CELL, 0.0, float(cell.y) * CELL)


func _closest_walkable(point: Vector3) -> Vector2i:
	var local_point := to_local(point)
	var nearest := Vector2i(roundi(local_point.x / CELL), roundi(local_point.z / CELL))
	if navigation.is_in_boundsv(nearest) and not navigation.is_point_solid(nearest):
		return nearest
	var best := SPAWN
	var distance := INF
	for z: int in range(nearest.y - 2, nearest.y + 3):
		for x: int in range(nearest.x - 2, nearest.x + 3):
			var cell := Vector2i(x, z)
			if navigation.is_in_boundsv(cell) and not navigation.is_point_solid(cell):
				var candidate := (_local_cell(cell) - local_point).length_squared()
				if candidate < distance:
					distance = candidate
					best = cell
	return best


func _build_structure() -> void:
	navigation.region = Rect2i(0, 0, MAP[0].length(), MAP.size())
	navigation.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	navigation.update()
	var midpoint := Vector3(float(MAP[0].length() - 1) * CELL * 0.5, 0.0, float(MAP.size() - 1) * CELL * 0.5)
	var footprint := Vector3(float(MAP[0].length()) * CELL, 0.30, float(MAP.size()) * CELL)
	var wall := _surface("wall", 0, Color("#c2bfa6"), Vector2(1.84, 1.84), 0.85, 1.0)
	wall.set_shader_parameter("lower_tint", Color("#6d8274"))
	var floor_material := _surface("tile", 1, Color("#ecebd9"), Vector2(1.83, 1.83), 0.73, 1.0)
	var ceiling := _surface("wall", 0, Color("#8d8b73"), Vector2(2.08, 2.08), 0.45, 1.0)
	ceiling.set_shader_parameter("lower_tint", Color("#8d8b73"))
	_box(self, midpoint + Vector3.DOWN * 0.15, footprint, floor_material, true)
	_box(self, midpoint + Vector3.UP * 2.86, footprint, ceiling, false)
	for z: int in MAP.size():
		var run_start := -1
		for x: int in range(MAP[z].length() + 1):
			if x < MAP[z].length() and MAP[z][x] == "#":
				navigation.set_point_solid(Vector2i(x, z))
				if run_start == -1:
					run_start = x
			elif run_start != -1:
				var width := float(x - run_start) * CELL
				var center := Vector3((float(run_start + x - 1) * 0.5) * CELL, 1.37, float(z) * CELL)
				_box(self, center, Vector3(width, 2.74, CELL), wall, true)
				run_start = -1
	_add_skirting()


func _add_skirting() -> void:
	var trims: Array[Transform3D] = []
	for z: int in range(1, MAP.size() - 1):
		for x: int in range(1, MAP[z].length() - 1):
			if MAP[z][x] != ".":
				continue
			var position_on_grid := _local_cell(Vector2i(x, z))
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if MAP[z + side.y][x + side.x] != "#":
					continue
				var offset := Vector3(side.x, 0, side.y) * (CELL * 0.5 - 0.012)
				var dimensions := Vector3(CELL, 0.12, 0.042) if side.x == 0 else Vector3(0.042, 0.12, CELL)
				trims.append(Transform3D(Basis.from_scale(dimensions), position_on_grid + offset + Vector3.UP * 0.06))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = BoxMesh.new()
	batch.instance_count = trims.size()
	for i: int in trims.size():
		batch.set_instance_transform(i, trims[i])
	var molding := MultiMeshInstance3D.new()
	molding.name = "RubberWallBase"
	molding.multimesh = batch
	molding.material_override = _skirting
	add_child(molding)


func _build_furniture() -> void:
	_make_locker(Vector2i(5, 2), PI * 0.5, "12")
	_make_locker(Vector2i(11, 2), PI * 0.5, "18")
	_make_locker(Vector2i(19, 2), PI * 0.5, "21")
	_make_locker(Vector2i(8, 8), PI * 0.5, "SAN")
	_make_locker(Vector2i(13, 8), -PI * 0.5, "MAL")
	_make_locker(Vector2i(4, 14), PI * 0.5, "17")
	_make_locker(Vector2i(12, 14), PI * 0.5, "08")
	_make_locker(Vector2i(19, 14), PI * 0.5, "15")
	for cell: Vector2i in [Vector2i(1, 2), Vector2i(7, 2), Vector2i(13, 2), Vector2i(1, 14), Vector2i(8, 14), Vector2i(15, 14)]:
		_make_bunk(cell)
	_make_table(Vector2i(5, 8), Vector3(0.02, 0.0, 0.0), true)
	_make_table(Vector2i(17, 1), Vector3.ZERO, false)
	_make_rack(Vector2i(15, 8))
	_make_rack(Vector2i(18, 2))
	_make_rack(Vector2i(11, 15))
	_make_rack(Vector2i(5, 15))
	_make_crates(Vector2i(19, 6), 0.20)
	_make_crates(Vector2i(1, 10), -0.12)
	var clothes := _local_cell(Vector2i(5, 13))
	_prop("Closet2", self, clothes, Vector3(0.56, 1.82, 0.85), PI * 0.5, {
		"DarkWood.001": _wood, "Wood.003": _door_metal,
	})
	navigation.set_point_solid(Vector2i(5, 13))
	_collider(self, clothes + Vector3.UP * 0.9, Vector3(0.87, 1.8, 0.56))
	_prop("ChairHandle", self, _local_cell(Vector2i(17, 1)) + Vector3(0.96, 0.0, 0.19),
		Vector3(0.56, 0.90, 0.58), -0.46, {"DarkWood.010": _canvas, "Wood.012": _wood})
	for placement: Vector2i in [Vector2i(5, 14), Vector2i(11, 1), Vector2i(19, 11)]:
		if MAP[placement.y][placement.x] == ".":
			_prop("Trashcan", self, _local_cell(placement) + Vector3(0.5, 0.0, 0.49),
				Vector3(0.31, 0.56, 0.40), 0.12, {"Black": _black, "DarkGreen": _locker_metal})


func _make_locker(cell: Vector2i, yaw: float, number: String) -> void:
	navigation.set_point_solid(cell)
	var unit := Node3D.new()
	unit.name = "Dolap_" + number
	unit.set_meta("number", number)
	unit.position = _local_cell(cell)
	unit.rotation.y = yaw
	add_child(unit)
	lockers.append(unit)
	_collider(unit, Vector3(0.0, 0.96, 0.016), Vector3(1.02, 1.92, 0.78))
	_box(unit, Vector3(0.0, 0.98, 0.407), Vector3(1.02, 1.96, 0.04), _locker_metal)
	_box(unit, Vector3(0.0, 1.94, 0.0), Vector3(1.02, 0.045, 0.84), _locker_metal)
	_box(unit, Vector3(0.0, 0.05, 0.0), Vector3(1.02, 0.10, 0.84), _black)
	_box(unit, Vector3(0.0, 1.883, -0.425), Vector3(1.04, 0.037, 0.04), _door_metal)
	_box(unit, Vector3(0.0, 0.115, -0.425), Vector3(1.04, 0.039, 0.04), _door_metal)
	for side: float in [-1.0, 1.0]:
		_box(unit, Vector3(side * 0.50, 0.98, 0.0), Vector3(0.04, 1.94, 0.84), _locker_metal)
		var door := Node3D.new()
		door.name = "LeftLeaf" if side < 0.0 else "RightLeaf"
		door.position = Vector3(side * 0.50, 0.0, -0.40)
		unit.add_child(door)
		_box(door, Vector3(-side * 0.218, 1.01, 0.0), Vector3(0.44, 1.84, 0.044), _locker_metal)
		_box(door, Vector3(-side * 0.375, 1.02, -0.039), Vector3(0.064, 0.21, 0.030), _door_metal)
		_box(door, Vector3(-side * 0.374, 1.06, -0.061), Vector3(0.023, 0.09, 0.035), _brass)
		_box(door, Vector3(-side * 0.371, 0.961, -0.063), Vector3(0.020, 0.019, 0.020), _black)
		for bank: float in [0.31, 1.67]:
			for vent: int in range(4):
				var y := bank + float(vent) * 0.029
				_box(door, Vector3(-side * 0.22, y, -0.024), Vector3(0.27, 0.014, 0.014), _black)
				_box(door, Vector3(-side * 0.22, y + 0.007, -0.031), Vector3(0.29, 0.010, 0.019), _door_metal)
		if side < 0.0:
			_box(door, Vector3(0.21, 1.50, -0.027), Vector3(0.215, 0.115, 0.020), _brass)
			_box(door, Vector3(0.21, 1.50, -0.041), Vector3(0.169, 0.075, 0.014), _paper)
			_label(door, number, Vector3(0.21, 1.50, -0.051), PI, 0.0030, Color("#403925"))
	if number == "17":
		unit.set_meta("archive", true)
		_archive_door(unit.get_node(^"LeftLeaf") as Node3D)


func _archive_door(door: Node3D) -> void:
	# Both sides travel with the leaf. Keep the peephole clear during inspection.
	var tape := _material(Color("#96855b"), 0.0, 0.82)
	var card := _emissive_material(Color("#c8b997"), 0.23)
	var holder := Node3D.new()
	holder.name = "Sicil"
	holder.position = Vector3(0.21, 1.38, -0.027)
	holder.rotation.z = -0.037
	door.add_child(holder)
	_box(holder, Vector3.ZERO, Vector3(0.343, 0.084, 0.007), card)
	_label(holder, "MAHİR KAYA", Vector3(0.0, 0.0, -0.005), PI, 0.00173, Color("#482c1f"))
	for edge: float in [-0.155, 0.155]:
		_box(holder, Vector3(edge, -0.003, -0.005), Vector3(0.024, 0.100, 0.002), tape)
	_box(holder, Vector3(-0.054, -0.027, -0.005), Vector3(0.189, 0.003, 0.002), tape)
	_box(holder, Vector3(0.102, 0.031, -0.005), Vector3(0.036, 0.004, 0.002), tape)
	var nameplate := Node3D.new()
	nameplate.name = "İç kapak"
	nameplate.position = Vector3(0.275, 1.532, 0.026)
	nameplate.rotation.z = 0.048
	door.add_child(nameplate)
	_box(nameplate, Vector3.ZERO, Vector3(0.242, 0.072, 0.006), card)
	_label(nameplate, "17   /   Mahir Kaya", Vector3(0, 0, 0.004), 0.0, 0.00104, Color("#362919"))
	for edge: float in [-0.11, 0.11]:
		_box(nameplate, Vector3(edge, 0.004, 0.005), Vector3(0.016, 0.081, 0.002), tape)
	# Seventeen cuts, in groups of five, batched into one draw.
	var marks := MultiMesh.new()
	marks.transform_format = MultiMesh.TRANSFORM_3D
	marks.mesh = BoxMesh.new()
	marks.instance_count = 17
	for index in marks.instance_count:
		var crossed := index % 5 == 4
		var offset := 0.217 + floorf(index / 5.0) * 0.051
		var x := offset + (0.014 if crossed else (index % 5) * 0.009)
		var y := 1.453 + 0.002 * sin(index * 4.7)
		var tilt := -1.03 if crossed else -0.16 + 0.06 * sin(index * 2.3)
		var height := 0.055 if crossed else (0.032 + 0.006 * sin(index * 2.2))
		var axis := Basis(Vector3.BACK, tilt) * Basis.from_scale(Vector3(0.0023, height, 0.001))
		marks.set_instance_transform(index, Transform3D(axis, Vector3(x, y, 0.023)))
	var tally := MultiMeshInstance3D.new()
	tally.name = "Çentikler"
	tally.multimesh = marks
	tally.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tally.material_override = _emissive_material(Color("#b9b198"), 0.32)
	door.add_child(tally)


func _make_bunk(cell: Vector2i) -> void:
	navigation.set_point_solid(cell)
	var center := _local_cell(cell)
	_collider(self, center + Vector3(0.0, 0.82, 0.0), Vector3(0.91, 1.65, 1.91))
	for x: float in [-0.43, 0.43]:
		for z: float in [-0.94, 0.94]:
			_box(self, center + Vector3(x, 0.82, z), Vector3(0.04, 1.64, 0.04), _metal)
	for level: float in [0.46, 1.40]:
		_prop("Bed", self, center + Vector3(0.0, level - 0.145, 0.0), Vector3(1.89, 0.36, 0.86), PI * 0.5, {
			"DarkBrown": _door_metal, "Sheets": _canvas, "White": _mattress, "Wood": _metal,
		})
		for z: float in [-0.93, 0.93]:
			_box(self, center + Vector3(0.0, level + 0.17, z), Vector3(0.89, 0.035, 0.045), _metal)
	_prop("Backpack", self, center + Vector3(0.08, 0.67, 0.37), Vector3(0.28, 0.24, 0.13), PI * 0.76, {
		"Brown": _hard_rubber, "Gold": _brass, "Green": _canvas, "LightGreen": _enamel,
	})


func _make_table(cell: Vector2i, offset: Vector3, medical: bool) -> void:
	navigation.set_point_solid(cell)
	var center := _local_cell(cell) + offset
	_collider(self, center + Vector3.UP * 0.44, Vector3(0.85, 0.89, 1.12))
	_prop("Table", self, center, Vector3(0.86, 0.89, 1.12), 0.0, {
		"DarkWood.012": _door_metal, "Wood.014": _locker_metal if medical else _wood,
	})
	if medical:
		_prop("FirstAidKit_Hard", self, center + Vector3(-0.10, 0.891, -0.19), Vector3(0.43, 0.23, 0.15), -0.26, {
			"Grey": _metal, "LightGrey": _mattress, "Red": _material(Color("#8b463a"), 0.0, 0.75), "White": _paper,
		})
		_prop("Bandages", self, center + Vector3(0.21, 0.89, 0.27), Vector3(0.127, 0.148, 0.141), 0.7, {
			"Red": _brass, "White": _paper,
		})
	else:
		for i: int in 3:
			_box(self, center + Vector3(0.11, 0.90 + float(i) * 0.022, 0.15), Vector3(0.32, 0.021, 0.41), _mattress)
		_prop("Radio", self, center + Vector3(-0.16, 0.89, -0.26), Vector3(0.23, 0.29, 0.09), -0.22, {
			"Black": _black, "DarkGrey": _door_metal, "LightGrey": _metal, "Red": _red_glass,
		})
		_prop("Torch", self, center + Vector3(0.28, 0.89, -0.31), Vector3(0.10, 0.28, 0.10), 0.80, {
			"Black": _hard_rubber, "DarkYellow": _brass, "LightBlue": _mattress, "Yellow": _enamel,
		})


func _make_rack(cell: Vector2i) -> void:
	navigation.set_point_solid(cell)
	var center := _local_cell(cell)
	_collider(self, center + Vector3.UP * 0.9, Vector3(0.76, 1.80, 0.84))
	_prop("BookCase", self, center, Vector3(0.84, 1.77, 0.77), PI * 0.5, {
		"DarkWood.002": _door_metal, "Wood.004": _locker_metal,
	})
	for level: float in [0.44, 0.87, 1.37]:
		_box(self, center + Vector3(0.06, level, -0.20), Vector3(0.47, 0.26, 0.29), _wood)
		_box(self, center + Vector3(0.06, level + 0.06, -0.352), Vector3(0.09, 0.025, 0.018), _black)


func _make_crates(cell: Vector2i, yaw: float) -> void:
	navigation.set_point_solid(cell)
	var crate_stack := Node3D.new()
	crate_stack.position = _local_cell(cell)
	crate_stack.rotation.y = yaw
	add_child(crate_stack)
	_box(crate_stack, Vector3.UP * 0.28, Vector3(0.86, 0.56, 0.71), _wood, true)
	_box(crate_stack, Vector3(0.12, 0.73, 0.03), Vector3(0.54, 0.34, 0.51), _canvas, true)
	for x: float in [-0.28, 0.28]:
		_box(crate_stack, Vector3(x, 0.28, -0.357), Vector3(0.055, 0.53, 0.024), _metal)
	_prop("GasCan", crate_stack, Vector3(-0.30, 0.57, 0.08), Vector3(0.24, 0.36, 0.087), 0.51, {
		"Black": _black, "DarkRed": _door_metal, "Red": _enamel,
	})


func _build_fixtures() -> void:
	for cell: Vector2i in [
		Vector2i(2, 5), Vector2i(7, 6), Vector2i(12, 5), Vector2i(17, 6),
		Vector2i(2, 11), Vector2i(8, 10), Vector2i(13, 11), Vector2i(18, 10),
		Vector2i(3, 2), Vector2i(9, 2), Vector2i(16, 2), Vector2i(7, 8),
		Vector2i(14, 8), Vector2i(2, 14), Vector2i(10, 14), Vector2i(17, 14),
	]:
		var pos := _local_cell(cell)
		_box(self, pos + Vector3.UP * 2.67, Vector3(1.15, 0.10, 0.28), _metal)
		var glass := _frosted_glass.duplicate() as StandardMaterial3D
		_bulbs.append(glass)
		_box(self, pos + Vector3.UP * 2.613, Vector3(0.94, 0.043, 0.17), glass)
		for side: float in [-1.0, 1.0]:
			_box(self, pos + Vector3(0.526 * side, 2.625, 0.0), Vector3(0.105, 0.07, 0.269), _door_metal)
			_box(self, pos + Vector3(0.0, 2.58, 0.09 * side), Vector3(0.95, 0.016, 0.016), _metal)
		var cold := cell.y in [5, 6, 10, 11] and cell.x >= 7
		var tint := Color("#b5c7bc") if cold else Color("#d7b780")
		if cell == Vector2i(7, 8):
			tint = Color("#92cfcc")
		elif cell == Vector2i(14, 8) or cell == Vector2i(17, 14):
			tint = Color("#e1a265")
		elif cell == Vector2i(9, 2) or cell == Vector2i(10, 14):
			tint = Color("#a4b6cc")
		glass.emission = tint
		var bounce := _omni(pos + Vector3.UP * 2.52, tint, 0.91 if cold else 0.70, 4.4)
		var spot := _downlight(pos + Vector3.UP * 2.54, tint, 1.62 if cold else 1.35, 5.4, (cell.x + cell.y) % 3 == 0)
		_fixtures.append_array([bounce, spot])
		_fixture_power.append_array([bounce.light_energy, spot.light_energy])
	for cell: Vector2i in [Vector2i(3, 8), Vector2i(10, 8), Vector2i(17, 8), Vector2i(18, 11)]:
		var pos := _local_cell(cell) + Vector3.UP * 2.52
		_box(self, pos + Vector3.UP * 0.08, Vector3(0.25, 0.11, 0.21), _black)
		_box(self, pos, Vector3(0.19, 0.08, 0.16), _red_glass)
		for direction: float in [-1.0, 1.0]:
			_box(self, pos + Vector3(direction * 0.073, 0.01, 0.0), Vector3(0.014, 0.12, 0.177), _black)
		alarm_lights.append(_omni(pos - Vector3.UP * 0.12, Color("#ed4e24"), 0.9, 5.0))
	for row: int in [5, 10]:
		var pos := _local_cell(Vector2i(10, row))
		_box(self, pos + Vector3(-0.1, 2.585, -0.68), Vector3(28.6, 0.043, 0.043), _metal)
		_box(self, pos + Vector3(-0.1, 2.51, -0.68), Vector3(28.6, 0.027, 0.027), _metal)
		for x: int in range(2, 20, 3):
			_box(self, _local_cell(Vector2i(x, row)) + Vector3(0.0, 2.57, -0.68), Vector3(0.088, 0.14, 0.14), _black)
	_sign("KOĞUŞ 01", Vector2i(3, 4), Vector3(0.0, 2.39, 0.82), 0.0)
	_sign("KOĞUŞ 02", Vector2i(9, 4), Vector3(0.0, 2.39, 0.82), 0.0)
	_sign("NÖBETÇİ ODASI", Vector2i(15, 4), Vector3(0.0, 2.39, 0.82), 0.0)
	_sign("REVİR", Vector2i(7, 7), Vector3(0.0, 2.39, -0.82), PI)
	_sign("MALZEME", Vector2i(14, 7), Vector3(0.0, 2.39, -0.82), PI)
	_sign("REVİR", Vector2i(6, 9), Vector3(0.0, 2.39, 0.82), 0.0)
	_sign("MALZEME", Vector2i(14, 9), Vector3(0.0, 2.39, 0.82), 0.0)
	_sign("İNTİKAL GİRİŞİ", Vector2i(2, 12), Vector3(0.0, 2.39, -0.82), PI)
	_sign("TESLİM ALMA", Vector2i(10, 12), Vector3(0.0, 2.39, -0.82), PI)
	_sign("DEPO", Vector2i(17, 12), Vector3(0.0, 2.39, -0.82), PI)
	_corridor_markers()
	_build_entry_details()


func _corridor_markers() -> void:
	# Numbers and room names remain readable without relying on band color.
	for row: int in [6, 11]:
		var north := row == 6
		var stripe := _material(Color("#427b74" if north else "#ba8a55"), 0.04, 0.84)
		for end: int in [1, 19]:
			var signpost := Node3D.new()
			signpost.name = "Hat_%d_%d" % [row, end]
			signpost.rotation.y = PI * 0.5 if end == 1 else -PI * 0.5
			signpost.position = _local_cell(Vector2i(end, row)) + Vector3.UP * 1.66
			add_child(signpost)
			_box(signpost, Vector3(0, 0, -0.801), Vector3(1.36, 0.48, 0.012), _skirting)
			_box(signpost, Vector3(0, 0.19, -0.79), Vector3(1.33, 0.07, 0.008), stripe)
			var heading := "A   /   KOĞUŞLAR" if north else "B   /   İÇ HAT"
			_label(signpost, heading, Vector3(0, -0.033, -0.789), 0.0, 0.0051, Color("#c0bba2"))


func _build_fittings() -> void:
	for doorway: Vector2i in [Vector2i(3, 4), Vector2i(9, 4), Vector2i(15, 4),
		Vector2i(7, 7), Vector2i(14, 7), Vector2i(6, 9), Vector2i(14, 9),
		Vector2i(2, 12), Vector2i(10, 12), Vector2i(17, 12),
	]:
		var pos := _local_cell(doorway)
		for z: float in [-0.757, 0.757]:
			_box(self, pos + Vector3(0.0, 2.68, z), Vector3(1.66, 0.15, 0.13), _door_metal)
			_box(self, pos + Vector3(0.0, 0.008, z), Vector3(1.58, 0.014, 0.075), _metal)
			for side: float in [-1.0, 1.0]:
				_box(self, pos + Vector3(side * 0.789, 1.34, z), Vector3(0.10, 2.68, 0.13), _door_metal)
				_box(self, pos + Vector3(side * 0.749, 1.1, z), Vector3(0.023, 0.17, 0.042), _brass)
	var entrance := _local_cell(Vector2i(2, 12))
	_box(self, entrance + Vector3(0.0, 2.40, 0.874), Vector3(0.53, 0.21, 0.056), _black)
	_box(self, entrance + Vector3(0.0, 2.40, 0.91), Vector3(0.46, 0.15, 0.025), _green_glass)
	_label(self, "ÇIKIŞ  ↑", entrance + Vector3(0.0, 2.40, 0.929), 0.0, 0.0027, Color("#143f2a"))
	_omni(entrance + Vector3(0.0, 2.28, 1.03), Color("#94d58c"), 0.46, 2.0)
	for checkpoint: Vector2i in [Vector2i(1, 6), Vector2i(16, 5), Vector2i(19, 10)]:
		var face := _local_cell(checkpoint)
		var near_left_wall := checkpoint.x < 10
		var distance := -0.73 if near_left_wall else 0.73
		var rail_color := _locker_metal if near_left_wall else _door_metal
		_box(self, face + Vector3(distance, 0.49, 0.0), Vector3(0.115, 0.69, 1.21), rail_color)
		for column: int in range(10):
			var z := -0.535 + float(column) * 0.121
			_box(self, face + Vector3(distance * 0.91, 0.49, z), Vector3(0.066, 0.60, 0.051), _metal)
	var paint := _material(Color("#8e8051"), 0.0, 0.79)
	var peeled := _material(Color("#54584b"), 0.0, 0.91)
	for row: int in [6, 10]:
		for column: int in range(3, 19, 2):
			var line := _local_cell(Vector2i(column, row)) + Vector3(0.0, 0.0012, -0.64)
			_box(self, line, Vector3(1.28, 0.0023, 0.047), paint)
			_box(self, line + Vector3(0.19, 0.0005, 0.0), Vector3(0.083, 0.0021, 0.049), peeled)
	var wire_tint := _material(Color("#56594f"), 0.27, 0.56)
	for x: int in [2, 10, 17]:
		var middle := _local_cell(Vector2i(x, 8)) + Vector3(0.49, 2.631, 0.0)
		_box(self, middle, Vector3(0.040, 0.041, 6.9), wire_tint)
		_box(self, middle + Vector3(-0.084, -0.067, 0.0), Vector3(0.026, 0.027, 6.9), _metal)


func _build_entry_details() -> void:
	var face := _local_cell(Vector2i(2, 12)) + Vector3(0.0, 0.0, 0.82)
	var safety_red := _material(Color("#79382d"), 0.28, 0.59)
	var notice := face + Vector3(1.75, 1.49, 0.035)
	_box(self, notice, Vector3(0.95, 0.62, 0.037), _black)
	_box(self, notice + Vector3(0.0, 0.0, 0.02), Vector3(0.89, 0.55, 0.021), _mattress)
	_box(self, notice + Vector3(0.0, 0.21, 0.035), Vector3(0.89, 0.12, 0.013), safety_red)
	_label(self, "NÖBET ÇİZELGESİ", notice + Vector3(0.0, 0.21, 0.046), 0.0, 0.0027, Color("#e3d4aa"))
	for row: int in range(5):
		_box(self, notice + Vector3(0.0, 0.124 - float(row) * 0.086, 0.036), Vector3(0.82, 0.003, 0.006), _metal)
	_box(self, notice + Vector3(-0.17, -0.048, 0.036), Vector3(0.004, 0.344, 0.006), _metal)
	_box(self, notice + Vector3(0, -0.177, 0.035), Vector3(0.808, 0.072, 0.006), _paper)
	var roster := [["DOLAP", "NÖBETÇİ"], ["03", "D. YILDIZ"], ["08", "M. ÇELİK"], ["17", "MAHİR KAYA"]]
	for index in roster.size():
		var line := notice + Vector3(0, 0.081 - index * 0.086, 0.042)
		var ink := Color("#6c2d23") if index == 3 else Color("#443a29")
		_label(self, roster[index][0], line + Vector3.LEFT * 0.29, 0.0, 0.0021, ink)
		_label(self, roster[index][1], line + Vector3.RIGHT * 0.12, 0.0, 0.0021, ink)
	var secondary := notice + Vector3(0.0, -0.61, -0.012)
	_box(self, secondary, Vector3(0.56, 0.41, 0.014), _paper)
	_box(self, secondary + Vector3(0.0, 0.13, 0.012), Vector3(0.54, 0.12, 0.013), safety_red)
	_label(self, "DİKKAT", secondary + Vector3(0.0, 0.13, 0.023), 0.0, 0.0028, Color("#eadcb3"))
	_label(self, "GECE İNTİKALİ\nİÇ HAT 04", secondary + Vector3(0.0, -0.029, 0.014), 0.0, 0.0022, Color("#524730"))
	var extinguisher := face + Vector3(-1.56, 0.82, 0.16)
	_box(self, extinguisher + Vector3(0.0, 0.0, -0.11), Vector3(0.28, 0.63, 0.057), _black)
	_cylinder(extinguisher, 0.105, 0.41, safety_red)
	_cylinder(extinguisher + Vector3.UP * 0.22, 0.057, 0.078, _metal)
	_box(self, extinguisher + Vector3(-0.041, 0.256, 0.01), Vector3(0.18, 0.031, 0.069), _black)
	_box(self, extinguisher + Vector3(0.0, 0.02, 0.106), Vector3(0.12, 0.11, 0.007), _mattress)
	_label(self, "YANGIN", extinguisher + Vector3(0.0, 0.54, 0.014), 0.0, 0.0036, Color("#e19672"))
	var tube := face + Vector3(1.12, 2.62, 0.038)
	_box(self, tube, Vector3(0.026, 0.027, 3.3), _metal)
	_box(self, tube + Vector3(0.0, -0.33, 0.027), Vector3(0.034, 0.67, 0.031), _metal)
	_box(self, tube + Vector3(0.0, -0.66, 0.05), Vector3(0.15, 0.20, 0.086), _black)
	var gauge := extinguisher + Vector3(0.008, 0.276, 0.077)
	var pointer := _material(Color("#d7d0b6"), 0.24, 0.35)
	_box(self, gauge, Vector3(0.039, 0.041, 0.011), pointer)
	_box(self, gauge + Vector3(0.005, 0.001, 0.008), Vector3(0.009, 0.020, 0.005), _black)
	var grate := face + Vector3(0.0, 0.011, 1.32)
	_box(self, grate, Vector3(1.33, 0.020, 0.64), _hard_rubber)
	for bar: int in range(13):
		_box(self, grate + Vector3(-0.58 + float(bar) * 0.097, 0.012, 0.0), Vector3(0.047, 0.006, 0.59), _skirting)
	var shelf := face + Vector3(1.85, 0.78, 0.23)
	_box(self, shelf, Vector3(0.93, 0.05, 0.41), _wood)
	for bracket: float in [-0.34, 0.34]:
		_box(self, shelf + Vector3(bracket, -0.14, -0.155), Vector3(0.083, 0.26, 0.071), _door_metal)
	_prop("Radio", self, shelf + Vector3(0.22, 0.027, 0.02), Vector3(0.21, 0.26, 0.09), -0.21, {
		"Black": _black, "DarkGrey": _door_metal, "LightGrey": _metal, "Red": _red_glass,
	})
	_box(self, shelf + Vector3(-0.22, 0.044, 0.037), Vector3(0.24, 0.022, 0.26), _paper)


func _build_room_details() -> void:
	var glazing := _material(Color("#344947"), 0.37, 0.36)
	var blind := _material(Color("#5b6659"), 0.13, 0.62)
	for cell: Vector2i in [Vector2i(3, 1), Vector2i(9, 1), Vector2i(16, 1),
		Vector2i(2, 15), Vector2i(10, 15), Vector2i(17, 15),
	]:
		var side := 1.0 if cell.y == 1 else -1.0
		var face := _local_cell(cell) + Vector3(0.0, 1.73, -side * 0.76)
		_box(self, face, Vector3(1.67, 0.98, 0.065), _black)
		_box(self, face + Vector3(0.0, 0.0, side * 0.025), Vector3(1.56, 0.86, 0.04), glazing)
		_box(self, face + Vector3(0.0, -0.46, side * 0.08), Vector3(1.76, 0.10, 0.23), _door_metal)
		for x: float in [-0.766, -0.253, 0.253, 0.766]:
			_box(self, face + Vector3(x, 0.0, side * 0.05), Vector3(0.027, 0.917, 0.075), _door_metal)
		for slat: int in range(6):
			var height := 0.35 - float(slat) * 0.13
			_box(self, face + Vector3(0.0, height, side * 0.071), Vector3(1.58, 0.052, 0.053), blind)
		_omni(face + Vector3(0.0, 0.0, side * 0.21), Color("#749598"), 0.39, 2.62)
	var medical := _local_cell(Vector2i(5, 8)) + Vector3(-0.771, 1.70, 0.0)
	_box(self, medical, Vector3(0.040, 0.47, 0.46), _paper)
	var clinic_green := _material(Color("#466d5b"), 0.0, 0.72)
	_box(self, medical + Vector3(0.026, 0.0, 0.0), Vector3(0.015, 0.25, 0.063), clinic_green)
	_box(self, medical + Vector3(0.027, 0.0, 0.0), Vector3(0.016, 0.063, 0.25), clinic_green)
	_label(self, "REVİR", medical + Vector3(0.034, -0.172, 0.0), PI * 0.5, 0.0024, Color("#425e45"))
	_omni(medical + Vector3(0.46, 0.32, 0.0), Color("#cabba1"), 0.65, 2.0)
	var med_rod := _local_cell(Vector2i(6, 8)) + Vector3(0.0, 2.51, -0.48)
	_box(self, med_rod, Vector3(1.25, 0.035, 0.034), _metal)
	for fold: int in range(11):
		var offset := float(fold) * 0.040 - 0.58
		var hang := Node3D.new()
		hang.position = med_rod + Vector3(offset, -0.038, sin(float(fold) * 1.7) * 0.038)
		add_child(hang)
		_box(hang, Vector3(0.0, -0.53, 0.0), Vector3(0.055, 1.08, 0.037), _canvas)
		_curtain_folds.append(hang)


func _cylinder(center: Vector3, radius: float, height: float, material: Material, parent: Node3D = null) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	cylinder.radial_segments = 12
	var item := MeshInstance3D.new()
	item.mesh = cylinder
	item.position = center
	item.material_override = material
	(self if parent == null else parent).add_child(item)


func _sign(content: String, cell: Vector2i, offset: Vector3, yaw: float) -> void:
	var center := _local_cell(cell) + offset
	_box(self, center, Vector3(1.33, 0.29, 0.075), _black)
	var facing := 1.0 if is_zero_approx(yaw) else -1.0
	_box(self, center + Vector3(0.0, 0.19, -0.038 * facing), Vector3(0.15, 0.16, 0.03), _metal)
	_label(self, content, center + Vector3(0.0, 0.0, 0.042 * facing), yaw, 0.004, Color("#ccd8b2"))


func _label(parent: Node3D, content: String, center: Vector3, yaw: float, pixel_size: float, tint: Color) -> void:
	var text := Label3D.new()
	text.text = content
	text.position = center
	text.rotation.y = yaw
	text.font_size = 24
	text.pixel_size = pixel_size
	text.outline_size = 0
	text.modulate = tint
	parent.add_child(text)


func _box(parent: Node3D, center: Vector3, dimensions: Vector3, material: Material, solid: bool = false) -> void:
	var shape := BoxMesh.new()
	shape.size = dimensions
	var item := MeshInstance3D.new()
	item.mesh = shape
	item.material_override = material
	item.position = center
	parent.add_child(item)
	if solid:
		_collider(parent, center, dimensions)


func _collider(parent: Node3D, center: Vector3, dimensions: Vector3) -> void:
	var blocker := StaticBody3D.new()
	blocker.collision_layer = 1
	blocker.collision_mask = 0
	blocker.position = center
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	hit.shape = shape
	blocker.add_child(hit)
	parent.add_child(blocker)


func _omni(pos: Vector3, tint: Color, strength: float, radius: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = tint
	light.light_energy = strength
	light.omni_range = radius
	light.omni_attenuation = 1.58
	add_child(light)
	return light


func _downlight(pos: Vector3, tint: Color, strength: float, radius: float, shadows: bool) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.position = pos
	light.rotation.x = -PI * 0.5
	light.light_color = tint
	light.light_energy = strength
	light.light_volumetric_fog_energy = 0.65
	light.shadow_enabled = shadows
	light.spot_range = radius
	light.spot_angle = 60.0
	light.spot_attenuation = 1.28
	light.spot_angle_attenuation = 0.78
	add_child(light)
	return light


func _surface(asset: String, kind: int, tint: Color, dimensions: Vector2, bump: float, finish: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE_SHADER
	material.set_shader_parameter("surface_kind", kind)
	material.set_shader_parameter("surface_albedo", load(ASSET_PATH + asset + "_albedo.jpg"))
	material.set_shader_parameter("surface_normal", load(ASSET_PATH + asset + "_normal.jpg"))
	material.set_shader_parameter("surface_arm", load(ASSET_PATH + asset + "_arm.jpg"))
	material.set_shader_parameter("upper_tint", tint)
	material.set_shader_parameter("map_size", dimensions)
	material.set_shader_parameter("bump_strength", bump)
	material.set_shader_parameter("finish_strength", finish)
	return material


func _prop(asset: String, parent: Node3D, center: Vector3, dimensions: Vector3, yaw: float,
		material_overrides: Dictionary[String, Material]) -> Node3D:
	var geometry := load(ASSET_PATH + asset + ".obj") as ArrayMesh
	var bounds := geometry.get_aabb()
	var anchor := Node3D.new()
	anchor.name = asset
	anchor.position = center
	anchor.rotation.y = yaw
	parent.add_child(anchor)
	var instance := MeshInstance3D.new()
	instance.mesh = geometry
	instance.scale = dimensions / bounds.size
	var origin := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	instance.position = -origin * instance.scale
	for i: int in geometry.get_surface_count():
		var existing := geometry.surface_get_material(i)
		if existing != null and material_overrides.has(existing.resource_name):
			instance.set_surface_override_material(i, material_overrides[existing.resource_name])
	anchor.add_child(instance)
	return anchor


func _material(tint: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = metallic
	material.roughness = roughness
	return material


func _fabric(tint: Color, albedo: Texture2D = null) -> StandardMaterial3D:
	var material := _material(tint, 0.0, 0.95)
	material.albedo_texture = albedo
	material.normal_enabled = true
	material.normal_texture = CANVAS_NORMAL
	material.normal_scale = 0.77
	material.roughness_texture = CANVAS_ROUGHNESS
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(7.0, 7.0, 7.0)
	return material


func _emissive_material(tint: Color, strength: float) -> StandardMaterial3D:
	var material := _material(tint, 0.05, 0.7)
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = strength
	return material
