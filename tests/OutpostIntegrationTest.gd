extends SceneTree
## Run with --headless --script res://tests/OutpostIntegrationTest.gd -- --no-save.

const Scene := preload("res://scenes/Main.tscn")
const Network := preload("res://scripts/CameraNetwork.gd")
const Apex := preload("res://scripts/ApexThreat.gd")
const Siege := preload("res://scripts/Night100Director.gd")

var _failed: int = 0


func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--no-save"):
		push_error("Enter -- --no-save to protect the player's checkpoint.")
		quit(2)
		return
	await _run()
	print("Outpost integration: %d failures." % _failed)
	quit(1 if _failed else 0)


func _run() -> void:
	await process_frame
	var game = Scene.instantiate()
	root.add_child(game)
	await process_frame
	_check(game.mode == "menu", "Ana sahne menüyle başlar.")
	await _scenario(_camera_network, game)
	await _scenario(_player_targets, game)
	await _scenario(_binocular_and_tea, game)
	await _scenario(_radio_and_apex, game)
	await _scenario(_emergency_panel, game)
	await _scenario(_rotation, game)
	await _scenario(_night_100, game)
	game.queue_free()
	await process_frame
	# The audio mixer drains playback on its own real-time thread.
	var mixer_deadline := Time.get_ticks_msec() + 180
	while Time.get_ticks_msec() < mixer_deadline:
		await process_frame


func _scenario(test: Callable, game: Node) -> void:
	if await test.call(game) != true:
		_check(false, "Test tamamlanmadı: %s" % test.get_method())


func _camera_network(game) -> bool:
	game.start_night(1)
	var network: Network = game.network
	_check(network.feeds.size() == 8 and network.cameras.size() == 8, "Sekiz ayrı SubViewport ve Camera3D oluşturuldu.")
	_check(game.world.monitor_screens.size() == 1, "Kulübede tek fiziksel CRT görüntüsü var.")
	for index in range(network.feeds.size()):
		_check(network.cameras[index].get_viewport() == network.feeds[index], "Kamera %d kendi SubViewport düğümünde." % (index + 1))
		_check(network.feeds[index].find_world_3d() == game.world.get_world_3d(), "Kamera %d ortak sahneyi görüntülüyor." % (index + 1))
	game._show_monitor()
	var feed := game.hud.find_child("MonitorFeed", true, false) as TextureRect
	_check(feed != null and feed.texture == network.feeds[0].get_texture(), "Arayüz ilk kanalı tek ekrana bağlar.")
	_press(game.hud, "06")
	_check(network.selected == 5 and feed.texture == network.feeds[5].get_texture(), "Kanal düğmesi aynı ekranı değiştirir.")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_8
	key.pressed = true
	game._input(key)
	_check(network.selected == 7 and feed.texture == network.feeds[7].get_texture(), "Numara tuşu sekizinci kanalı açar.")
	key.physical_keycode = KEY_RIGHT
	game._input(key)
	_check(network.selected == 0 and feed.texture == network.feeds[0].get_texture(), "Ok tuşu kanal listesinin başına döner.")
	game._return_to_watch()
	_advance(game, 10.0)
	_check(network.states[3] == Network.State.INTERFERENCE, "Gece olayı geçici paraziti uygular.")
	_advance(game, 22.0)
	_check(network.states[3] == Network.State.LIVE, "Kısa parazit zamanla temizlenir.")
	_check(network.states[0] == Network.State.TECHNICAL, "Teknik arıza kanal 01'i kapatır.")
	_check(network.system_sizes[2].x > Network.BASE_SIZE.x and network.system_fps[2] > Network.BASE_FPS, "Teknik arıza çözünürlük ve FPS'i artırır.")
	var redistributed_size := network.system_sizes[2]
	var redistributed_fps := network.system_fps[2]
	_advance(game, 40.0)
	_check(network.states[1] == Network.State.LIVE and game._lens_attacks.size() == 1, "Engellemeden önce varlık lense doğru hareket eder.")
	_advance(game, 6.0)
	_check(network.states[1] == Network.State.OCCLUDED, "Fiziksel engel kanal 02'yi kapatır.")
	_check(network.system_sizes[2] == redistributed_size and is_equal_approx(network.system_fps[2], redistributed_fps), "Fiziksel engel ek bant genişliği vermez.")
	_advance(game, 34.0)
	_check(network.states[1] == Network.State.LIVE and network.shifted[2], "Engel kalkar, diğer fiziksel olay kamera açısını kaydırır.")
	_advance(game, 31.0)
	_check(not network.shifted[2], "Açı olayı bitince kameranın referans açısı döner.")
	network.reset()
	network.set_condition(1, Network.State.OCCLUDED)
	_check(network.system_sizes[2] == Network.BASE_SIZE and is_equal_approx(network.system_fps[2], Network.BASE_FPS),
			"Tek başına fiziksel engel aktarım bütçesini değiştirmez.")
	network.set_condition(0, Network.State.TECHNICAL)
	_check(network.system_sizes[2].x > Network.BASE_SIZE.x and network.system_fps[2] > Network.BASE_FPS,
			"Fiziksel engelle çakışan teknik arıza kendi aktarım payını serbest bırakır.")
	_check(network.system_sizes[2] == redistributed_size and is_equal_approx(network.system_fps[2], redistributed_fps),
			"Engellenen kanal arızalı kanal gibi ek pay oluşturmaz.")
	network.set_condition(0, Network.State.LIVE)
	_check(network.system_sizes[2] == Network.BASE_SIZE and is_equal_approx(network.system_fps[2], Network.BASE_FPS),
			"Arızalı hat geri gelince fiziksel engele rağmen aktarım tabana döner.")
	return true


