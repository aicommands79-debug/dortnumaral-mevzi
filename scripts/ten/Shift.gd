extends RefCounted

# Stateless rendering: one authority for contact lifetimes, camera evidence, interlocks and endings.
signal contact(kind: String)
signal cleared(kind: String)
signal gate_changed(id: String, closed: bool)
signal notice(line: String)
signal concluded(result: String)
signal infiltrated(kind: String)

const Orders := preload("res://scripts/ten/Orders.gd")
const DURATION := 720.0
const LINK_DELAY := 75.0
const LAST_STAND := DURATION - LINK_DELAY
const TIMEOUT := {"fast":18.0, "slow":42.0, "fence":39.0, "pit":43.0, "soldier":47.0, "birds":32.0, "apex":52.0}
const CHANNEL := {"fence":2, "pit":3, "boar":1, "soldier":1, "birds":1, "apex":1}
const SHORT := {"fence":"03 • Çit", "pit":"04 • Tuzak", "boar":"02 • Domuz", "soldier":"02 • Er", "birds":"02 • Sürü", "apex":"02 • Gölge", "fast":"ANA • Koşucu", "slow":"Sürüngen", "tree":"Ön • Dürbün"}
const DONE := {"fast":"Koşu sesi kesildi. Ana kilit sekiz saniye sonra açılır.", "slow":"Doğu kolu temiz. Kilitler sekiz saniye sonra açılır.",
	"fence":"Akım verildi. Örümcek telleri bıraktı.", "pit":"Kapak açıldı. Örümcek kuyuya düştü.",
	"soldier":"Sıhhiye eri teslim aldı. Nabzı normale dönüyor.", "birds":"Frekans kesildi. Kuşlar serbest.",
	"boar":"Yaban domuzu kayda geçti. Devriye sürüyü yönlendiriyor.", "apex":"KULE  /  Gölge uzaklaştı. Artık hareket edebilirsin.",
	"tree":"Dalı bıraktı. Az önce tam gözlerinin içine baktı."}

var night: int
var elapsed := 0.0
var phase := "watch"
var command := false
var phone_time := 0.0
var active := {}
var gates := {"main":false, "a":false, "b":false, "c":false}
var cooldowns := {}
var repelled := {}
var rescued: Array[int] = []
var assist := false
var rear := false
var in_tunnel := false
var sheltered := false
var infiltration_possible := false
var hunted := false
var _release := {}
var _events: Array = []
var _next := 0
var _rng := RandomNumberGenerator.new()

func _init(number: int, easier := false, sequence := -1) -> void:
	night = clampi(number, 1, 10)
	assist = easier
	if sequence >= 0:
		_rng.seed = sequence
	for at: int in Orders.CONTACTS[night]:
		var kind: String = Orders.CONTACTS[night][at]
		# Small variation on return visits. Radio scenes retain their own times.
		_events.append([float(at + _rng.randi_range(-3, 3)), kind])
	for at: int in Orders.RADIO[night]:
		_events.append([float(at), "radio", Orders.RADIO[night][at]])
	_events.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])

static func checkpoint(number: int) -> int:
	return 3 if number >= 3 else 1

func clock_text() -> String:
	var minutes := mini(360, floori((elapsed + phone_time) * 0.5))
	return "%02d:%02d" % [floori(minutes / 60.0), minutes % 60]

func _spawn(kind: String) -> void:
	if active.has(kind):
		return
	var limit := 0.0
	if TIMEOUT.has(kind):
		var factor := lerpf(1.2, 0.72, (night - 1) / 9.0)
		if night == 10:
			factor = lerpf(0.84, 0.56, elapsed / LAST_STAND)
		if kind == "apex":
			factor = maxf(factor, 0.82)
		limit = TIMEOUT[kind] * factor * (1.45 if assist else 1.0)
	# Crossing the gallery can take longer than a normal board response.
	if in_tunnel and kind in ["pit", "soldier", "fence", "birds", "apex"]:
		limit += 35.0
	var code := 0
	if kind == "soldier":
		code = 17 if night == 5 and rescued.is_empty() else _rng.randi_range(10, 99)
		while rescued.has(code):
			code = _rng.randi_range(10, 99)
	active[kind] = {"age":0.0, "limit":limit, "seen":false, "code":code, "step":0, "quiet":0.0, "urgent":false}
	contact.emit(kind)
	notice.emit(Orders.WARN[kind])
	if kind == "fast" and gates.main:
		_finish(kind)
	elif kind == "slow":
		# The crawler reached A from the far gallery. A pressure fault behind
		# it vents the other locks. They must be closed after each retreat.
		for id: String in ["b", "c"]:
			if gates[id]:
				_set_gate(id, false)
		_push_back()

