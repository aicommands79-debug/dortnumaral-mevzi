extends SceneTree
## Physical navigation, hiding and persistent containment regression test.
const Tunnels := preload("res://scripts/ten/Tunnels.gd")
const Guard := preload("res://scripts/ten/Guard.gd")
const Maze := preload("res://scripts/ten/TunnelMaze.gd")

var halls := Tunnels.new()
var guard := Guard.new()
var errors := 0
var scares := 0
var attacks := 0
var breaches := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1


func _run() -> void:
	root.add_child(halls)
	halls.position.y = -12.0
	root.add_child(guard)
	guard.set_physics_process(false)
	halls.scare.connect(func() -> void: scares += 1)
	halls.caught.connect(func() -> void: attacks += 1)
	halls.breach.connect(func() -> void: breaches += 1)
	for night in [1, 2, 3, 4, 5, 6, 10]:
		halls.setup(night)
		await physics_frame
		await physics_frame
		var block := halls._works
		var expected := 7 if night <= 3 else (10 if night == 4 else (13 if night == 5 else 15))
		check(block.rooms == expected and block.routes.get_point_count() == expected + 1, "open rooms %d" % night)
		for room in range(1, expected + 1):
			check(block.routes.get_id_path(0, room).size() > 1, "reachable %d" % room)
		check(block.routes.has_point(15) == (night >= 6), "rear route %d" % night)
		for edge: Array in [[0, 1]] + Maze.LINKS:
			if edge[0] > expected:
				continue
			var start := block.routes.get_point_position(edge[0])
			var finish := block.routes.get_point_position(edge[1]) if edge[1] <= expected else start + block._future_direction(edge[0], edge[1]) * Maze.SPACING
			var axis := start.direction_to(finish)
			guard.arrive(halls.to_global(start + Vector3.UP * 0.04), true)
			var motion := finish - start
			if edge[1] in Maze.CELLS:
				motion -= axis * 1.46
			check(guard.test_move(guard.global_transform, motion) == (edge[1] > expected), "night %d | passage %s" % [night, str(edge)])
		guard.enabled = true
		for id: String in block.shelters:
			var frame: Node3D = block.shelters[id].frame
			guard.arrive(frame.to_global(Vector3(0, 0.04, 1.34)), true)
			guard.look_toward(frame.to_global(Vector3(0, 1.4, 0.45)))
			guard._update_focus()
			check(guard.focus_id == id, "focus %s" % id)
			check(not guard.test_move(guard.global_transform, Vector3.UP * 0.08, null, 0.001, true), "space at %s" % id)
		if night == 5:
			halls.tick(150.0, guard, false, true)
			check(halls.escaped.is_empty(), "breach waits for combat lull")
			halls.tick(0.1, guard, false)
			check(halls.escaped == [6] and breaches == 1, "first breach")
			check(block.cells[6].marks.visible and not block.cells[6].subject.visible, "empty cell")
			check(block.cells[10].subject.visible, "other inmates remain")
		if night >= 6:
			guard.arrive(halls.rear_return_point(), true)
			guard.look_toward(halls.to_global(Maze.REAR + Vector3(0, 1.42, Maze.HALF)))
			guard._update_focus()
			check(guard.focus_id == "rear_up", "rear ladder")
			halls.set_blocked(true)
			check(halls.interact(guard.focus_id, guard), "rear sealed")
			halls.set_blocked(false)
			check(not halls.interact(guard.focus_id, guard), "rear accessible")
	halls.setup(7, [6.0, 6, 43])
	await physics_frame
	await physics_frame
	check(halls.escaped == [6] and halls._hunter != null, "restored one escapee")
	var frame: Node3D = halls._works.shelters.locker_1.frame
	guard.arrive(frame.to_global(Vector3(0, 0.04, 1.4)), true)
	guard.set_torch(true)
	halls._occupied = "locker_1"
	halls.interact("locker_1", guard)
	check(not halls.hidden and scares == 0, "torch inspection")
	guard.set_torch(false)
	halls.interact("locker_1", guard)
	check(scares == 1 and not halls.hidden, "locker ambush")
	halls.interact("locker_1", guard)
	guard._update_focus()
	check(halls.hidden and guard.hiding and guard.focus_id == "hide_exit", "hidden")
	for i in 250:
		halls.tick(0.1, guard)
	check(not halls.is_hunting() and attacks == 0, "undetected")
	check(halls._step_index > 10, "patrol left tracks")
	halls.interact("hide_exit", guard)
	check(not halls.hidden and not guard.hiding, "released")
	halls._hunter.position = halls._works.routes.get_point_position(1) + Vector3.UP
	guard.arrive(halls.to_global(halls._works.routes.get_point_position(1) + Vector3(0, 0.04, 0.9)), true)
	halls.tick(0.1, guard)
	check(halls.is_hunting() and attacks == 0, "reaction window")
	for i in 38:
		halls.tick(0.1, guard)
	check(attacks == 1, "failed to flee")
	guard.queue_free()
	halls.queue_free()
	await process_frame
	await create_timer(0.85).timeout
	print("TEN TUNNELS: ", errors, " errors")
	quit(1 if errors else 0)

