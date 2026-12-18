extends Node3D

const Shift := preload("res://scripts/ten/Shift.gd")
const Orders := preload("res://scripts/ten/Orders.gd")
const Yard := preload("res://scripts/ten/Yard.gd")
const Tunnels := preload("res://scripts/ten/Tunnels.gd")
const Console := preload("res://scripts/ten/Console.gd")
const Guard := preload("res://scripts/ten/Guard.gd")
const Archive := preload("res://scripts/WatchArchive.gd")
const Preferences := preload("res://scripts/WatchPreferences.gd")
const Options := preload("res://scripts/WatchOptions.gd")
const SAVE := "user://on_gece.cfg"
const CHANNELS: Array[String] = ["01  /  Batı çiti", "02  /  Doğu tuzağı", "03  /  Kışla avlusu", "04  /  Kule ve gökyüzü"]
const FINDINGS := {
	"memory":"Porselenin dibinde iki harf var. M. K. Çay kaşığının ucuna kurşun kalemle 17 yazılmış.",
	"archive":"Dolap 17  /  Mahir Kaya. Son vardiyasında iki çay istemiş. İkincisini kime getirdiği sorulunca “Bana yirmi dakika sonra cevap verecek adama” demiş.",
	"relay":"Bant 04  /  “Rütbeyi de sesimizi de taklit ediyor. Sahra telefonu ayrı devrede. Dış hat düşerse ahizeyi kapatma. Yeniden bağlanması yetmiş beş saniye.”"
}

var world := Yard.new()
var tunnels := Tunnels.new()
var player := Guard.new()
var network := SecurityCameraNetwork.new()
var hud := OutpostHUD.new()
var audio := ShiftAudio.new()
var console := Console.new()
var prefs := Preferences.new()
var options: Options
var shift: Shift
var mode := "brief"
var underground := false
var _dialog := ""
var _save_enabled := true
var _save_path := SAVE
var _save_failed := false
var _reduced_intensity := false
var _slot := 1
var _file := {}
var _notes: Array[String] = []
var _light := true
var _curtains := [false, false, false]
var _last := ""
var _linger := 0.0
var _dwell := 0.0
var _entered := false
var _cup := 0
var _next_sound := 19.0
var _beat := 0.0
var _outcome := ""
var _channel_hint := ""
var _ending_step := 0
var _control: Button
var _last_feed: TextureRect
var _echo := 0.0
var _echo_step := -1.0
var _last_foot := Vector3.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var jump := 0
	for arg in OS.get_cmdline_user_args():
		if arg == "--no-save":
			_save_enabled = false
		elif arg.begins_with("--ten="):
			jump = clampi(int(arg.get_slice("=", 1)), 1, 10)
			_save_enabled = false
	if _save_enabled:
		prefs.load_settings()
		var data := Archive.read(_save_path)
		_slot = clampi(data.get("night", 1), 1, 10)
		_file = data.get("evidence", {})
	tunnels.position.y = -12
	for node in [world, tunnels, player, network]:
		node.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(node)
	for node in [hud, audio, console]:
		add_child(node)
	player.seat_position = world.seat_position
	player.reset(world.player_spawn)
	player.interacted.connect(_interact)
	player.stepped.connect(audio.player_step)
	player.stepped.connect(_footfall)
	console.action.connect(_action)
	console.dismissed.connect(_resume)
	network.setup(world.security_cameras, world.monitor_screens)
	# At this distance the cloth digits must remain readable through the CRT.
	for index in network.feeds.size():
		network.feeds[index].size = Vector2i(768,432)
		network.system_sizes[index] = network.feeds[index].size
		network.system_fps[index] = 18.0
	prefs.apply(self)
	options = Options.new(self)
	if jump > 0:
		start(jump)
	else:
		_brief()

func _save(number: int) -> void:
	_slot = number
	if _save_enabled:
		_save_failed = Archive.write(_save_path, _slot, 0, _file) != OK

func _storage() -> String:
	return "\n\nKayıt yazılamadı. İlerleme yalnızca bu oturumda geçerli." if _save_failed else ""

