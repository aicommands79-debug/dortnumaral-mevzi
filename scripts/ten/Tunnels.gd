extends Node3D
## Underground section of the ten-night campaign. The director owns encounter time.

signal notice(line: String)
signal breach
signal caught
signal scare

const Gallery := preload("res://scripts/ten/TunnelMaze.gd")
const Creature := preload("res://assets/runtime/characters/CreatureRig.gd")
const Sounds := preload("res://scripts/AudioSamples.gd")
const Guard := preload("res://scripts/ten/Guard.gd")

var escaped: Array[int] = []
var hidden := false
var _hide_id := ""
var _occupied := ""
var _blocked := false
var _release_time := INF
var _release_room := 0
var _hunter: Creature
var _scrape: AudioStreamPlayer3D
var _destination := 0
var _last_seen := Vector3.ZERO
var _search := 0.0
var _grace := 0.0
var _inspection := 0.0
var _patrol_pause := 0.0
var _trail: Array[Node3D] = []
var _step_index := 0
var _stride := 0.0
var _route: PackedVector3Array
var _repath := 0.0

var _works: Gallery
var _threats: Dictionary[String, Creature] = {}
var _targets: Dictionary[String, Vector3] = {}
var _steps: Dictionary[String, AudioStreamPlayer3D] = {}
var _shadows: Dictionary[String, MeshInstance3D] = {}
var _drip: AudioStreamPlayer3D
var _time := 0.0
var _next_drip := 3.1


func setup(night: int, escaped_rooms: Array = []) -> void:
	if _works != null:
		clear_threats()
		_threats.clear()
		_steps.clear()
		_shadows.clear()
		remove_child(_works)
		_works.queue_free()
	_time = 0.0
	_next_drip = 3.1
	_works = Gallery.new()
	add_child(_works)
	_works.build(night)
	_setup_containment(night, escaped_rooms)
	_drip = _source(_works, "drip", -11, &"Ambience")
	_drip.position = Vector3(0.41, 0.12, 7.85)
	var hum := _source(_works, "building", -12, &"Ambience")
	hum.position = Vector3(-1.02, 1.6, 2.05)
	hum.pitch_scale = 0.81
	hum.play()
	for id: String in _works.gates:
		_source(_works.gates[id].frame, "impact", -10).name = "Bolt"


func spawn_point() -> Vector3:
	return to_global(Vector3(0, 0.03, 3.4))


func return_point() -> Vector3:
	return to_global(Vector3(0, 0.03, 1.25))


func rear_return_point() -> Vector3:
	return to_global(Gallery.REAR + Vector3(0, 0.03, 1.55))


func set_blocked(value: bool) -> void:
	_blocked = value
	_works.block_rear(value)


func is_hunting() -> bool:
	return _search > 0.0 or _inspection > 0.0


func set_gate(id: String, closed: bool) -> void:
	if not _works.gates.has(id) or _works.gates[id].closed == closed:
		return
	_works.request_gate(id, closed)
	var bolt := _works.gates[id].frame.get_node(^"Bolt") as AudioStreamPlayer3D
	bolt.position.y = 1.25
	bolt.pitch_scale = 0.77 if closed else 1.17
	bolt.play()


