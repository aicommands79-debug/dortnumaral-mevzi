extends SceneTree

const Campaign := preload("res://scripts/ten/Campaign.gd")
const Scene := preload("res://scenes/TenNights.tscn")
const Archive := preload("res://scripts/WatchArchive.gd")
var game: Campaign
var errors := 0

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--no-save"):
		quit(2)
		return
	_run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		push_error(label)
		errors += 1

func _run() -> void:
	game = Scene.instantiate()
	root.add_child(game)
	var scratch := OS.get_cache_dir().path_join("ten-%d.cfg" % Time.get_ticks_usec())
	game._save_path = scratch
	game._save_enabled = true
	game.set_process(false)
	check(game.mode == "brief" and game.network.feeds.size() == 10, "initial scene")
	game._guide()
	game._back()
	game.start(1)
	await physics_frame
	game._process(1.0)
	game._pause_screen()
	game._save_enabled = false
	game.options.show_menu()
	game.options.back()
	game._save_enabled = true
	game._process(8.0)
	check(game.shift.elapsed == 1.0 and paused, "pause")
	game._resume()
	game._board()
	check(game._dialog == "local", "local panel")
	game._resume()
	game._interact("tunnel_up")
	game._journal()
	game._back()
	game._interact("tunnel_down")
	check(game.underground and game.player.global_position.y < -10, "travel")
	game._interact("tunnel_up")
	game._interact("control")
	game._action("monitor")
	game._channel(3, false)
	check(game._dialog == "monitor" and game.network.selected == 3,"feed")
	game.shift._spawn("pit")
	game._process(16.0)
	game._board()
	game._action("pit")
	check(not game.shift.active.has("pit"), "camera and board")
	game._resume()
	for n in [1,2,3,4,9,10]:
		game.start(n)
		check(Archive.read(scratch).get("night") == n,"save on arrival")
		game._interact("tunnel_up")
		game.shift._events.clear()
		game.shift._spawn("fence")
		game._process(60.0)
		check(game.mode == "finish" and game._slot == (1 if n < 3 else 3),"loss %d" % n)
		check(Archive.read(scratch).get("night") == game._slot,"checkpoint on disk")
		game._process(2.0)
		check(game.mode == "result", "loss screen")
		await process_frame
	for n in range(1,11):
		game.start(n)
		game._interact("tunnel_up")
		var s := game.shift
		if n == 10:
			game._interact("radio")
			check("devre dışı" in game._last,"commander disabled")
		for step in 1450:
			game._process(0.5)
			if game.mode != "watch":
				break
			var forest := game.watch
			if not s.urgent() and not forest.visitor.is_empty():
				match forest.visitor:
					"still", "echo":
						if forest.visitor == "echo" and forest._confirmed:
							game._resume()
						else:
							if game._dialog != "monitor":
								game._monitor()
							if game.network.selected != forest.channel:
								game._channel(forest.channel, false)
					"crown":
						game._resume()
						if game._light:
							game._interact("lamp")
			elif game._dialog == "monitor" and not s.urgent():
				game._resume()
			for kind: String in s.active.keys():
				var a: Dictionary = s.active[kind]
				if a.age < 1.0:
					continue
				if kind == "apex":
					game._resume()
					if game._light:
						game._interact("lamp")
					for i in 3:
						if not game._curtains[i]:
							game._interact("curtain_%d" % i)
					continue
				if kind == "tree":
					s.see_tree()
					continue
				if kind in ["soldier","pit"] and not a.seen:
					if game._dialog != "monitor":
						game._monitor()
					if game.network.selected != s.CHANNEL[kind]:
						game._channel(s.CHANNEL[kind], false)
					continue
				if kind == "slow" and s.cooldowns.has("retreat"):
					continue
				game._board()
				match kind:
					"slow": game._action(["gate_a","gate_b","gate_c"][a.step])
					"fast": game._action("gate_main")
					"fence","pit": game._action(kind)
					"boar": game._action("report")
					"birds": game._action("jam")
					"soldier": game._action("soldier_%02d" % a.code)
				game._resume()
			if step % 100 == 0:
				await process_frame
		if n < 10:
			check(game._outcome == "dawn" and game._slot == n+1,"night %d %s" % [n, game._outcome])
			game._process(2.0)
			game._brief()
		else:
			check(game.mode == "phone" and game.console.opened and s.command,"phone")
			game._action("help")
			check(game.mode == "phone","help locked")
			game._process(75)
			game._action("help")
			game._process(2)
			game._process(4)
			game._process(4)
			check(game._outcome == "help" and game.mode == "result","rescue")
		await process_frame
	for ending in ["escape", "fight"]:
		game.start(10)
		game.shift._events.clear()
		game.shift.elapsed = 644.99
		game._process(0.05)
		game._action(ending)
		check(Archive.read(scratch).get("night") == 3,"ending saved before animation")
		game._process(3)
		game._process(2)
		check(game._slot == 3 and game._outcome == ending and game.mode == "result", ending)
		await process_frame
	game.audio.set_shift(false)
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(scratch+suffix):
			DirAccess.remove_absolute(scratch+suffix)
	game.queue_free()
	await process_frame
	await create_timer(0.45).timeout
	print("TEN SCENE: ", errors, " errors, 10 nights, 6 deaths and 3 endings")
	quit(0 if errors == 0 else 1)
