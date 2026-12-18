extends RefCounted

const Record := preload("res://scripts/FieldRecord.gd")
const DESK := Vector3(0.57, 0.93, -0.526)
const DOOR := Vector3(0.44, 1.43, 1.12)
const NAMES := ["", "İkinci bardak", "Bandın öteki yüzü", "Devir teslim"]
const CUES := {
	1: [
		[21, "tape", "Astsubay · Çay tek kişilik. Vardiyayı tek başına devraldın."],
		[87, "cup", "Masadan ince bir çınlama geldi."],
		[101, "watch", "İç hat · Güney kamerasını aç. Kapının önünde bekleyen sen misin?"],
		[181, "knock", "Üç vuruş. İçeriden."],
		[233, "tape", "Merkez · Defterde iki kişilik yer bırakılmış. İkinci satır sana ait."],
		[326, "answer", "İç hat · Çay soğudu. Beni daha ne kadar bekleteceksin?"]
	],
	2: [
		[17, "answer", ""],
		[54, "cup", "Yağmurun altında iki bardak birbirine değdi."],
		[98, "watch", "İç hat · Kamera 05. Elini kapıya koymuş. Yağmur üstüne yağmıyor."],
		[149, "tape", "Arşiv · 18 Kasım gecesine ait bant çözüldü. Defterin arasına koydum."],
		[204, "knock", "Mahir · Vurunca açma. Vurunca cevap ver."],
		[289, "answer", "Merkez · Bu gece orman hiç susmadı. Perdeleri kim çekti?"],
		[339, "tape", "Bant sonu · Kendi sesin, yarınki nöbeti devralıyor."]
	],
	3: [
		[22, "knock", ""],
		[77, "cup", "İki bardak. İkisi de sıcak."],
		[97, "watch", "Mahir · Güney kamerasında yüzüme bak. Şimdi adımı hatırlıyor musun?"],
		[150, "tape", "Kâğıdın altından bir isim çıktı. Tırnağınla kazıdığın kendi imzan."],
		[232, "answer", "Merkez · Boş kalan satırı bu sabah kapatıyoruz. Kimin adına yazalım?"],
		[332, "knock", "Kapının dışındaki ses · Altı oldu mu?"]
	]
}

# Quiet shifts in the long campaign carry an occasional trace of the dossier.
const MESSAGES := [
	"Defterdeki karbon kâğıdında bu sabahın tarihi var. Altında bir sonraki nöbetçinin imzası.",
	"Arşiv · Dördüncü mevzide iki kişi görünüyor. Yanındaki er neden yirmi sekiz yıldır izin kullanmamış?",
	"Dış hat · Flamanın altında bekleyen adam gitti. Ayak izleri yalnızca ormana doğru.",
	"Merkez · Kulübedeki saati bir dakika geri alın. Burada sizden bir dakika önce cevap veriyoruz.",
	"Masadaki ikinci bardağın dibinde taze çay var. İki kulp da sola dönük.",
	"İç hat · Sabah imzaladığın kâğıt hâlâ dönmedi. Getiren astsubayı tarif eder misin?",
	"Arşiv · Yağmur kaydının sonundaki ses temizlendi. Adını bize ilk sen söylemişsin.",
	"Kapının altından eski bir nöbet fişi uzatıldı. Bugün doğacak birinin adına kesilmiş.",
]
var game
var night := 1
var evidence := {}
var cursor := 0
var stage := 0
var guard: OutpostFigure
var watch_time := 0.0
var observed := false
var decision := ""
var found := false
var ready_to_choose := false
var _guard_gone := false
var _message_index := -1
var _message_time := 0.0

func _init(owner: Node) -> void:
	game = owner

func start(number: int, saved: Dictionary) -> void:
	night = number
	evidence = saved.duplicate(true)
	cursor = 0
	stage = 0
	observed = false
	decision = ""
	found = false
	watch_time = 0.0
	ready_to_choose = false
	guard = null
	_guard_gone = false
	_message_index = -1
	if number > 3 and number != 100 and (number == 4 or number % 3 == 2):
		_message_index = (number / 3 + 3 * int(evidence.get("tag", false))) % MESSAGES.size()
		_message_time = 93.0 + float((number * 79) % 39)

