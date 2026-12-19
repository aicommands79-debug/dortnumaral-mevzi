extends SceneTree
## Exercise the campaign's second watch post and shared camera rig without touching saves.

const Yard := preload("res://scripts/ten/Yard.gd")
const Guard := preload("res://scripts/ten/Guard.gd")
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		push_error(label)


func _run() -> void:
	var world := Yard.new()
	var guard := Guard.new()
	root.add_child(world)
	root.add_child(guard)
	guard.set_physics_process(false)
	guard.enabled = true
	world.set_watch_night(6)
	guard.arrive(world.rear_spawn, false)
	await physics_frame
	await physics_frame
	check(world.security_cameras.size() == 10, "Ten live mounts")
	check(world.monitor_screens.size() == 2, "One receiver mesh in each booth")
	var env := world.get_world_3d().environment
	check(env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH and env.fog_depth_end <= 50, "Tree line cutoff")
	check(not guard.test_move(guard.global_transform, Vector3.UP * 0.02, null, 0.001, true), "Clear rear spawn")
	check(guard.test_move(guard.global_transform, Vector3.DOWN * 0.1), "Solid floor")
	for id in ["rear_down", "monitor", "control", "lamp", "rear_log", "curtain_0", "curtain_1", "curtain_2", "thermos", "logbook", "radio", "seat"]:
		var aimed := false
		for node: StaticBody3D in world.find_children("*", "StaticBody3D", true, false):
			if node.get_meta("interaction_id", "") != id or node.global_position.z < 60:
				continue
			guard.look_toward(node.global_position)
			guard._update_focus()
			aimed = guard.focus_id == id
			break
		check(aimed, "Rear booth focus from spawn: " + id)
	for index in 10:
		var mount := world.security_cameras[index]
		check((-mount.basis.z).dot(mount.origin.direction_to(world.AIM[index])) > 0.999, "Camera aim %d" % index)
		world.set_forest("scribe", index, 0.3)
		check(world._visitors.scribe.visible, "Kâtip on %d" % index)
	world.set_forest("still", 9, 0.0)
	var first_position: Vector3 = world._visitors.still.position
	world.set_forest("still", 5, 0.36)
	check(first_position.distance_to(world._visitors.still.position) > 10, "Duran moves between cameras")
	world.set_forest("echo", 6, 0.5)
	world.set_forest("crown", 7, 0.8)
	world.set_forest("phantom", 8, 0.7)
	world.set_forest("phantom", 8, -1)
	check(not world._visitors.phantom.visible and world._visitors.echo.visible, "Independent apparitions")
	world.set_apparition(true, true)
	check(world._visitors.glass.position.distance_to(guard.position) < 3, "Figure outside rear glass")
	world.set_breach(0.12)
	check(world._visitors.intruder.position.z < 0, "Intrusion starts at the front")
	world.set_breach(0.48)
	check(not world._visitors.intruder.visible, "Concealed in tunnel")
	world.set_breach(0.92)
	check(world._visitors.intruder.position.z > 60 and world._latch.rotation.x < 0, "Breach reaches rear post")
	world.set_trap(false, true)
	check(world._hatch_stain.visible, "Handprints during warning")
	world.clear_contacts()
	check(not world._hatch_stain.visible and is_zero_approx(world._latch.rotation.x), "Door reset")
	for actor in world._visitors.values():
		check(not actor.visible, "No stale visitors after reset")
	world.queue_free()
	guard.queue_free()
	await process_frame
	print("TenWorld errors: ", errors)
	quit(1 if errors else 0)
