extends Node3D

const WORLD := preload("res://scenes/OutpostWorld.tscn")
const ESCAPE := preload("res://scenes/BarracksEscape.tscn")
const INCIDENT_FX := preload("res://scripts/IncidentFX.gd")
const Archive := preload("res://scripts/WatchArchive.gd")
const Story := preload("res://scripts/WatchStory.gd")
const Options := preload("res://scripts/WatchOptions.gd")
const Preferences := preload("res://scripts/WatchPreferences.gd")
const CHANNELS: Array[String] = ["01 / KUZEY", "02 / BATI", "03 / DOĞU", "04 / KAPI",
	"05 / GÜNEY", "06 / İÇ HAT", "07 / KIŞLA", "08 / AĞAÇ HATTI"]
const REPORT_FIELDS := ["Konum", "Durum", "Değerlendirme"]
const FIRST_APEX_PREPARATION := 25.0
const LENS_CONTACT_TIME := 5.4
const DEBRIS_AMBER := Color("#ffac60")
const ENCOUNTER_LAYOUT := {
	"crawler": [Vector3(0.05, -0.04, -7.4), Vector3(2.6, 0.0, 3.7), "scrape"],
	"echo": [Vector3(13.85, 0.005, 2.88), Vector3(-1.32, 0.0, -0.95), "breath"],
	"hanger": [Vector3(6.8, 4.03, -39.0), Vector3(0.32, 0.0, 0.52), "scrape"],
	"wire": [Vector3(-0.73, -0.02, 2.45), Vector3(1.55, 0.0, 0.04), "scrape"],
}
const ENDINGS := {
	"court": ["Askerî mahkeme", "Tam seferberlik emri yetki dışı verildi. Nöbet kaydı delil olarak alındı; askerî mahkemeye sevk edildiniz."],
	"apex": ["Mevziden yanıt yok", "Son ses kaydı kabin içinden alındı. 4 numaralı mevziye ulaşan ekip telsizi açık buldu."],
	"overrun": ["Dış çeper aşıldı", "Son koridor lambası sönünce iç hat sustu. Takviye ekibi kışlaya erişemedi."],
	"escape_lost": ["Koridor bağlantısı kesildi", "Arama ekibi geldiğinde iç hatta hiçbir çağrıya cevap alınamadı."],
	"convoy": ["Konvoy imha edildi", "Araçlar görüş hattından birkaç dakika sonra ayrıldı. Güzergâhta pusuya düşen konvoydan dönüş olmadı."],
	"shelter": ["104. gün · Son kayıt", "Havalandırma kapandığında kapı içeriden açılmadı. Son vardiya deftere havasızlık nedeniyle yarıda kesildi olarak geçti."],
}

var world
var player: OutpostPlayer
var network: SecurityCameraNetwork
var night: NightManager
var radio: RadioSystem
var apex: ApexThreat
var director: Night100Director
var hud: OutpostHUD
var audio: ShiftAudio
var escape_scene: Node3D
var mode := "menu"
var _dialog := ""
var _save_enabled := true
var _checkpoint_night := 1
var _checkpoint_trust := 75
var _shift_start_trust := 75
var _curtains: Array[bool] = []
var _light := true
var _hatch := false
var _selections: Array[String] = []
var _journal: Array[String] = []
var _event_actors: Dictionary[String, Array] = {}
var _scene_actors: Array[Node3D] = []
var _clue: OutpostFigure
var _clue_seen := false
var _dawn_figure: OutpostFigure
var _dawn_progress := 0.0
var _siege_cadence := 0.0
var _sight_cooldown := 0.0
var _paused := false
var _fx: INCIDENT_FX
var _encounters: Dictionary[String, UncannyEncounter] = {}
var _lens_attacks: Dictionary[String, Dictionary] = {}
var _apex_stalker: OutpostFigure
var _apex_age := 0.0
var _apex_knocks := 0
var _incident_strength := 0.0
var _incident_at := Vector3.ZERO
var _reduced_intensity := false

var prefs := Preferences.new()
var options: Options
var story: Story
var _short := false
var _saves := {false: {}, true: {}}
var _checkpoint_evidence := {}
var _morning_text := ""
var _save_problem := false
var _tip_index := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ten=") and not get_tree().has_meta("ten_started"):
			get_tree().set_meta("ten_started", true)
			set_process(false)
			set_physics_process(false)
			set_process_input(false)
			set_process_unhandled_input(false)
			_ten_nights.call_deferred()
			return
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = WORLD.instantiate()
	add_child(world)
	player = OutpostPlayer.new()
	player.name = "PlayerController"
	add_child(player)
	player.seat_position = world.seat_position
	player.reset(world.player_spawn)
	player.interacted.connect(_interact)
	network = SecurityCameraNetwork.new()
	network.name = "CameraNetwork"
	add_child(network)
	network.setup(world.security_cameras, world.monitor_screens)
	night = NightManager.new()
	radio = RadioSystem.new()
	apex = ApexThreat.new()
	director = Night100Director.new()
	hud = OutpostHUD.new()
	audio = ShiftAudio.new()
	_fx = INCIDENT_FX.new()
	for node in [night, radio, apex, director, hud, audio, _fx]:
		add_child(node)
	night.event_started.connect(_on_event_started)
	night.event_ended.connect(_on_event_ended)
	night.dawn_reached.connect(_on_dawn)
	night.escape_changed.connect(_on_escape_changed)
	night.notice.connect(_on_notice)
	night.ending_requested.connect(_ending)
	night.panel_activated.connect(_on_panel)
	apex.warning.connect(_on_apex_warning)
	apex.shelter_started.connect(_on_apex_shelter)
	apex.finished.connect(_on_apex_finished)
	apex.failed.connect(_ending.bind("apex"))
	apex.forest_silence_changed.connect(audio.set_silence)
	director.notice.connect(_on_notice)
	director.uplink_ready.connect(_on_uplink)
	director.reinforcements_arrived.connect(_on_special_units)
	director.resolved.connect(night.finish_night_100)
	director.ending_requested.connect(_ending)
	var override := 0
	for arg in OS.get_cmdline_user_args():
		if arg == "--no-save":
			_save_enabled = false
		elif arg.begins_with("--night="):
			override = int(arg.get_slice("=", 1))
			_save_enabled = false
	for node in [world, player, network, night, radio, apex, director, _fx]:
		node.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.stepped.connect(audio.player_step)
	if _save_enabled:
		prefs.load_settings()
		_saves[false] = Archive.read(Archive.CAMPAIGN)
		_saves[true] = Archive.read(Archive.SHORT_STORY)
	prefs.apply(self)
	story = Story.new(self)
	options = Options.new(self)
	_select_slot(false)
	if override >= 1:
		start_night(override)
	else:
		_show_title()