func _brief() -> void:
	mode = "brief"
	var chapter := "%02d   /   %s" % [_slot, Orders.TITLES[_slot]]
	var extra := "Her gece yaklaşık 12 dakika sürer. 3. geceye ulaşınca kalıcı dönüş noktası açılır. Ani görüntüler, ışık ve sesler içerir."
	if _slot >= 3:
		extra = "Ölürsen üçüncü geceye dönersin. Nöbetten çıkarsan bulunduğun gecenin başından devam edersin."
	if _file.get("won", false) and _slot == 1:
		extra = "Şafak sonunu gördün. Yeni bir vardiyaya başlayabilirsin."
	_open("DEVİR TESLİM   /   ON GECE      •      00.00 – 06.00", chapter,
		Orders.BRIEF[_slot] + "\n\n" + extra + _storage(), "brief", 850)
	hud.add_button("Nöbeti devral   /   Gece %d" % _slot, start.bind(_slot)).grab_focus()
	hud.add_button("Savunma ve tuşlar", _guide)
	hud.add_button("Ana menü", _home)

func start(number: int) -> void:
	shift = Shift.new(number, prefs.values.assist)
	shift.contact.connect(_contact)
	shift.cleared.connect(_cleared)
	shift.gate_changed.connect(tunnels.set_gate)
	shift.notice.connect(_notice)
	shift.concluded.connect(_conclude)
	_save(number)
	world.clear_contacts()
	world.set_watch_night(number)
	world.set_siege(false)
	world.set_barracks_population(100)
	world.set_apex_atmosphere(false)
	_light = true
	world.set_interior_light(true)
	for i in 3:
		_curtains[i] = false
		world.set_curtain(i, false)
	tunnels.setup(number)
	network.select_channel(0)
	for i in network.disturbances.size():
		network.disturbances[i] = 0.0
	player.reset(tunnels.spawn_point())
	player.arrive(tunnels.spawn_point(), true)
	underground = true
	_entered = false
	_notes.clear()
	_beat = 0
	_dwell = 0
	_cup = 0
	_echo = 0
	_echo_step = -1.0
	_outcome = ""
	_next_sound = 19
	_last = ""
	_linger = 0
	_ending_step = 0
	_channel_hint = ""
	mode = "watch"
	hud.clear_message()
	hud.reset_effects()
	audio.set_watch_night(number)
	audio.set_shift(true)
	_resume()
	_notice("%02d  /  %s     •     %s ile merdivene yaklaş. %s ile yukarı çık." % [number, Orders.TITLES[number], prefs.key_name("forward"), prefs.key_name("interact")])

func _home() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	audio.set_shift(false)
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _freeze(state: bool) -> void:
	get_tree().paused = state
	audio.set_paused(state)

func _cursor(active: bool) -> void:
	player.enabled = active
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE

func _open(caption: String, title: String, body: String, name_id: String, width := 800) -> void:
	_dialog = name_id
	_cursor(false)
	console.close()
	hud.set_hud_visible(name_id == "monitor")
	hud.open(caption, title, body, width)

func _resume() -> void:
	if mode != "watch":
		return
	_dialog = ""
	_freeze(false)
	console.close()
	hud.close()
	hud.set_hud_visible(true)
	_cursor(true)

func _pause_screen() -> void:
	_freeze(true)
	_open("VARDİYA  /  %s" % shift.clock_text(), "Nöbet durdu",
		"Ayrılırsan bu geceyi baştan oynarsın. Ölümde dönüş noktan %d. gece." % Shift.checkpoint(shift.night), "pause", 730)
	hud.add_button("Devam et", _resume).grab_focus()
	hud.add_button("Savunma ve tuşlar", _guide)
	hud.add_button("Ayarlar", options.show_menu)
	hud.add_button("Ana menü", _home)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "watch" and is_inside_tree() and not get_tree().paused:
		if DisplayServer.get_name() != "headless" and OS.get_environment("MEVZI_CAPTURE").is_empty():
			_pause_screen()