func progress(kind: String) -> float:
	if not active.has(kind):
		return -1.0
	var a: Dictionary = active[kind]
	if kind == "slow":
		return 0.6 - a.step * 0.29 + 0.36 * a.age / a.limit
	return clampf(a.age / (a.limit if a.limit > 0.0 else 9.0), 0.0, 1.0)

func observe(channel: int) -> void:
	if phase != "watch":
		return
	for kind: String in active:
		if CHANNEL.get(kind, -1) != channel:
			continue
		if kind == "pit" and progress(kind) < 0.30:
			continue
		if not active[kind].seen:
			active[kind].seen = true
			if kind == "pit":
				notice.emit("04  /  Kapakta ağırlık var. Şimdi panelden tuzağı aç.")

func see_tree() -> void:
	if phase == "watch" and active.has("tree"):
		_finish("tree")

func _finish(kind: String, evaded := false) -> void:
	if kind == "soldier":
		rescued.append(active[kind].code)
	if kind == "fast" and gates.main:
		_release.main = 8.0
	if kind == "slow":
		for id: String in ["a","b","c"]:
			if gates[id]:
				_release[id] = 8.0
	active.erase(kind)
	repelled[kind] = repelled.get(kind, 0) + 1
	cleared.emit(kind)
	notice.emit("Adımlar uzaklaştı. Saklandığın yeri görmedi." if evaded else DONE[kind])

func _set_gate(id: String, closed: bool) -> void:
	gates[id] = closed
	_release.erase(id)
	if closed:
		_release[id] = 12.0
	gate_changed.emit(id, closed)

func _push_back() -> void:
	var a: Dictionary = active.slow
	var stage: int = a.step
	var id: String = ["a","b","c"][stage]
	if not gates[id] or cooldowns.has("retreat"):
		return
	_release.erase(id)
	a.step += 1
	if a.step == 3:
		_finish("slow")
		return
	cooldowns.retreat = 1.5
	notice.emit("Sürüngen geri çekiliyor. Sıradaki kapı  /  " + ("B" if stage == 0 else "C"))

func _gate(id: String) -> void:
	if not gates.has(id) or (night < 4 and id != "main"):
		notice.emit("Doğu kolu mühürlü. Dördüncü gece açılacak.")
		return
	if active.has("slow") and gates[id] and id != "main" and not _release.has(id):
		notice.emit("Basınç var. Önce doğu kolunu boşalt.")
		return
	if active.has("slow") and id != "main" and not gates[id]:
		var expected: String = ["a","b","c"][active.slow.step]
		if cooldowns.has("retreat"):
			notice.emit("Geri çekiliyor. Kilit durana kadar bekle.")
			return
		if id != expected:
			notice.emit("Hat basıncı düşük. Önce %s kapısını kapat." % expected.to_upper())
			return
	_set_gate(id, not gates[id])
	cooldowns["gate_" + id] = 0.7
	if id == "main" and gates.main and active.has("fast"):
		_finish("fast")
	elif id != "main" and active.has("slow"):
		_push_back()
	else:
		notice.emit(("ANA" if id == "main" else id.to_upper()) + (" kapandı. Emniyet kilidi 12 sn sonra açılır." if gates[id] else " açıldı."))

