extends SceneTree
## Exercise the new rule boundaries and both booths without touching the player's save.
const Scene := preload("res://scenes/TenNights.tscn")
const Campaign := preload("res://scripts/ten/Campaign.gd")
const Watch := preload("res://scripts/ten/NightWatch.gd")
const Shift := preload("res://scripts/ten/Shift.gd")
const Archive := preload("res://scripts/WatchArchive.gd")
var errors := 0
var scares: Array[String] = []
var losses: Array[String] = []
var game: Campaign

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--no-save"):
		quit(2)
		return
	_rules()
	_play.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1

func _rules() -> void:
	var w := Watch.new(9, 17)
	var s := Shift.new(9, false, 6)
	w.jump.connect(func(kind: String) -> void: scares.append(kind))
	w.lost.connect(func(kind: String) -> void: losses.append(kind))
	check(w.REAL == [0,30,40,45,50,55,60,70,80,90,95], "fear weights")
	w.power(44.99, true)
	check(w.can_view(), "cut off too early")
	w.power(0.01, true)
	check(w.energy == 0 and not w.can_view(), "drain")
	w.power(90, false)
	check(is_equal_approx(w.energy, 1.0) and w.can_view(), "recharge")
	w.power(33, true)
	w.malfunction()
	check(w.fault and not is_equal_approx(w.charge(), w.energy), "false reading")
	w.damaged = true
	var before := w.energy
	w.power(9, false)
	check(w.energy < before + 0.1, "damaged charger")
	w.restore()
	check(not w.damaged and not w.fault and w.charge() == w.energy, "meter repair")
	w.begin_visit("still", false)
	w._last_view = 9
	w._visit(0.3, 6, false, false, false)
	check(w.channel == 5, "Duran did not move")
	w._visit(3.0, 5, false, false, false)
	check(w.visitor.is_empty(), "hold lens")
	w.begin_visit("echo", false)
	w._visit(4.2, -1, true, false, false)
	check(w.visitor == "echo", "blind echo")
	w._visit(0.25, 6, false, false, false)
	w._visit(4.1, -1, true, false, false)
	check(w.visitor.is_empty(), "silent receiver")
	w.begin_visit("crown", false)
	var deadline := w.remaining
	w._visit(6.2, -1, false, false, true)
	check(deadline == w.remaining, "urgent order priority")
	w._visit(3, -1, false, true, false)
	check(w.visitor.is_empty(), "darkness")
	for kind: String in ["still", "echo"]:
		w.begin_visit(kind, false)
		w._visit(w.remaining + 1.0, -1, true, false, false)
	check(scares == ["still"] and losses == ["echo"], "forest strikes")
	w._write(8)
	w._rush = true
	w._watcher(2.0, 8, false)
	check(w.inscription == "GÖZLERİNİ ÇEK", "scribe warning")
	w._watcher(0.1, 7, false)
	check(w.inscription == "" and scares.size() == 1, "look away")
	w.watched[8] = 40.0
	w._write(8)
	w._rush = true
	w._watcher(4.2, 8, false)
	check(scares.back() == "scribe" and w.surge == 1.0 and w.trauma == 14, "scribe jump")
	w.tick(14.0, s, "", 8, false)
	check(w.surge == 0.0 and w.trauma == 14, "lingering fear")
	s._events.clear()
	s.in_tunnel = true
	s.sheltered = true
	s._spawn("fast")
	s.tick(24)
	check(s.phase == "watch" and not s.active.has("fast"), "locker vs runner")
	s._spawn("fence")
	s.tick(96)
	check(s.phase == "ended", "locker protects against forest")

func key(code: int) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = code
	press.keycode = code
	press.pressed = true
	root.push_input(press, true)
	press.pressed = false
	root.push_input(press, true)

func _play() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	var scratch := OS.get_cache_dir().path_join("receiver-%d.cfg" % Time.get_ticks_usec())
	game._save_path = scratch
	game._save_enabled = true
	game.start(5)
	game._interact("rear_up")
	check(game.underground and not game.rear, "early rear travel")
	game.tunnels._release_cell()
	check(Archive.read(scratch).evidence.escaped == [6], "escape on disk")
	game.start(6)
	check(game.tunnels.escaped == [6], "persistent escape")
	await physics_frame
	game._interact("rear_up")
	check(game.rear and not game.underground and game.player.position.is_equal_approx(game.world.rear_spawn), "rear post")
	game._interact("rear_log")
	check(Archive.read(scratch).evidence.rear_log, "rear note on disk")
	game._interact("rear_down")
	check(game.underground and game.player.position.is_equal_approx(game.tunnels.rear_return_point()), "return stairs")
	game._interact("rear_up")
	game.shift._events.clear()
	var w := game.watch
	w._event_time = 300.0
	w.trap_time = 13.0
	for i in 10:
		key(KEY_1 + i if i < 9 else KEY_0)
		check(game.console.monitor_open and game.network.selected == i, "key %d" % i)
	key(KEY_RIGHT)
	check(game.network.selected == 0 and w.energy == 1.0, "channel wrap")
	key(KEY_LEFT)
	check(game.network.selected == 9, "backwards wrap")
	game._process(2.0)
	check(w.directive().contains("kapanıyor") and not w.trapped, "early warning")
	game._process(43.0)
	check(w.trapped and not game.console.monitor_open and game.player.enabled, "trapped and power down")
	game._interact("rear_down")
	check(game.rear, "rear hatch bypass")
	key(KEY_1)
	check(not game.console.monitor_open, "power bypass")
	game._process(90.0)
	w.malfunction()
	game._board()
	game.console._buttons.repair.pressed.emit()
	check(not w.fault and w.energy == 1.0, "repair from panel")
	game._resume()
	game.shift._spawn("fence")
	var limit: float = game.shift.active.fence.limit
	game._process(limit - 0.05)
	game._process(0.1)
	check(game.mode == "watch" and w.invasion >= 0.0, "front infiltration")
	if w.invasion < 0.35:
		game._process(14.0)
	game._board()
	game.console._buttons.seal.pressed.emit()
	check(w.invasion < 0 and w.trauma == 0, "seal defense")
	game._resume()
	w.begin_invasion()
	game._process(40.0)
	check(w.trauma > 0 and game.player.fright > 0 and game.player.pulse > 100.0, "rear assault")
	game.shift.elapsed = 719.8
	game._process(0.3)
	check(game._outcome == "dawn", "survive while trapped")
	game.start(7)
	check(not game.watch.trapped and game.watch.trauma == 0 and game.tunnels.escaped.has(6), "next shift")
	game.start(10)
	game._interact("rear_up")
	game.shift._events.clear()
	game.shift.elapsed = 644.95
	game._process(0.1)
	check(game.mode == "phone" and game.rear and game.world._subjects.swarm.position.z > 60, "rear siege")
	game._process(75.0)
	game._action("help")
	check(game._outcome == "help", "rear rescue")
	game.audio.set_shift(false)
	game.queue_free()
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(scratch + suffix):
			DirAccess.remove_absolute(scratch + suffix)
	await process_frame
	await create_timer(0.85).timeout
	print("TEN WATCH: ", errors, " errors")
	quit(1 if errors else 0)
