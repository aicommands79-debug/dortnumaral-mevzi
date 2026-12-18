class_name ApexThreat
extends Node

signal warning(message: String)
signal shelter_started
signal finished
signal failed
signal forest_silence_changed(active: bool)

const WARNING_SECONDS := 15.0
const SHELTER_SECONDS := 11.0

var phase: String = "idle"
var seconds_remaining: float = 0.0
var failure_reason := ""


func start(preparation_seconds := WARNING_SECONDS) -> void:
	if phase != "idle":
		return
	phase = "warning"
	seconds_remaining = preparation_seconds
	failure_reason = ""
	forest_silence_changed.emit(true)
	warning.emit("Perdeleri kapatın, ışığı söndürün. Ses tekrar gelene kadar olduğunuz yerde kalın.")


func reset() -> void:
	if phase != "idle":
		forest_silence_changed.emit(false)
	phase = "idle"
	seconds_remaining = 0.0
	failure_reason = ""


func tick(delta: float, curtains_closed: bool, light_off: bool, moved: bool) -> void:
	match phase:
		"warning":
			seconds_remaining = maxf(0.0, seconds_remaining - delta)
			if seconds_remaining == 0.0:
				if not curtains_closed or not light_off:
					_fail("Üç perdeyi de kapatıp iç ışığı söndürmek için verilen süre doldu.")
					return
				phase = "shelter"
				seconds_remaining = SHELTER_SECONDS
				shelter_started.emit()
		"shelter":
			if not curtains_closed or not light_off:
				_fail("Saklanma sırasında perde veya iç ışık açık kaldı.")
				return
			if moved:
				_fail("Saklanma sırasında hareket algılandı. Uyarı bitene kadar fareyi ve hareket tuşlarını bırak.")
				return
			seconds_remaining = maxf(0.0, seconds_remaining - delta)
			if seconds_remaining == 0.0:
				phase = "idle"
				forest_silence_changed.emit(false)
				finished.emit()


func _fail(reason: String) -> void:
	failure_reason = reason
	phase = "failed"
	seconds_remaining = 0.0
	failed.emit()