func tick(now: float, delta: float) -> void:
	if not CUES.has(night):
		if _message_index >= 0 and now >= _message_time and cursor == 0:
			cursor = 1
			stage = 1
			game.world.set_memory_stage(1)
			game.audio.story_cue("cup", DESK)
			_note(MESSAGES[_message_index])
		elif cursor == 1 and now >= _message_time + 43.0:
			cursor = 2
			stage = 2
			game.world.set_memory_stage(2)
		return
	var cues: Array = CUES[night]
	while cursor < cues.size() and now >= cues[cursor][0]:
		var cue: Array = cues[cursor]
		cursor += 1
		_cue(cue[1], cue[2])
	if not ready_to_choose and now >= (149.0 if night == 2 else 150.0):
		ready_to_choose = true
		refresh_objective()
	if is_instance_valid(guard):
		if now >= 202.0 or (observed and (game._dialog != "monitor" or game.network.selected != 4)):
			_disappear()
		elif game._dialog == "monitor" and game.network.selected == 4:
			watch_time += delta
			# An impossible continuous shot. He turns as the player watches.
			guard.rotation.y = smoothstep(1.4, 3.7, watch_time) * -2.86
			guard.position = Vector3(0.44, 0.0, 2.42).lerp(Vector3(1.04, 0.0, 4.68), smoothstep(4.0, 8.0, watch_time))
			if watch_time >= 1.35 and not observed:
				observed = true
				game.radio.record_event({"id": "archive_05", "location": "cam_4", "start": now,
					"reportable": true, "optional": true, "situation": "unknown_movement", "assessment": "monitor"})
				evidence["sight_%d" % night] = true
				game.network.shock(4, 0.34)
				game.player.spike(18.0)
				game.audio.story_cue("knock", DOOR)
				_note("Kamera 05 · Kapıda bir nöbetçi. Canlı görüntünün altında dünün tarihi var.")
	if not _guard_gone and now >= 202.0:
		_disappear()

func _cue(kind: String, words: String) -> void:
	if kind == "cup":
		stage = 1
		game.world.set_memory_stage(stage)
		refresh_objective()
	if kind == "watch":
		# Only the south camera can see this actor. Leaving the feed changes the desk.
		guard = game._create_figure(Vector3(0.44, 0.0, 2.42), true)
		guard.set_meta("scripted", true)
		for mesh in guard.find_children("*", "GeometryInstance3D", true, false):
			mesh.layers = 8
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.network.archive_signal = true
		game.network.shock(4, 0.34)
	else:
		game.audio.story_cue(kind, DOOR if kind == "knock" else DESK)
	if words.is_empty():
		if night == 2:
			words = "Astsubay · İkinci nöbetçiyi kayda geçirmişsin. Kimliğini teyit et." if evidence.get("choice_1") == "file" else "Astsubay · Tek kişiydin. Peki ikinci çay kimin?"
		else:
			words = "Mahir · Dün cevap verdin. Bu gece ben seni bekleyeceğim." if evidence.get("choice_2") == "file" else "Mahir · Her gece bir kere vuruyorum. Bu sonuncusu."
	_note(words)

func _disappear() -> void:
	if is_instance_valid(guard):
		guard.hide()
		guard.queue_free()
	guard = null
	game.network.archive_signal = false
	_guard_gone = true
	stage = 2
	game.world.set_memory_stage(stage)
	if observed:
		game.audio.story_cue("cup", DESK)
		_note("Bardak kayıp. Defterin yanında ıslak bir halka duruyor.")
	refresh_objective()

func _note(words: String) -> void:
	game._journal.append("%s · %s" % [game.night.clock_text(), words])
	game.hud.message(words, 7.0)

func refresh_objective() -> void:
	if not game.prefs.values.hints or game.apex.phase != "idle" or not decision.is_empty():
		return
	var key: String = game.prefs.key_name("journal")
	if not found and stage == 1 and not ready_to_choose:
		game.hud.objective("Termosun yanına bak  ·  " + game.prefs.key_name("interact"))
	elif ready_to_choose:
		game.hud.objective(key + "  /  Dosya 17 · Karar")
	else:
		game.hud.objective(key + "  /  Dosya 17")

func inspect_desk() -> void:
	if night > 3:
		game._freeze_watch()
		game._open("DOSYA 17   /   NÖBET %03d     •     SAAT DURDU" % night, "Kâğıdın arka yüzü", MESSAGES[_message_index], "case", 760)
		var prior: String = evidence.get("last_note", "")
		var copy := prior if not prior.is_empty() else "“Üç vuruşu duydum. Cevap verdiğimde ses dışarıdan değil, çay bardağının içinden geldi.”"
		game.hud.add_content(Record.new(1, night, copy, game.prefs.values.text / 100.0))
		game.hud.add_button("Nöbete dön", game._return_to_watch)
		return
	found = true
	evidence["trace_%d" % night] = true
	game.audio.story_cue("cup", DESK)
	game._journal.append("%s · %s" % [game.night.clock_text(),
		"İkinci bardağın kulpu sola dönük. Pirinç plakada 17 yazıyor." if stage == 1 else "Islak halkanın ortasında ters basılmış bir 17."])
	open_page(night)

