extends SceneTree

# Capture at the project's native aspect, --fixed-fps 30 --write-movie <scratch>/mevzi.avi -- --no-save.
# Shots use the live world, player camera, archive, security feed and original score.
const Scene := preload("res://scenes/Main.tscn")
const FPS := 30
const CUTS := [0, 135, 264, 363, 537, 627, 768, 873, 1050]
const DESK := Vector3(0.57, 0.93, -0.526)
const DOOR := Vector3(0.44, 1.43, 1.12)
var game
var camera: Camera3D
var fade := ColorRect.new()
var overlay := CanvasLayer.new()
var cue := Label.new()
var copy := Label.new()


func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--no-save") or OS.get_environment("MEVZI_CAPTURE").is_empty():
		quit(2)
		return
	_capture.call_deferred()


func _capture() -> void:
	root.gui_disable_input = true
	game = Scene.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_input(false)
	game.set_process_unhandled_input(false)
	game._select_slot(true)
	game.start_night(2)
	game.player.set_physics_process(false)
	game.hud.set_hud_visible(false)
	camera = game.player.camera
	overlay.layer = 40
	root.add_child(overlay)
	overlay.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_type(cue, game.hud._mono, 21, Color("#efb16b"))
	_type(copy, game.hud._serif, 43, Color("#f3e9d2"))
	game.audio.set_mix(1, 1, 1, 1)
	game.audio.set_title(true)
	for shot in CUTS.size() - 1:
		_cut(shot)
		var frames: int = CUTS[shot + 1] - CUTS[shot]
		for i in frames:
			var t := i / float(frames)
			var left := (frames - 1 - i) / float(FPS)
			var seconds := i / float(FPS)
			_camera(shot, smoothstep(0.0, 1.0, t))
			_actions(shot, i)
			var incoming := 1.05 if shot in [0, 7] else (0.05 if shot in [3, 4] else 0.38)
			var outgoing := 1.0 if shot == 7 else (0.04 if shot in [2, 3] else 0.33)
			var opacity := smoothstep(0.0, incoming, seconds) * smoothstep(0.0, outgoing, left)
			fade.color = Color(0.007, 0.015, 0.015, 1.0 - opacity)
			cue.modulate.a = smoothstep(0.27, 0.93, seconds) * smoothstep(0.15, 0.53, left)
			copy.modulate.a = smoothstep(0.45, 1.19, seconds) * smoothstep(0.15, 0.53, left)
			game.audio.tick(1.0 / FPS, 112.0 if shot in [3, 4] else 74.0)
			game.network.drive(1.0 / FPS)
			if shot == 3:
				game.hud.update_monitor(game.network, game.CHANNELS)
			await process_frame
	quit()


func _type(label: Label, font: Font, point_size: int, tint: Color) -> void:
	overlay.add_child(label)
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", point_size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.03, 0.72))
	label.add_theme_constant_override("outline_size", 5)


func _cut(shot: int) -> void:
	cue.text = ""
	copy.text = ""
	cue.position = Vector2(110, 686)
	copy.position = Vector2(110, 726)
	match shot:
		0:
			cue.text = "00.00   /   NÖBET DEVRİ"
			copy.text = "Orman sınırı. Tek nöbetçi."
		1:
			game.audio.set_title(false)
			game.audio.story_cue("tape", DESK)
			cue.text = "47.750 MHz   /   İÇ HAT"
			copy.text = "“Çay tek kişilik.”"
		2:
			game.night.elapsed = 98.0
			game.hud.clear_message()
			game.hud.set_hud_visible(true)
			game.hud.objective("")
			game.hud.telemetry(2, "01:38", 83, false, 22, "", false, 0)
		3:
			game.story.cursor = 3
			game.story._cue("watch", "İç hat · Kamera 05.")
			game.hud.clear_message()
			game._show_monitor()
			game.audio.sfx("switch")
		4:
			game._return_to_watch()
			game.hud.set_hud_visible(false)
			game.audio.set_silence(true)
			game.audio.story_cue("knock", DOOR)
		5:
			game.audio.set_silence(false)
			game.hud.clear_message()
			game.story.open_page(2)
			game._unfreeze()
		6:
			game._return_to_watch()
			game.world.set_memory_stage(1)
			game.audio.story_cue("cup", DESK)
			copy.text = "İkinci bardak kimin?"
		7:
			game.audio.set_shift(false)
			game._show_title()
			game.hud._title.options.hide()
			game.audio.story_cue("dawn", DESK)
			cue.position = Vector2(122, 505)
			copy.position = Vector2(122, 543)
			cue.text = "DOSYA 17   /   ÜÇ GECELİK ÖYKÜ"
			copy.text = "İkinci Bardak"


func _actions(shot: int, frame: int) -> void:
	if shot == 3:
		if frame == 80:
			print("Security feed: ", game._dialog, " / ", game.network.selected, " / ", game.hud.modal_open)
		if frame == 28:
			game._change_channel(4, false)
		game.story.tick(98.0 + frame / float(FPS), 1.0 / FPS)
		game.hud.clear_message()
	if shot == 6 and frame == 55:
		game.audio.story_cue("answer", DESK)
	if shot == 7 and frame == 118:
		game.audio.set_title(false)


func _camera(shot: int, u: float) -> void:
	match shot:
		0:
			_move(Vector3(-0.08, 1.57, 0.16), Vector3(0.17, 1.49, -0.24),
				Vector3(0.1, 1.54, -5.0), 62, u)
		1, 6:
			_move(Vector3(0.48, 1.12, -0.04), Vector3(0.675, 1.038, -0.185),
				Vector3(0.59, 0.926, -0.551), 42, u if shot == 1 else 1.0 - u)
		2:
			_move(Vector3(0.18, 1.54, 0.53), Vector3(-0.09, 1.28, 0.21),
				Vector3(-0.4, 1.13, -0.64), 66, u)
		4:
			_move(Vector3(0.34, 1.47, -0.22), Vector3(0.44, 1.48, 0.32),
				Vector3(0.44, 1.48, 1.05), 51, u)
		7:
			_move(Vector3(-0.02, 1.54, 0.55), Vector3(0.04, 1.49, 0.51),
				Vector3(0.1, 1.12, -0.77), 72, u)


func _move(start: Vector3, finish: Vector3, focus: Vector3, fov: float, u: float) -> void:
	camera.global_position = start.lerp(finish, u)
	camera.look_at(focus)
	camera.fov = fov