func _player_targets(game) -> bool:
	game.start_night(1)
	await physics_frame
	await physics_frame
	var player = game.player
	for interaction in ["monitor", "radio", "thermos", "logbook", "curtain_0", "curtain_1", "curtain_2", "lamp", "hatch", "exit"]:
		var target := _find_focus(game.world, interaction)
		if not is_instance_valid(target):
			_check(false, "%s etkileşim gövdesi var." % interaction)
			continue
		player.camera.look_at(target.global_position)
		player._update_focus()
		_check(player.focus_id == interaction, "%s için RayCast3D hedefi. Bulunan: %s" % [interaction, player.focus_id])
	return true


func _radio_and_apex(game) -> bool:
	game.start_night(1)
	_advance(game, 73.0)
	game._interact("radio")
	_check(game.hud.modal_open, "Telsiz RayCast etkileşiminin hedefi rapor menüsünü açar.")
	_press(game.hud, "Kamera 02")
	_press(game.hud, "Görüntü kaybı")
	_press(game.hud, "Fiziksel engel şüphesi")
	_check(game.radio.commander_trust == 79, "Kamera olayı ana sahneden rapor sistemine ulaşıyor.")

	_advance(game, 203.0)
	_check(game.apex.phase == "warning", "Apex olayı uyarıyı başlatır.")
	_check(game.apex.seconds_remaining > Apex.WARNING_SECONDS, "İlk gece daha uzun hazırlık verir.")
	_prepare_shelter(game)
	_advance(game, game.apex.seconds_remaining)
	_check(game.apex.phase == "shelter" and game.mode == "watch", "Perdeler ve lamba ile sığınma sağlanır.")
	_advance(game, Apex.SHELTER_SECONDS)
	_check(game.apex.phase == "idle" and game.mode == "watch", "Apex gittikten sonra vardiya sürer.")
	_advance(game, 84.0)
	_check(game.mode == "dawn", "Normal vardiya sabah sorgusuna ulaşır.")
	_check(game._checkpoint_night == 2 and game.night.clock_text() == "06:00", "Sabah kaydı ikinci geceyi işaretler.")
	game._process(2.5)
	_press(game.hud, "Sonraki nöbet  /  Gece 2")
	_check(game.mode == "watch" and game.night.night_number == 2 and game.night.clock_text() == "00:00",
		"Tutanaktaki düğme ikinci geceyi 00:00'da başlatır.")
	game.start_night(1)
	_advance(game, 302.0)
	_check(game.mode == "ending" and not game.apex.failure_reason.is_empty() and game._checkpoint_night == 2,
		"Apex kaybı açıklanır ve tamamlanmış vardiya kaydını geriye almaz.")
	return true


func _binocular_and_tea(game) -> bool:
	game.start_night(1)
	await physics_frame
	_advance(game, 157.0)
	var player = game.player
	var point: Vector3 = game.world.clue_positions[0]
	player.camera.look_at(point)
	var resting_pulse: float = player.pulse
	game._observe_clue()
	_check(is_equal_approx(player.pulse, resting_pulse), "Optik açık değilken gizli hareket görülmez.")
	player.binoculars = true
	game._observe_clue()
	_check(player.pulse > resting_pulse, "Gizli hareket dürbünde görülür ve nabız yükselir.")
	var panic_pulse: float = player.pulse
	player.binoculars = false
	game._interact("thermos")
	_check(player.pulse < panic_pulse, "Termos etkileşimi yükselen nabzı düşürür.")
	return true


func _emergency_panel(game) -> bool:
	game.start_night(1)
	await process_frame
	var siren := _find_focus(game.world, "panel_2")
	_check(is_instance_valid(siren) and siren.collision_layer == 0, "Kapak kapalıyken siren düğmesi hedeflenemez.")
	game._interact("hatch")
	await process_frame
	_check(is_instance_valid(siren) and siren.collision_layer == 2, "Kapak açıldığında siren düğmesi hedeflenebilir.")
	game._interact("panel_2")
	_check(game.mode == "ending", "Normal vardiyada siren askeri mahkeme sonunu açar.")

	game.start_night(7)
	_advance(game, 320.0, true)
	game._interact("hatch")
	game._interact("panel_2")
	_advance(game, 40.0)
	_check(game.mode == "dawn", "Tek nöbetçi olarak yoğun temasta siren sabaha ulaşır.")
	return true


