extends RefCounted
## The receiver, forest and second booth share a single clock, stopped by pause.
## Historical orders and the telephone sequence remain under Shift's authority.
const Shift := preload("res://scripts/ten/Shift.gd")
const REAL := [0, 30, 40, 45, 50, 55, 60, 70, 80, 90, 95]
const DRAIN := 45.0
const RECHARGE := 90.0
const TRACKS := {"still":[9, 5, 4], "echo":[6], "crown":[7]}
const SIGNS := {
	"still":"Duran’ın ayak izleri çoğalıyor. Kanalı bul, üç saniye bak.",
	"echo":"YANKICI  /  07’yi doğrula, sonra tüm ekranlardan dört saniye uzaklaş.",
	"crown":"TAÇ SAKİNİ  /  08’de dallar kırıldı. Lambayı ve feneri üç saniye söndür."
}
signal notice(line: String)
signal vision(kind: String, channel: int, progress: float)
signal illusion(kind: String)
signal jump(kind: String)
signal blocked
signal breach(progress: float)
signal lost(kind: String)

var night: int
var energy := 1.0
var fault := false
var frozen := false
var damaged := false
var depleted := false
var surge := 0.0
var trauma := 0
var trapped := false
var trap_time := -1.0
var invasion := -1.0
var visitor := ""
var channel := -1
var remaining := 0.0
var inscription := ""
var writing_channel := -1
var watched := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _gauge := 0.0
var _fault_time := 0.0
var _event_time := 12.0
var _budget := 0
var _age := 0.0
var _hold := 0.0
var _confirmed := false
var _step := 0
var _last_view := -1
var _rest := 0.0
var _last_visitor := ""
var _strikes := 0
var _phantom := -1
var _fade := 0.0
var _scribe := 0.0
var _reading := 0.0
var _rush := false
var _next_scribe := 0.0
var _rear_trial := false
var _breach_trial := false
var _rear_clock := 0.0
var _seal_time := 0.0

func _init(number: int, sequence := -1) -> void:
	night = number
	if sequence >= 0:
		_rng.seed = sequence
	watched.resize(10)
	_budget = _rng.randi_range(0, 99)
	_next_scribe = _rng.randf_range(21.0, 46.0)
	_rest = 24.0

func charge() -> float:
	if not fault:
		return energy
	return _gauge if frozen else clampf(energy + _gauge, 0.01, 1.0)

func malfunction() -> void:
	fault = true
	frozen = _rng.randf() < 0.5
	damaged = night >= 3 and _rng.randf() < 0.45
	_gauge = maxf(0.46, energy) if frozen else (0.34 if energy < 0.65 else -0.28)
	_fault_time = _rng.randf_range(24.0, 47.0)
	illusion.emit("static")

func restore() -> void:
	damaged = false
	fault = false
	frozen = false
	_fault_time = 0.0

func can_view() -> bool:
	return not depleted and energy > 0.0

func power(delta: float, viewing: bool) -> void:
	if viewing:
		energy = maxf(0.0, energy - delta / DRAIN)
		if energy < 0.00001:
			energy = 0.0
			depleted = true
	else:
		energy = minf(1.0, energy + delta / RECHARGE * (0.45 if damaged else 1.0))
		if energy >= 0.05:
			depleted = false
	if fault:
		_fault_time -= delta
		if _fault_time <= 0.0:
			restore()

func fright(kind: String) -> void:
	trauma = mini(25, trauma + 7)
	surge = 1.0
	jump.emit(kind)

func _imagined(view: int) -> void:
	var choice := _rng.randi_range(0, 5)
	if view >= 4 or choice == 0:
		_phantom = view if view >= 4 else _rng.randi_range(4, 9)
		_fade = _rng.randf_range(1.5, 4.3)
		vision.emit("phantom", _phantom, _rng.randf_range(0.3, 0.76))
		if view < 4:
			illusion.emit("glass" if view < 0 else "branch")
	else:
		illusion.emit(["breath", "steps", "static", "whisper", "glass", "breath"][choice])

