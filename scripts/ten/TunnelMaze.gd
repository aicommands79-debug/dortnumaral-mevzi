extends "res://scripts/ten/TunnelWorks.gd"
## Beyond the old four-way junction. Rooms, directional signs and patrols all
## share one graph so a locked passage cannot become a shortcut for the hunter.

const Creature := preload("res://assets/runtime/characters/CreatureRig.gd")
const ROOMS := [
	"", "KABUL", "BAKIM", "İKMAL", "KONTROL", "KARANTİNA", "HÜCRE  I", "SIĞINAK",
	"ESKİ ARŞİV", "TRAFO", "HÜCRE  II", "HAVALANDIRMA", "POMPA", "HÜCRE  III",
	"SERVİS GEÇİDİ", "ARKA ÇIKIŞ"
]
const PLAN := [
	[6, 2, 1, 3, 7],
	[8, 5, 4, 9, 10],
	[13, 12, 11, 14, 15],
]
const LINKS := [
	[1, 2], [1, 3], [1, 4], [2, 5], [2, 6], [3, 7], [3, 9],
	[4, 5], [4, 9], [5, 8], [5, 12], [7, 10], [9, 14],
	[11, 12], [11, 14], [12, 13], [14, 15],
]
const CELLS := [6, 10, 13]
const LOCKERS := [1, 3, 5, 8, 11, 14]
const REFUGES := [2, 7, 9, 12]
const RECORDS := {
	"record_3": "İKMAL FİŞİ  /  Altı dolap teslim edildi. İçeriden kilitlenen dördü söktük. Sabah yine altı tane vardı.",
	"record_5": "GÖZLEM 06  /  Kapıyı görmeden kaçabiliyor. Dönüşleri ezberliyor. İzleri kesilince ışığını söndür.",
	"record_15": "SON NÖBET  /  Ön kulübe boştu. Kapağı iki kez tıklattı. Karşılık vermedim. O zaman benim sesimle konuştu."
}
const HALF := 2.8
const SPACING := 8.0
const REAR := Vector3(16, 0, 38.8)
const CARDINAL := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]

var routes := AStar3D.new()
var rooms := 0
var cells := {}
var shelters := {}
var _rear_cover: Node3D
var _rear_target: StaticBody3D
var _stair_tracks: Node3D


func build(night: int) -> void:
	super.build(night)
	rooms = [0, 7, 7, 7, 10, 13, 15, 15, 15, 15, 15][night]
	_tone("mud", Color("#2b1b19"))
	_tone("pale", Color("#b6b6a2"))
	_stair_tracks = _mount(self, Vector3.ZERO)
	_stair_tracks.visible = false
	for i in 12:
		var pad := _footprint(_stair_tracks, Vector3(0.19 * sin(i * 0.81) + (0.12 if i % 2 else -0.12), 0.015, 1.4 + i * 0.57), i % 2 == 0)
		pad.rotation.y += PI
	routes.add_point(0, Vector3(0, 0, 8))
	for row in PLAN.size():
		for col in PLAN[row].size():
			var id: int = PLAN[row][col]
			if id <= rooms:
				routes.add_point(id, Vector3((col - 2) * SPACING, 0, 20 + HALF + row * SPACING))
	routes.connect_points(0, 1)
	for pair: Array in LINKS:
		if pair[1] <= rooms:
			routes.connect_points(pair[0], pair[1])
	for id in range(1, rooms + 1):
		_room(id)
	for pair: Array in LINKS:
		if pair[0] <= rooms and pair[1] > rooms:
			# Mappings point from the open side to the sealed side.
			_sealed_link(pair[0], pair[1])
	if night >= 6:
		_rear_exit()


func _direction(id: int, other: int) -> Vector3:
	return routes.get_point_position(id).direction_to(routes.get_point_position(other))


