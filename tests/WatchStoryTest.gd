extends SceneTree

const Scene := preload("res://scenes/Main.tscn")
const Archive := preload("res://scripts/WatchArchive.gd")
const Prefs := preload("res://scripts/WatchPreferences.gd")

var game
var failures := 0
var passed := 0

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--no-save"):
		quit(2)
		return
	_run.call_deferred()

func _run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	await process_frame
	_expect(_files() == true, "archive test completed")
	_expect(_schedules() == true, "schedule test completed")
	_expect(await _play() == true, "story test completed")
	game.audio.set_shift(false)
	game.queue_free()
	await process_frame
	await create_timer(0.24).timeout
	print("Watch story: %d passed, %d failures." % [passed, failures])
	quit(1 if failures else 0)

func _files() -> bool:
	var prefix := "user://test17_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var path := prefix + ".cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("watch", "night", 4)
	cfg.set_value("watch", "trust", 0)
	_expect(cfg.save(path) == OK and Archive.read(path).night == 4, "legacy save at zero trust")
	_expect(Archive.write(path, 5, 25, {"choice_1": "file"}) == OK, "upgrade")
	_expect(Archive.read(path).evidence.choice_1 == "file", "progress restored")
	_expect(Archive.write(path, 6, 44, {}) == OK, "rotate an existing backup")
	var invalid := ConfigFile.new()
	invalid.set_value("watch", "night", "bad")
	invalid.save(path)
	_expect(Archive.read(path).night == 5, "semantically invalid primary falls back")
	_expect(Archive.write(path, 7, 45, {}) == OK and Archive.read(path + ".bak").night == 5, "retain good backup")
	var prefs := Prefs.new()
	prefs.capture = "interact"
	_expect(not prefs.bind_key(KEY_ESCAPE) and prefs.bind_key(KEY_J) and prefs.keys.journal == KEY_E, "reserved key rejected and collision swapped")
	prefs.values.master = 0
	prefs.values.text = 120
	_expect(prefs.save(prefix) == OK, "settings saved")
	var other := Prefs.new()
	other.load_settings(prefix)
	_expect(other.keys.interact == KEY_J and other.values.master == 0 and other.values.text == 120, "settings round trip")
	for suffix in ["", ".cfg", ".cfg.bak", ".cfg.tmp"]:
		if FileAccess.file_exists(prefix + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(prefix + suffix))
	return true

func _schedules() -> bool:
	var night := NightManager.new()
	for i in range(1, 126):
		night.start_night(i)
		var first := night._schedule.duplicate(true)
		night.start_night(i)
		_expect(first == night._schedule, "deterministic night %d" % i)
		var previous := -1.0
		var ok := true
		for event: Dictionary in first:
			ok = ok and event.start > previous and event.ends_at <= 360.01
			if event.kind == "apex":
				ok = ok and i != 2 and (event.start + 38.0 < 320.0)
			if i <= 3 and event.kind == "wire":
				ok = ok and (event.ends_at < 97.0 or event.start > 202.0)
			previous = event.start
		_expect(ok, "non-conflicting schedule %d" % i)
	night.free()
	return true

func _play() -> bool:
	game._brief_story()
	game._play_slot(true)
	game._show_journal()
	game.advance_shift(60.0)
	_expect(paused and is_zero_approx(game.night.elapsed), "journal freezes watch")
	game._return_to_watch()
	_expect(not paused, "journal releases pause")
	game._pause_screen()
	game._settings()
	game.options.comfort()
	game.options._set_value(120, "text")
	game.options.bindings()
	game.options._capture("interact")
	game.options.receive(KEY_T)
	_expect(game.hud.interact_key == "T" and game.player.keys.interact == KEY_T, "input prompts and controller agree")
	game.options._reset_keys()
	game.options.show_menu()
	game.options.close()
	_expect(paused and game._dialog == "pause", "settings return to pause")
	game._return_to_watch()
	for i in range(1, 4):
		if i > 1:
			game._play_slot(true)
		_expect(game.night.night_number == i, "correct chapter %d" % i)
		_advance(91.0)
		_expect(game.story.stage == 1, "cup appears on night %d" % i)
		await physics_frame
		await physics_frame
		game.player.camera.look_at(Vector3(0.57, 0.89, -0.526))
		game.player._update_focus()
		_expect(game.player.focus_id == "memory", "cup ray target")
		game._interact("memory")
		_expect(game.story.found and game._dialog == "case" and paused, "inspect evidence")
		game.story.choose("file")
		_expect(game.story.decision == "", "early decision unavailable")
		game._return_to_watch()
		_advance(14.0)
		game._show_monitor()
		game._change_channel(4, false)
		_advance(2.0)
		_expect(game.story.observed and game.network.archive_signal, "south camera owns apparition")
		_expect(not game.player.camera.get_cull_mask_value(4) and game.network.cameras[4].get_cull_mask_value(4), "apparition layer")
		game._change_channel(3, false)
		_advance(1.0)
		_expect(game.story.stage == 2 and not game.network.archive_signal, "cup leaves ring")
		game._return_to_watch()
		_advance(53.0)
		game._open_case()
		game.story.choose("file")
		_expect(not paused and game.story.decision == "file", "choice recorded")
		_advance(200.0)
		_expect(game.mode == "dawn" and game._saves[true].night == i + 1, "dawn autosave")
		game._process(2.6)
		_expect(game._dialog == "debrief", "debrief visible")
		await process_frame
	_expect(game._saves[false].is_empty(), "campaign save untouched")
	game._epilogue()
	_expect(game.mode == "epilogue" and game.story.evidence.ending == "delivered", "witness ending")
	_expect(game._collected_endings() == ["delivered"], "completed short story is replayable in the archive")
	game.story.start(3, {"choice_1": "file"})
	game.story.close_shift(0)
	_expect(game.story.evidence.ending == "redacted", "redacted ending")
	game.story.start(3, {})
	game.story.close_shift(0)
	_expect(game.story.evidence.ending == "loop", "loop ending")
	game._leave_watch()
	game._play_slot(true)
	_expect(game.night.night_number == 1 and game.story.evidence.is_empty(), "clean short replay")
	game._select_slot(false)
	game.start_night(4, 85)
	_advance(320)
	game._start_escape()
	await physics_frame
	_expect(game.mode == "escape" and game.escape_scene.prefs.values.text == 120, "barracks receives preferences")
	var locker: Node3D = game.escape_scene._layout.lockers[5]
	game.escape_scene._nearby_locker = locker
	game.escape_scene._switch_hiding()
	_expect(game.escape_scene.archive_found, "locker 17 tag discovered")
	game.escape_scene.finished.emit(true)
	_expect(game.mode == "dawn" and game._checkpoint_evidence.get("tag", false), "escape saves tag")
	game._checkpoint_night = 100
	game.start_night(100)
	_advance(50.5)
	game._show_terminal()
	game._send_tag()
	_advance(23.5)
	_expect(game.night.night_number == 101 and game.story.evidence.get("tag_sent", false), "tag attached to 100th night uplink")
	return true

func _advance(seconds: float) -> void:
	var remaining := seconds
	var prepared := false
	while remaining > 0.0:
		var dt := minf(0.25, remaining)
		game.advance_shift(dt)
		if game.apex.phase == "warning" and not prepared:
			prepared = true
			for index in 3:
				game._interact("curtain_%d" % index)
			game._interact("lamp")
		remaining -= dt

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
	else:
		passed += 1
