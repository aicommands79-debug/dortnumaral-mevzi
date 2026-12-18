extends SceneTree

const Escape := preload("res://scenes/BarracksEscape.tscn")
const Layout := preload("res://scripts/escape/BarracksLayout.gd")
const Prowler := preload("res://scripts/escape/WardProwler.gd")

var failures: int = 0
var outcome: Array[bool] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var escape := Escape.instantiate() as Node3D
	escape.set("survival_seconds", 5.0)
	escape.position.z = 160.0
	escape.connect("finished", _record_outcome)
	root.add_child(escape)
	await _physics_frames(14)
	var layout := escape.get("_layout") as Layout
	var player := escape.get("_player") as CharacterBody3D
	var pursuers: Array = escape.get("_prowlers")
	var pursuer := pursuers[0] as Prowler
	_expect(player.global_position.distance_to(layout.world_cell(Layout.SPAWN)) < 0.1, "spawn translated into offset scene")
	_expect(pursuer.global_position.distance_to(layout.world_cell(pursuer.patrol[0])) > 0.07, "enemy patrol moves in world space")
	for locker: Node3D in layout.lockers:
		_expect(layout.route(layout.world_cell(Layout.SPAWN), layout.locker_approach(locker)).size() > 1,
			"locker has a walkable approach from entry")
	var hiding_place := layout.lockers[5]
	player.global_position = layout.locker_approach(hiding_place)
	player.global_rotation.y = hiding_place.global_rotation.y + PI
	await _physics_frames(10)
	_press_interact(escape)
	await _physics_frames(3)
	_expect(escape.get("_hidden_locker") == hiding_place, "interact hides while looking at close locker")
	_press_interact(escape)
	await _physics_frames(3)
	_expect(escape.get("_hidden_locker") == null, "interact can leave locker")
	_expect(player.global_position.distance_to(layout.locker_approach(hiding_place)) < 0.2, "leaving restores the player's safe position")
	await _physics_frames(230)
	_expect(pursuer.global_position.distance_to(layout.world_cell(pursuer.patrol[0])) > 4.0,
		"patrol leaves the starting room through its doorway")
	await _physics_frames(255)
	_expect(outcome == [true], "reinforcement timer emits exactly one successful ending")
	escape.queue_free()
	await process_frame

	outcome.clear()
	escape = Escape.instantiate() as Node3D
	escape.connect("finished", _record_outcome)
	root.add_child(escape)
	await _physics_frames(4)
	layout = escape.get("_layout") as Layout
	player = escape.get("_player") as CharacterBody3D
	pursuers = escape.get("_prowlers")
	pursuer = pursuers[0] as Prowler
	var listener := pursuers[1] as Prowler
	_expect(pursuer.role != listener.role, "the bright-eyed ambusher and the listener use separate roles")
	var noisy_end := layout.world_cell(Vector2i(10, 6))
	var quiet_end := layout.world_cell(Vector2i(5, 6))
	pursuer.global_position = quiet_end
	listener.global_position = quiet_end
	pursuer.rotation.y = PI * 0.5
	listener.rotation.y = PI * 0.5
	pursuer.call("_perceive", 29.0, noisy_end, 1.6, null, 9.6, false)
	listener.call("_perceive", 29.0, noisy_end, 1.6, null, 9.6, false)
	_expect(pursuer.mode == Prowler.Mode.PATROL and listener.mode == Prowler.Mode.SEARCH,
		"the listener investigates distant footsteps while the ambusher does not")
	pursuer.global_position = layout.world_cell(Vector2i(8, 6))
	pursuer.rotation.y = PI
	for sample: int in range(5):
		pursuer.call("_perceive", 13.0 + sample * 0.1, layout.world_cell(Vector2i(8, 8)), 1.6, null, 0.0, true)
	_expect(is_zero_approx(pursuer.awareness), "an intervening wall blocks visual confirmation")
	var aisle := layout.world_cell(Vector2i(4, 6))
	player.global_position = aisle
	pursuer.global_position = aisle + Vector3(0.0, 0.0, -0.52)
	escape.set("elapsed", 14.0)
	await _physics_frames(20)
	_expect(pursuer.mode == Prowler.Mode.WINDUP and outcome.is_empty(), "close visual contact telegraphs the strike")
	await _physics_frames(37)
	_expect(escape.get("_ending") and outcome.is_empty(), "capture starts its presentation before handing control back")
	await _physics_frames(150)
	_expect(outcome == [false], "physical threat contact plays out then emits exactly one failed ending")
	escape.queue_free()
	await process_frame
	print("Barracks escape checks completed with %d failure(s)." % failures)
	quit(1 if failures > 0 else 0)


func _record_outcome(survived: bool) -> void:
	outcome.append(survived)


func _press_interact(escape: Node3D) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	escape.call("_unhandled_input", event)


func _physics_frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _expect(passed: bool, detail: String) -> void:
	if not passed:
		failures += 1
		push_error("Barracks escape: %s" % detail)