func set_threat(kind: String, progress: float) -> void:
	if kind != "fast" and kind != "slow":
		return
	if progress < 0:
		_targets.erase(kind)
		if _threats.has(kind):
			_threats[kind].visible = false
			_shadows[kind].visible = false
			_steps[kind].stop()
		return
	var fast := kind == "fast"
	if not _threats.has(kind):
		var body := Creature.new()
		body.name = "Runner" if fast else "Crawler"
		_works.add_child(body)
		body.build(Creature.Form.CONTACT if fast else Creature.Form.WARD)
		body.scale = Vector3(0.93, 1.01, 1.04) if fast else Vector3(1.4, 0.86, 1.05)
		body.visible = false
		_threats[kind] = body
		_shadows[kind] = _contact_shadow(fast)
		_steps[kind] = _source(body, "footsteps" if fast else "scrape", -5)
		_steps[kind].pitch_scale = 1.52 if fast else 0.69
	var p := minf(1.0, progress)
	if fast:
		_targets[kind] = Vector3(0, 0, lerpf(18.96, 0.85, p))
	else:
		# Stages .6, .3 and 0 place the crawler behind A, B and C respectively.
		# The head leads its hip pivot by 1.7 m. Late interventions still
		# force that entire body behind the last pressure lock.
		var x := lerpf(13.93, 1.93, minf(1, p / 0.90))
		var sealed := _works.gates.has("a") and _works.gates.a.closed
		if sealed:
			x = maxf(x, 9.93 if _works.gates.b.closed else 5.93)
		_targets[kind] = Vector3(x, 0.0, 8)
		if p > 0.9 and not sealed:
			_targets[kind] = _targets[kind].lerp(Vector3(0, 0, 6.8), (p - 0.9) * 10)
	var creature := _threats[kind]
	if not creature.visible:
		creature.position = _targets[kind]
		creature.visible = true
		_pose(kind, 0.0)


func clear_threats() -> void:
	for kind: String in _threats:
		set_threat(kind, -1)


func tick(delta: float, player: Guard = null, underground := true, busy := false) -> void:
	_time += delta
	_works.visible = underground
	if _time >= _release_time and not busy:
		_release_cell()
	if underground and player != null:
		_patrol(delta, player, busy)
		for id: int in _works.cells:
			if not escaped.has(id):
				var captive: Creature = _works.cells[id].subject
				captive.head.rotation.z = -0.32 + 0.26 * sin(_time * 0.93 + id)
				captive.head.rotation.y = 0.46 * sin(_time * 0.47 + id)
				captive.head.position.y = 1.78 + 0.012 * cos(_time * 2.1 + id)
	elif not underground:
		_search = 0.0
		_inspection = 0.0
	_works.animate_gates(delta)
	for fan in _works.fans:
		fan.rotate_z(-delta * 0.69)
	if _time >= _next_drip:
		_drip.pitch_scale = 0.92 + sin(_time) * 0.21
		_drip.play()
		_next_drip = _time + 4.8 + 2.8 * sin(_time * 0.53)
	for kind: String in _targets:
		_pose(kind, delta)
	for lamp in _works.lights:
		var loss := 0.0
		if _hunter != null:
			loss = 1.0 - smoothstep(2.2, 5.4, lamp.position.distance_to(_hunter.position))
		for kind: String in _targets:
			var distance := lamp.position.distance_to(_threats[kind].position)
			loss = maxf(loss, 1.0 - smoothstep(2.2, 4.8, distance))
		var power: float = lamp.get_meta("base")
		var energy := power * (1.0 - loss * (0.51 + sin(_time * 4.0 + lamp.position.z) * 0.12))
		if absf(lamp.light_energy - energy) > 0.01:
			lamp.light_energy = energy


func _setup_containment(night: int, escaped_rooms: Array) -> void:
	hidden = false
	_blocked = false
	_hide_id = ""
	_occupied = ""
	_release_room = 0
	_release_time = INF
	_hunter = null
	_scrape = null
	_search = 0.0
	_grace = 0.0
	_inspection = 0.0
	_patrol_pause = 0.0
	_repath = 0.0
	_route.clear()
	_trail.clear()
	_step_index = 0
	_stride = 0.0
	escaped = []
	if night < 5:
		return
	for room in escaped_rooms:
		if room is int or room is float:
			var id := int(room)
			if _works.cells.has(id) and not escaped.has(id):
				escaped.append(id)
				_works.open_cell(id)
	# Only one escapee is on patrol at a time. Empty cells survive night changes.
	if not escaped.is_empty():
		_spawn_escapee(escaped.pick_random())
	if escaped.is_empty() or (night >= 7 and randf() < 0.47):
		for id: int in Gallery.CELLS:
			if not escaped.has(id):
				_release_room = id
				_release_time = randf_range(58.0, 128.0)
				break
	if randf() < 0.30:
		var candidates := _works.shelters.keys().filter(func(key: String) -> bool: return key.begins_with("locker_"))
		_occupied = candidates.pick_random()
		_works.shelters[_occupied].traces.visible = true