func open_page(which: int) -> void:
	if which == night:
		evidence["read_%d" % night] = true
	game._freeze_watch()
	var copy := [
		"",
		"“Çayı ben doldurdum. Mahir sol eliyle aldı. Sabah, karşımdaki sandalyeyi kışlaya geri götürdüler.”",
		"“Mahir, kapıdayım. Üç kere vuracağım.”  [Üç vuruş]  “İçerideki benim sesimle cevap verirse sakın açma.”",
		"“Er Mahir Kaya saat 06.00’da nöbeti teslim etti.” Altında senin imzan. Tarihin üzerinden yirmi sekiz yıl geçmiş."
	]
	if which == 2 and not ready_to_choose and night == 2:
		copy[2] = "Bandın başındaki ses silinmiş. Kayıtta yalnızca yağmur ve üst üste binen iki nefes duyuluyor."
	var details := ""
	if which == night:
		if observed:
			details += "05 kaydı · Nöbetçi kapıda. Görüntünün tarihi bir gün geride.\n"
		if found:
			details += "Masa · 17 numaralı bardağın izi defterin iki sayfasına da geçmiş.\n"
		if not ready_to_choose:
			details += "Tutanak açık. Saat 02.30’da kararını yazabilirsin."
		elif not decision.is_empty():
			details += "Kayda geçti · " + decision_text()
		else:
			details += ["", "İkinci nöbetçiyi tutanağa yazacak mısın?", "Vuruşlara cevap verecek misin?", "Nöbeti kimin adına kapatacaksın?"][night]
	else:
		details = "Arşivden alındı. Bu sayfa mühürlenmiş."
	game._open("NÖBET DEFTERİ   /   DOSYA 17     •     SAAT DURDU", NAMES[which], details, "case", 790)
	game.hud.add_content(Record.new(which, night, copy[which], game.prefs.values.text / 100.0))
	if which == 2:
		game.audio.story_cue("tape", DESK)
	if which == night and ready_to_choose and decision.is_empty():
		game.hud.add_button(["", "İkinci nöbetçiyi kayda geçir", "Üç kere karşılık ver", "Mahir Kaya’nın adını geri yaz"][night], choose.bind("file"))
		game.hud.add_button(["", "İkinci satırı boş bırak", "Sessiz kal", "Yalnız kendi adınla imzala"][night], choose.bind("omit"))
	if which > 1:
		game.hud.add_button("Önceki belge", open_page.bind(which - 1))
	if which < night:
		game.hud.add_button("Bugünkü belge", open_page.bind(night))
	game.hud.add_button("Nöbete dön", game._return_to_watch)

func choose(choice: String) -> void:
	if not decision.is_empty() or not ready_to_choose or choice not in ["file", "omit"]:
		return
	decision = choice
	evidence["choice_%d" % night] = decision
	game._return_to_watch()
	game.hud.objective("")
	game.audio.story_cue("knock" if night == 2 and decision == "file" else "tape", DESK)
	_note("Dosya 17 · " + decision_text())

func decision_text() -> String:
	if decision == "file":
		return ["", "İki kişi nöbette.", "Üç vuruşa üç vuruş.", "Mahir Kaya’nın adı çizelgeye döndü."][night]
	if decision == "omit":
		return ["", "İkinci satır boş.", "Çağrı yanıtsız.", "Tek imza."][night]
	return "Tutanak imzasız kaldı."

func close_shift(trust: int) -> String:
	if not CUES.has(night):
		return ""
	if decision.is_empty():
		evidence["choice_%d" % night] = "unanswered"
	if night == 1:
		return decision_text() + (" Sabah iki kişilik kumanya geldi." if decision == "file" else " Sabah boş satırın üstünde bir çay lekesi buldun.")
	if night == 2:
		return decision_text() + (" Kapının ardındaki adam adını söyledi. Mahir Kaya." if decision == "file" else " Cevap vermedin. Bantta yine de senin sesin var.")
	var traces := 0
	for i in range(1, 4):
		if evidence.get("sight_%d" % i, false) or evidence.get("trace_%d" % i, false):
			traces += 1
	if decision == "file" and traces >= 2 and (evidence.get("choice_2") == "file" or trust >= 70):
		evidence.ending = "delivered"
	elif decision == "file" or evidence.get("choice_1") == "file":
		evidence.ending = "redacted"
	else:
		evidence.ending = "loop"
	return decision_text()

func epilogue() -> Array:
	return ending_page(evidence.get("ending", ""))

static func ending_page(id: String) -> Array:
	match id:
		"delivered":
			return ["Devir teslim", "Sabah kapı açıldığında Mahir ilk kez içeri giriyor. Bardağı sol eliyle alıyor.\n\n“Yirmi sekiz yıldır biri defteri imzalasın diye bekliyorum.”\n\nNöbeti devredip çıkıyorsun. Arkandan tek bir kaşığın sesi geliyor."]
		"redacted":
			return ["Karbon kopya", "Astsubay satırı cetvelle çiziyor. “Bu isim burada geçemez.”\n\nAlt sayfayı cebine koyuyorsun. Kapıda, kâğıttaki ikinci imzanın hâlâ atıldığını görüyorsun. Harf harf, senin el yazınla."]
	return ["Tek kişilik", "Astsubay bir bardak bırakıyor. “Çay tek kişilik. Vardiyayı tek başına devraldın.”\n\nSen daha cevap vermeden içeriden üç vuruş duyuluyor. Camın öteki tarafında, biraz önce oturduğun sandalyede sen varsın."]