func _guide() -> void:
	_open("SAHA KILAVUZU   /   04", "Kumanda ve gözetleme", "", "guide", 890)
	var keys := "%s hareket   •   %s koş   •   %s eğil   •   %s fener\n%s etkileşim   •   %s otur / kalk   •   %s nefes   •   %s defter\n%s panel   •   1–4 arka kameralar   •   Esc kapat / duraklat" % [
		prefs.movement_text(),prefs.key_name("sprint"),prefs.key_name("crouch"),prefs.key_name("torch"),prefs.key_name("interact"),
		prefs.key_name("chair"),prefs.key_name("breathe"),prefs.key_name("journal"),prefs.key_name("command")]
	hud.add_scroll_text(keys + "\n\nÖN CAM    Sağ fareye basılı tut, tekerlekle yaklaş. Camı örten perdeyi tekrar aç. Ağaçtaki şey zarar vermez.\n\nARKA HAT    01 tel akımı. 02 örümceği kapağın üstünde görünce tuzak. 03 sırttaki iki rakamla asker kurtarma, domuz için tek rapor. 04 kuşlar için sinyal kesici.\n\nTÜNEL    Kapak panelin altında. Ana kapı koşanı durdurur. Diğeri için A, B ve C’yi sırayla kapat. Kilitler kısa süre sonra açılır. Tüneldeki kumandadan yalnız kapılara erişirsin.\n\nKULE    Yenilmez varlıkta kulübede üç perde ve iç ışığı kapat, feneri söndür, ekrandan ayrıl ve altı saniye kıpırdama.\n\nPanelde ve kameralarda süre işler. Defterde ve duraklatma menüsünde durur.", 452)
	hud.add_button("Geri", _back).grab_focus()

func _journal() -> void:
	_freeze(true)
	_open("NÖBET DEFTERİ   /   %s" % shift.clock_text(), "%02d   %s" % [shift.night, Orders.TITLES[shift.night]], "", "journal", 890)
	var lines := _notes.duplicate()
	lines.reverse()
	var page: String = Orders.BRIEF[shift.night]
	for key: String in FINDINGS:
		if _file.get(key, false):
			page += "\n\n" + FINDINGS[key]
	hud.add_scroll_text(page + "\n\nSON KAYITLAR\n" + "\n\n".join(lines), 430)
	hud.add_button("Nöbete dön", _resume).grab_focus()
	hud.add_button("Savunma ve tuşlar", _guide)

func _back() -> void:
	match _dialog:
		"brief": _home()
		"settings", "options": options.back()
		"guide":
			if mode == "brief":
				_brief()
			else:
				_pause_screen()
		"pause", "journal", "monitor", "board", "local": _resume()
		"":
			if mode == "watch":
				_pause_screen()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if not prefs.capture.is_empty():
		options.receive(code)
	elif code == KEY_ESCAPE:
		_back()
	elif mode != "watch" or get_tree().paused:
		return
	elif code == player.keys.command:
		if console.opened:
			_resume()
		else:
			_board()
	elif code == player.keys.journal:
		_journal()
	elif console.opened:
		return
	elif not underground and ((code >= KEY_1 and code <= KEY_4) or (code >= KEY_KP_1 and code <= KEY_KP_4)):
		var channel := code - (KEY_1 if code <= KEY_4 else KEY_KP_1)
		if _dialog != "monitor":
			_monitor()
		_channel(channel, false)
	elif _dialog == "monitor" and code in [KEY_LEFT, KEY_RIGHT]:
		_channel(-1 if code == KEY_LEFT else 1, true)
	else:
		return
	get_viewport().set_input_as_handled()

func _interact(id: String) -> void:
	if mode != "watch" or not _dialog.is_empty():
		return
	if id.begins_with("curtain_"):
		var index := int(id.get_slice("_",1))
		_curtains[index] = not _curtains[index]
		world.set_curtain(index, _curtains[index])
		audio.sfx("switch")
		return
	if id.begins_with("gate_"):
		_action(id)
		return
	match id:
		"tunnel_up":
			underground = false
			player.arrive(world.player_spawn, false)
			audio.sfx("footsteps")
			if not _entered:
				_entered = true
				_notice("1–4  Arka kameralar     •     %s  Kontrol paneli     •     Sağ fare  Dürbün     •     %s  Defter" % [prefs.key_name("command"), prefs.key_name("journal")])
		"tunnel_down":
			underground = true
			player.arrive(tunnels.return_point(), true, true)
			audio.sfx("footsteps")
			var wings := "Yan kollar mühürlü" if shift.night < 4 else "Batı arşiv   •   Doğu kilitler"
			_notice("Kavşak  /  %s   •   %s yerel panel" % [wings, prefs.key_name("command")])
		"control", "local_panel": _board()
		"monitor": _monitor()
		"logbook": _journal()
		"radio":
			if shift.night == 10:
				_notice("Ana komutan telsizi devre dışı. Yerel savunma paneli çalışıyor.")
			elif shift.active.has("boar"):
				_action("report")
			else:
				_notice("SANTRAL  /  Yalnız domuz geçişlerini bildir. Savunma yetkisi sende.")
		"thermos":
			if player.drink_tea():
				audio.sfx("tea")
				_notice("Sıcak çay. Nefesin düzene giriyor.")
			else:
				_notice("Çay hâlâ çok sıcak.")
		"lamp":
			_light = not _light
			world.set_interior_light(_light)
			audio.sfx("switch")
		"seat": player.toggle_seat()
		"archive", "relay", "memory":
			if not _file.has(id):
				_file[id] = true
				_save(shift.night)
			audio.story_cue("cup" if id == "memory" else "tape", player.camera.global_position + Vector3.FORWARD)
			_notice(FINDINGS[id])

