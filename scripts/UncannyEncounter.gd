class_name UncannyEncounter
extends Node3D

signal scare_window(at: Vector3, strength: float)
signal environmental_contact(at: Vector3, impulse: float)

const Geometry := preload("res://assets/runtime/characters/EncounterGeometry.gd")

const REVEALS := {
	"crawler": Vector4(0.13, 0.82, 0.27, 0.64),
	"hanger": Vector4(0.16, 0.85, 0.36, 0.82),
	"echo": Vector4(0.12, 0.86, 0.54, 0.48),
	"wire": Vector4(0.10, 0.91, 0.43, 0.72),
}

var kind := ""
var duration := 0.0
var elapsed := 0.0

var _travel := Vector3.ZERO
var _body: Node3D
var _head: Node3D
var _limbs: Array[Node3D] = []
var _echoes: Array[MeshInstance3D] = []
var _strands: Array[MeshInstance3D] = []
var _face_yaw := 0.0
var _scare_sent := false
var _contact_sent := false
var _sight_height := 0.0


func configure(kind_id: String, origin: Vector3, travel: Vector3, seconds: float) -> void:
	if is_instance_valid(_body):
		_body.free()
	for strand in _strands:
		strand.free()
	_limbs.clear()
	_echoes.clear()
	_strands.clear()
	_head = null
	elapsed = 0.0
	kind = kind_id
	duration = maxf(0.01, seconds)
	_travel = travel
	_scare_sent = false
	_contact_sent = false
	global_position = origin
	if not REVEALS.has(kind):
		push_warning("Unknown uncanny encounter %s" % kind)
		return
	_body = Node3D.new()
	_body.name = "Figure"
	add_child(_body)
	var toward_outpost := Vector3(-origin.x, 0, 0.25 - origin.z)
	var along_route := Vector3(travel.x, 0, travel.z)
	if kind == "hanger" or kind == "echo" or along_route.length_squared() < 0.001:
		_face_yaw = _yaw(toward_outpost)
	else:
		_face_yaw = _yaw(-along_route if kind == "wire" else along_route)
	_body.rotation.y = _face_yaw
	match kind:
		"crawler":
			_build_crawler()
		"hanger":
			_build_hanger()
		"echo":
			_build_echo()
		"wire":
			_build_wire()
	tick(0.0)


func tick(delta: float) -> void:
	if not is_instance_valid(_body):
		return
	elapsed = clampf(elapsed + delta, 0.0, duration)
	var phase := elapsed / duration
	var reveal: Vector4 = REVEALS[kind]
	var exposed := phase >= reveal.x and phase <= reveal.y
	_body.visible = exposed
	for strand in _strands:
		strand.visible = exposed
	if not exposed:
		return
	match kind:
		"crawler":
			_pose_crawler(phase)
		"hanger":
			_pose_hanger(phase)
		"echo":
			_pose_echo(phase)
		"wire":
			_pose_wire(phase)
	if not _scare_sent and phase >= reveal.z:
		_scare_sent = true
		scare_window.emit(visual_position(), reveal.w)


func is_exposed() -> bool:
	return is_instance_valid(_body) and _body.visible


func visual_position() -> Vector3:
	if is_instance_valid(_head):
		return _head.global_position
	if is_instance_valid(_body):
		return _body.to_global(Vector3(0, _sight_height, 0))
	return global_position


func _build_crawler() -> void:
	_part(_body, "crawler_body")
	_head = _pivot(_body, Vector3(0, 0.42, -0.56))
	_part(_head, "crawler_head")
	for row in range(3):
		for side: int in [-1, 1]:
			var joint := _pivot(_body, Vector3(side * 0.18, 0.38, 0.39 - row * 0.345))
			_part(joint, "crawler_leg").scale.x = side
			_limbs.append(joint)


func _pose_crawler(phase: float) -> void:
	var first := _ease(0.12, 0.38, phase)
	var second := _ease(0.51, 0.81, phase)
	var gait := maxf(1.0 - _ease(0.32, 0.40, phase), _ease(0.50, 0.59, phase))
	_body.position = _travel * (first * 0.46 + second * 0.54)
	_body.position.y += absf(sin(elapsed * 13.7)) * 0.039 * gait
	_body.rotation.y = _face_yaw + sin(elapsed * 4.4) * 0.08 + _ease(0.38, 0.44, phase) * (1.0 - second) * 0.32
	_head.rotation.x = -0.29 * (1.0 - gait)
	_head.rotation.y = sin(elapsed * 4.2) * 0.20
	for index in _limbs.size():
		var side := -1.0 if index % 2 == 0 else 1.0
		var row := floori(index / 2.0)
		var angle := elapsed * 15.3 + (row + index % 2) * PI
		var step := sin(angle)
		_limbs[index].rotation.y = side * ((row - 1) * 0.35 + step * gait * 0.27)
		_limbs[index].rotation.z = side * maxf(0.0, cos(angle)) * gait * 0.17


func _build_hanger() -> void:
	_sight_height = -1.84
	_part(_body, "hanger_body")
	for side: int in [-1, 1]:
		var joint := _pivot(_body, Vector3(side * 0.142, -1.335, 0.05))
		_part(joint, "hanger_arm").scale.x = side
		_limbs.append(joint)