func _room(id: int) -> void:
	var center := routes.get_point_position(id)
	var room := _mount(self, center)
	room.name = "Oda%02d" % id
	_solid(room, Vector3(0, -0.12, 0), Vector3(HALF * 2, 0.24, HALF * 2), "floor")
	_solid(room, Vector3(0, HEIGHT + 0.12, 0), Vector3(HALF * 2, 0.24, HALF * 2), "wall")
	var doors: Dictionary[Vector3, int] = {}
	for next: int in routes.get_point_connections(id):
		doors[_direction(id, next)] = next
	# A passage unlocking later has a physical seal on the accessible side.
	for edge: Array in LINKS:
		if edge[0] == id and edge[1] > rooms:
			doors[_future_direction(id, edge[1])] = -1
	var forward_exit := routes.get_id_path(id, 0)[1]
	var rear_exit := -1
	if rooms == 15 and id != 15:
		rear_exit = routes.get_id_path(id, 15)[1]
	var solid_walls: Array[Node3D] = []
	for outward: Vector3 in CARDINAL:
		var wall := _mount(room, outward * HALF, atan2(-outward.x, -outward.z))
		if not doors.has(outward):
			_wall(wall, 0, HALF * 2)
			if not (id == 15 and outward == Vector3.BACK):
				solid_walls.append(wall)
			continue
		var next := doors[outward]
		for side: int in [-1, 1]:
			_wall(wall, side * 2.0, 1.6)
			_box(wall, Vector3(side * 1.16, 1.32, 0), Vector3(0.12, HEIGHT, 0.24), "iron")
		if next == -1:
			continue
		_box(wall, Vector3(0, 2.46, 0), Vector3(WIDTH, 0.38, 0.23), "iron")
		var destination := "%02d  /  %s" % [next, ROOMS[next]] if next else "04   /   ÖN KULÜBE"
		var to_rear := next == rear_exit and next != forward_exit
		_board(wall, Vector3(0, 2.47, 0.14), 0, destination + ("  •  ARKA ↑" if to_rear else ""), 2.09)
		if next == forward_exit or next == rear_exit:
			_box(wall, Vector3(0, 2.30, 0.142), Vector3(1.82, 0.04, 0.025), "amber" if to_rear else "on")
			for sign_side: int in [-1, 1]:
				var arrow := _box(wall, Vector3(0.13 * sign_side, 0.008, 0.47), Vector3(0.075, 0.01, 0.43), "ochre" if to_rear else "pale")
				arrow.rotation.y = sign_side * 0.76
		if next > id:
			_link(wall)
	_fixture(center, PI / 2 if id % 2 else 0.0, WARM if id in [2, 5, 7, 8, 11, 14, 15] else COOL)
	# Service signs remain visible from every entrance, even with a dead bulb.
	for side: int in [-1, 1]:
		_box(room, Vector3(side * 2.60, 1.33, -2.60), Vector3(0.26, HEIGHT, 0.26), "rust")
		if side < 0 or not solid_walls.is_empty():
			_board(room, Vector3(side * 2.46, 1.77, -2.46), -side * PI / 4, "%02d" % id, 0.42)
		for z: float in [-2.11, 2.11]:
			for i in 2:
				var duct := _round(room, Vector3(side * (2.12 + i * 0.21), 2.42, z), 0.12 + i * 0.04, 1.38, "iron" if i else "rust")
				duct.rotation.x = PI / 2
			_box(room, Vector3(side * 2.46, 2.31, z), Vector3(0.69, 0.058, 0.082), "iron")
			_box(room, Vector3(side * 2.14, 2.47, z), Vector3(0.03, 0.36, 0.044), "black")
	if id in CELLS:
		var door: Vector3 = doors.keys()[0]
		_cell(id, center, door)
		return
	if id in LOCKERS or id in REFUGES:
		# Through rooms may have no spare wall. Keep the doorway and sightline clear.
		var spot: Node3D = solid_walls[0] if not solid_walls.is_empty() else _mount(room, Vector3(1.91, 0, -HALF))
		_shelter(spot, id, id in LOCKERS)
	if not solid_walls.is_empty():
		_furnish(solid_walls.back(), id)
	if id in [1, 4, 9, 14]:
		_terminal(center + Vector3(-1.92, 1.36, -2.65), 0, "local_panel", "YEREL KUMANDA", "Savunma panelini aç")
	var record := "record_%d" % id
	if RECORDS.has(record):
		var holder := _mount(room, Vector3(-1.81, 1.42, -2.73))
		_box(holder, Vector3.ZERO, Vector3(0.38, 0.48, 0.04), "black")
		_box(holder, Vector3(0, 0, 0.021), Vector3(0.32, 0.44, 0.005), "paper")
		_box(holder, Vector3(0, 0.19, 0.027), Vector3(0.14, 0.054, 0.021), "iron")
		for i in 7:
			_box(holder, Vector3(-0.02, 0.11 - 0.037 * i, 0.025), Vector3(0.21 + sin(i) * 0.042, 0.009, 0.003), "ink")
		_target(holder, Vector3(0, 0, 0.032), Vector3(0.56, 0.67, 0.1), record, "Nöbetçinin notunu oku")


