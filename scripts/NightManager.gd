class_name NightManager
extends Node

signal event_started(event: Dictionary)
signal event_ended(event: Dictionary)
signal dawn_reached
signal escape_changed(allowed: bool)
signal ending_requested(ending: String)
signal notice(message: String)
signal panel_activated(level: int)

const NIGHT_SECONDS := 360.0
const DAWN_MINUTES := 360

var night_number: int = 1
var profile: String = "routine"
var escape_allowed: bool = false
var elapsed: float = 0.0

var _schedule: Array[Dictionary] = []
var _active_events: Array[Dictionary] = []
var _next_event: int = 0
var _running: bool = false
var _escaping: bool = false
var _silent_called: bool = false
var _siren_called: bool = false


func start_night(number: int) -> void:
	night_number = maxi(1, number)
	profile = _profile_for_night(night_number)
	elapsed = 0.0
	_next_event = 0
	_escaping = false
	_silent_called = false
	_siren_called = false
	_active_events.clear()
	_set_escape_allowed(false)
	_schedule = _make_schedule()
	_running = true


func tick(delta: float) -> void:
	if not _running or _escaping:
		return
	if profile == "siege":
		elapsed = minf(NIGHT_SECONDS - 1.0, elapsed + delta)
		return
	var target_time := minf(NIGHT_SECONDS, elapsed + delta)
	while _running and _next_event < _schedule.size():
		var event := _schedule[_next_event]
		var event_time: float = event["start"]
		if event_time > target_time:
			break
		elapsed = event_time
		_expire_events()
		if not _running:
			return
		_next_event += 1
		_active_events.append(event)
		event_started.emit(event)
		if event["kind"] == "massive" and profile == "rotation":
			_set_escape_allowed(true)
		var cue: String = event["cue"]
		if not cue.is_empty():
			notice.emit(cue)
	if not _running:
		return
	elapsed = target_time
	_expire_events()
	if _running and elapsed >= NIGHT_SECONDS:
		_reach_dawn()


func clock_text() -> String:
	var minute := mini(DAWN_MINUTES, floori(elapsed * DAWN_MINUTES / NIGHT_SECONDS))
	return "%02d:%02d" % [floori(float(minute) / 60.0), minute % 60]


func briefing_text() -> String:
	match profile:
		"rotation":
			return "BİRLİK DEĞİŞİMİ · Personel %10. Geniş çaplı temas bildirildiğinde kışla koridoruna çekilme emri geçerlidir."
		"isolated":
			return "TEK NÖBETÇİ · Hazır kıta nöbet dışı. Tam seferberlik yetkisi yalnız geniş çaplı temas sırasında size aittir."
		"siege":
			return "DIŞ HAT KAPALI · Rütbelilere ulaşılamıyor. Bakanlık devresi çevrimdışı."
	return "NORMAL NÖBET · Hazır kıta görevde. Sınırlı sızmada sessiz takviye. Tam seferberlik yetkisi komutanlıktadır."


func activate_panel(level: int) -> void:
	if not _running or _escaping or profile == "siege":
		return
	if level == 1:
		_call_silent_support()
	elif level == 2:
		_call_full_mobilization()


func begin_escape() -> bool:
	if not _running or _escaping or not escape_allowed:
		return false
	_escaping = true
	_set_escape_allowed(false)
	notice.emit("İç hat · Kışla koridoruna çekilin. Takviye yolda.")
	return true


func complete_escape(survived: bool) -> void:
	if not _escaping:
		return
	_escaping = false
	if survived:
		_reach_dawn()
	else:
		_end_night("escape_lost")


func finish_night_100() -> void:
	if _running and profile == "siege":
		_reach_dawn()


