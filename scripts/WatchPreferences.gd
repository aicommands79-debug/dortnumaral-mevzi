extends RefCounted

const Archive := preload("res://scripts/WatchArchive.gd")
const FILE := "user://mevzi_ayarlar.cfg"
const DEFAULT_KEYS := {
	"interact": KEY_E, "journal": KEY_J, "chair": KEY_C, "breathe": KEY_SPACE,
	"command": KEY_R, "torch": KEY_F, "sprint": KEY_SHIFT, "crouch": KEY_CTRL,
	"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D
}
const LABELS := {
	"interact": "Etkileşim", "journal": "Nöbet defteri", "chair": "Otur / kalk",
	"breathe": "Nefesi düzenle", "command": "Komuta", "torch": "Fener",
	"sprint": "Koş", "crouch": "Eğil", "forward": "İleri", "back": "Geri",
	"left": "Sol", "right": "Sağ"
}
const DEFAULTS := {
	"master": 85, "ambience": 85, "effects": 80, "voice": 100,
	"brightness": 100, "fov": 75, "sensitivity": 100, "zoom": 100, "text": 100,
	"reduced": false, "fullscreen": false, "performance": false, "hints": true,
	"captions": true, "invert": false, "assist": false, "limit": 60
}
const LIMITS := {
	"fov": [60, 95], "brightness": [70, 140], "sensitivity": [25, 200],
	"zoom": [25, 200], "text": [100, 120], "limit": [0, 144]
}

var values := DEFAULTS.duplicate()
var keys := DEFAULT_KEYS.duplicate()
var capture := ""
var _restore_size := Vector2i(1280, 800)
var _using_backup := false

func load_settings(path := FILE) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		cfg = ConfigFile.new()
		if cfg.load(path + ".bak") != OK:
			return
		_using_backup = true
	for id: String in DEFAULTS:
		var v: Variant = cfg.get_value("display", id, DEFAULTS[id])
		if typeof(v) != typeof(DEFAULTS[id]):
			continue
		if v is int:
			var bounds: Array = LIMITS.get(id, [0, 100])
			values[id] = clampi(v, bounds[0], bounds[1])
		else:
			values[id] = v
	if values.limit not in [0, 30, 60, 90, 120, 144]:
		values.limit = 60
	var loaded := {}
	for id: String in DEFAULT_KEYS:
		var key: Variant = cfg.get_value("keys", id, DEFAULT_KEYS[id])
		if key is not int or not allowed(key) or loaded.values().has(key):
			return
		loaded[id] = key
	keys = loaded

func save(path := FILE) -> Error:
	var cfg := ConfigFile.new()
	for id: String in values:
		cfg.set_value("display", id, values[id])
	for id: String in keys:
		cfg.set_value("keys", id, keys[id])
	var err := Archive.replace(cfg, path, not _using_backup)
	if err == OK:
		_using_backup = false
	return err

func key_name(id: String) -> String:
	var code: int = keys[id]
	if code == KEY_SPACE:
		return "Boşluk"
	return OS.get_keycode_string(code)

func allowed(code: int) -> bool:
	return (code >= KEY_A and code <= KEY_Z) or code in [KEY_SHIFT, KEY_CTRL, KEY_SPACE, KEY_TAB]

func bind_key(code: int) -> bool:
	if capture.is_empty() or not allowed(code):
		return false
	var other: Variant = keys.find_key(code)
	if other != null:
		keys[other] = keys[capture]
	keys[capture] = code
	capture = ""
	return true

func movement_text() -> String:
	return "%s%s%s%s" % [key_name("forward"), key_name("left"), key_name("back"), key_name("right")]

func apply(game) -> void:
	var player = game.player
	player.keys = keys
	player.base_fov = float(values.fov)
	player.look_scale = float(values.sensitivity) * 0.01
	player.zoom_scale = float(values.zoom) * 0.01
	player.invert_y = values.invert
	player.reduce_motion = values.reduced
	game._reduced_intensity = values.reduced
	game.hud.interact_key = key_name("interact")
	game.hud.base_fov = player.base_fov
	game.hud.reduced_intensity = values.reduced
	game.network.reduced_intensity = values.reduced
	game.hud.set_text_scale(float(values.text) / 100.0)
	game.audio.set_mix(values.master / 100.0, values.ambience / 100.0, values.effects / 100.0, values.voice / 100.0)
	var viewport: Viewport = game.get_viewport()
	var env := viewport.find_world_3d().environment
	if env != null:
		env.tonemap_exposure = values.brightness / 100.0
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = values.limit
	viewport.scaling_3d_scale = 0.75 if values.performance else 1.0
	var window := viewport.get_window()
	if values.fullscreen and window.mode != Window.MODE_FULLSCREEN:
		_restore_size = window.size
		window.mode = Window.MODE_FULLSCREEN
	elif not values.fullscreen and window.mode == Window.MODE_FULLSCREEN:
		window.mode = Window.MODE_WINDOWED
		window.size = _restore_size
