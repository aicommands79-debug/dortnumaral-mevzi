extends RefCounted

const CHAIR := preload("res://assets/runtime/booth/ChairCushioned.obj")
const FIRST_AID := preload("res://assets/runtime/booth/FirstAidKit_Hard.obj")
const FIELD_PACK := preload("res://assets/runtime/booth/Backpack.obj")
const COMPASS := preload("res://assets/runtime/booth/Compass_Open.obj")
const HANDSET := preload("res://assets/runtime/booth/Phone.obj")
const PORTABLE_RADIO := preload("res://assets/runtime/booth/Radio.obj")
const BIN := preload("res://assets/runtime/booth/Trashcan.obj")
const LAMP := preload("res://assets/runtime/booth/Lamp2.obj")

static func dress(booth: Node3D, desk: Node3D) -> void:
	var kit := _prop(booth, "İlk yardım çantası", FIRST_AID, Vector3(-0.903, 1.278, 0.18), Vector3(0.29, 0.18, 0.11),
		["#a8a598", "#7b302c", "#666b61", "#393d37"])
	kit.rotation.y = PI * 0.5
	var field_pack := _prop(booth, "Nöbetçi saha çantası", FIELD_PACK, Vector3(-0.76, 0.023, 0.77), Vector3(0.29, 0.39, 0.18),
		["#544837", "#515941", "#897d5f", "#434a36"])
	field_pack.rotation.y = -0.29
	var compass := _prop(desk, "Saha pusulası", COMPASS, Vector3(0.078, 0.834, -0.535), Vector3(0.094, 0.051, 0.082),
		["#927954", "#232624", "#726148", "#773d31", "#b2ae94"])
	compass.rotation.y = 0.4
	var handset := _prop(desk, "Saha telefonu ahizesi", HANDSET, Vector3(0.119, 0.833, -0.814), Vector3(0.066, 0.146, 0.035),
		["#474946", "#212624", "#383c36"])
	handset.rotation_degrees = Vector3(84, -29, 0)
	var standby := _prop(desk, "Yedek el telsizi", PORTABLE_RADIO, Vector3(0.612, 0.834, -0.91), Vector3(0.106, 0.21, 0.062),
		["#323934", "#202722", "#6e7564", "#823b31"])
	standby.rotation.y = PI * 0.25
	var bin := _prop(booth, "Yıpranmış metal kutu", BIN, Vector3(0.78, 0.02, 0.82), Vector3(0.135, 0.25, 0.14),
		["#515649", "#262924"])
	bin.rotation.y = 0.19
	_prop(desk, "Masa köşe lambası", LAMP, Vector3(-0.857, 0.834, -0.898), Vector3(0.092, 0.31, 0.092),
		["#55594d", "#43473b"])

static func chair(parent: Node3D) -> void:
	var seat := _prop(parent, "Ahşap ve deri sandalye", CHAIR, Vector3.ZERO, Vector3(0.39, 0.91, 0.40),
		["#392e24", "#514033", "#413c32"])
	seat.rotation.y = PI

static func _prop(parent: Node3D, label: String, source: Mesh, floor_at: Vector3, target_size: Vector3,
		palette: Array) -> Node3D:
	var stand := Node3D.new()
	stand.name = label
	stand.position = floor_at
	parent.add_child(stand)
	var prop := MeshInstance3D.new()
	prop.mesh = source
	var bounds := source.get_aabb()
	var fit := target_size / bounds.size
	prop.scale = fit
	prop.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * fit
	for surface in source.get_surface_count():
		if surface < palette.size():
			var material := StandardMaterial3D.new()
			material.albedo_color = Color(palette[surface])
			material.roughness = 0.78
			prop.set_surface_override_material(surface, material)
	stand.add_child(prop)
	return stand

static func curtain_mesh(width: float, height: float, side: int) -> ArrayMesh:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 9
	var columns := 48
	for row in rows:
		for column in columns:
			var base := Vector2(float(column) / columns, float(row) / rows)
			var du := Vector2(1.0 / columns, 0.0)
			var dv := Vector2(0.0, 1.0 / rows)
			for uv: Vector2 in [base, base + du, base + dv, base + du, base + du + dv, base + dv]:
				var t := uv.x
				var v := uv.y
				var wave := sin(t * TAU * 8.0 + sin(t * TAU * 1.4) * 0.25)
				var swag := -sin(t * PI) * (0.007 + v * 0.013)
				var z := (0.015 + 0.016 * v) * wave + v * v * 0.010 * sin(t * TAU * 2.0)
				cloth.set_uv(Vector2(t * 1.5, v * 1.7))
				cloth.add_vertex(Vector3(side * t * width, (0.5 - v) * height + swag, z))
	cloth.index()
	cloth.generate_normals()
	cloth.generate_tangents()
	return cloth.commit()

static func rounded_case(size: Vector3, corner: float, bevel: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var half := size * 0.5
	for level in 4:
		var inset := bevel if level == 0 or level == 3 else 0.0
		var h := Vector2(half.x - inset, half.y - inset)
		var radius := corner - inset * 0.6
		var depth: float = [-half.z, -half.z + bevel, half.z - bevel, half.z][level]
		var ring := PackedVector3Array()
		for arc in 4:
			var mid := PI * 0.25 + arc * PI * 0.5
			var center := Vector2(signf(cos(mid)) * (h.x - radius), signf(sin(mid)) * (h.y - radius))
			for index in 5:
				var beta := arc * PI * 0.5 + index * PI * 0.125
				var point := center + Vector2(cos(beta), sin(beta)) * radius
				ring.append(Vector3(point.x, point.y, depth))
		rings.append(ring)
	for depth in 3:
		var rear := rings[depth]
		var front := rings[depth + 1]
		for index in rear.size():
			var next := (index + 1) % rear.size()
			_triangle(tool, rear[index], front[index], rear[next])
			_triangle(tool, rear[next], front[index], front[next])
	for level in [0, 3]:
		var ring := rings[level]
		var center := Vector3(0, 0, ring[0].z)
		for index in ring.size():
			var next := (index + 1) % ring.size()
			if level == 0:
				_triangle(tool, center, ring[index], ring[next])
			else:
				_triangle(tool, center, ring[next], ring[index])
	tool.generate_normals()
	return tool.commit()

static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)
