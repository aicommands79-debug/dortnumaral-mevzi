extends Node3D
## Independent, reusable silhouettes for the selected lens and the two guard posts.
const World := preload("res://scripts/OutpostWorld.gd")
const Rig := preload("res://assets/runtime/characters/CreatureRig.gd")

var _body := Rig.new()
var _kind: String
var _throat: Node3D
var _tracks: Array[Node3D] = []
var _progress := 0.0
var _scale: Vector3


func build(yard: World, kind: String) -> void:
	name = kind
	_kind = kind
	add_child(_body)
	_body.build(Rig.Form.APEX if kind in ["still", "intruder"] else Rig.Form.CONTACT)
	match kind:
		"still":
			_scale = Vector3(0.96, 1.66, 1.02)
			for arm in _body.arms:
				arm.scale.y = 1.51
			for i in 7:
				var print_at := Vector3(0.24 * (i % 2 - 0.5), 0.03, 0.14 + i * 0.41)
				var print_root := yard._anchor(self, "İz", print_at)
				_tracks.append(print_root)
				_oval(yard, print_root, Vector3.ZERO, Vector3(0.154, 0.012, 0.31), "void")
				for j in 3:
					_oval(yard, print_root, Vector3((j - 1) * 0.052, 0, -0.168), Vector3(0.031, 0.018, 0.052), "bone")
		"echo":
			_scale = Vector3(1.25, 1.09, 1.24)
			_throat = yard._anchor(_body.head, "Gırtlak", Vector3(0, -0.092, -0.11))
			_oval(yard, _throat, Vector3.ZERO, Vector3(0.17, 0.24, 0.083), "void")
			for side in [-1, 1]:
				for i in 4:
					_oval(yard, _throat, Vector3(side * 0.076, 0.078 - i * 0.042, -0.028), Vector3(0.04, 0.021, 0.067), "ivory")
				var fan := _oval(yard, _body.head, Vector3(side * 0.17, 0.12, 0.03), Vector3(0.12, 0.46, 0.064), "hide")
				fan.rotation.z = -side * 0.68
		"crown":
			_scale = Vector3(1.38, 1.27, 1.3)
			for side in [-1, 1]:
				var stem := Vector3(0.08 * side, 0.09, 0)
				var fork := Vector3(0.28 * side, 0.32, 0.11)
				yard._forest_limb(_body.head, stem, fork, 0.038)
				for i in 4:
					var tip := Vector3(side * (0.16 + 0.132 * i), 0.68 - 0.044 * i, 0.095 * sin(i))
					yard._forest_limb(_body.head, fork, tip, 0.018)
					_oval(yard, _body.head, tip, Vector3(0.026, 0.084, 0.026), "ivory")
			for arm in _body.arms:
				arm.scale.y = 1.37
		"scribe":
			_scale = Vector3(1.18, 1.21, 1.16)
			_body.head.scale = Vector3(1.61, 1.32, 1.32)
			_oval(yard, _body.head, Vector3(0, 0.041, -0.072), Vector3(0.228, 0.328, 0.156), "insulator")
			_oval(yard, _body.head, Vector3(0, -0.079, -0.103), Vector3(0.147, 0.162, 0.077), "insulator")
			for i in 7:
				var x := (i - 3) * 0.016
				var slit := _oval(yard, _body.head, Vector3(x, -0.081 + 0.014 * cos(i), -0.138),
					Vector3(0.009, 0.11 - absf(x) * 1.2, 0.012), "oxide")
				slit.rotation.z = -1.8 * x
			for side in [-1, 1]:
				var cheek := _oval(yard, _body.head, Vector3(0.077 * side, -0.029, -0.094),
					Vector3(0.047, 0.188, 0.056), "shell")
				cheek.rotation.z = -0.37 * side
			for pos in [Vector3(0, 0.117, -0.147), Vector3(-0.053, 0.038, -0.148), Vector3(0.053, 0.038, -0.148)]:
				_oval(yard, _body.head, pos, Vector3(0.076, 0.076, 0.027), "void")
				_oval(yard, _body.head, pos + Vector3.FORWARD * 0.01, Vector3(0.048, 0.048, 0.018), "bulb")
				_oval(yard, _body.head, pos + Vector3.FORWARD * 0.018, Vector3(0.026, 0.026, 0.008), "void")
		"intruder":
			_scale = Vector3(1.18, 1, 1.14)
		"glass":
			_scale = Vector3(1.18, 0.94, 1.25)
			_body.head.scale = Vector3(1.48, 1.32, 1.34)
			_body.head.rotation.z = -0.52
			_body.rotation.x = -0.09
			for i in 2:
				_body.arms[i].rotation.x = 1.15
				_body.arms[i].rotation.z = 0.29 * (1 - i * 2)
				_body.arms[i].scale.y = 0.7
				_oval(yard, _body.head, Vector3(0.06 * (1 - i * 2), 0.052, -0.105), Vector3(0.027, 0.015, 0.019), "bulb")
		_:
			_scale = Vector3(0.86, 1.26, 0.97)
	_body.scale = _scale
	if kind in ["phantom", "scribe"]:
		for piece in find_children("*", "VisualInstance3D", true, false):
			piece.layers = 16


