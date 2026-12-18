extends SceneTree

# Run with --no-save. Go through actual scene transitions and public input paths.
const Main := preload("res://scenes/Main.tscn")
var errors := 0

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--no-save"):
		quit(2)
		return
	_run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		errors += 1

func key(code: int) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func _run() -> void:
	change_scene_to_packed(Main)
	await scene_changed
	var title = current_scene
	var entries := title.hud._body.get_children() as Array
	check(entries.size() == 6 and entries[0].text.begins_with("On Gece"), "new title action")
	var launch: Button = entries[0]
	launch.pressed.emit()
	await scene_changed
	var game = current_scene
	check(game.mode == "brief", "story briefing")
	root.gui_get_focus_owner().pressed.emit()
	await physics_frame
	check(game.underground and game.player.enabled, "spawn")
	key(KEY_R)
	check(game._dialog == "local", "local remote")
	key(KEY_ESCAPE)
	game._interact("tunnel_up")
	key(KEY_2)
	check(game._dialog == "monitor" and game.network.selected == 1, "monitor shortcut")
	game.shift._events.clear()
	game.shift._spawn("pit")
	game._process(18)
	key(KEY_R)
	check(game.console.opened, "open board")
	game.console._buttons.pit.pressed.emit()
	check(game._dialog == "monitor" and not game.shift.active.has("pit"), "trap and confirmation")
	key(KEY_ESCAPE)
	key(KEY_J)
	check(paused and game._dialog == "journal", "journal shortcut")
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(paused and game._dialog == "pause", "pause shortcut")
	game._home()
	await scene_changed
	check(current_scene.mode == "menu" and not paused, "menu return")
	current_scene.audio.set_title(false)
	current_scene.queue_free()
	await process_frame
	await create_timer(0.3).timeout
	print("TEN LAUNCH: ", errors, " errors")
	quit(0 if errors == 0 else 1)