func _monitor() -> void:
	if underground or mode != "watch":
		return
	_open("KAPALI DEVRE   /   ARKA HAT", "Kamera ağı", "", "monitor", 1040)
	hud.add_monitor(network, CHANNELS, _channel)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	hud.add_content(actions)
	_control = Button.new()
	_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_control.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_control.pressed.connect(_board)
	actions.add_child(_control)
	var back := Button.new()
	back.text = "Ayrıl"
	back.custom_minimum_size = Vector2(128,44)
	back.pressed.connect(_resume)
	actions.add_child(back)
	_channel_hint = ""
	_update_control()
	_dwell = 0.0

func _update_control() -> void:
	var line := "%s   /   Panele geç" % prefs.key_name("command")
	var info := shift.pending()
	if not info.is_empty():
		line += "      •      " + info
	if _channel_hint != line:
		_channel_hint = line
		_control.text = line

func _channel(value: int, relative: bool) -> void:
	var previous := network.selected
	network.select_channel(previous + value if relative else value)
	if previous != network.selected:
		_dwell = 0.0
		network.shock(network.selected, 0.22)
		audio.sfx("switch")
	hud.update_monitor(network, CHANNELS)
	hud.focus_monitor_channel(network.selected)

func _data() -> Dictionary:
	var status := shift.pending()
	if shift.cooldowns.has("retreat"):
		status = "Kilit kuruluyor   /   %d sn" % ceili(shift.cooldowns.retreat)
	if _linger > 0 and (status.length() < 46 or _last.length() < 50):
		status = _last + ("\n" + status if not status.is_empty() else "")
	return {"night":shift.night, "time":shift.clock_text(), "gates":shift.gates,
		"active":shift.active.keys(), "status":status, "online":shift.phone_time >= Shift.LINK_DELAY,
		"signal":shift.phone_time / Shift.LINK_DELAY, "text_scale":prefs.values.text / 100.0, "reduced":_reduced_intensity,
		"locked":["a","b","c"] if shift.night < 4 else [], "cooldowns":shift.cooldowns}

func _board() -> void:
	if mode != "watch":
		return
	_dialog = "local" if underground else "board"
	_cursor(false)
	hud.close()
	hud.set_hud_visible(false)
	console.show_board(_data(), underground)
	audio.sfx("switch")

func _action(id: String) -> void:
	if mode == "phone":
		shift.act(id)
		return
	if mode != "watch" or get_tree().paused:
		return
	if underground and not id.begins_with("gate_"):
		return
	if id == "monitor":
		_monitor()
		return
	audio.sfx("switch")
	shift.act(id)
	if console.opened:
		console.refresh(_data())

func _notice(line: String) -> void:
	if line.begins_with("YÜZBAŞI") and shift.command:
		world.set_siege(true)
	_last = line
	_linger = clampf(line.length() / 12.0, 4.0, 11.0)
	_notes.append(shift.clock_text() + "     " + line)
	hud.message(line, _linger)
	if "  /  " in line and not line.begins_with("0"):
		audio.sfx("radio")
	if line.begins_with("—"):
		_echo = 6.0
		audio.spatial("breath", player.camera.global_position + player.global_basis.z * 0.44, -7.0)
		player.spike(13)
	if line.begins_with("ACİL"):
		audio.sfx("impact")
		hud.jolt(0.28, -1)
		player.spike(19)