func _call_silent_support() -> void:
	if _silent_called:
		notice.emit("İç hat · Hazır kıta zaten görevlendirildi.")
		return
	var intrusion := _get_active_event("intrusion")
	if intrusion.is_empty():
		notice.emit("İç hat · Sessiz takviye için sınırlı sızma teyidi bekleniyor.")
		return
	intrusion["ends_at"] = minf(intrusion["ends_at"], elapsed + 8.0)
	_silent_called = true
	panel_activated.emit(1)
	notice.emit("İç hat · Hazır kıta sessizce sevk edildi. Mevzide kalın.")


func _call_full_mobilization() -> void:
	if _siren_called:
		notice.emit("İç hat · Tam seferberlik yürürlükte.")
		return
	var assault := _get_active_event("massive")
	if profile != "isolated" or assault.is_empty():
		panel_activated.emit(2)
		_end_night("court")
		return
	_siren_called = true
	assault["ends_at"] = minf(assault["ends_at"], elapsed + 10.0)
	panel_activated.emit(2)
	notice.emit("İç hat · Tam seferberlik yürürlükte. Takviye hattı devralıyor.")


func _get_active_event(kind: String) -> Dictionary:
	for event in _active_events:
		if event["kind"] == kind:
			return event
	return {}


func _expire_events() -> void:
	for index in range(_active_events.size() - 1, -1, -1):
		var event := _active_events[index]
		if float(event["ends_at"]) > elapsed:
			continue
		_active_events.remove_at(index)
		event_ended.emit(event)
		if event["kind"] == "massive":
			_set_escape_allowed(false)
			if not _siren_called:
				_end_night("overrun")
				return


func _reach_dawn() -> void:
	_running = false
	elapsed = NIGHT_SECONDS
	_clear_active_events()
	dawn_reached.emit()


func _end_night(ending: String) -> void:
	_running = false
	_escaping = false
	_clear_active_events()
	ending_requested.emit(ending)


func _clear_active_events() -> void:
	_set_escape_allowed(false)
	for event in _active_events:
		event_ended.emit(event)
	_active_events.clear()


func _set_escape_allowed(allowed: bool) -> void:
	if allowed == escape_allowed:
		return
	escape_allowed = allowed
	escape_changed.emit(allowed)


func _profile_for_night(number: int) -> String:
	if number == 100:
		return "siege"
	if number == 101:
		return "routine"
	match number % 12:
		4:
			return "rotation"
		7:
			return "isolated"
	return "routine"