func _future_direction(id: int, other: int) -> Vector3:
	for row in PLAN.size():
		var col: int = PLAN[row].find(other)
		if col >= 0:
			var point := Vector3((col - 2) * SPACING, 0, 20 + HALF + row * SPACING)
			return routes.get_point_position(id).direction_to(point)
	return Vector3.ZERO


func _sealed_link(id: int, next: int) -> void:
	var outward := _future_direction(id, next)
	var at := routes.get_point_position(id) + outward * HALF
	var unlock := 4 if next <= 10 else (5 if next <= 13 else 6)
	_seal(at, atan2(-outward.x, -outward.z), "%02d   •   GECE %d" % [next, unlock])


func _wall(face: Node3D, x: float, length: float) -> void:
	_solid(face, Vector3(x, HEIGHT * 0.5, -0.12), Vector3(length, HEIGHT, 0.24), "wall")
	_box(face, Vector3(x, 0.47, 0), Vector3(length, 0.94, 0.02), "paint")
	_box(face, Vector3(x, 1.01, 0), Vector3(length, 0.05, 0.025), "ochre")
	_box(face, Vector3(x, 0.06, 0), Vector3(length, 0.12, 0.05), "iron")


func _link(face: Node3D) -> void:
	var length := SPACING - 2.0 * HALF
	for y: float in [-0.12, HEIGHT + 0.12]:
		_solid(face, Vector3(0, y, -length * 0.5), Vector3(WIDTH, 0.24, length), "floor" if y < 0 else "wall")
	for side: int in [-1, 1]:
		var wall := _mount(face, Vector3(side * 1.2, 0, -length * 0.5), -side * PI / 2)
		_wall(wall, 0, length)
		_round(face, Vector3(side * 1.02, 2.34, -length * 0.5), 0.14, length, "rust").rotation.x = PI / 2
		_box(face, Vector3(side * 0.86, 0.005, -length * 0.5), Vector3(0.052, 0.008, length), "ochre")


func _furnish(face: Node3D, id: int) -> void:
	var rack := _mount(face, Vector3(-1.64, 0, 0.52))
	match id:
		2, 9, 12:
			for i in 3:
				_round(rack, Vector3(i * 0.31, 1.32, -0.25), 0.21, HEIGHT, "rust" if i != 1 else "iron")
				_round(rack, Vector3(i * 0.31, 1.1, -0.25), 0.28, 0.09, "iron")
			_box(rack, Vector3(0.31, 1.53, 0), Vector3(1.05, 0.4, 0.29), "slate")
			for i in 5:
				_box(rack, Vector3(-0.09 + i * 0.20, 1.53, 0.16), Vector3(0.055, 0.15, 0.031), "off" if i == id % 5 else "on")
		7, 14:
			_prop(rack, "Bed", Vector3(0.24, 0, 0.01), Vector3(1.68, 0.68, 0.86), 0.0)
			_prop(rack, "Backpack", Vector3(0.76, 0.68, 0.0), Vector3(0.38, 0.47, 0.3), -0.25)
		8:
			_prop(rack, "BookCase", Vector3(0.15, 0, -0.07), Vector3(1.37, 2.09, 0.55), 0.0)
		11:
			_end_vent(face.position + (face.get_parent() as Node3D).position + face.basis.z * 0.03, face.rotation.y)
			return
		_:
			_solid(rack, Vector3(0.15, 0.36, 0), Vector3(1.35, 0.72, 0.70), "iron")
			_box(rack, Vector3(0.15, 0.755, 0), Vector3(1.41, 0.07, 0.77), "paint")
			_prop(rack, "Radio" if id % 2 else "FirstAidKit_Hard", Vector3(-0.07, 0.80, -0.08), Vector3(0.43, 0.35, 0.27), 0.15)
			for i in 4:
				_box(rack, Vector3(0.53, 0.794 + i * 0.014, 0.05), Vector3(0.27, 0.014, 0.36), "paper").rotation.y = 0.14 * i
			return
	_collider(rack, Vector3(0.21, 0.54, 0.0), Vector3(1.6, 1.08, 0.83))