func _contact(kind: String) -> void:
	if kind == "swarm":
		_phone()
		return
	player.spike(11 if kind != "apex" else 35)
	if kind in ["fast","slow"]:
		tunnels.set_threat(kind, shift.progress(kind))
		audio.sfx("footsteps" if kind == "fast" else "scrape")
		return
	world.set_contact(kind, 0, shift.active[kind].code)
	if Shift.CHANNEL.has(kind):
		network.shock(Shift.CHANNEL[kind], 0.32)
	match kind:
		"apex":
			audio.set_silence(true)
			world.set_apex_atmosphere(true)
			audio.story_cue("knock", Vector3(0.2,1,1.28))
		"tree":
			audio.spatial("scrape", Vector3(-0.7,2,-1.2), -7)
		"fence","pit": audio.sfx("scrape")
		_: audio.sfx("radio")

func _cleared(kind: String) -> void:
	if kind in ["fast","slow"]:
		tunnels.set_threat(kind, -1)
		audio.sfx("impact")
	else:
		world.resolve_contact(kind)
		if _dialog == "board" and kind in ["fence","pit","soldier","birds","boar"]:
			_monitor()
			_channel(Shift.CHANNEL[kind], false)
		match kind:
			"tree":
				player.spike(42)
				hud.jolt(0.94, -1)
				hud.flash()
				audio.story_cue("answer", player.camera.global_position + Vector3.RIGHT * 0.16)
			"apex":
				audio.set_silence(false)
				world.set_apex_atmosphere(false)
				audio.story_cue("knock", Vector3(-0.3,1,1.2))
			"fence": audio.sfx("electrical")
			"pit": audio.sfx("impact")
			_: audio.sfx("uplink")

func _quiet() -> bool:
	if underground or _light or player.torch_on or _curtains.has(false) or not player.enabled:
		return false
	if shift.assist:
		return player.velocity.length_squared() < 0.04
	return not player.motion and not player.binoculars

func _objective() -> String:
	if shift.active.has("apex"):
		if underground:
			return "KULE  /  Kulübeye dön!"
		if _curtains.has(false) or _light or player.torch_on:
			return "Perde %d/3    •    %s\nIşık %s   /   Fener %s" % [_curtains.count(true), "Gizlen", "açık" if _light else "kapalı", "açık" if player.torch_on else "kapalı"]
		return "Kıpırdama   /   %d sn" % ceili(6 - shift.active.apex.quiet)
	if not _entered:
		return "Merdivene yaklaş\n%s   /   Kulübeye çık" % prefs.key_name("interact")
	var alert := shift.pending()
	if not alert.is_empty():
		return alert.replace("   /   ", "\n")
	if not prefs.values.hints:
		return ""
	if underground:
		return "%s   /   Yerel panel\n%s   /   Fener" % [prefs.key_name("command"),prefs.key_name("torch")]
	if shift.command:
		return "Komuta sende\nDış hat kesik"
	if (shift.night == 4 and not _file.has("archive")) or (shift.night == 7 and not _file.has("relay")):
		return "Batı tüneli\n" + ("Arşive bak" if shift.night == 4 else "Röleyi dinle")
	return "1–4   /   Kamera\n%s   /   Kontrol paneli" % prefs.key_name("command")

func _footfall(_running: bool) -> void:
	if underground and shift.night >= 4 and not shift.active.has("fast"):
		# A second set of footsteps follows the player, then takes one step too many.
		_last_foot = player.global_position + Vector3.UP * 0.27
		_echo_step = 0.94