func _make_schedule() -> Array[Dictionary]:
	var schedule: Array[Dictionary] = []
	if profile == "siege":
		return schedule
	var rng := RandomNumberGenerator.new()
	rng.seed = night_number ^ 0x4d45565a
	var first_night := night_number == 1
	var channel := 0 if first_night else rng.randi_range(0, 3)
	var shift := 0.0 if first_night else rng.randf_range(-5.0, 5.0)
	var clue := 0 if first_night else rng.randi_range(0, 3)
	var permanent := first_night or rng.randf() < 0.42
	var outage_duration := NIGHT_SECONDS - (32.0 + shift) if permanent else 24.0
	var visual_channel := (channel + 1) % 4
	var displaced_channel := (channel + 2) % 4
	var intrusion_channel := (channel + 3) % 4
	schedule.append(_event("interference", 10.0, 12.0, (channel + 3) % 4, -1, "", "", "",
			"Hat bakımı · Kısa süreli parazit. Yerel beslemeyi izleyin." if first_night else ""))
	schedule.append(_event("technical", 32.0 + shift, outage_duration, channel, -1, "", "", "",
			"Hat bakımı · Bir kanal enerji dışı. Kalan hatlara aktarım otomatik." if first_night else ""))
	schedule.append(_event("occlusion", 72.0 + shift, 32.0, visual_channel, -1,
			_camera_location(visual_channel), "visual_loss", "verify_contact",
			"Telsiz · Görüntü kaybında sağlam kanalların hat kalitesini karşılaştırın." if first_night else ""))
	schedule.append(_event("shift", 112.0 - shift, 30.0, displaced_channel, -1,
			_camera_location(displaced_channel), "angle_change", "monitor",
			"Telsiz · Direk hizalarını önceki görüntüyle karşılaştırın." if first_night else ""))
	schedule.append(_event("binocular", 156.0 + shift, 40.0, -1, clue,
			"treeline", "unknown_movement", "monitor",
			"Dış hat · Ağaç üst hattında kısa bir yansıma. Dürbünle tarayın."))
	schedule.append(_event("intrusion", 210.0 - shift, 44.0, intrusion_channel, -1,
			"perimeter", "perimeter_entry", "request_support",
			"Dış hat · Tel boyunca seyrek hareket. Sınırlı sızma şüphesi."))
	# A night of rain breaks the shelter pattern. Later rotations have a
	# bounded window so the final emergency can never interrupt shelter.
	if night_number != 2 and (night_number <= 7 or profile != "routine" or rng.randf() > 0.28):
		var warning_time := 276.0 + shift
		if night_number == 3:
			warning_time = 263.0
		elif night_number > 3:
			warning_time = rng.randf_range(255.0, 273.0)
		schedule.append(_event("apex", warning_time, 55.0 if night_number in [1, 3] else 45.0, -1, -1, "", "", "", ""))
	if profile == "rotation" or profile == "isolated":
		var order := "Kışla koridoru açık. Hemen içeri çekilin." if profile == "rotation" else "Tek nöbetçi yetkisi açık. Tam seferberlik başlatın."
		schedule.append(_event("massive", 320.0, 39.0, intrusion_channel, -1,
				"perimeter", "concentrated_contact", "major_breach",
				"Dış hat · Birden çok kesimde yoğun temas. " + order))
	elif night_number > 3 and rng.randf() < 0.55:
		schedule.append(_event("occlusion", 325.0, 27.0, displaced_channel, -1,
				_camera_location(displaced_channel), "visual_loss", "verify_contact", ""))
	schedule.append(_event("crawler", 46.0 + shift, 19.0, 5, -1,
			_camera_location(5), "unknown_movement", "monitor", ""))
	schedule.append(_event("echo", 124.0 - shift, 21.0, 6, -1,
			_camera_location(6), "unknown_movement", "monitor", ""))
	schedule.append(_event("hanger", 184.0 + shift, 24.0, 7, -1,
			_camera_location(7), "unknown_movement", "monitor", ""))
	schedule.append(_event("wire", 252.0 - shift, 19.0, 4, -1,
			_camera_location(4), "unknown_movement", "monitor", ""))
	# Keep physical encounters on the cameras that can actually see them.
	# Shuffle time slots, not their locations. Replays keep the same seed.
	if not first_night:
		var slots := [39.0, 114.0, 178.0, 237.0]
		if night_number == 2:
			slots = [33.0, 127.0, 218.0, 295.0]
		for index in range(3, 0, -1):
			var swap := rng.randi_range(0, index)
			var old: float = slots[index]
			slots[index] = slots[swap]
			slots[swap] = old
		for index in 4:
			var encounter := schedule[schedule.size() - 4 + index]
			if encounter["kind"] == "wire" and night_number <= 3 and slots[index] in [114.0, 127.0, 178.0]:
				slots[index] = 63.0
			encounter["start"] = slots[index] + rng.randf_range(-6.0, 6.0)
			encounter["ends_at"] = encounter["start"] + encounter["duration"]
			encounter["id"] = "%s_%03d" % [encounter["kind"], roundi(encounter["start"])]
	schedule.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["start"] < b["start"])
	return schedule


func _camera_location(channel: int) -> String:
	return "cam_%d" % channel


func _event(kind: String, time: float, duration: float, camera: int, clue: int,
		location: String, situation: String, assessment: String, cue: String) -> Dictionary:
	return {
		"id": "%s_%03d" % [kind, roundi(time)],
		"kind": kind,
		"camera": camera,
		"clue": clue,
		"location": location,
		"situation": situation,
		"assessment": assessment,
		"reportable": not location.is_empty(),
		"cue": cue,
		"start": time,
		"duration": duration,
		"ends_at": time + duration,
	}