func _pose_hanger(phase: float) -> void:
	var reveal := _ease(0.15, 0.35, phase)
	var retreat := _ease(0.62, 0.86, phase)
	var tension := reveal * (1.0 - retreat)
	var sway := sin(elapsed * 5.1) * 0.12 * tension
	_body.position = _travel * (reveal * 0.28 + retreat * 0.72)
	_body.position.y += 1.38 - tension * 1.38
	_body.rotation.x = sin(elapsed * 3.1) * 0.095 * tension
	_body.rotation.y = _face_yaw + sin(elapsed * 4.9) * 0.20 * tension
	_body.rotation.z = sway + 0.096
	for index in _limbs.size():
		var side := -1.0 if index == 0 else 1.0
		_limbs[index].rotation.z = side * (0.50 * tension - 0.18 + sin(elapsed * 6.8 + index) * 0.08)
		_limbs[index].rotation.x = tension * -0.17 + sin(elapsed * 5.7 + index * 1.1) * 0.28
	if not _contact_sent and phase >= 0.29:
		_contact_sent = true
		environmental_contact.emit(global_position, 0.47)


func _build_echo() -> void:
	_sight_height = 1.84
	for index in range(3):
		var shadow := _part(_body, "echo_body")
		shadow.material_override = Geometry.echo()
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_echoes.append(shadow)


func _pose_echo(phase: float) -> void:
	var sweep := _ease(0.16, 0.74, phase)
	var envelope := _ease(0.12, 0.24, phase) * (1.0 - _ease(0.68, 0.86, phase))
	_body.position = _travel * sweep
	_body.position.y += sin(elapsed * 1.44) * 0.06
	_body.rotation.y = _face_yaw + 0.08 * sin(elapsed * 2.3)
	for index in _echoes.size():
		var layer := _echoes[index]
		var delay := float(index)
		var drift := 0.15 * delay * (1.0 + sin(phase * TAU) * 0.4)
		var pulse := 0.90 + 0.10 * sin(elapsed * (13.0 + delay * 1.5) - delay * 1.8)
		var brightness := envelope * (0.96 if index == 0 else 0.40 / delay) * pulse
		layer.position = Vector3(-drift, -0.065 * delay, 0.10 * delay)
		layer.rotation.z = sin(elapsed * 2.15 - delay) * (0.033 + delay * 0.014)
		var material := layer.material_override as ShaderMaterial
		material.set_shader_parameter("strength", brightness)
		material.set_shader_parameter("shift", elapsed * 2.0 + delay * 2.31)


func _build_wire() -> void:
	_part(_body, "wire_body")
	_head = _pivot(_body, Vector3(-0.07, 2.27, -0.18))
	_part(_head, "wire_head")
	for side: int in [-1, 1]:
		var joint := _pivot(_body, Vector3(side * 0.15, 1.93, 0.018))
		_part(joint, "wire_arm").scale.x = side
		_limbs.append(joint)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#747867")
	material.roughness = 0.50
	material.metallic = 0.55
	var wire := CylinderMesh.new()
	wire.top_radius = 0.011
	wire.bottom_radius = 0.011
	wire.radial_segments = 5
	wire.rings = 1
	wire.height = 1.0
	for index in range(6):
		var strand := MeshInstance3D.new()
		strand.mesh = wire
		strand.material_override = material
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strand)
		_strands.append(strand)


func _pose_wire(phase: float) -> void:
	var recoil := _ease(0.35, 0.43, phase) * (1.0 - _ease(0.46, 0.67, phase))
	var retreat := _ease(0.70, 0.90, phase)
	var flex := sin(elapsed * 11.2) * (0.12 + recoil * 0.12)
	_body.position = _travel * (0.10 + recoil * 0.30 + retreat * 0.82)
	_body.rotation.x = -0.13 + recoil * 0.28
	_body.rotation.y = _face_yaw + retreat * 1.16 + flex * 0.11
	_head.rotation.x = 0.14 - recoil * 0.34
	_head.rotation.z = -0.13 + flex
	_limbs[0].rotation.x = 0.35 - recoil * 0.42
	_limbs[1].rotation.x = 0.17 - recoil * 0.72 + flex * 0.21
	_limbs[0].rotation.y = 0.26 - recoil * 0.11
	_limbs[1].rotation.y = -0.20 + recoil * 0.20
	for index in range(3):
		var side := (index - 1) * 0.32
		var wrist := _limbs[index % 2]
		var grip := wrist.to_global(Vector3((-0.24 if index % 2 == 0 else 0.24) + side * 0.11, -0.51, -0.69))
		var fixed_local := Vector3(side, 1.35 + index * 0.18, -1.27).rotated(Vector3.UP, _face_yaw)
		var anchor := to_global(fixed_local)
		var sag := (0.20 - recoil * 0.17) + sin(elapsed * 31.0 + index) * recoil * 0.07
		var middle := grip.lerp(anchor, 0.49) - Vector3.UP * sag
		_place_strand(_strands[index * 2], grip, middle)
		_place_strand(_strands[index * 2 + 1], middle, anchor)
	if not _contact_sent and phase >= 0.42:
		_contact_sent = true
		environmental_contact.emit(to_global(Vector3(0, 1.54, -1.27).rotated(Vector3.UP, _face_yaw)), 0.82)


func _place_strand(strand: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var direction := to - from
	var up := direction.normalized()
	var right := (Vector3.FORWARD if absf(up.z) < 0.95 else Vector3.RIGHT).cross(up).normalized()
	strand.global_transform = Transform3D(Basis(right, direction, right.cross(up)), (from + to) * 0.5)


func _part(parent: Node3D, shape: String) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = shape
	instance.mesh = Geometry.part(shape)
	instance.material_override = Geometry.skin()
	parent.add_child(instance)
	return instance


func _pivot(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


func _yaw(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)


func _ease(start: float, end: float, value: float) -> float:
	return smoothstep(start, end, value)