func _process(delta: float) -> void:
	if mode == "escape":
		return
	if _paused:
		hud.telemetry(night.night_number, night.clock_text(), player.pulse, false, player.zoom, "", player.seated, 0.0 if _dialog == "pause" else delta)
		return
	if mode == "watch":
		advance_shift(delta)
	elif mode == "dawn" and is_instance_valid(_dawn_figure):
		_dawn_progress = move_toward(_dawn_progress, 1.0, delta * 0.4)
		_dawn_figure.position = Vector3(0.44, 0.0, lerpf(4.5, 1.20, _dawn_progress))
		_dawn_figure.sway(_dawn_progress * 24.0, sin(_dawn_progress * PI) * 0.4)
		if _dawn_progress >= 1.0 and _dialog != "debrief":
			_show_debrief()
	network.drive(delta)
	hud.telemetry(night.night_number, night.clock_text(), player.pulse, player.binoculars,
		player.zoom, player.focus_label, player.seated, delta)
	if _dialog == "monitor":
		hud.update_monitor(network, CHANNELS)
	audio.tick(delta, player.pulse)
	_animate_actors(Time.get_ticks_msec() / 1000.0)

func _physics_process(delta: float) -> void:
	if mode != "watch" or not player.enabled or _paused:
		return
	if apex.phase == "shelter" and player.motion and (not prefs.values.assist or player.velocity.length_squared() > 0.01):
		apex.tick(0.0, not _curtains.has(false), not _light, true)
	if night.escape_allowed and player.global_position.z > world.exit_position.z + 0.22:
		hud.objective("Yeşil ışıkları izle  /  %s ile koş" % prefs.key_name("sprint"))
		if player.global_position.distance_to(world.barracks_entry) < 0.70:
			_start_escape()
			return
	_observe_clue()
	_sight_cooldown -= delta
	if _sight_cooldown <= 0.0:
		_sight_cooldown = 0.16
		_observe_contacts()

func advance_shift(delta: float) -> void:
	if mode != "watch" or _paused:
		return
	radio.tick(delta)
	night.tick(delta)
	if mode != "watch":
		return
	world.set_watch_time(night.elapsed)
	story.tick(night.elapsed, delta)
	_teach()
	_tick_horror(delta)
	var moved: bool = player.motion and (not prefs.values.assist or player.velocity.length_squared() > 0.01)
	apex.tick(delta, not _curtains.has(false), not _light, moved)
	if apex.phase == "warning":
		hud.objective("HAZIRLIK %02d sn\nPerde %d/%d  ·  Işık %s" % [
			ceili(apex.seconds_remaining), _curtains.count(true), _curtains.size(),
			"AÇIK" if _light else "KAPALI"])
	elif apex.phase == "shelter":
		hud.objective("HAREKETSİZ KAL  ·  %02d sn" % ceili(apex.seconds_remaining))
	director.tick(delta)
	if mode != "watch":
		return
	if director.phase in ["waiting", "online", "response"]:
		_siege_cadence -= delta
		if _siege_cadence <= 0.0:
			audio.sfx("siege")
			hud.flash()
			player.spike(23.0)
			var sites := [Vector3(-5.3, 0.7, -8.6), Vector3(6.2, 0.7, -6.45), Vector3(13.6, 1.1, 0.8)]
			var site: Vector3 = sites[floori(night.elapsed / 10.0) % sites.size()]
			_fx.burst(site, DEBRIS_AMBER, 1.9)
			_illuminate(site, 1.0)
			_siege_cadence = 10.0

func _teach() -> void:
	if night.night_number != 1 or not prefs.values.hints or _tip_index >= 4:
		return
	var times := [42, 65, 134, 255]
	if night.elapsed < times[_tip_index]:
		return
	var text := [
		"Kamera 06’yı izle. Gölge görürsen telsize geç. Belirsiz hareket ve Gözlem sürüyor seçeneklerini kullan.",
		"Teknik arıza diğer kanalları güçlendirir. Arızayı raporlama. Hattı kapatan bir şey varsa fiziksel engel bildir.",
		"Defterdeki Dosya 17’yi oku. İkinci çağrı geldiğinde kararı sen vereceksin.",
		"İki ön perdeyi ve sağdaki yan perdeyi bul. İç ışık anahtarı sağ duvarda."
	]
	_on_notice(text[_tip_index])
	_tip_index += 1

func _input(event: InputEvent) -> void:
	if not prefs.capture.is_empty() and event is InputEventKey and event.pressed and not event.echo:
		options.receive(event.physical_keycode)
		get_viewport().set_input_as_handled()
		return
	if _dialog != "monitor" or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	if event.unicode >= KEY_1 and event.unicode <= KEY_8:
		key = event.unicode
	if key >= KEY_1 and key <= KEY_8:
		_change_channel(key - KEY_1, false)
	elif key >= KEY_KP_1 and key <= KEY_KP_8:
		_change_channel(key - KEY_KP_1, false)
	elif key == KEY_LEFT or key == KEY_RIGHT:
		_change_channel(1 if key == KEY_RIGHT else -1, true)
	else:
		return
	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or mode == "escape":
		return
	var code: int = event.physical_keycode
	if code == KEY_ESCAPE and _dialog in ["settings", "options"]:
		options.back()
	elif mode == "menu" and code == KEY_ESCAPE and _dialog == "ending_copy":
		_endings()
	elif mode == "menu" and code == KEY_ESCAPE and _dialog == "endings":
		_brief_story()
	elif mode == "menu" and code == KEY_ESCAPE and _dialog != "title":
		_show_title()
	elif mode != "watch":
		return
	elif code == KEY_ESCAPE:
		if hud.modal_open:
			_return_to_watch()
		else:
			_pause_screen()
	elif code == prefs.keys.journal and apex.phase == "idle" and not _paused:
		_show_journal()
	elif code == prefs.keys.command and apex.phase == "idle" and night.profile == "siege" and not _paused:
		_show_command()
	else:
		return
	get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "watch" and not _paused and is_instance_valid(hud) and not hud.modal_open and DisplayServer.get_name() != "headless" and OS.get_environment("MEVZI_CAPTURE").is_empty():
		_pause_screen()