func _event(view: int, s: Shift) -> void:
	# Use a random starting offset and carry remainders between beats. A quiet
	# first shift still has the same 100-point budget as a late shift.
	_budget += REAL[night]
	if _budget < 100:
		_imagined(view)
		return
	_budget -= 100
	if night >= 4 and not s.in_tunnel and _rest <= 0 and visitor.is_empty() and invasion < 0 and not s.urgent() and energy > 0.23 and _scribe <= 0:
		var choices := ["still", "echo", "crown"]
		choices.erase(_last_visitor)
		var pick: String = choices[_rng.randi_range(0, choices.size() - 1)]
		begin_visit(pick, s.assist)
	elif night >= 2 and not fault and _rng.randf() < 0.37:
		malfunction()
	else:
		illusion.emit("patrol" if _rng.randf() < 0.5 else "branch")

func begin_visit(kind: String, assist: bool) -> void:
	visitor = kind
	_last_visitor = kind
	remaining = (34.0 - night) * (1.45 if assist else 1.0)
	_age = 0.0
	_hold = 0.0
	_step = 0
	_confirmed = false
	channel = TRACKS[kind][0]
	vision.emit(kind, channel, 0.0)
	notice.emit(SIGNS[kind])
	illusion.emit("mimic" if kind == "echo" else "branch")

func _finish_visit(success: bool) -> void:
	var kind := visitor
	vision.emit(kind, channel, -1.0)
	visitor = ""
	_rest = _rng.randf_range(44.0, 69.0) - night * 2.0
	if success:
		notice.emit("Orman hattı temiz. İzler ağaçların arasında kesiliyor.")
		return
	_strikes += 1
	if _strikes >= 2:
		lost.emit(kind)
	else:
		fright(kind)
		notice.emit("Camda bir el izi var. Bir daha yaklaşmasına izin verme.")

func _visit(delta: float, view: int, screens_off: bool, dark: bool, busy: bool) -> void:
	if visitor.is_empty():
		return
	# Main orders take priority. A player can still complete the forest defense.
	if not busy:
		remaining -= delta
		_age += delta
	match visitor:
		"still":
			var switched := _last_view >= 0 and _last_view != view and view >= 0
			if not busy and view != channel and _step < 2 and (switched or _age > 8.0 * (_step + 1)):
				_step += 1
				channel = TRACKS.still[_step]
				illusion.emit("steps")
			_hold = _hold + delta if view == channel else 0.0
		"echo":
			if view == channel:
				_confirmed = true
			_hold = _hold + delta if _confirmed and screens_off else 0.0
		"crown":
			_hold = _hold + delta if dark else 0.0
	var progress := _age / maxf(1.0, _age + remaining)
	if visitor == "still":
		progress = maxf(progress, _step * 0.36)
	vision.emit(visitor, channel, progress)
	if _hold >= (4.0 if visitor == "echo" else 3.0):
		_finish_visit(true)
	elif remaining <= 0:
		_finish_visit(false)

func _write(view: int) -> void:
	var favorite := watched.find(Array(watched).max())
	writing_channel = favorite if watched[favorite] > 4.0 and _rng.randf() < 0.6 else view
	_rush = _rng.randf() < 0.46
	_reading = 0.0
	_scribe = 14.0
	_next_scribe = _rng.randf_range(63.0, 101.0)
	inscription = "YİNE AYNI KAMERA" if writing_channel == favorite else "SENİ GÖRÜYORUM"
	if not _rush:
		inscription = ["17 NUMARAYI SİLDİLER", "İKİNCİ BARDAK BENİM", "ARKANA BAK", "HÂLÂ BURADAYIM"][_rng.randi_range(0,3)]
	vision.emit("scribe", writing_channel, 0.0)

func _watcher(delta: float, view: int, busy: bool) -> void:
	if night < 8:
		return
	_next_scribe -= delta
	if _scribe <= 0:
		if _next_scribe <= 0 and view >= 0 and not busy and visitor.is_empty() and invasion < 0:
			_write(view)
		return
	_scribe -= delta
	if busy:
		_scribe = 0.0
	elif view == writing_channel:
		_reading += delta
		if _rush:
			vision.emit("scribe", view, clampf(_reading / 4.0, 0.0, 1.0))
			if _reading > 1.4:
				inscription = "GÖZLERİNİ ÇEK"
			if _reading >= 4.0:
				fright("scribe")
				_scribe = 0.0
	elif _reading > 0.0:
		_scribe = 0.0
	if _scribe <= 0:
		inscription = ""
		vision.emit("scribe", writing_channel, -1.0)
		writing_channel = -1

func enter_rear() -> void:
	if not _rear_trial:
		_rear_trial = true
		if _rng.randf() < (0.26 if night == 6 else 0.56):
			trap_time = _rng.randf_range(23.0, 58.0)