func _release_cell() -> void:
	_release_time = INF
	_works.open_cell(_release_room)
	escaped.append(_release_room)
	if _hunter == null:
		_spawn_escapee(_release_room)
	_source(_works.cells[_release_room].leaf, "impact", -5).play()
	notice.emit("TECRİT %02d  /  Hücre boş. Çamur izlerine bak. Fenerle dolabı kontrol et, söndürüp saklan." % _release_room)
	breach.emit()


func _spawn_escapee(room: int) -> void:
	_hunter = Creature.new()
	_hunter.name = "HücreKaçağı"
	_works.add_child(_hunter)
	_hunter.build(Creature.Form.WARD)
	_hunter.position = _works.routes.get_point_position(room)
	_hunter.scale = Vector3(0.92, 1.02, 0.89)
	_hunter.rotation.x = -0.18
	_hunter.position.y = 0.014
	# A broken restraint on one wrist identifies it outside the cell.
	_works._round(_hunter.arms[0], Vector3(-0.15, -0.77, -0.12), 0.17, 0.085, "ochre")
	_scrape = _source(_hunter, "scrape", -7)
	_scrape.pitch_scale = 0.83
	_destination = 1
	_patrol_pause = 2.0
	for i in 16:
		var mark := _works._footprint(_works, Vector3.ZERO, i % 2 == 0)
		mark.visible = false
		_trail.append(mark)


func interact(id: String, player: Guard) -> bool:
	if Gallery.RECORDS.has(id):
		notice.emit(Gallery.RECORDS[id])
		return true
	if id == "rear_up" and (_blocked or _works.rooms < 15):
		notice.emit("Arka geçit mühürlü.")
		return true
	if id == "hide_exit" and hidden:
		_leave_shelter(player)
		return true
	if not _works.shelters.has(id):
		return false
	if hidden:
		return true
	var shelter: Dictionary = _works.shelters[id]
	var frame: Node3D = shelter.frame
	if player.torch_on:
		if id.begins_with("refuge_"):
			notice.emit("Işık seni ele verir. Önce fenerini kapat.")
		elif id == _occupied:
			notice.emit("Izgarada parmaklar var. Başka bir dolap bul.")
		else:
			notice.emit("İçi boş. Fenerini kapatıp saklanabilirsin.")
		return true
	if id == _occupied:
		shelter.traces.visible = false
		_occupied = ""
		_grace = 2.5
		notice.emit("Kapak içeriden açıldı!")
		scare.emit()
		return true
	var seen := _search > 0.0 and _hunter != null and _hunter.global_position.distance_to(player.global_position) < 6.5 \
		and player.sightline_clear(_hunter.global_position + Vector3.UP * 1.30)
	_hide_id = id
	hidden = true
	shelter.barrier.collision_layer = 0
	player.arrive(frame.to_global(Vector3(0, 0.02, -0.11)), true)
	player.rotation.y = frame.global_rotation.y + PI
	player.hiding = true
	if seen:
		_inspection = 3.0
		notice.emit("Seni gördü. Saklandığın yeri kontrol edecek!")
	else:
		_search = 0.0
		notice.emit("Sessiz kal. Işık seni ele verir.")
	return true


func _leave_shelter(player: Guard) -> void:
	var shelter: Dictionary = _works.shelters[_hide_id]
	var frame: Node3D = shelter.frame
	player.arrive(frame.to_global(Vector3(0, 0.03, 1.03)), true)
	player.rotation.y = frame.global_rotation.y + PI
	shelter.barrier.collision_layer = 1
	_hide_id = ""
	hidden = false
	_inspection = 0.0