func _select_slot(short_story: bool) -> void:
	_short = short_story
	var data: Dictionary = _saves[short_story]
	_checkpoint_night = data.get("night", 1)
	_checkpoint_trust = data.get("trust", 75)
	_checkpoint_evidence = data.get("evidence", {}).duplicate(true)
	if short_story and _checkpoint_night > 3:
		_checkpoint_night = 1
		_checkpoint_trust = 75
		_checkpoint_evidence = {}

func _play_slot(short_story: bool) -> void:
	_select_slot(short_story)
	start_night(_checkpoint_night, _checkpoint_trust)


func start_night(number: int, trust := 75) -> void:
	mode = "watch"
	_shift_start_trust = trust
	_unfreeze()
	_tip_index = 0
	_morning_text = ""
	story.start(number, _checkpoint_evidence if number == _checkpoint_night else {})
	world.set_watch_night(number)
	audio.set_watch_night(number)
	_sight_cooldown = 0.0
	_journal.clear()
	_clear_actors()
	network.active = true
	network.reset()
	hud.show()
	hud.set_hud_visible(true)
	hud.clear_message()
	hud.reset_effects()
	hud.objective("")
	apex.reset()
	director.reset()
	radio.start_night(trust)
	_curtains.resize(world.curtain_count)
	_curtains.fill(false)
	for index in range(world.curtain_count):
		world.set_curtain(index, false)
	_light = true
	_hatch = false
	world.set_interior_light(true)
	world.set_hatch(false)
	world.set_exit(false)
	world.set_barracks_entry(false)
	world.set_terminal_status(false)
	player.reset(world.player_spawn)
	night.start_night(number)
	world.set_barracks_population(10 if night.profile == "rotation" else (20 if night.profile == "isolated" else 100))
	world.set_terminal_available(night.profile == "siege")
	world.set_siege(night.profile == "siege")
	audio.set_shift(true)
	_return_to_watch()
	if night.profile == "siege":
		director.start()
		_siege_cadence = 0.0
		_spawn_siege()
		if story.evidence.get("tag", false):
			world.set_memory_stage(2)
			story.stage = 2
		_show_command()
	else:
		if number <= 3:
			var opening: String = ["", "Masadaki monitöre bak. %s ile aç, 1–8 ile kanalı değiştir." % prefs.key_name("interact"),
				"Yağmur başladı. Bu gece defterin arasındaki bandı bul.", "Güneyde sis var. Gün doğmadan nöbeti kime devredeceğine karar ver."][number]
			_on_notice("%02d  /  %s   ·   %s" % [number, Story.NAMES[number], opening])
			_journal.append(night.briefing_text())
		else:
			_on_notice(night.briefing_text())
		if prefs.values.hints:
			hud.objective("%s  /  Nöbet talimatları" % prefs.key_name("journal"))
		if number > 3:
			_journal.append("Künye 17 sende. Bakanlık bağlantısı kurulduğunda kayıp kaydını ilet." if story.evidence.get("tag", false) and not story.evidence.get("tag_sent", false) else "Sınır karakolu · Vardiya %03d." % number)
			if _shift_start_trust >= 70:
				_journal.append("Komutan güveni yüksek. Sessizlikte üç saniye ek hazırlık süren var.")
	if _saves[_short].get("source", "") != "":
		hud.message("Kayıt yedekten kurtarıldı. İlerleme nöbet sonunda kaydedilecek.", 7.0)

func _show_title() -> void:
	mode = "menu"
	_unfreeze()
	network.active = true
	network.reset()
	world.set_watch_night(1)
	world.set_terminal_available(false)
	world.set_interior_light(true)
	world.set_exit(false)
	world.set_barracks_entry(false)
	world.set_hatch(false)
	for i in world.curtain_count:
		world.set_curtain(i, false)
	player.reset(world.player_spawn)
	hud.set_hud_visible(false)
	hud.clear_message()
	hud.reset_effects()
	audio.set_title(true)
	_open("KARAKOL HİZMETİ  /  00:00–06:00", "4 NUMARALI\nMEVZİ", "", "title", 690)
	var short_number: int = _saves[true].get("night", 1)
	var endless: int = _saves[false].get("night", 1)
	var label := "İkinci Bardak   /   Üç gecelik öykü"
	if short_number in [2, 3]:
		label = "İkinci Bardak   /   Gece %d" % short_number
	elif short_number > 3:
		label = "İkinci Bardak   /   Yeniden oyna"
	hud.add_button("On Gece   /   Devir Teslim", _ten_nights).grab_focus()
	hud.add_button(label, _brief_story)
	hud.add_button("Sürekli nöbet   /   Gece %d" % endless, _play_slot.bind(false))
	hud.add_button("Ayarlar", _settings)
	hud.add_button("Künye", _credits)
	hud.add_button("Oyundan çık", get_tree().quit)

func _ten_nights() -> void:
	get_tree().change_scene_to_file("res://scenes/TenNights.tscn")

func _brief_story() -> void:
	_open("DOSYA 17   /   ÜÇ GECE     •     18 DK", "İkinci Bardak",
		"Defterde tek isim var. Masada tek bardak. Saat altıda nöbeti devredecek birini bul.\n\nMonitörü izle. Gördüklerini telsizle bildir. Defterden Dosya 17’yi açıp kararını yaz. Orman susarsa önce iki ön perdeyi ve sağdaki yan perdeyi kapat. Sağ duvardaki ışığı söndür ve kıpırdama.\n\nHer sabah ayrı kayıt alınır. Sürekli nöbet kaydın korunur.\n\nAni sesler ve ışık değişimleri içerir.", "brief", 790)
	hud.add_button("Nöbeti devral", _play_slot.bind(true)).grab_focus()
	var collected: Array = _collected_endings()
	if not collected.is_empty():
		hud.add_button("Son tutanakları oku   /   %d / 3" % collected.size(), _endings)
	hud.add_button("Ayarlar", _settings)
	hud.add_button("Geri", _show_title)

func _collected_endings() -> Array:
	var result := []
	var data: Dictionary = _saves[true].get("evidence", {})
	for id in ["delivered", "redacted", "loop"]:
		if data.get("unlocked_" + id, false) or data.get("ending") == id:
			result.append(id)
	return result

func _endings() -> void:
	_open("DOSYA 17   /   MÜHÜRLENENLER", "Son tutanaklar", "Önceki nöbetlerden kalan karbon kopyalar.", "endings", 720)
	for id: String in _collected_endings():
		hud.add_button(Story.ending_page(id)[0], _read_ending.bind(id))
	hud.add_button("Geri", _brief_story)

func _read_ending(id: String) -> void:
	var entry := Story.ending_page(id)
	_open("DOSYA 17   /   SURET", entry[0], entry[1], "ending_copy", 760)
	hud.add_button("Tutanaklara dön", _endings).grab_focus()