func act(id: String) -> void:
	if phase == "phone":
		if id in ["fight","escape"] or (id == "help" and phone_time >= LINK_DELAY):
			_end(id)
		return
	if phase != "watch" or cooldowns.has(id):
		return
	if id.begins_with("gate_"):
		_gate(id.trim_prefix("gate_"))
		return
	if id.begins_with("soldier_"):
		if cooldowns.has("rescue"):
			notice.emit("Sağlık ekibi teyit bekliyor. %d sn" % ceili(cooldowns.rescue))
		elif not active.has("soldier") or not active.soldier.seen:
			notice.emit("Önce 02’den üniforma numarasını doğrula.")
		elif id != "soldier_%02d" % active.soldier.code:
			cooldowns.rescue = 4.0
			notice.emit("Yanlış numara. 02’yi tekrar kontrol et. Teyit 4 sn sürecek.")
		else:
			_finish("soldier")
		return
	var kind: String = {"fence":"fence", "pit":"pit", "jam":"birds", "report":"boar"}.get(id, "")
	if kind.is_empty():
		return
	if kind == "pit" and active.has(kind) and not active.pit.seen:
		cooldowns.pit = 3.0
		notice.emit("Hedef doğrulanmadı. 04’te örümceği kapağın üzerinde gör. Kilit 3 sn.")
		return
	if id != "report":
		cooldowns[id] = 5.0
	if active.has(kind):
		_finish(kind)
	else:
		notice.emit("Bu hatta temas yok." if not active.has("apex") else "Gölgeye işlemiyor. Karanlıkta sessiz kal.")

func tick(delta: float, hidden := false) -> void:
	if phase == "phone":
		phone_time = minf(LINK_DELAY, phone_time + delta)
		return
	if phase != "watch":
		return
	elapsed += delta
	for id: String in cooldowns.keys():
		cooldowns[id] -= delta
		if cooldowns[id] <= 0:
			cooldowns.erase(id)
	for id: String in _release.keys():
		_release[id] -= delta
		if _release[id] <= 0:
			_set_gate(id, false)
	for kind: String in active.keys():
		var a: Dictionary = active[kind]
		if hunted and kind in ["pit","soldier","fence","birds","apex"]:
			continue
		a.age += delta
		if kind == "apex":
			a.quiet = a.quiet + delta if hidden else 0.0
			if a.quiet >= 6.0:
				_finish(kind)
				continue
		if a.limit <= 0:
			continue
		if a.age >= a.limit:
			if sheltered and in_tunnel and kind in ["fast", "slow"]:
				_finish(kind, true)
				continue
			if rear and infiltration_possible and kind in ["fence", "pit", "soldier"]:
				infiltration_possible = false
				active.erase(kind)
				infiltrated.emit(kind)
				continue
			_end(kind)
			return
		if not a.urgent and a.age >= a.limit * 0.70:
			a.urgent = true
			notice.emit("ACİL  /  " + Orders.WARN[kind])
	while _next < _events.size() and _events[_next][0] <= elapsed:
		var event: Array = _events[_next]
		_next += 1
		if event[1] == "radio":
			if night == 10 and event[0] == 223.0:
				command = true
			notice.emit(event[2])
		else:
			_spawn(event[1])
	# Dawn and the phone never erase unfinished attacks, including on assisted timing.
	for kind: String in active:
		if active[kind].limit > 0.0:
			return
	if night == 10 and elapsed >= LAST_STAND:
		elapsed = LAST_STAND
		phase = "phone"
		contact.emit("swarm")
	elif night < 10 and elapsed >= DURATION:
		_end("dawn")

func _end(result: String) -> void:
	phase = "ended"
	concluded.emit(result)

func urgent() -> bool:
	for kind: String in active:
		if active[kind].limit > 0:
			return true
	return false

func pending() -> String:
	var parts := PackedStringArray()
	for kind: String in active:
		var a: Dictionary = active[kind]
		var label: String = SHORT[kind]
		match kind:
			"slow": label += " → " + ["A","B","C"][a.step]
			"pit": label += " ✓" if a.seen else " ?"
			"apex": label += "  %d/6" % floori(a.quiet)
		if a.limit > 0:
			label += "  %d sn" % ceili(a.limit - a.age)
			parts.insert(0, label)
		else:
			parts.append(label)
	return "   /   ".join(parts)
