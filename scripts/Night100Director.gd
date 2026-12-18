class_name Night100Director
extends Node

signal notice(message: String)
signal uplink_ready
signal reinforcements_arrived
signal resolved
signal ending_requested(ending: String)

const UPLINK_SECONDS := 50.0
const RESPONSE_SECONDS := 12.0
const INSPECTION_SECONDS := 10.0
const FIELD_UPDATES := [
	[9.0, "Batı koridoru · Dış hatlar koptu. Komutanlık frekansları sessiz."],
	[19.0, "Kışla iç hattı · Teğmene ulaşamıyoruz. Erler emrinizi bekliyor."],
	[31.0, "Araç hangarı · Konvoy ve sığınak hazırlıkları tamamlandı. Karar sizde."],
	[42.0, "Dış çeper · Gözcüler çekiliyor. 4 numaralı mevzi, durum bildirin."],
]

var phase: String = "inactive"
var elapsed: float = 0.0

var _next_update: int = 0


func start() -> void:
	phase = "waiting"
	elapsed = 0.0
	_next_update = 0
	notice.emit("Kışla iç hattı · Yüz gecedir aynı mevzidesiniz. Rütbeliler dağıldı. Komuta sizde.")


func reset() -> void:
	phase = "inactive"
	elapsed = 0.0
	_next_update = 0


func tick(delta: float) -> void:
	match phase:
		"waiting":
			elapsed = minf(UPLINK_SECONDS, elapsed + delta)
			while _next_update < FIELD_UPDATES.size() and elapsed >= float(FIELD_UPDATES[_next_update][0]):
				notice.emit(FIELD_UPDATES[_next_update][1])
				_next_update += 1
			if elapsed >= UPLINK_SECONDS:
				phase = "online"
				uplink_ready.emit()
				notice.emit("Bakanlık terminali · Şifreli uydu devresi kuruldu.")
		"response":
			elapsed += delta
			if elapsed >= RESPONSE_SECONDS:
				phase = "inspection"
				elapsed = 0.0
				reinforcements_arrived.emit()
				notice.emit("Özel birlik · Çeper kontrol altında. Bakanlık heyeti mevziye giriyor.")
		"inspection":
			elapsed += delta
			if elapsed >= INSPECTION_SECONDS:
				phase = "resolved"
				notice.emit("Bakanlık müfettişi · Komuta yetkiniz devralındı. Tutanak mühürlendi. Sonraki vardiyanıza dönün.")
				resolved.emit()


func choose_escape() -> void:
	_choose_plan("convoy")


func choose_shelter() -> void:
	_choose_plan("shelter")


func send_distress() -> bool:
	if phase != "online":
		return false
	phase = "response"
	elapsed = 0.0
	notice.emit("Bakanlık terminali · Acil yardım çağrısı doğrulandı. Özel birlik intikal ediyor.")
	return true


func _choose_plan(ending: String) -> void:
	if phase == "waiting" or phase == "online":
		phase = "ending"
		ending_requested.emit(ending)