func _credits() -> void:
	_open("4 NUMARALI MEVZİ    /    DOSYA 17", "Künye",
		"İkinci Bardak  ·  Üç gecelik öykü\n\nKarakterler, çevre ve eşyalar     Quaternius\nYüzeyler     Poly Haven\nSes ve müzik     Prosedürel sentez\nOyun motoru     Godot 4.7.2\n\nVarlık dökümü ve motor lisansları dağıtım klasöründedir.", "credits", 700)
	hud.add_button("Ana menü", _show_title).grab_focus()

func _settings() -> void:
	options.show_menu()


func _open(caption: String, title: String, text: String, key: String, width := 580) -> void:
	_dialog = key
	player.enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.open(caption, title, text, width)

func _freeze_watch() -> void:
	_paused = true
	get_tree().paused = true
	audio.set_paused(true)

func _unfreeze() -> void:
	_paused = false
	get_tree().paused = false
	audio.set_paused(false)

func _return_to_watch() -> void:
	if _paused:
		_unfreeze()
	_dialog = ""
	hud.close()
	if mode == "watch":
		player.enabled = true
		if OS.get_environment("MEVZI_CAPTURE").is_empty():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _pause_screen() -> void:
	_freeze_watch()
	_open("VARDİYA DURAKLATILDI", "Nöbet arası", "Ana menüye dönersen bu geceyi baştan oynarsın.", "pause", 680)
	hud.add_button("Nöbete dön", _return_to_watch).grab_focus()
	hud.add_button("Ayarlar", _settings)
	hud.add_button("Ana menü", _leave_watch)

func _leave_watch() -> void:
	audio.set_shift(false)
	world.set_siege(false)
	apex.reset()
	director.reset()
	_clear_actors()
	_show_title()

func _open_case() -> void:
	if night.night_number in [1, 2, 3]:
		story.open_page(night.night_number)

func _show_journal() -> void:
	_freeze_watch()
	var notes := night.briefing_text() + "\n\n%s  Hareket  ·  Fare  Bakış  ·  %s  Etkileşim\n%s  Otur / kalk  ·  %s  Nefesini düzenle\nSağ tık basılı + teker  Dürbün  ·  Esc  Geri\nMonitör   1–8 veya ← / →  Kanal değiştir\n\n" % [
		prefs.movement_text(), prefs.key_name("interact"), prefs.key_name("chair"), prefs.key_name("breathe")]
	notes += RadioSystem.REPORT_GUIDE + "\n\nAcil durum paneli batı duvarının arka köşesindeki kapak altında. Orman susarsa iki ön perde ile sağdaki yan perdeyi kapat. Sağ duvardaki ışığı söndür. Sonra fareyi ve tuşları bırak."
	var ledger := "Komutan güveni  %d / 100\n" % radio.commander_trust
	if not _journal.is_empty():
		ledger += "\n" + "\n".join(_journal) + "\n\n"
	_open("4 NO’LU MEVZİ  /  SAAT DURDU", "Nöbet defteri", "", "journal", 800)
	if night.night_number <= 3:
		hud.add_button("Dosya 17   /   " + Story.NAMES[night.night_number], _open_case)
	hud.add_scroll_text(notes + "\n\n" + ledger, 330)
	hud.add_button("Defteri kapat", _return_to_watch).grab_focus()


func _show_monitor() -> void:
	_open("KAPALI DEVRE  /  YEREL HAT", "Kamera ağı", "", "monitor", 1040)
	hud.add_monitor(network, CHANNELS, _change_channel)
	hud.add_button("Ekrandan ayrıl", _return_to_watch)

func _change_channel(value: int, relative: bool) -> void:
	var previous := network.selected
	network.select_channel(previous + value if relative else value)
	if previous != network.selected:
		network.shock(network.selected, 0.23)
		audio.sfx("switch")
	hud.update_monitor(network, CHANNELS)
	hud.focus_monitor_channel(network.selected)

func _begin_report() -> void:
	if night.profile == "siege":
		_show_command()
		return
	_selections.clear()
	_report_step(0)

func _report_step(step: int) -> void:
	var data: Dictionary = [RadioSystem.LOCATIONS, RadioSystem.SITUATIONS, RadioSystem.ASSESSMENTS][step]
	var prior := ""
	if step >= 1:
		prior = RadioSystem.LOCATIONS[_selections[0]]
	if step >= 2:
		prior += "  /  " + RadioSystem.SITUATIONS[_selections[1]]
	_open("TELSİZ FORMU  /  %d / 3" % (step + 1), REPORT_FIELDS[step], prior, "radio")
	for code: String in data:
		hud.add_button(data[code], _select_field.bind(step, code))
	hud.add_button("Geri" if step > 0 else "Telsizi bırak", _report_back.bind(step))

func _report_back(step: int) -> void:
	if step > 0:
		_selections.resize(step - 1)
		_report_step(step - 1)
	else:
		_return_to_watch()

func _select_field(step: int, value: String) -> void:
	_selections.append(value)
	if step < 2:
		_report_step(step + 1)
		return
	var reply := radio.submit_report(_selections[0], _selections[1], _selections[2])
	_return_to_watch()
	_on_notice(reply["message"])
	if night.night_number == 1 and prefs.values.hints and reply["status"] == "recorded" and story.stage == 0:
		hud.objective("Teyitler sabah tutanağında")

func _show_command() -> void:
	if director.phase == "response" or director.phase == "inspection":
		_on_notice("Bakanlık · Çağrı kayıtta. Mevzide bekleyin.")
		return
	if director.phase not in ["waiting", "online"]:
		return
	_open("100. GECE  /  KOMUTA DEVRİ", "Emir bekleniyor", "Dış hat sustu. Erler mevziden çıkacak emri bekliyor.", "command", 690)
	hud.add_button("Kaçış  /  Konvoyu çıkar", director.choose_escape)
	hud.add_button("Sığınak  /  Kışlayı boşalt", director.choose_shelter)
	hud.add_button("Mevziye dön", _return_to_watch)