func _rotation(game) -> bool:
	game.start_night(4)
	_check(not game.night.escape_allowed, "Birlik değişiminde erken çekilme kilitli.")
	_advance(game, 320.0, true)
	_check(game.night.escape_allowed, "Yoğun temas çekilme iznini açar.")
	game._interact("exit")
	_check(game.mode == "watch", "Arka kapı oyuncuyu doğrudan kışla içine ışınlamaz.")
	await physics_frame
	var path := PackedVector3Array([
		Vector3(0.44, 0.04, 0.52),
		Vector3(0.44, 0.04, 1.96),
		Vector3(game.world.barracks_entry.x - 0.80, 0.04, 1.96),
		Vector3(game.world.barracks_entry.x - 0.80, 0.04, game.world.barracks_entry.z),
	])
	for index in range(path.size() - 1):
		var travel := PhysicsTestMotionParameters3D.new()
		travel.from = Transform3D(Basis.IDENTITY, path[index])
		travel.motion = path[index + 1] - path[index]
		_check(not PhysicsServer3D.body_test_motion(game.player.get_rid(), travel),
				"Tahliye yolunun %d. bölümü oyuncu gövdesine açık." % (index + 1))
	game.player.global_position = game.world.barracks_entry + Vector3.LEFT
	await physics_frame
	var entrance := _find_focus(game.world, "barracks_entry")
	_check(is_instance_valid(entrance) and entrance.collision_layer == 2, "Yoğun temasta kışla girişinin etkileşim alanı açılır.")
	if is_instance_valid(entrance):
		game.player.camera.look_at(entrance.global_position)
		game.player._update_focus()
		_check(game.player.focus_id == "barracks_entry", "Kışla girişi kapıya yaklaşınca hedeflenebilir.")
	game._interact("barracks_entry")
	await process_frame
	_check(game.mode == "escape" and is_instance_valid(game.escape_scene), "Kışla girişi kaçış sahnesine geçer.")
	if is_instance_valid(game.escape_scene):
		game.escape_scene.emit_signal("finished", true)
		_check(game.mode == "dawn", "Kışladan takviye sonucu ana sahnede sabahı başlatır.")
	return true


func _night_100(game) -> bool:
	game.start_night(100)
	_press(game.hud, "Kaçış  /  Konvoyu çıkar")
	_check(game.mode == "ending", "Konvoy emri kuşatma sonunu açar.")
	game.start_night(100)
	_press(game.hud, "Sığınak  /  Kışlayı boşalt")
	_check(game.mode == "ending", "Sığınak emri kuşatma sonunu açar.")
	game.start_night(100)
	await process_frame
	_check(game.world.terminal_mount.visible and game.director.phase == "waiting", "Kuşatmada Bakanlık terminali bağlantı bekler.")
	_advance(game, 49.0 - game.director.elapsed)
	_check(not game.director.send_distress(), "50 saniyeden önce çağrı gönderilemez.")
	_advance(game, 1.0)
	_check(game.director.phase == "online", "50 saniyeden sonra terminal bağlanır.")
	game._interact("terminal")
	_press(game.hud, "Acil yardım çağrısı gönder")
	_check(game.director.phase == "response", "Terminalin etkileşimi yardım çağrısını gönderir.")
	_advance(game, Siege.RESPONSE_SECONDS)
	_advance(game, Siege.INSPECTION_SECONDS)
	await process_frame
	_check(game.mode == "watch" and game.night.night_number == 101 and not game.world.terminal_mount.visible,
			"Denetimden sonra 101. gece döngüsüne dönülür.")
	return true


func _advance(game, seconds: float, prepare_at_warning := false) -> void:
	var remaining := maxf(0.0, seconds)
	var prepared := false
	while remaining > 0.0:
		var step := minf(0.25, remaining)
		game.advance_shift(step)
		if prepare_at_warning and not prepared and game.apex.phase == "warning":
			_prepare_shelter(game)
			prepared = true
		remaining -= step


func _prepare_shelter(game) -> void:
	for index in range(game.world.curtain_count):
		game._interact("curtain_%d" % index)
	game._interact("lamp")


func _press(hud: CanvasLayer, text: String) -> void:
	var button := _find_visible_button(hud, text)
	_check(button != null, "%s düğmesi etkin menüde kullanılabilir." % text)
	if button != null:
		button.pressed.emit()


func _find_visible_button(node: Node, text: String) -> Button:
	if node is Button and node.text == text and node.is_visible_in_tree():
		return node
	for child in node.get_children():
		var button := _find_visible_button(child, text)
		if button != null:
			return button
	return null


func _find_focus(node: Node, interaction: String) -> CollisionObject3D:
	if node is CollisionObject3D and node.get_meta("interaction_id", "") == interaction:
		return node
	for child in node.get_children():
		var match_node := _find_focus(child, interaction)
		if match_node != null:
			return match_node
	return null


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failed += 1
		push_error(description)