func _patrol(delta: float, player: Guard, busy: bool) -> void:
	if _hunter == null:
		return
	_grace = maxf(0.0, _grace - delta)
	_patrol_pause = maxf(0.0, _patrol_pause - delta)
	if busy and not is_hunting():
		return
	var pos := Vector3(_hunter.position.x, 0, _hunter.position.z)
	var target := to_local(player.global_position)
	target.y = 0.0
	var distance := pos.distance_to(target)
	var detectable := not hidden and target.z > 4.65 and distance < (15.0 if player.torch_on else 9.5)
	var visible_now := detectable and _clear_path(pos, target)
	if visible_now:
		if _search <= 0.0:
			notice.emit("Hücre Kaçağı! Köşeyi dön, feneri söndür ve saklan.")
			_grace = maxf(_grace, 2.6)
			_patrol_pause = 0.8
		_search = 6.0
		_last_seen = target
		if distance < 0.94 and _grace <= 0.0 and not busy:
			_search = 0.0
			_grace = 3.0
			caught.emit()
			return
	elif _search > 0:
		_search = maxf(0.0, _search - delta)
	if hidden and player.torch_on and distance < 5.0 and _inspection <= 0:
		notice.emit("Işığı gördü. Saklandığın yere geliyor!")
		_inspection = 3.0
	if _inspection > 0:
		_inspection -= delta
		var frame: Node3D = _works.shelters[_hide_id].frame
		_last_seen = to_local(frame.to_global(Vector3(0, 0, 1.08)))
		_search = 3.0
		if _inspection <= 0 and distance < 2.4:
			_leave_shelter(player)
			_grace = 3.0
			scare.emit()
			return
	if _patrol_pause > 0.0:
		return
	if not is_hunting() and pos.distance_to(_works.routes.get_point_position(_destination)) < 0.25:
		_destination = (1 if _destination != 1 else randi_range(2, _works.rooms))
		while _destination in Gallery.CELLS and not escaped.has(_destination):
			_destination = randi_range(2, _works.rooms)
		_repath = 0.0
		_patrol_pause = randf_range(0.4, 1.7)
		return
	var goal := _last_seen if is_hunting() else _works.routes.get_point_position(_destination)
	_repath -= delta
	if visible_now or _clear_path(pos, goal):
		_route = PackedVector3Array([goal])
	elif _repath <= 0 or _route.is_empty():
		_repath = 0.45
		_route = _works.routes.get_point_path(_works.routes.get_closest_point(pos), _works.routes.get_closest_point(goal))
		while _route.size() > 1 and _clear_path(pos, _route[1]):
			_route.remove_at(0)
	while not _route.is_empty() and pos.distance_to(_route[0]) < 0.1:
		_route.remove_at(0)
	if _route.is_empty():
		return
	var speed := 2.52 if is_hunting() else 1.13
	var next := pos.move_toward(_route[0], minf(delta * speed, 0.38))
	if not _clear_path(pos, next):
		_repath = 0.0
		return
	_move_escapee(pos, next)