func _oval(yard: World, parent: Node3D, at: Vector3, size: Vector3, material: String) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 16
	shape.rings = 8
	var mesh := yard._mesh(parent, at, shape, yard._colors[material])
	mesh.scale = size
	return mesh


func place(lens: Vector3, target: Vector3, progress: float) -> void:
	show()
	_progress = progress
	var direction := (lens - target).normalized()
	rotation.y = atan2(-direction.x, -direction.z)
	var approach := progress
	if _kind == "still":
		approach = floorf(progress * 4.0) / 4.0
		for i in _tracks.size():
			_tracks[i].visible = i < 2 + int(7.0 * approach)
	elif _kind == "crown":
		# The nest holds its feet while it leans over the branch.
		approach = 0.034 * progress
	var near_point := lens - direction * (0.81 if _kind == "scribe" else 2.21)
	var floor_height := target.y - 1.1 if target.y > 4 else -0.12
	position = target.lerp(near_point, approach)
	position.y = floor_height
	if _kind == "scribe":
		# Enter from the far edge of the frame. Preserve the badge and the
		# centre of the traps even when another order arrives mid-encounter.
		var side := Vector3.UP.cross(direction).normalized()
		var focus := target.lerp(near_point, approach)
		var distance := lens.distance_to(focus)
		var shoulder := 0.49 * distance * (1.0 - smoothstep(0.72, 1, approach))
		position += side * shoulder
		var face := focus.y - 1.79 * _scale.y + minf(0.35, 0.1 * distance)
		position.y = lerpf(floor_height, face, smoothstep(0.42, 1, approach))
		var facing := lens - position
		rotation.y = atan2(-facing.x, -facing.z)
		_body.head.rotation.x = asin(direction.y)


func breach(progress: float) -> void:
	_progress = progress
	visible = progress < 0.37 or progress > 0.59
	if progress < 0.37:
		position = Vector3(0.05, -0.084, lerpf(-3.84, -1.35, progress / 0.37))
		rotation.y = PI * smoothstep(0.05, 0.31, progress)
	else:
		position = Vector3(0.36, -0.12, lerpf(54.6, 62.77, (progress - 0.59) / 0.41))
		rotation.y = PI


func pose(t: float) -> void:
	var sway := sin(t * 2.2)
	match _kind:
		"glass":
			_body.head.rotation.z = -0.57 + 0.087 * sway
		"still":
			_body.head.rotation.z = 0.42
		"echo":
			_throat.scale.y = 0.9 + 0.54 * sin(t * 9.4)
			_body.head.rotation.x = 0.36 - 0.19 * cos(t * 3.2)
			_body.arms[0].rotation.z = -0.46 + 0.34 * sway
			_body.arms[1].rotation.z = 0.62 - 0.47 * sway
			_body.legs[0].rotation.x = sin(_progress * 39.0) * 0.29
			_body.legs[1].rotation.x = -_body.legs[0].rotation.x
		"crown":
			_body.rotation.z = 0.17 * sin(t * 1.12)
			_body.rotation.x = -0.49 - 0.36 * _progress
			_body.head.rotation.x = 0.14 + 0.35 * _progress
			_body.arms[0].rotation.z = -0.31 + 0.23 * sway
			_body.arms[1].rotation.z = 0.37 + 0.23 * sway
			_body.arms[0].rotation.x = 0.67
			_body.arms[1].rotation.x = 0.89
			_body.legs[0].rotation.x = 0.82
			_body.legs[1].rotation.x = -0.31
		"scribe":
			_body.head.rotation.z = 0.07 * sway + 0.45 * smoothstep(0.42, 0.61, _progress)
			_body.arms[1].rotation.x = 0.92 + 0.18 * sway
			_body.arms[1].rotation.z = 0.21 * cos(t * 2.3)
		_:
			_body.head.rotation.z = 0.21 * sway
			for i in 2:
				var step := sin(_progress * 39.0 + i * PI) * 0.51
				_body.legs[i].rotation.x = step
				_body.arms[i].rotation.x = -step * 0.73
