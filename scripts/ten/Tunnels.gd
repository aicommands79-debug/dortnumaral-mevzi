extends Node3D
## Underground section of the ten-night campaign. The director owns encounter time.

const Gallery := preload("res://scripts/ten/TunnelWorks.gd")
const Creature := preload("res://assets/runtime/characters/CreatureRig.gd")
const Sounds := preload("res://scripts/AudioSamples.gd")

var _works: Gallery
var _threats: Dictionary[String, Creature] = {}
var _targets: Dictionary[String, Vector3] = {}
var _steps: Dictionary[String, AudioStreamPlayer3D] = {}
var _shadows: Dictionary[String, MeshInstance3D] = {}
var _drip: AudioStreamPlayer3D
var _time := 0.0
var _next_drip := 3.1


func setup(night: int) -> void:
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


func tick(delta: float) -> void:
	_time += delta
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
		for kind: String in _targets:
			var distance := lamp.position.distance_to(_threats[kind].position)
			loss = maxf(loss, 1.0 - smoothstep(2.2, 4.8, distance))
		var power: float = lamp.get_meta("base")
		var energy := power * (1.0 - loss * (0.51 + sin(_time * 4.0 + lamp.position.z) * 0.12))
		if absf(lamp.light_energy - energy) > 0.01:
			lamp.light_energy = energy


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