func _atmosphere(delta: float) -> void:
	if _echo_step > 0:
		_echo_step -= delta
		if _echo_step <= 0 and underground and not shift.active.has("fast"):
			audio.spatial("board_c", _last_foot, -9)
	if _echo > 0:
		_echo = maxf(0, _echo - delta)
		var depth := sin(PI * _echo / 6.0)
		world.voltage(depth * (0.28 if _reduced_intensity else 0.94))
		# Only the physical clock is affected. The player's watch stays reliable.
		world.set_watch_time(shift.elapsed * 0.5 - depth * 17.0)
		network.shock(network.selected, depth * 0.12)
		if _echo + delta > 3.0 and _echo <= 3.0:
			audio.story_cue("answer", player.camera.global_position - player.global_basis.x * 0.65)
	if shift.night < 10 and shift.elapsed > 669 and not shift.active.has("apex"):
		world.sunrise((shift.elapsed - 669.0) / 51.0)
	if shift.elapsed >= 128 and _cup == 0:
		_cup = 1
		world.set_memory_stage(1)
		audio.story_cue("cup", Vector3(0.28,1,-0.6))
	if shift.elapsed >= 464 and _cup == 1:
		_cup = 2
		world.set_memory_stage(2)
		audio.story_cue("cup", Vector3(0.28,1,-0.6))
	if shift.active.has("birds") and not _reduced_intensity:
		var strength := shift.progress("birds")
		network.shock(network.selected, 0.04 + strength * 0.26)
	_next_sound -= delta
	if _next_sound <= 0:
		_next_sound = randf_range(19,46) - shift.night
		var behind := player.camera.global_position + player.global_basis.z * 0.8
		if shift.active.has("apex"):
			audio.story_cue("knock", behind)
		elif shift.night >= 6 and randf() < 0.46:
			audio.spatial("breath", behind, -12)
			player.spike(7)
		elif underground:
			audio.spatial("scrape", behind, -13)
		else:
			audio.story_cue("knock" if randf() < 0.46 else "cup", Vector3(randf_range(-1,1), 1, 0.9))

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if mode == "finish":
		_ending(delta)
		return
	if mode == "phone":
		var before := shift.phone_time
		shift.tick(delta)
		for at in [12,25,38,50,62,75]:
			if before < at and shift.phone_time >= at:
				audio.sfx("uplink" if at == 75 else "radio")
		console.refresh(_data())
		network.drive(delta)
		audio.tick(delta, player.pulse)
		return
	if mode != "watch":
		return
	_linger -= delta
	shift.assist = prefs.values.assist
	shift.tick(delta, _quiet())
	if mode != "watch":
		return
	tunnels.tick(delta)
	world.set_watch_time(shift.elapsed * 0.5)
	_atmosphere(delta)
	for kind: String in shift.active:
		if kind in ["fast","slow"]:
			tunnels.set_threat(kind, shift.progress(kind))
		else:
			world.set_contact(kind, shift.progress(kind), shift.active[kind].code)
	if shift.active.has("tree") and player.binoculars and not underground and player.enabled:
		var target := (world.tree_point() - player.camera.global_position).normalized()
		if not _curtains[1] and -player.camera.global_basis.z.dot(target) > cos(deg_to_rad(player.zoom * 0.33)):
			shift.see_tree()
	network.drive(delta)
	hud.telemetry(shift.night, shift.clock_text(), player.pulse, player.binoculars, player.zoom, player.focus_label, player.seated, delta)
	hud.objective(_objective())
	if _dialog == "monitor":
		_dwell += delta
		if _dwell > 0.32:
			shift.observe(network.selected)
		hud.update_monitor(network, CHANNELS)
		_update_control()
	elif console.opened:
		console.refresh(_data())
	audio.tick(delta, player.pulse)

func _phone() -> void:
	mode = "phone"
	_dialog = "phone"
	_cursor(false)
	console.close()
	hud.close()
	hud.set_hud_visible(false)
	hud.clear_message()
	player.arrive(world.player_spawn, false)
	player.set_torch(false)
	underground = false
	for i in 3:
		world.set_curtain(i, false)
	world.set_interior_light(false)
	world.set_siege(true)
	world.set_contact("swarm", 1.0)
	network.select_channel(2)
	audio.sfx("siren")
	player.spike(50)
	console.show_phone(_data())

func _conclude(result: String) -> void:
	# Commit before any animation so closing the game cannot undo a fatal order.
	mode = "finish"
	_dialog = ""
	_outcome = result
	_beat = 0
	_ending_step = 0
	_cursor(false)
	console.close()
	hud.close()
	hud.clear_message()
	hud.objective("")
	hud.set_hud_visible(false)
	audio.set_silence(false)
	audio.set_shift(false)
	if result == "dawn":
		_save(shift.night + 1)
		audio.story_cue("dawn", Vector3.ZERO)
		world.set_siege(false)
		world.set_watch_time(360)
	elif result == "help":
		_file.won = true
		_save(1)
		world.set_siege(false)
		audio.sfx("uplink")
		hud.set_hud_visible(true)
		hud.message("BAKANLIK  /  Dört, talep alındı. Birlikler çevreyi sardı. Yere yat!", 3.1)
	else:
		_save(Shift.checkpoint(shift.night))
		if result in ["fight","escape"]:
			world.set_barracks_population(0)
			audio.sfx("siege")
			_last_feed = TextureRect.new()
			_last_feed.texture = network.feeds[2].get_texture()
			_last_feed.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_last_feed.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			_last_feed.material = ShaderMaterial.new()
			_last_feed.material.shader = OutpostHUD.CRT_DISPLAY
			_last_feed.material.set_shader_parameter("intensity",0.0 if _reduced_intensity else 1.0)
			_last_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hud.add_child(_last_feed)
			hud.move_child(_last_feed,0)
			_last_feed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			hud.set_hud_visible(true)
			hud.message("ER CAN  /  Ateş serbest! Arkadan da geliyorlar!" if result == "fight" else "ER CAN  /  Çıkış kapısındalar. Daha kimse dışarı çıkamadı!", 3.0)
		else:
			_scare(result)

