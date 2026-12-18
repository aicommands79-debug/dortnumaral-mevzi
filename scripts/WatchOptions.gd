extends RefCounted

const Preferences := preload("res://scripts/WatchPreferences.gd")
var game
var prefs: Preferences
var hud: OutpostHUD

func _init(owner: Node) -> void:
	game = owner
	prefs = game.prefs
	hud = game.hud

func show_menu() -> void:
	game._open("TERCİHLER  /  04", "Ayarlar", "Değişiklikler hemen uygulanır. Geri döndüğünde kaydedilir.", "settings", 710)
	hud.add_button("Ses ve altyazılar", sound).grab_focus()
	hud.add_button("Görüntü ve hareket", video)
	hud.add_button("Oynanış ve erişilebilirlik", comfort)
	hud.add_button("Tuş atamaları", bindings)
	hud.add_button("Geri", close)

func close() -> void:
	if game._save_enabled and prefs.save() != OK:
		hud.message("Ayarlar diske yazılamadı. Bu oturum için geçerli.", 6.0)
	if game.mode == "menu":
		game._show_title()
	else:
		game._pause_screen()

func back() -> void:
	if not prefs.capture.is_empty():
		prefs.capture = ""
		bindings()
	elif game._dialog == "settings":
		close()
	else:
		show_menu()

func _slider(id: String, label: String, lo := 0, hi := 100, step := 5) -> void:
	hud.add_slider(label, prefs.values[id], lo, hi, step, _set_value.bind(id))

func _set_value(amount: float, id: String) -> void:
	prefs.values[id] = roundi(amount)
	prefs.apply(game)

func _switch(id: String, text: String) -> void:
	var button := hud.add_button("", _flip.bind(id))
	button.set_meta("setting", id)
	button.text = text + ("    •    Açık" if prefs.values[id] else "    •    Kapalı")
	button.pressed.connect(func() -> void:
		button.text = text + ("    •    Açık" if prefs.values[id] else "    •    Kapalı"))

func _flip(id: String) -> void:
	prefs.values[id] = not prefs.values[id]
	prefs.apply(game)

func sound() -> void:
	game._open("AYARLAR   /   01", "Ses ve altyazılar", "Telsiz konuşmaları ve hikâye metinleri her zaman ekranda gösterilir.", "options", 730)
	_slider("master", "Genel ses")
	_slider("ambience", "Ortam ve müzik")
	_slider("effects", "Efektler")
	_slider("voice", "Telsiz ve kayıtlar")
	_switch("captions", "Önemli sesleri yazıyla göster")
	hud.add_button("Sesi dene", game.audio.story_cue.bind("answer", Vector3(0.43, 0.92, -0.8)))
	hud.add_button("Geri", show_menu)

func video() -> void:
	game._open("AYARLAR   /   02", "Görüntü ve hareket", "Performans modunda 3B görüntü %75 çözünürlükte çizilir. Yazılar tam çözünürlükte kalır.", "options", 770)
	_slider("brightness", "Pozlama (%)", 70, 140)
	_slider("fov", "Görüş açısı (°)", 60, 95, 1)
	_slider("sensitivity", "Fare hassasiyeti (%)", 25, 200)
	_slider("zoom", "Dürbün hassasiyeti (%)", 25, 200)
	_switch("invert", "Dikey bakışı ters çevir")
	_switch("fullscreen", "Tam ekran")
	_switch("performance", "Performans modu")
	var limit := hud.add_button(_limit_label(), _cycle_limit)
	limit.pressed.connect(func() -> void: limit.text = _limit_label())
	hud.add_button("Geri", show_menu)

func _limit_label() -> String:
	return "Kare sınırı    •    " + ("%d FPS" % prefs.values.limit if prefs.values.limit else "Sınırsız")

func _cycle_limit() -> void:
	const CAPS := [30, 60, 90, 120, 144, 0]
	prefs.values.limit = CAPS[(CAPS.find(prefs.values.limit) + 1) % CAPS.size()]
	prefs.apply(game)

func comfort() -> void:
	game._open("AYARLAR   /   03", "Oynanış ve erişilebilirlik", "Ani sesler, ışık değişimleri ve takip sahneleri vardır. Kolaylaştırma, yaklaşan tehlikede hazırlık süresini uzatır ve fare titremesini yok sayar.", "options", 810)
	_slider("text", "Yazı boyutu (%)", 100, 120)
	_switch("reduced", "Sarsıntıyı ve flaşı azalt")
	_switch("hints", "Görev ipuçları")
	_switch("assist", "Saklanmayı kolaylaştır")
	hud.add_button("Geri", show_menu)

func bindings(selected := "") -> void:
	game._open("AYARLAR   /   04", "Tuş atamaları", "Bir eylem seçip yeni tuşa bas. Kullanımdaki iki tuş yer değiştirir. Esc geri döner.", "options", 770)
	for id: String in prefs.keys:
		var button := hud.add_button("%s    /    %s" % [Preferences.LABELS[id], prefs.key_name(id)], _capture.bind(id))
		if id == selected:
			button.grab_focus()
	hud.add_button("Varsayılan tuşları yükle", _reset_keys)
	hud.add_button("Geri", show_menu)

func _reset_keys() -> void:
	prefs.keys = Preferences.DEFAULT_KEYS.duplicate()
	prefs.apply(game)
	bindings()

func _capture(id: String) -> void:
	prefs.capture = id
	game._open("TUŞ ATAMASI", Preferences.LABELS[id], "Bir harfe, Shift, Ctrl, Tab veya Boşluk tuşuna bas.", "options", 670)
	hud.add_button("İptal", back)

func receive(code: int) -> void:
	var id := prefs.capture
	if code == KEY_ESCAPE:
		back()
	elif prefs.bind_key(code):
		prefs.apply(game)
		bindings(id)
	else:
		hud.message("Bu tuş ayrılamıyor. Bir harf, Shift, Ctrl, Tab veya Boşluk kullan.", 3.0)
