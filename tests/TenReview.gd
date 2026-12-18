extends SceneTree

const Scene := preload("res://scenes/TenNights.tscn")
const Main := preload("res://scenes/Main.tscn")
var game
var folder := ""

func _initialize() -> void:
	folder = OS.get_environment("MEVZI_CAPTURE")
	if not OS.get_cmdline_user_args().has("--no-save") or DisplayServer.get_name() == "headless" or folder.is_empty():
		quit(2)
		return
	_run.call_deferred()

func _run() -> void:
	game = Main.instantiate()
	root.add_child(game)
	await _shot("Menu", 16)
	game.audio.set_title(false)
	game.queue_free()
	await process_frame
	game = Scene.instantiate()
	root.add_child(game)
	await _shot("Brief")
	game.start(1)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _shot("Giris")
	game._interact("tunnel_up")
	game.hud.clear_message()
	await _shot("Kulube")
	game._interact("tunnel_down")
	await _shot("Tunel")
	game.start(5)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game._interact("tunnel_up")
	game.shift._events.clear()
	game.shift._spawn("fence")
	game._monitor()
	await _shot("Cit",15)
	game._board()
	await _shot("Panel")
	game._action("fence")
	await _shot("Akim")
	game._resume()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.shift._spawn("pit")
	game.shift.active.pit.age = 15
	game._monitor()
	game._channel(1,false)
	await _shot("Tuzak",24)
	game._board()
	game._action("pit")
	game._resume()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.shift._spawn("soldier")
	game._monitor()
	game._channel(2,false)
	await _shot("Er",24)
	game._resume()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game._interact("tunnel_down")
	game.player.global_position = Vector3(1.3, -11.94, 8.0)
	game.player.look_toward(Vector3(6,-11.35,8))
	game.shift._spawn("slow")
	game.hud.clear_message()
	await _shot("Koridor",21)
	game.start(10)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game._interact("tunnel_up")
	game.shift._events.clear()
	game.shift._spawn("apex")
	game._monitor()
	game._channel(3,false)
	await _shot("Kule",20)
	game._resume()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.shift._finish("apex")
	game.shift.elapsed = 644.97
	await _shot("Telefon",30)
	game.shift.phone_time = 75
	await _shot("Hat")
	game._action("help")
	await _shot("Kusatma",14)
	while game._beat < 3.5:
		await process_frame
	await _shot("Destek")
	while game._beat < 7.6:
		await process_frame
	await _shot("Safak")
	game.start(10)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.shift._events.clear()
	game.shift.elapsed = 644.98
	await _shot("Kusatma2",12)
	game._action("escape")
	while game._beat < 1.76:
		await process_frame
	await _shot("Yikim",2)
	while game._beat < 2.87:
		await process_frame
	await _shot("Korku",2)
	game.audio.set_shift(false)
	game.queue_free()
	await process_frame
	await create_timer(0.35).timeout
	quit()

func _shot(title: String, frames := 8) -> void:
	for i in frames:
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(folder.path_join(title + ".png"))
	print("Captured ", title)
