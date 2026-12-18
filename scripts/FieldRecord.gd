extends Control

# The three archive scraps are physical inserts inside the ledger.
var page := 1
var number := 1
var transcript := ""
var text_scale := 1.0
var mono: SystemFont
var serif: SystemFont
var _age := 0.0
const INK := Color("#2a332e")
const STAMP := Color("#8a352d")
const FADED := Color("#656449")
const PAPER := Color("#d6c9a5")

func _init(which: int, night: int, words: String, scale_factor: float) -> void:
	page = which
	number = night
	transcript = words
	text_scale = scale_factor
	mono = SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "Liberation Mono"])
	serif = SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "DejaVu Serif"])
	custom_minimum_size.y = 236.0 * text_scale
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(page == 2)

func _process(delta: float) -> void:
	_age += delta
	if _age >= 4.0:
		set_process(false)
	queue_redraw()

func _print(at: Vector2, words: String, font_size: int, tint := INK) -> void:
	draw_string(mono, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(font_size * text_scale), tint)

func _draw() -> void:
	var width := size.x
	var height := size.y
	var rng := RandomNumberGenerator.new()
	rng.seed = page * 73
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	for i in 520:
		var pt := Vector2(rng.randf() * width, rng.randf() * height)
		draw_line(pt, pt + Vector2(rng.randf_range(0.3, 3.3), 0.3), Color(0.21, 0.16, 0.07, rng.randf_range(0.025, 0.11)), 1.0)
	draw_line(Vector2(14, 0), Vector2(14, height), Color("#a05a4566"), 1.0)
	_print(Vector2(28, 29), ["", "ZİMMET FİŞİ   /   17", "TELSİZ BANDI   /   47.750", "NÖBET ÇİZELGESİ   /   04"][page], 16)
	_print(Vector2(width - 122, 29), "EK  %02d / 03" % page, 13, STAMP)
	draw_line(Vector2(26, 40), Vector2(width - 20, 40), FADED)
	var bottom := height - 26.0
	if page == 2:
		var x0 := 27.0
		var w := width - 50.0
		draw_rect(Rect2(x0, 54, w, 54), INK)
		for i in 148:
			var x := x0 + 5.0 + (w - 10.0) * i / 148.0
			var strength := absf(sin(i * 0.12) * sin(i * 0.217))
			var level := rng.randf_range(2.0, 5.0) + strength * rng.randf_range(9.0, 20.0)
			var played := i / 148.0 <= _age / 4.0
			draw_line(Vector2(x, 81 - level), Vector2(x, 81 + level), Color("#e2b467") if played else Color("#879186"), 2.0)
	else:
		_print(Vector2(28, 69), "18 KASIM 1998" if page == 1 else "19 KASIM 1998", 14, FADED)
		_print(Vector2(28, 99), "Emaye bardak    2 adet    Teslim alan  M. Kaya" if page == 1 else "00.00 – 06.00      17     Mahir Kaya", 16)
		for i in 3:
			var center := Vector2(width - 81, 90)
			draw_arc(center, 34.0 + i * 1.5, 0.28 * i, 5.6 + i * 0.2, 56, Color(0.28, 0.17, 0.03, 0.20), 1.4, true)
		draw_set_transform(Vector2(width - 82, 88), -0.13)
		draw_rect(Rect2(-41, -15, 82, 31), STAMP, false, 2.0)
		_print(Vector2(-31, 6), "İPTAL", 18, STAMP)
		draw_set_transform(Vector2.ZERO)
	draw_multiline_string(serif, Vector2(28, 143), transcript, HORIZONTAL_ALIGNMENT_LEFT,
		width - 56, roundi(18 * text_scale), 3, INK)
	draw_line(Vector2(26, bottom - 3), Vector2(width - 20, bottom - 3), Color("#8d8266"))
	_print(Vector2(28, bottom + 14), "4 NO'LU MEVZİ     •     GECE %02d     /     SURET" % number, 12, FADED)
