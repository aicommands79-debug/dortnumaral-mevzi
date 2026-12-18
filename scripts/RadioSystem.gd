class_name RadioSystem
extends Node

const LOCATIONS := {
	"cam_0": "Kamera 01",
	"cam_1": "Kamera 02",
	"cam_2": "Kamera 03",
	"cam_3": "Kamera 04",
	"cam_4": "Kamera 05",
	"cam_5": "Kamera 06",
	"cam_6": "Kamera 07",
	"cam_7": "Kamera 08",
	"treeline": "Ağaç üst hattı",
	"perimeter": "Tel örgü hattı",
}
const SITUATIONS := {
	"visual_loss": "Görüntü kaybı",
	"angle_change": "Açı sapması",
	"unknown_movement": "Belirsiz hareket",
	"perimeter_entry": "Sınırlı sızma",
	"concentrated_contact": "Yoğun temas",
}
const ASSESSMENTS := {
	"technical_check": "Teknik arıza",
	"verify_contact": "Fiziksel engel şüphesi",
	"monitor": "Gözlem sürüyor",
	"request_support": "Sessiz takviye gerekli",
	"major_breach": "Geniş çaplı ihlal",
}
const REPORT_GUIDE := (
	"Kamerada görüntü kaybı · Diğer kanallar güçlendiyse bakım kaydıdır. Sabit ya da düşük kalitede fiziksel engel şüphesi bildirin.\n"
	+ "Hiza kayması ya da dürbün teması · Sapmayı veya hareketi bildirin, gözlemi sürdürün.\n"
	+ "Kamera çevresinde şekil veya gölge · Kanal numarasıyla belirsiz hareket bildirin.\n"
	+ "Tel hattında sınırlı sızma · Sessiz takviye isteyin. Birden çok kesimde yoğun temas · Geniş çaplı ihlal bildirin."
)

var commander_trust: int = 75

var _events: Array[Dictionary] = []
var _reports: Array[Dictionary] = []
var _matched: Dictionary[String, bool] = {}
var _failed_combinations: Dictionary[String, bool] = {}
var _elapsed: float = 0.0
var _debrief: Dictionary = {}


func start_night(trust: int) -> void:
	commander_trust = clampi(trust, 0, 100)
	_elapsed = 0.0
	_events.clear()
	_reports.clear()
	_matched.clear()
	_failed_combinations.clear()
	_debrief = {}


func tick(delta: float) -> void:
	if _debrief.is_empty():
		_elapsed += delta


func record_event(event: Dictionary) -> void:
	if event.get("reportable", false) and _debrief.is_empty():
		_events.append(event.duplicate())


func submit_report(location: String, situation: String, assessment: String) -> Dictionary:
	if not _debrief.is_empty():
		return _reply("closed", "Nöbet kaydı kapandı.")
	if not LOCATIONS.has(location) or not SITUATIONS.has(situation) or not ASSESSMENTS.has(assessment):
		return _reply("incomplete", "Konum, durum ve değerlendirme gerekli.")
	var combination := "%s/%s/%s" % [location, situation, assessment]
	var already_confirmed := false
	for index in range(_events.size() - 1, -1, -1):
		var event := _events[index]
		if event["location"] != location or event["situation"] != situation or event["assessment"] != assessment:
			continue
		var id: String = event["id"]
		if _matched.has(id):
			already_confirmed = true
			continue
		_matched[id] = true
		_record_report(location, situation, assessment, id)
		_adjust_trust(4)
		return _reply("recorded", "Merkez · Bildirim alındı. Nöbeti sürdürün.")
	if already_confirmed or _failed_combinations.has(combination):
		return _reply("duplicate", "Merkez · Aynı bildirim nöbet kaydında mevcut.")
	_failed_combinations[combination] = true
	_record_report(location, situation, assessment, "")
	_adjust_trust(-9)
	return _reply("recorded", "Merkez · Bildirim alındı. Nöbeti sürdürün.")


func debrief() -> Dictionary:
	if not _debrief.is_empty():
		return _debrief
	var lines: Array[String] = []
	var confirmed := 0
	var false_alarms := 0
	var missed := 0
	for report in _reports:
		if report["event_id"] == "":
			false_alarms += 1
			lines.append("%s · TEYİTSİZ · %s" % [_clock(report["time"]), report["text"]])
		else:
			confirmed += 1
			lines.append("%s · TEYİT EDİLDİ · %s" % [_clock(report["time"]), report["text"]])
	for event in _events:
		if not _matched.has(event["id"]) and not event.get("optional", false):
			missed += 1
			lines.append("%s · BİLDİRİM EKSİK · %s" % [
				_clock(event["start"]), _report_text(event["location"], event["situation"], event["assessment"])
			])
	_adjust_trust(-3 * missed)
	if lines.is_empty():
		lines.append("Nöbetçi astsubay · Bildirime tabi temas kaydı bulunmuyor.")
	_debrief = {
		"trust": commander_trust,
		"lines": lines,
		"confirmed": confirmed,
		"false_alarms": false_alarms,
		"missed": missed,
	}
	return _debrief


func _adjust_trust(amount: int) -> void:
	commander_trust = clampi(commander_trust + amount, 0, 100)


func _record_report(location: String, situation: String, assessment: String, event_id: String) -> void:
	_reports.append({
		"time": _elapsed,
		"event_id": event_id,
		"text": _report_text(location, situation, assessment),
	})


func _report_text(location: String, situation: String, assessment: String) -> String:
	return "%s / %s / %s" % [LOCATIONS[location], SITUATIONS[situation], ASSESSMENTS[assessment]]


func _reply(status: String, message: String) -> Dictionary:
	return {"status": status, "message": message}


func _clock(seconds: float) -> String:
	var minute := clampi(floori(seconds), 0, 360)
	return "%02d:%02d" % [floori(float(minute) / 60.0), minute % 60]