func _show_terminal() -> void:
	if director.phase == "online":
		var info := "Saha devresi açık. 4 numaralı mevzi için acil yardım çağrısı gönderilebilir."
		if story.evidence.get("tag", false):
			info += "\n\nKünye 17 okundu. Sistemde iki imza var. Mahir Kaya’nın kaydını da gönderebilirsin."
		_open("BAKANLIK  /  ŞİFRELİ UYDU HATTI", "Bağlantı kuruldu", info, "terminal", 710)
		if story.evidence.get("tag", false):
			hud.add_button("Çağrıya kayıp nöbetçinin kaydını ekle", _send_tag)
		hud.add_button("Acil yardım çağrısı gönder", _request_distress).grab_focus()
		hud.add_button("Terminalden ayrıl", _return_to_watch)
	elif director.phase == "waiting":
		_open("BAKANLIK  /  ACİL DURUM TERMİNALİ", "HAT YOK", "Şifreli devre çevrimdışı.", "terminal", 690)
		hud.add_button("Terminalden ayrıl", _return_to_watch).grab_focus()
	elif director.phase in ["response", "inspection"]:
		_on_notice("Bakanlık · Çağrı doğrulandı. Yeni emir bekleyin.")

func _send_tag() -> void:
	story.evidence["tag_sent"] = true
	_request_distress()

func _request_distress() -> void:
	if director.send_distress():
		_return_to_watch()
		hud.objective("Özel birlik intikal ediyor")

func _on_uplink() -> void:
	world.set_terminal_status(true)
	audio.sfx("uplink")
	if _dialog in ["command", "terminal"]:
		_return_to_watch()
	hud.objective("%s  /  Masadaki Bakanlık terminali" % prefs.key_name("interact"))

func _on_special_units() -> void:
	world.set_siege(false)
	for figure: Node3D in _scene_actors.duplicate():
		if is_instance_valid(figure) and figure.get_meta("creature", false):
			_retreat(figure)
	_place_response_team(4, true)
	_illuminate(Vector3(13.4, 1.4, 1.7), 0.72)
	hud.objective("Bakanlık heyeti intikal ediyor")

func _interact(id: String) -> void:
	if mode != "watch" or _paused:
		return
	if apex.phase == "shelter":
		return
	if id.begins_with("curtain_"):
		var index := int(id.get_slice("_", 1))
		if index >= 0 and index < _curtains.size():
			_curtains[index] = not _curtains[index]
			world.set_curtain(index, _curtains[index])
			audio.sfx("switch")
		return
	if id == "lamp":
		_light = not _light
		world.set_interior_light(_light)
		audio.sfx("switch")
		return
	if apex.phase == "warning":
		return
	match id:
		"memory":
			if night.profile == "siege" and story.evidence.get("tag", false):
				_on_notice("Künye 17 · Terminal çevrimiçi olduğunda kayıp nöbetçinin kaydını gönder.")
			elif story.stage > 0:
				story.inspect_desk()
		"monitor":
			_show_monitor()
		"radio":
			_begin_report()
		"thermos":
			if player.drink_tea():
				audio.sfx("tea")
			else:
				hud.message("Biraz bekle.", 2.0)
		"seat":
			player.toggle_seat()
		"hatch":
			_hatch = not _hatch
			world.set_hatch(_hatch)
			audio.sfx("switch")
		"panel_1", "panel_2":
			if _hatch:
				night.activate_panel(int(id.right(1)))
		"logbook":
			_show_journal()
		"exit":
			if night.escape_allowed:
				hud.message("Kışla yolundaki yeşil lambaları izle.", 4.0)
			else:
				hud.message("Kapı kapalı. Mevzide kal.", 3.0)
		"barracks_entry":
			if night.escape_allowed and player.global_position.distance_to(world.barracks_entry) < 1.70:
				_start_escape()
		"terminal":
			if night.profile == "siege":
				_show_terminal()

func _on_notice(value: String) -> void:
	hud.message(value, 8.0)
	audio.sfx("radio")
	if mode == "watch":
		_journal.append("%s · %s" % [night.clock_text(), value])

func _on_panel(level: int) -> void:
	if level == 1:
		_place_response_team(2, false)
		audio.sfx("footsteps")
	else:
		_place_response_team(5, false)
		world.set_siege(true)
		audio.sfx("siren")
		hud.flash()

func _on_escape_changed(allowed: bool) -> void:
	world.set_exit(allowed)
	world.set_barracks_entry(allowed)
	player.sprint_allowed = allowed
	if allowed:
		hud.objective("Arka kapı  /  Kışlaya çekil")
	elif mode == "watch":
		hud.objective("")

func _start_escape() -> void:
	if not night.begin_escape():
		return
	mode = "escape"
	player.enabled = false
	player.set_physics_process(false)
	network.active = false
	network.drive(0.0)
	hud.close()
	hud.hide()
	_dialog = ""
	audio.set_shift(false)
	world.hide()
	escape_scene = ESCAPE.instantiate()
	escape_scene.position.z = 165.0
	escape_scene.set("night_seed", night.night_number)
	escape_scene.set("prefs", prefs)
	escape_scene.set("base_fov", player.base_fov)
	escape_scene.set("look_sensitivity", 0.0023 * player.look_scale)
	escape_scene.set("reduced_intensity", _reduced_intensity)
	escape_scene.connect("finished", _on_escape_finished)
	add_child(escape_scene)

func _on_escape_finished(survived: bool) -> void:
	if survived and escape_scene.get("archive_found"):
		story.evidence["tag"] = true
		_morning_text = "Dolap 17’den aldığın künye tutanağa eklendi. Aynı numarayı iki kişiye vermişler."
		radio.commander_trust = mini(radio.commander_trust + 12, 100)
	escape_scene.queue_free()
	escape_scene = null
	world.show()
	hud.show()
	network.active = true
	player.set_physics_process(true)
	player.reset(world.player_spawn)
	mode = "watch"
	night.complete_escape(survived)

func _on_apex_warning(text: String) -> void:
	_return_to_watch()
	player.spike(47.0)
	world.set_apex_atmosphere(true)
	audio.spatial("breath", Vector3(1.47, 1.38, -0.64), -5.0)
	hud.message("Telsiz · " + text, apex.seconds_remaining)
	hud.objective("Perdeler ve iç ışık")
	_journal.append("%s · Çeperde sessizlik. Korunma talimatı." % night.clock_text())

func _on_apex_shelter() -> void:
	hud.objective("Hareketsiz kal")
	hud.clear_message()

func _on_apex_finished() -> void:
	world.set_apex_atmosphere(false)
	if is_instance_valid(_apex_stalker):
		_apex_stalker.hide()
	hud.objective("")
	hud.message("Dış hat yeniden duyuluyor.", 4.0)
	if night.night_number <= 3:
		story.refresh_objective()