func _scare(kind: String) -> void:
	console.scare(kind, _reduced_intensity)
	audio.scare(_reduced_intensity)

func _ending(delta: float) -> void:
	_beat += delta
	hud.telemetry(shift.night, shift.clock_text(), player.pulse, false, 24, "", false, delta)
	if _outcome == "help":
		network.drive(delta)
		if _beat > 3.7:
			world.sunrise((_beat - 3.7) / 3.6)
		if _beat > 1.65 and _ending_step == 0:
			_ending_step = 1
			audio.sfx("siege")
			world.resolve_contact("swarm")
			hud.jolt(0.36, 1)
		if _beat >= 4.8 and _ending_step == 1:
			_ending_step = 2
			world.set_watch_time(360)
			world.set_interior_light(true)
			audio.story_cue("dawn", Vector3.ZERO)
			hud.message("BAKANLIK  /  Son temas da yok edildi. Kışla emniyette.", 4)
		if _beat < 9:
			return
	elif _outcome in ["fight","escape"]:
		network.drive(delta)
		if _beat > 0.65:
			world.collapse(_beat - 0.65, _reduced_intensity)
			if not _reduced_intensity:
				_last_feed.material.set_shader_parameter("disturbance", 0.23 * smoothstep(0.7,2.5,_beat))
		if _beat > 2.8 and _ending_step == 0:
			_ending_step = 1
			_last_feed.material.set_shader_parameter("state", 1)
			_scare("swarm")
			world.set_siege(false)
			world.set_apex_atmosphere(true)
		if _beat < 4:
			return
		_last_feed.queue_free()
		_last_feed = null
	elif _beat < 1.45:
		return
	mode = "result"
	hud.clear_message()
	if _outcome == "help":
		_open("10   /   06.00     •     DEVİR TESLİM", "Şafak",
			"Bakanlık birlikleri kuşatmayı kırdı. Yenilmez sandığımız sürünün tamamı yok edildi. Kışla kurtuldu.\n\n" +
			("Mahir Kaya, dolabındaki ikinci bardağı almaya geldi. “Bu sefer telefonu kapatmadın.”" if _file.has("archive") else "Kapaktan biri seslendi. “Dört, nöbeti devralıyorum.”") +
			"\n\nEr Can ilk kez sana rütbenle değil, adınla seslendi." + _storage(), "result", 800)
	elif _outcome == "dawn":
		var status := "Müdahale  %02d     /     Kurtarılan er  %02d" % [_count(),shift.rescued.size()]
		if shift.active.has("boar"):
			status += "     /     Domuz geçişi bildirilmedi"
		_open("GECE %02d   /   06.00     •     %s" % [shift.night, status], "Sabah tutanağı",
			Orders.DAWN[shift.night] + ("\n\nDönüş noktası açıldı. Bundan sonra her ölümde üçüncü geceden başlayacaksın." if _slot == 3 else "") + _storage(), "result", 820)
		hud.add_button("Sonraki nöbet   /   %02d    %s" % [_slot, Orders.TITLES[_slot]], _brief).grab_focus()
	else:
		var title: String = {"fight":"Son Emir", "escape":"Kesilen Hat"}.get(_outcome, "Nöbet yarıda kaldı")
		_open("GECE %02d   /   %s     •     KAYIP" % [shift.night,shift.clock_text()], title,
			Orders.FAIL[_outcome] + "\n\nDönüş noktası   /   Gece %d" % _slot + _storage(), "result", 810)
		hud.add_button("Yeniden başla   /   Gece %d" % _slot, start.bind(_slot)).grab_focus()
	hud.add_button("Ana menü", _home)

func _count() -> int:
	var total := 0
	for value: int in shift.repelled.values():
		total += value
	return total