func _clear_path(from: Vector3, to: Vector3) -> bool:
	if from.distance_squared_to(to) < 0.001:
		return true
	var query := PhysicsRayQueryParameters3D.create(to_global(from + Vector3.UP), to_global(to + Vector3.UP), 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _move_escapee(pos: Vector3, next: Vector3) -> void:
	var heading := next - pos
	_stride += heading.length()
	var step := sin(_stride * TAU / 1.24)
	_hunter.position = next
	_hunter.rotation.y = atan2(-heading.x, -heading.z)
	_hunter.head.rotation.z = -0.31 + sin(_time * 2.2) * 0.15
	var lowest := INF
	for i in 2:
		var side := -1 if i == 0 else 1
		_hunter.legs[i].rotation.x = 0.18 + step * side * 0.43
		_hunter.arms[i].rotation.x = 0.41 - step * side * 0.62
		_hunter.arms[i].rotation.z = 0.25 * side
		var toe := _hunter.legs[i].transform * Vector3(side * 0.1, -0.96, -0.19)
		lowest = minf(lowest, (_hunter.basis * toe).y)
	_hunter.position.y = 0.012 - lowest
	if _stride < (_step_index + 1) * 0.62:
		return
	var pad := _trail[_step_index % _trail.size()]
	pad.visible = true
	pad.rotation.y = _hunter.rotation.y + PI
	pad.position = next + pad.basis.x * (0.13 if _step_index % 2 else -0.13)
	pad.position.y = 0.012
	_step_index += 1
	if not _scrape.playing:
		_scrape.play()



func _pose(kind: String, delta: float) -> void:
	var body := _threats[kind]
	var fast := kind == "fast"
	var phase := _time * (11.4 if fast else 4.15)
	var step := sin(phase)
	var target := _targets[kind]
	body.position.x = move_toward(body.position.x, target.x, delta * 5.8)
	body.position.z = target.z if fast else move_toward(body.position.z, target.z, delta * 4.8)
	body.rotation.y = 0 if fast else PI * 0.5 - maxf(0, 8.0 - body.position.z)
	body.rotation.z = 0.038 * step
	body.head.rotation.y = sin(phase * 0.27) * 0.21
	body.head.rotation.z = -0.18 - 0.12 * cos(phase * 0.61)
	if fast:
		body.rotation.x = -0.15
		body.head.rotation.x = 0.16
		body.position.x = 0.16 * cos(phase * 0.41)
	else:
		body.rotation.x = -1.10
		body.head.rotation.x = 0.98
	var lowest := INF
	for i in 2:
		var side := 1 if i else -1
		body.arms[i].rotation.x = -0.21 + side * step * 0.78 if fast else 1.09 + side * step * 0.35
		body.arms[i].rotation.z = side * (0.17 if fast else 0.26)
		body.legs[i].rotation.x = -side * step * 0.50 if fast else 0.24 - side * step * 0.25
		body.legs[i].rotation.z = 0.0 if fast else side * 0.52
		# Measure the tips in the rig's current pose. Counteract the lean of
		# the torso to keep the supporting toes or fingers on the floor.
		var toe := body.legs[i].transform * Vector3(side * 0.1, -0.96, -0.19)
		var finger := body.arms[i].transform * Vector3(side * 0.18, -0.98 if i == 0 else -0.88, -0.21)
		lowest = minf(lowest, minf((body.basis * toe).y, (body.basis * finger).y))
	body.position.y = -lowest + 0.012
	var shadow := _shadows[kind]
	shadow.visible = true
	shadow.rotation.y = body.rotation.y
	shadow.position = body.position - shadow.basis.z * (0.13 if fast else 0.99)
	shadow.position.y = 0.022
	if not _steps[kind].playing:
		_steps[kind].play()


func _contact_shadow(fast: bool) -> MeshInstance3D:
	var gradient := GradientTexture2D.new()
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(0.5, 0.5)
	gradient.fill_to = Vector2(0.5, 0.0)
	gradient.gradient = Gradient.new()
	gradient.gradient.colors = PackedColorArray([Color(0, 0, 0, 0.81), Color(0, 0, 0, 0)])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = gradient
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.04, 1.49) if fast else Vector2(2.11, 2.4)
	var decal := MeshInstance3D.new()
	decal.mesh = plane
	decal.material_override = mat
	decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_works.add_child(decal)
	return decal


func _source(parent: Node3D, cue: String, level: float, bus: StringName = &"Effects") -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = Sounds.bank()[cue]
	player.bus = bus
	player.volume_db = level
	player.max_distance = 9.5
	player.unit_size = 2.2
	parent.add_child(player)
	return player