func _cell(id: int, center: Vector3, door: Vector3) -> void:
	var cage := _mount(self, center, atan2(door.x, door.z))
	var grille := _mount(cage, Vector3(0, 0, 0.69))
	# Two fixed wings flank a sliding leaf. A single collider keeps the bars solid.
	for side: int in [-1, 1]:
		_collider(grille, Vector3(1.85 * side, 1.30, 0), Vector3(1.90, HEIGHT, 0.12))
		for i in 9:
			_round(grille, Vector3(side * (0.97 + i * 0.22), 1.325, 0), 0.044, HEIGHT, "iron")
	var leaf := _mount(grille, Vector3(0, 0, 0.12))
	var barrier := _collider(leaf, Vector3(0, 1.325, 0), Vector3(1.8, HEIGHT, 0.14))
	for i in 9:
		_round(leaf, Vector3((i - 4) * 0.215, 1.325, 0), 0.045, HEIGHT, "rust")
	for y: float in [0.15, 0.94, 2.19]:
		_box(leaf, Vector3(0, y, 0), Vector3(1.85, 0.091, 0.09), "iron")
	_board(leaf, Vector3(0, 2.19, 0.06), 0, "%02d     /     YAKLAŞMA" % id, 1.53)
	var latch := _box(leaf, Vector3(0.66, 0.97, 0.07), Vector3(0.28, 0.095, 0.053), "on")
	_light(center - door * 1.4 + Vector3.UP * 1.32, DANGER, 1.14, 3.6)
	var subject := Creature.new()
	cage.add_child(subject)
	subject.build(Creature.Form.WARD)
	subject.position = Vector3(-0.095, 0.024, -0.36)
	subject.rotation.y = PI
	subject.rotation.x = -0.18
	subject.scale = Vector3(0.92, 1.02, 0.89)
	for i in 2:
		subject.arms[i].rotation.x = 1.17 - i * 0.31
		_round(subject.arms[i], Vector3(-0.16 if not i else 0.16, -0.71 + i * 0.09, -0.12), 0.15, 0.08, "ochre")
	for side: int in [-1, 1]:
		var strip := _mount(cage, Vector3(side * 2.03, 0.009, 1.24))
		for i in 6:
			_box(strip, Vector3((i - 2.5) * 0.23, 0, 0), Vector3(0.104, 0.008, 0.32), "ochre").rotation.y = -0.56
	var marks := _mount(cage, Vector3(0, 0, 0.18))
	for i in 8:
		_footprint(marks, Vector3(0.15 * (-1 if i % 2 else 1), 0.012, 0.15 + i * 0.52), i % 2 == 0)
	marks.visible = false
	cells[id] = {"subject":subject, "leaf":leaf, "barrier":barrier, "latch":latch, "marks":marks}


func open_cell(id: int) -> void:
	_stair_tracks.visible = true
	var cell: Dictionary = cells[id]
	cell.leaf.position.x = 1.82
	cell.barrier.collision_layer = 0
	cell.subject.visible = false
	cell.marks.visible = true
	cell.latch.material_override = _materials["off"]


func _footprint(parent: Node3D, at: Vector3, left: bool) -> Node3D:
	var pad := _mount(parent, at, -0.22 if left else 0.22)
	_round(pad, Vector3.ZERO, 0.128, 0.004, "mud").scale.z *= 1.55
	for i in 3:
		_box(pad, Vector3((i - 1) * 0.055, 0, 0.133), Vector3(0.024, 0.006, 0.098), "mud").rotation.y = (i - 1) * 0.26
	return pad


