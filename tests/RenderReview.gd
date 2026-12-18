extends SceneTree

# Opt-in render review. Never load a user's save or capture the pointer.
const Scene := preload("res://scenes/Main.tscn")
var game
var folder := ""
var errors := 0

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--no-save") or DisplayServer.get_name() == "headless":
		quit(2)
		return
	folder = OS.get_environment("MEVZI_CAPTURE")
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		quit(2)
		return
	_run.call_deferred()

func _run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	await _shot("Menu", 12)
	game.start_night(1)
	game.set_process(false)
	game.world.set_watch_night(1)
	game.world.set_memory_stage(1)
	game.hud.clear_message()
	await _shot("Kulube")
	game.player.look_toward(Vector3(0.42, 0.9, -0.58))
	await _shot("Bardak")
	game.world.set_memory_stage(2)
	await _shot("Halka")
	game.start_night(2)
	game.hud.clear_message()
	game.player.look_toward(Vector3(0.0, 1.54, -2.0))
	await _shot("Yagmur", 30)
	game.start_night(3)
	game.player.look_toward(Vector3(0.0, 1.4, -2.0))
	game.hud.clear_message()
	await _shot("Sis")
	await _story()
	game.audio.set_shift(false)
	game.queue_free()
	await process_frame
	await create_timer(0.35).timeout
	quit(errors)

func _story() -> void:
	game.start_night(1)
	game.set_process(false)
	for index in 420:
		game.advance_shift(0.25)
	game._show_monitor()
	game._change_channel(4, false)
	for index in 10:
		game.advance_shift(0.25)
		game.network.drive(0.25)
		await process_frame
	game._process(0.0)
	await _shot("Kamera")
	game._return_to_watch()
	game._open_case()
	await _shot("Dosya")
	game._return_to_watch()
	for index in 200:
		game.advance_shift(0.25)
	game._open_case()
	await _shot("Karar")
	game._return_to_watch()
	game._show_journal()
	await _shot("Defter")
	game._return_to_watch()
	game._begin_report()
	await _shot("Telsiz")
	game._return_to_watch()
	game._pause_screen()
	game._settings()
	await _shot("Ayarlar")
	game.options.video()
	await _shot("Goruntu")
	game._return_to_watch()
	game.start_night(2)
	game.advance_shift(0.25)
	for index in 660:
		game.advance_shift(0.25)
	game._open_case()
	await _shot("Bant")
	game._return_to_watch()
	game.start_night(4)
	for index in 1280:
		game.advance_shift(0.25)
		if game.apex.phase == "warning" and game._light:
			for i in 3:
				game._interact("curtain_%d" % i)
			game._interact("lamp")
	game._start_escape()
	await _shot("Kisla", 18)
	var layout = game.escape_scene._layout
	var locker: Node3D = layout.lockers[5]
	game.escape_scene._player.global_position = layout.locker_approach(locker)
	game.escape_scene._player.global_rotation.y = locker.global_rotation.y + PI
	await _shot("Dolap", 10)
	game.escape_scene.finished.emit(true)
	await process_frame

func _shot(label: String, frames := 6) -> void:
	if game.mode == "watch":
		game._process(0.0)
	var start := Time.get_ticks_usec()
	for index in frames:
		await RenderingServer.frame_post_draw
	var ms := (Time.get_ticks_usec() - start) * 0.001 / frames
	var img := root.get_texture().get_image()
	if img == null or img.save_png(folder.path_join(label + ".png")) != OK:
		errors += 1
	print("REVIEW %s   %.2f ms/frame   draws %s" % [label, ms, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