func _on_dawn() -> void:
	if night.profile == "siege":
		_checkpoint_for(night.night_number + 1, radio.commander_trust)
		start_night(_checkpoint_night, _checkpoint_trust)
		if story.evidence.get("tag_sent", false):
			_on_notice("Bakanlık · Mahir Kaya’nın kayıp kaydı kapatıldı. Annesi künyeyi teslim aldı.")
		else:
			_on_notice("İç hat · Standart vardiya protokolü yürürlükte.")
		return
	mode = "dawn"
	_paused = false
	player.enabled = false
	_return_to_watch()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	world.set_siege(false)
	audio.set_silence(true)
	audio.sfx("footsteps")
	hud.clear_message()
	hud.objective("")
	hud.message("06:00 · Nöbetçi astsubay mevziye yaklaşıyor.", 5.0)
	_dawn_figure = _create_figure(Vector3(0.44, 0.0, 4.5), true)
	_dawn_progress = 0.0
	world.set_exit(true)
	_dawn_figure.rotation.y = 0.0
	player.look_toward(Vector3(0.44, 1.38, 1.6))
	audio.story_cue("dawn", Story.DOOR)
	var result := radio.debrief()
	if night.night_number <= 3:
		_morning_text = story.close_shift(result["trust"])
	_checkpoint_for(night.night_number + 1, result["trust"])

func _show_debrief() -> void:
	var result := radio.debrief()
	var detail := "Teyit %d  ·  Yanlış alarm %d  ·  Eksik %d  ·  Komutan güveni %d/100" % [
		result["confirmed"], result["false_alarms"], result["missed"], result["trust"]]
	if not _morning_text.is_empty():
		detail += "\n\n" + _morning_text
	if _save_problem:
		detail += "\nKayıt yazılamadı. İlerleme bu oturumda geçerli."
	_open("06:00  /  NÖBET DEVİR TUTANAĞI", "Nöbetçi astsubay", detail, "debrief", 750)
	hud.add_scroll_text("\n\n".join(result["lines"]), 280)
	if night.night_number == 3:
		hud.add_button("Dosya 17   /   Son tutanak", _epilogue).grab_focus()
	else:
		hud.add_button("Sonraki nöbet  /  Gece %d" % _checkpoint_night,
			start_night.bind(_checkpoint_night, _checkpoint_trust)).grab_focus()
	hud.add_button("Ana menü", _leave_watch)

func _epilogue() -> void:
	mode = "epilogue"
	hud.set_hud_visible(false)
	audio.story_cue("dawn", Story.DESK)
	var ending := story.epilogue()
	_open("DOSYA 17    /    06:01     •     SON TUTANAK", ending[0], ending[1], "epilogue", 760)
	if not _short:
		hud.add_button("Sonraki nöbet  /  Gece 4", start_night.bind(4, _checkpoint_trust)).grab_focus()
	hud.add_button("Ana menü", _leave_watch).grab_focus()

func _ending(reason: String) -> void:
	if mode == "ending":
		return
	mode = "ending"
	_paused = false
	hud.set_hud_visible(false)
	hud.clear_message()
	var lines: Array = ENDINGS.get(reason, ENDINGS["overrun"])
	var detail: String = lines[1]
	if reason == "apex" and not apex.failure_reason.is_empty():
		detail = apex.failure_reason + "\n\n" + detail
	if reason != "court":
		audio.set_shift(false)
	if reason == "apex":
		_play_apex_strike()
		get_tree().create_timer(0.90).timeout.connect(_present_ending.bind(lines, detail))
	else:
		if reason != "court":
			audio.sfx("impact")
		_present_ending(lines, detail)

func _present_ending(lines: Array, detail: String) -> void:
	if mode != "ending":
		return
	_open("NÖBET TAMAMLANAMADI  /  GECE %d  /  %s" % [night.night_number, night.clock_text()],
		lines[0], detail, "ending", 680)
	hud.add_button("Bu nöbeti yeniden başlat",
		start_night.bind(night.night_number, _shift_start_trust)).grab_focus()
	hud.add_button("Ana menü", _leave_watch)

func _on_event_started(event: Dictionary) -> void:
	radio.record_event(event)
	var channel: int = event["camera"]
	var actors: Array[OutpostFigure] = []
	match String(event["kind"]):
		"interference":
			network.set_condition(channel, SecurityCameraNetwork.State.INTERFERENCE)
		"technical":
			var pole: Vector3 = world.security_cameras[channel].origin
			_fx.burst(pole, DEBRIS_AMBER, 1.25)
			audio.spatial("electrical", pole, -8.0)
			network.set_condition(channel, SecurityCameraNetwork.State.TECHNICAL)
		"occlusion":
			_begin_lens_attack(event, actors)
		"shift":
			network.set_shift(channel, true)
			audio.spatial("scrape", world.security_cameras[channel].origin)
		"binocular":
			var i: int = event["clue"]
			if i >= 0 and i < world.clue_positions.size():
				_clue = _create_figure(world.clue_positions[i] - Vector3.UP * 1.95, false, true)
				_clue_seen = false
				actors.append(_clue)
		"intrusion":
			_spawn_contact(channel, actors, 3)
			var contact := actors[0].global_position
			audio.spatial("footsteps", contact, -7.0)
			_illuminate(contact, 0.40)
		"massive":
			_spawn_contact(channel, actors, 9)
			audio.sfx("siege")
			hud.flash()
			player.spike(42.0)
			var contact := actors[0].global_position
			_illuminate(contact, 0.76)
			_fx.burst(contact + Vector3.UP * 0.7, DEBRIS_AMBER, 1.5)
		"apex":
			_apex_age = 0.0
			_apex_knocks = 0
			_apex_stalker = _create_figure(Vector3(6.2, -0.10, -4.7), false, false, true)
			_apex_stalker.set_meta("scripted", true)
			_apex_stalker.hide()
			actors.append(_apex_stalker)
			var preparation := FIRST_APEX_PREPARATION if night.night_number in [1, 3] else ApexThreat.WARNING_SECONDS
			if prefs.values.assist:
				preparation += 12.0
			if night.night_number > 3 and _shift_start_trust >= 70:
				preparation += 3.0
			apex.start(preparation)
		"crawler", "echo", "hanger", "wire":
			_begin_encounter(event)
	_event_actors[event["id"]] = actors

func _on_event_ended(event: Dictionary) -> void:
	var channel: int = event["camera"]
	match String(event["kind"]):
		"technical", "interference", "occlusion":
			network.set_condition(channel, SecurityCameraNetwork.State.LIVE)
		"shift":
			network.set_shift(channel, false)
		"binocular":
			_clue = null
		"massive":
			world.set_siege(false)
	var id: String = event["id"]
	_lens_attacks.erase(id)
	if _encounters.has(id):
		_encounters[id].queue_free()
		_encounters.erase(id)
	for actor: Node3D in _event_actors.get(id, []):
		if is_instance_valid(actor):
			if String(event["kind"]) in ["intrusion", "massive"] and mode == "watch":
				_retreat(actor)
			else:
				actor.queue_free()
	_event_actors.erase(id)