func leave_rear() -> void:
	# Escaping the warning gives the guard a safe return, even if the hatch
	# would otherwise have closed a fraction of a second after re-entry.
	if trap_time > 0.0 and trap_time <= 12.0:
		trap_time = -1.0

func begin_invasion() -> void:
	if invasion >= 0:
		return
	invasion = 0.0
	breach.emit(0.0)
	notice.emit("01  /  Ön kulübenin kapısı açıldı. Bir şey merdivenden iniyor.")

func seal() -> void:
	if invasion < 0:
		notice.emit("Sürgü boşta. Geçitte hareket yok.")
	elif invasion < 0.35:
		notice.emit("Henüz geçitte değil. İkinci lambanın yanmasını bekle.")
	else:
		invasion = -1.0
		breach.emit(-1.0)
		_seal_time = 4.0
		notice.emit("Sürgü kapandı. Metalin öbür yanında tırnak sesleri kesildi.")

func _rear(delta: float, s: Shift) -> void:
	_seal_time = maxf(0.0, _seal_time - delta)
	if s.rear and not s.urgent():
		_rear_clock += delta
		if trap_time > 0:
			var before := trap_time
			trap_time -= delta
			if before > 12.0 and trap_time <= 12.0:
				notice.emit("Kapağın kenarında ıslak parmak izleri var. Geri dönmek için 12 saniyen kaldı.")
				illusion.emit("steps")
			if trap_time <= 0:
				trapped = true
				blocked.emit()
				notice.emit("Bir şey kapağı alttan tutuyor. Şafağa kadar bu kulübedesin.")
		if night >= 9 and not _breach_trial and _rear_clock >= 63.0 and visitor.is_empty() and invasion < 0:
			_breach_trial = true
			begin_invasion()
	if invasion < 0 or s.urgent():
		return
	var old := invasion
	invasion += delta / (56.0 if s.assist else 39.0)
	breach.emit(minf(1.0, invasion))
	if old < 0.35 and invasion >= 0.35:
		notice.emit("Aşağıda bir şey sürünüyor. Arka panelden sürgüyü çek.")
		illusion.emit("steps")
	if old < 0.78 and invasion >= 0.78:
		illusion.emit("branch")
		notice.emit("Kapaktaki mandal kalktı!")
	if invasion >= 1.0:
		invasion = -1.0
		breach.emit(-1.0)
		if s.rear:
			fright("breach")
		else:
			notice.emit("Arka kulübeden cam kırılma sesi geldi.")

func directive() -> String:
	if trap_time > 0.0 and trap_time <= 12.0:
		return "Geçit kapanıyor  /  %d sn" % ceili(trap_time)
	if invasion >= 0:
		return "01  /  Ön kapıda hareket" if invasion < 0.35 else "ARKA GEÇİT  /  Panelden sürgüyü çek"
	if not visitor.is_empty():
		var order: String
		match visitor:
			"still": order = "%02d  /  Bakışını tut" % (channel + 1)
			"echo": order = "Tüm ekranları kapat" if _confirmed else "07  /  Yankıcı’yı bul"
			"crown": order = "Lamba ve feneri söndür"
		return "%s  •  %d sn" % [order, ceili(remaining)]
	if _seal_time > 0:
		return "Geçit emniyette"
	return ""

func tick(delta: float, s: Shift, dialog: String, selected: int, dark: bool) -> void:
	var view := selected if dialog == "monitor" else -1
	if view >= 0:
		watched[view] += delta
	power(delta, view >= 0)
	surge = maxf(0.0, surge - delta / 13.0)
	_event_time -= delta
	_rest -= delta
	if _fade > 0:
		_fade -= delta
		if _fade <= 0 or (_last_view == _phantom and view != _phantom):
			_fade = 0
			vision.emit("phantom", _phantom, -1.0)
	if not s.active.has("apex") and _event_time <= 0:
		_event_time = _rng.randf_range(17.0, 27.0) - 0.78 * night
		_event(view, s)
		# Trauma lasts until dawn, independent from the short physical jolt.
		if trauma > 0 and _rng.randi_range(0, 99) < trauma + int(32 * surge):
			_imagined(view)
	_rear(delta, s)
	_watcher(delta, view, s.urgent())
	_visit(delta, view, dialog.is_empty(), dark and not s.in_tunnel, s.urgent() or s.hunted or invasion >= 0)
	_last_view = view