func _shelter(face: Node3D, id: int, locker: bool) -> void:
	var frame := _mount(face, Vector3(0, 0, 0.48))
	var key := ("locker_" if locker else "refuge_") + str(id)
	frame.name = key
	var steel := "paint" if locker else "slate"
	_box(frame, Vector3(0, 1.055, -0.42), Vector3(1.1, 2.11, 0.05), "black")
	for side: int in [-1, 1]:
		_box(frame, Vector3(0.52 * side, 1.055, 0), Vector3(0.064, 2.11, 0.89), steel)
	_box(frame, Vector3(0, 2.11, 0), Vector3(1.1, 0.055, 0.94), steel)
	# A real slot lets the hidden guard see a passing creature at eye height.
	_box(frame, Vector3(0, 0.73, 0.44), Vector3(1.03, 1.46, 0.05), steel)
	_box(frame, Vector3(0, 1.90, 0.44), Vector3(1.03, 0.42, 0.05), steel)
	if locker:
		_box(frame, Vector3(0, 1.58, 0.45), Vector3(1.03, 0.018, 0.047), "iron")
	else:
		for side: int in [-1, 1]:
			_round(frame, Vector3(0.51 * side, 1.325, 0.54), 0.17, HEIGHT, "rust")
		for i in 7:
			var slat := _box(frame, Vector3(0, 0.18 + i * 0.178, 0.52), Vector3(0.90, 0.131, 0.064), "iron")
			slat.rotation.x = -0.48
	_board(frame, Vector3(0, 1.92, 0.48), 0, ("D  /  %02d" if locker else "KÖR NOKTA  %02d") % id, 0.74)
	if locker:
		_box(frame, Vector3(0.36, 1.13, 0.5), Vector3(0.044, 0.32, 0.06), "iron")
		for i in 3:
			_box(frame, Vector3(0, 0.18 + i * 0.073, 0.465), Vector3(0.57, 0.033, 0.022), "black")
	var collider := _collider(frame, Vector3(0, 1.06, 0), Vector3(1.09, 2.12, 0.93))
	var prompt := "Dolap • Fener açıkken kontrol et, kapalıyken gizlen" if locker else "Girintiye saklan • Feneri kapat"
	_target(frame, Vector3(0, 1.05, 0.50), Vector3(1.04, 2.1, 0.1), key, prompt)
	var traces := _mount(frame, Vector3.ZERO)
	for i in 4:
		_box(traces, Vector3(0.19 + 0.045 * i, 1.49, 0.481), Vector3(0.028, 0.137 - i * 0.01, 0.032), "pale").rotation.z = -0.12
	_footprint(traces, Vector3(0.12, 0.012, 0.87), true)
	traces.visible = false
	shelters[key] = {"frame":frame, "traces":traces, "barrier":collider}


func _rear_exit() -> void:
	var mount := _mount(self, REAR + Vector3.BACK * HALF, PI)
	_box(mount, Vector3(0, 2.604, 0.53), Vector3(1.26, 0.08, 1.08), "amber")
	for side: int in [-1, 1]:
		_round(mount, Vector3(side * 0.37, 1.3, 0.22), 0.071, 2.6, "ochre")
	for i in 9:
		_round(mount, Vector3(0, 0.26 + 0.28 * i, 0.22), 0.047, 0.74, "iron").rotation.z = PI / 2
	_board(mount, Vector3(0, 1.82, 0.27), 0, "↑   ARKA KULÜBE", 1.22)
	_collider(mount, Vector3(0, 1.26, 0.15), Vector3(0.88, 2.52, 0.30))
	_rear_target = _target(mount, Vector3(0, 1.28, 0.22), Vector3(1.25, 2.55, 0.38), "rear_up", "Arka kulübeye çık")
	_rear_cover = _mount(mount, Vector3(0, 0, 0.32))
	for i in 7:
		_round(_rear_cover, Vector3((i - 3) * 0.18, 1.3, 0), 0.059, 2.6, "rust")
	_board(_rear_cover, Vector3(0, 1.45, 0.06), 0, "TECRİT  /  KİLİTLİ", 1.24)
	_box(_rear_cover, Vector3(0, 1.27, 0), Vector3(1.2, 0.05, 0.05), "off")
	block_rear(false)


func block_rear(value: bool) -> void:
	if _rear_cover != null:
		_rear_cover.visible = value
		_rear_target.set_meta("interaction_label", "Geçit kapalı" if value else "Arka kulübeye çık")