func _retreat(actor: Node3D) -> void:
	var away := Vector3(actor.position.x, 0.0, actor.position.z).normalized()
	actor.set_meta("scripted", true)
	actor.set_meta("contact", false)
	actor.rotation.y = atan2(-away.x, -away.z)
	var movement := actor.create_tween()
	movement.tween_property(actor, "position", actor.position + away * 10.5, 2.4)
	movement.tween_callback(actor.queue_free)

func _create_figure(at: Vector3, human: bool, detail := false, apex_form := false) -> OutpostFigure:
	var figure := OutpostFigure.new()
	add_child(figure)
	figure.position = at
	figure.build(human, detail, apex_form)
	figure.set_meta("creature", not human)
	figure.set_meta("origin", at)
	figure.set_meta("contact", not human and not detail)
	_scene_actors.append(figure)
	return figure

func _spawn_contact(channel: int, actors: Array[OutpostFigure], count: int) -> void:
	var mount: Transform3D = world.security_cameras[channel]
	var fwd := -mount.basis.z
	var right := mount.basis.x
	const DISTANCES := [9.5, 7.2, 7.0, 5.3, 4.1, 7.1, 3.9, 10.0]
	var distance: float = DISTANCES[channel]
	var narrow := channel == 4 or channel == 6
	for index in range(count):
		var step := float(index) - float(count - 1) / 2.0
		var lateral := (0.78 if narrow else 1.6) * step
		var spot := mount.origin + fwd * (distance + absf(step) * (0.0 if narrow else 0.65)) + right * lateral
		spot.y = 0.0
		var figure := _create_figure(spot, false)
		figure.rotation.y = atan2(fwd.x, fwd.z)
		figure.set_meta("drift", right * (0.42 + float(index % 3) * 0.36))
		actors.append(figure)

func _spawn_siege() -> void:
	for sector in [0, 1, 3, 5, 7]:
		var actors: Array[OutpostFigure] = []
		_spawn_contact(sector, actors, 6)

func _begin_encounter(event: Dictionary) -> void:
	var kind: String = event["kind"]
	var layout: Array = ENCOUNTER_LAYOUT[kind]
	var encounter := UncannyEncounter.new()
	add_child(encounter)
	encounter.configure(kind, layout[0], layout[1], event["duration"])
	encounter.scare_window.connect(_on_encounter_reveal.bind(int(event["camera"]), String(layout[2])))
	encounter.environmental_contact.connect(_on_encounter_contact)
	_encounters[event["id"]] = encounter

func _on_encounter_contact(point: Vector3, force: float) -> void:
	audio.spatial("scrape", point, -6.0)
	_fx.burst(point, Color("#aaa28e"), force)
	_illuminate(point, minf(force, 0.45))

func _on_encounter_reveal(point: Vector3, strength: float, channel: int, sound: String) -> void:
	audio.spatial(sound, point, -7.0)
	_illuminate(point, minf(strength * 0.65, 0.55))
	if prefs.values.captions and not hud.modal_open and apex.phase == "idle":
		hud.message("[Dışarıdan bir nefes]" if sound == "breath" else "[Metal üzerinde sürtünme]", 2.0)
	if _dialog == "monitor" and network.selected == channel:
		network.shock(channel, strength)
		if _point_in_cctv(point, channel):
			audio.scare(_reduced_intensity)
			player.spike(17.0 * strength)
	elif not hud.modal_open and player.global_position.distance_to(point) < 15.0:
		var direction := point - player.camera.global_position
		if direction.normalized().dot(-player.camera.global_basis.z) > 0.33 and player.sightline_clear(point):
			hud.jolt(strength * 0.73, direction.dot(player.camera.global_basis.x))
			player.spike(22.0 * strength)

func _point_in_cctv(point: Vector3, channel: int) -> bool:
	var camera := network.cameras[channel]
	return not camera.is_position_behind(point) and camera.is_position_in_frustum(point)

func _begin_lens_attack(event: Dictionary, actors: Array[OutpostFigure]) -> void:
	var channel: int = event["camera"]
	var mount: Transform3D = world.security_cameras[channel]
	var flank := mount.basis.x * (-1.0 if channel % 2 else 1.0)
	var approach := mount.origin - mount.basis.z * 4.2 + flank * 3.4 - Vector3.UP * 1.42
	var strike := mount.origin - mount.basis.z * 0.48 + flank * 0.30 - Vector3.UP * 1.73
	var figure := _create_figure(approach, false)
	figure.set_meta("scripted", true)
	figure.rotation.y = atan2(approach.x - mount.origin.x, approach.z - mount.origin.z)
	actors.append(figure)
	_lens_attacks[event["id"]] = {"actor": figure, "start": approach, "strike": strike, "mount": mount.origin,
		"channel": channel, "age": 0.0, "hit": false}
	audio.spatial("scrape", approach)

func _tick_horror(delta: float) -> void:
	for encounter in _encounters.values():
		encounter.tick(delta)
	for attack in _lens_attacks.values():
		if attack["hit"]:
			continue
		attack["age"] += delta
		var age: float = attack["age"]
		var figure: OutpostFigure = attack["actor"]
		var channel: int = attack["channel"]
		var push := pow(clampf(age / LENS_CONTACT_TIME, 0.0, 1.0), 2.7)
		var approach: Vector3 = attack["start"]
		figure.position = approach.lerp(attack["strike"], push)
		if age >= LENS_CONTACT_TIME:
			attack["hit"] = true
			network.set_condition(channel, SecurityCameraNetwork.State.OCCLUDED)
			network.shock(channel, 0.95)
			audio.spatial("impact", attack["mount"], -8.0)
			if _dialog == "monitor" and network.selected == channel:
				audio.scare(_reduced_intensity)
				player.spike(28.0)
	_tick_apex_pass(delta)
	if _incident_strength > 0.0:
		_incident_strength = move_toward(_incident_strength, 0.0, delta * 0.73)
		world.set_incident_lights(_incident_at, _incident_strength)

