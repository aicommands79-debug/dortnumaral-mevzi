extends SceneTree

const Night := preload("res://scripts/NightManager.gd")
const Radio := preload("res://scripts/RadioSystem.gd")
const Apex := preload("res://scripts/ApexThreat.gd")
const Siege := preload("res://scripts/Night100Director.gd")

var _failed: int = 0


func _initialize() -> void:
	for test in [_routine_and_reports, _panel_and_escape, _apex, _night_100]:
		if test.call() != true:
			_check(false, "Test tamamlanmadı: %s" % test.get_method())
	print("Watch systems: %d failures." % _failed)
	quit(1 if _failed else 0)


func _routine_and_reports() -> bool:
	var night := Night.new()
	var radio := Radio.new()
	var dawns: Array[bool] = []
	var observed: Array[String] = []
	night.event_started.connect(radio.record_event)
	night.event_started.connect(func(event: Dictionary) -> void: observed.append(event["kind"]))
	night.dawn_reached.connect(func() -> void: dawns.append(true))
	radio.start_night(75)
	night.start_night(1)
	_check(night.clock_text() == "00:00", "Nöbet gece yarısı başlar.")
	night.tick(72.0)
	radio.tick(72.0)
	_check(observed == ["interference", "technical", "crawler", "occlusion"], "İlk gece öğretici olay sırası.")
	_check(night.clock_text() == "01:12", "Dakika hızı.")
	radio.submit_report("cam_1", "visual_loss", "verify_contact")
	_check(radio.commander_trust == 79, "Doğru rapor güveni artırır.")
	var repeat := radio.submit_report("cam_1", "visual_loss", "verify_contact")
	_check(repeat["status"] == "duplicate", "Çifte raporun ikinci kredisi yok.")
	radio.submit_report("cam_0", "visual_loss", "technical_check")
	_check(radio.commander_trust == 70, "Teknik arıza raporu yanlış alarm sayılır.")
	night.tick(288.0)
	night.tick(12.0)
	_check(dawns.size() == 1 and night.clock_text() == "06:00", "Saat 06:00'da bir kez devir.")
	var debrief := radio.debrief()
	_check(debrief["confirmed"] == 1 and debrief["false_alarms"] == 1 and debrief["missed"] == 7, "Sabah doğrulama, yanlış alarm ve eksik kayıt.")
	_check(radio.debrief()["trust"] == 49, "Sorgu tek kez güven cezası uygular.")
	radio.free()
	night.free()
	return true


func _panel_and_escape() -> bool:
	var night := Night.new()
	var endings: Array[String] = []
	var activations: Array[int] = []
	var dawns: Array[bool] = []
	var ended: Array[String] = []
	night.ending_requested.connect(func(code: String) -> void: endings.append(code))
	night.panel_activated.connect(func(level: int) -> void: activations.append(level))
	night.dawn_reached.connect(func() -> void: dawns.append(true))
	night.event_ended.connect(func(event: Dictionary) -> void: ended.append(event["kind"]))
	night.start_night(1)
	night.tick(210.0)
	night.activate_panel(1)
	night.tick(8.0)
	_check(activations == [1] and ended.has("intrusion"), "Sessiz takviye sınırlı sızmayı dağıtır.")
	night.activate_panel(2)
	_check(endings == ["court"], "Normal gecede siren askeri mahkemeye götürür.")
	night.start_night(4)
	_check(night.profile == "rotation" and not night.begin_escape(), "Erken çekilme kapalı.")
	night.tick(320.0)
	_check(night.begin_escape(), "Birlik değişiminde yoğun temas çekilme izni açar.")
	night.tick(100.0)
	_check(dawns.is_empty(), "Kışla sekansı sürerken gece saati bekler.")
	night.complete_escape(true)
	_check(dawns.size() == 1, "Başarılı kışla savunması sabaha geçer.")
	night.start_night(7)
	night.activate_panel(2)
	_check(endings == ["court", "court"], "Tek nöbetçide erken seferberlik geçersiz.")
	night.start_night(7)
	night.tick(320.0)
	night.activate_panel(2)
	night.tick(40.0)
	_check(endings.size() == 2 and dawns.size() == 2, "Yoğun temasta yetkili seferberlik sabaha ulaşır.")
	night.start_night(7)
	night.tick(360.0)
	_check(endings.back() == "overrun", "Müdahalesiz büyük saldırı mevziyi düşürür.")
	night.start_night(125)
	night.tick(360.0)
	_check(dawns.size() == 3, "Döngü 100. geceden sonra sürer.")
	night.free()
	return true


func _apex() -> bool:
	var apex := Apex.new()
	var silence: Array[bool] = []
	var losses: Array[bool] = []
	apex.forest_silence_changed.connect(func(active: bool) -> void: silence.append(active))
	apex.failed.connect(func() -> void: losses.append(true))
	apex.start()
	apex.tick(Apex.WARNING_SECONDS, false, true, false)
	_check(losses.size() == 1, "Açık perde tehdidi tetikler.")
	apex.reset()
	apex.start()
	apex.tick(Apex.WARNING_SECONDS, true, true, false)
	apex.tick(0.1, true, true, true)
	_check(losses.size() == 2, "Sığınma sırasında hareket tehdidi tetikler.")
	apex.reset()
	apex.start()
	apex.tick(Apex.WARNING_SECONDS, true, true, false)
	apex.tick(Apex.SHELTER_SECONDS, true, true, false)
	_check(apex.phase == "idle" and silence == [true, false, true, false, true, false], "Hareketsiz bekleyişten sonra orman sesi döner.")
	apex.free()
	return true


func _night_100() -> bool:
	var director := Siege.new()
	var endings: Array[String] = []
	var completions: Array[bool] = []
	director.ending_requested.connect(func(code: String) -> void: endings.append(code))
	director.resolved.connect(func() -> void: completions.append(true))
	director.start()
	director.choose_escape()
	director.start()
	director.choose_shelter()
	_check(endings == ["convoy", "shelter"], "Konvoy ve sığınak farklı kötü sonlara gider.")
	director.start()
	director.tick(49.0)
	_check(not director.send_distress(), "Uydu devresi erken çağrı kabul etmez.")
	director.tick(1.0)
	_check(director.send_distress(), "50 saniyede şifreli yardım çağrısı.")
	director.choose_shelter()
	director.tick(Siege.RESPONSE_SECONDS)
	director.tick(Siege.INSPECTION_SECONDS)
	_check(completions.size() == 1 and endings.size() == 2, "Yardım çağrısını özel birlik ve inceleme izler.")
	var night := Night.new()
	night.start_night(100)
	night.tick(500.0)
	_check(night.profile == "siege" and night.clock_text() != "06:00", "Kuşatma normal saatle bitmez.")
	night.finish_night_100()
	_check(night.clock_text() == "06:00", "İnceleme geceyi bitirir.")
	night.start_night(101)
	_check(night.profile == "routine" and night.clock_text() == "00:00", "101. gece normal vardiya.")
	night.free()
	director.free()
	return true


func _check(condition: bool, description: String) -> void:
	if not condition:
		_failed += 1
		push_error(description)
