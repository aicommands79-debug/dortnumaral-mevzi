extends SceneTree
## Estimate connected floor area on a 25 cm grid with the standing guard's collision capsule.
const Tunnels := preload("res://scripts/ten/Tunnels.gd")
const STEP := 0.25
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var halls := Tunnels.new()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.add_child(halls)
	halls.setup(10)
	await physics_frame
	await physics_frame
	var space := halls.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.19
	capsule.height = 1.38
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	var pending: Array[Vector2i] = [Vector2i(0, 12)]
	var checked := {}
	var old := 0
	var count := 0
	while not pending.is_empty():
		var current: Vector2i = pending.pop_back()
		if checked.has(current):
			continue
		checked[current] = true
		var point := Vector3(current.x * STEP, 0.72, current.y * STEP)
		if absf(point.x) > 21 or point.z < 0 or point.z > 43:
			continue
		query.transform = Transform3D(Basis.IDENTITY, point)
		if not space.intersect_shape(query, 1).is_empty():
			continue
		count += 1
		# The original gallery ended at the 20 m wall. Including its threshold
		# in the baseline slightly overestimates the previous playable floor.
		if point.z <= 20:
			old += 1
		for offset: Vector2i in DIRECTIONS:
			pending.append(current + offset)
	# Reserve a conservative 12 m² for the existing front booth in both totals.
	var baseline := old * STEP * STEP + 12.0
	var expanded := count * STEP * STEP + 12.0
	print("TEN AREA: %.1f vs %.1f m², %.2fx" % [baseline, expanded, expanded / baseline])
	halls.queue_free()
	await process_frame
	await create_timer(0.85).timeout
	quit(0 if old > 0 and expanded >= 3 * baseline else 1)