func _tick_apex_pass(delta: float) -> void:
	if not is_instance_valid(_apex_stalker) or apex.phase not in ["warning", "shelter"]:
		return
	_apex_age += delta
	if _apex_age < 2.0:
		return
	var progress := clampf((_apex_age - 2.0) / 14.0, 0.0, 1.0)
	var east := Vector3(6.2, -0.10, -4.7).lerp(Vector3(1.55, -0.10, -0.44), clampf(progress * 1.8, 0.0, 1.0))
	var rear := Vector3(1.55, -0.10, -0.44).lerp(Vector3(0.76, -0.10, 2.8), clampf((progress - 0.55) / 0.45, 0.0, 1.0))
	_apex_stalker.position = east if progress < 0.55 else rear
	_apex_stalker.rotation.y = atan2(_apex_stalker.position.x, _apex_stalker.position.z)
	_apex_stalker.visible = progress < 1.0
	if progress >= 0.37 and _apex_knocks == 0:
		_apex_knocks = 1
		if prefs.values.captions and apex.phase == "shelter":
			hud.message("[Sağ camda sert bir vuruş]", 2.0)
		var glass := Vector3(1.12, 1.48, -0.49)
		_illuminate(glass, 0.42)
		audio.spatial("impact", glass, -5.0)
		hud.jolt(0.55, 1.0)
	elif progress >= 0.77 and _apex_knocks == 1:
		_apex_knocks = 2
		if prefs.values.captions and apex.phase == "shelter":
			hud.message("[Kapının arkasında sürtünme]", 2.0)
		audio.spatial("scrape", Vector3(0.47, 1.05, 1.15), -3.0)

func _play_apex_strike() -> void:
	_dialog = "impact"
	hud.close()
	player.enabled = false
	world.set_interior_light(false)
	world.set_exit(true)
	var attack := _create_figure(Vector3(0.96, -0.54, 1.72), false, false, true)
	attack.set_meta("scripted", true)
	attack.scale *= 0.66
	var arrival := Vector3(0.57, -0.46, 0.87)
	var toward_player := player.global_position - arrival
	attack.rotation.y = atan2(-toward_player.x, -toward_player.z)
	player.look_toward(Vector3(0.44, 1.43, 1.32))
	var motion := create_tween()
	motion.tween_property(attack, "position", arrival, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_interval(0.20)
	motion.tween_callback(attack.hide)
	world.set_incident_lights(Vector3(0.41, 1.40, 1.23), 0.82)
	hud.jolt(1.0, 1.0)
	audio.scare(_reduced_intensity)

func _illuminate(point: Vector3, strength: float) -> void:
	if strength < _incident_strength:
		return
	_incident_at = point
	_incident_strength = strength
	world.set_incident_lights(point, strength)

func _place_response_team(count: int, inspectors: bool) -> void:
	for index in range(count):
		var row := float(index / 2)
		var at := Vector3(13.9 - row * 0.68, 0.0, 2.18 + float(index % 2) * 0.56)
		var trooper := _create_figure(at, true)
		trooper.set_meta("scripted", true)
		trooper.rotation.y = PI * 0.5
		var patrol := trooper.create_tween()
		patrol.tween_interval(0.48 * index)
		patrol.tween_property(trooper, "position", Vector3(2.0 + row * 0.64, 0.0, at.z), 6.8 if inspectors else 5.6)
		patrol.tween_property(trooper, "rotation:y", 0.0, 0.28)

func _animate_actors(time: float) -> void:
	for actor in _scene_actors:
		if not is_instance_valid(actor) or actor == _dawn_figure:
			continue
		actor.sway(time * 2.1 + actor.position.x, 0.18)
		if actor.get_meta("scripted", false):
			continue
		var origin: Vector3 = actor.get_meta("origin")
		var drift: Vector3 = actor.get_meta("drift", Vector3.ZERO)
		actor.position = origin + drift * sin(time * 0.61 + origin.z)

func _observe_clue() -> void:
	if not player.binoculars or _clue_seen or not is_instance_valid(_clue):
		return
	var point := _clue.global_position + Vector3.UP * 1.96
	var relative := point - player.camera.global_position
	if relative.normalized().dot(-player.camera.global_basis.z) > cos(deg_to_rad(player.zoom * 0.21)) and player.sightline_clear(point):
		_clue_seen = true
		player.spike(38.0)
		hud.message("Dürbün · Üst hatta belirsiz hareket.", 4.5)
		_journal.append("%s · Dürbünde üst hat hareketi." % night.clock_text())

func _observe_contacts() -> void:
	var eye := player.camera.global_position
	var aim := -player.camera.global_basis.z
	var threshold := cos(deg_to_rad(player.camera.fov * 0.57))
	for actor in _scene_actors:
		if not is_instance_valid(actor) or not actor.visible or not actor.get_meta("contact", false):
			continue
		var point := actor.global_position + Vector3.UP * 1.57 * actor.scale.y
		var offset := point - eye
		if offset.length_squared() < 1200.0 and aim.dot(offset.normalized()) >= threshold and player.sightline_clear(point):
			actor.set_meta("contact", false)
			player.spike(17.0)

func _clear_actors() -> void:
	for encounter in _encounters.values():
		encounter.queue_free()
	_encounters.clear()
	_lens_attacks.clear()
	_apex_stalker = null
	_incident_strength = 0.0
	world.set_incident_lights(Vector3.ZERO, 0.0)
	world.set_apex_atmosphere(false)
	_fx.clear()
	for actor in _scene_actors:
		if is_instance_valid(actor):
			actor.queue_free()
	_scene_actors.clear()
	_event_actors.clear()
	_clue = null
	_dawn_figure = null

func _checkpoint_for(next_night: int, trust: int) -> void:
	_checkpoint_night = next_night
	_checkpoint_trust = trust
	_checkpoint_evidence = story.evidence.duplicate(true)
	if _short:
		for id: String in _collected_endings():
			_checkpoint_evidence["unlocked_" + id] = true
		if story.evidence.has("ending"):
			_checkpoint_evidence["unlocked_" + story.evidence.ending] = true
	elif story.night > 3 and story._message_index >= 0 and story.stage > 0:
		_checkpoint_evidence["last_note"] = Story.MESSAGES[story._message_index]
	_saves[_short] = {"night": next_night, "trust": trust, "evidence": _checkpoint_evidence}
	_save_problem = false
	if not _save_enabled:
		return
	var path := Archive.SHORT_STORY if _short else Archive.CAMPAIGN
	var err := Archive.write(path, next_night, trust, _checkpoint_evidence)
	_save_problem = err != OK
	if _save_problem:
		push_warning("Nöbet kaydedilemedi. " + error_string(err))
		hud.message("Kayıt yazılamadı. Yeni ilerleme yalnız bu oturumda geçerli.", 12.0)
