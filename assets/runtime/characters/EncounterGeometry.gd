extends RefCounted

const Rig := preload("res://assets/runtime/characters/CreatureRig.gd")
const SKIN := preload("res://assets/runtime/characters/CreatureSkin.gdshader")
const ECHO := preload("res://assets/runtime/characters/Echo.gdshader")

const CRAWLER_HIDE := Color(0.13, 0.155, 0.134, 0.0)
const RIDGE := Color(0.31, 0.32, 0.245, 0.0)
const BONE := Color(0.55, 0.53, 0.43, 0.018)
const BLACK := Color(0.027, 0.034, 0.032, 0.0)

static var _cache: Dictionary[String, ArrayMesh] = {}
static var _skin: ShaderMaterial


static func skin() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = SKIN
	return _skin


static func echo() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ECHO
	return material


static func part(shape: String) -> ArrayMesh:
	if _cache.has(shape):
		return _cache[shape]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match shape:
		"crawler_body":
			_crawler_body(surface)
		"crawler_leg":
			_crawler_leg(surface)
		"crawler_head":
			_crawler_head(surface)
		"hanger_body":
			_hanger_body(surface)
		"hanger_arm":
			_hanger_arm(surface)
		"echo_body":
			_echo_body(surface)
		"wire_body":
			_wire_body(surface)
		"wire_head":
			_wire_head(surface)
		"wire_arm":
			_wire_arm(surface)
	surface.index()
	var result := surface.commit()
	_cache[shape] = result
	return result


static func _crawler_body(surface: SurfaceTool) -> void:
	Rig.append_loft(surface, [
		Vector3(0.0, 0.32, 0.68), Vector3(-0.04, 0.44, 0.44), Vector3(0.05, 0.41, 0.12),
		Vector3(0.015, 0.46, -0.20), Vector3(-0.015, 0.41, -0.46), Vector3(0.0, 0.38, -0.67)],
		[Vector2(0.025, 0.03), Vector2(0.24, 0.19), Vector2(0.31, 0.17),
			Vector2(0.24, 0.17), Vector2(0.17, 0.125), Vector2(0.043, 0.05)], CRAWLER_HIDE, 2.42)
	for plates in range(6):
		var z := 0.49 - plates * 0.164
		var spread := 0.217 - absf(plates - 2.2) * 0.021
		Rig.append_loft(surface, [
			Vector3(-spread, 0.437, z + 0.06), Vector3(-spread * 0.63, 0.546, z + 0.015),
			Vector3(0.025, 0.607 + sin(plates * 1.3) * 0.019, z), Vector3(spread * 0.74, 0.537, z - 0.032),
			Vector3(spread, 0.434, z - 0.065)],
			[Vector2(0.014, 0.015), Vector2(0.052, 0.032), Vector2(0.074, 0.039),
				Vector2(0.055, 0.028), Vector2(0.008, 0.007)], RIDGE.darkened(plates * 0.023), plates * 0.86)


static func _crawler_leg(surface: SurfaceTool) -> void:
	Rig.append_loft(surface, [
		Vector3(-0.036, 0.005, 0), Vector3(0.129, 0.095, 0.025), Vector3(0.321, 0.135, 0.049),
		Vector3(0.411, 0.053, 0.020), Vector3(0.471, -0.131, -0.062),
		Vector3(0.569, -0.336, -0.155), Vector3(0.590, -0.367, -0.222)],
		[Vector2(0.057, 0.059), Vector2(0.080, 0.075), Vector2(0.051, 0.058), Vector2(0.044, 0.044),
			Vector2(0.028, 0.031), Vector2(0.018, 0.019), Vector2(0.003, 0.003)], CRAWLER_HIDE, 1.3)
	Rig.append_loft(surface, [
		Vector3(0.31, 0.10, 0.073), Vector3(0.42, 0.035, 0.049), Vector3(0.549, -0.254, -0.095)],
		[Vector2(0.012, 0.008), Vector2(0.025, 0.013), Vector2(0.006, 0.006)], BONE.darkened(0.38), 2.2)


static func _crawler_head(surface: SurfaceTool) -> void:
	Rig.append_loft(surface, [
		Vector3(0, 0.025, 0.16), Vector3(0.021, 0.045, 0.02),
		Vector3(-0.012, 0.02, -0.12), Vector3(0.008, -0.025, -0.22)],
		[Vector2(0.072, 0.06), Vector2(0.15, 0.115), Vector2(0.111, 0.08), Vector2(0.028, 0.025)], BONE.darkened(0.26), 5.2)
	for side: int in [-1, 1]:
		Rig.append_loft(surface, [
			Vector3(side * 0.068, 0.052, -0.09), Vector3(side * 0.118, 0.025, -0.17),
			Vector3(side * 0.088, -0.085, -0.21), Vector3(side * 0.046, -0.075, -0.263)],
			[Vector2(0.033, 0.039), Vector2(0.042, 0.032), Vector2(0.035, 0.023), Vector2(0.003, 0.003)], CRAWLER_HIDE, 4.2)
		Rig.append_loft(surface, [
			Vector3(side * 0.046, 0.052, -0.177), Vector3(side * 0.082, 0.054, -0.177),
			Vector3(side * 0.107, 0.046, -0.151)],
			[Vector2(0.003, 0.007), Vector2(0.017, 0.013), Vector2(0.003, 0.003)], Color(0.48, 0.32, 0.13, 0.24), side)


static func _hanger_body(surface: SurfaceTool) -> void:
	var hide := Color(0.136, 0.135, 0.157, 0.0)
	for side: int in [-1, 1]:
		Rig.append_loft(surface, [
			Vector3(side * 0.09, 0.12, -0.024), Vector3(side * 0.23, -0.19, 0.115),
			Vector3(side * 0.17, -0.46, 0.097), Vector3(side * 0.085, -0.85, 0.012)],
			[Vector2(0.019, 0.022), Vector2(0.056, 0.056), Vector2(0.079, 0.061), Vector2(0.066, 0.074)], hide, side * 0.9)
		Rig.append_loft(surface, [
			Vector3(side * 0.09, 0.09, -0.037), Vector3(side * 0.13, 0.10, 0.063), Vector3(side * 0.18, 0.055, 0.146)],
			[Vector2(0.032, 0.041), Vector2(0.023, 0.029), Vector2(0.001, 0.003)], BONE.darkened(0.54), side)
	Rig.append_loft(surface, [
		Vector3(0, -0.75, 0.014), Vector3(0.011, -0.95, 0.043), Vector3(0.01, -1.126, 0.062),
		Vector3(0.027, -1.338, 0.095), Vector3(-0.018, -1.55, -0.036), Vector3(0.01, -1.63, -0.105)],
		[Vector2(0.105, 0.087), Vector2(0.125, 0.086), Vector2(0.073, 0.067),
			Vector2(0.198, 0.104), Vector2(0.11, 0.073), Vector2(0.047, 0.045)], hide, 7.3)
	Rig.append_loft(surface, [
		Vector3(0.012, -1.54, -0.057), Vector3(0.013, -1.686, -0.105), Vector3(0.032, -1.801, -0.126),
		Vector3(0.023, -1.93, -0.103), Vector3(0.01, -2.04, -0.079)],
		[Vector2(0.052, 0.043), Vector2(0.076, 0.084), Vector2(0.116, 0.10), Vector2(0.101, 0.083), Vector2(0.011, 0.011)],
		BONE.darkened(0.34), 5.18)
	for side: int in [-1, 1]:
		Rig.append_loft(surface, [
			Vector3(side * 0.028, -1.858, -0.210), Vector3(side * 0.059, -1.845, -0.219), Vector3(side * 0.096, -1.825, -0.181)],
			[Vector2(0.006, 0.007), Vector2(0.024, 0.014), Vector2(0.003, 0.005)], BLACK, side + 8.21)
	for strip in range(5):
		var x := (strip - 2) * 0.039
		Rig.append_loft(surface, [
			Vector3(x, -1.93, -0.071), Vector3(x * 1.18, -2.055, -0.052),
			Vector3(x * 0.66, -2.24 - strip * 0.031, -0.02)],
			[Vector2(0.039, 0.026), Vector2(0.026, 0.022), Vector2(0.001, 0.003)], BLACK.lightened(0.038), strip * 1.8)


static func _hanger_arm(surface: SurfaceTool) -> void:
	Rig.append_loft(surface, [
		Vector3(-0.02, 0.015, 0.0), Vector3(0.17, -0.145, 0.006), Vector3(0.30, -0.33, -0.04),
		Vector3(0.398, -0.528, 0.008), Vector3(0.505, -0.78, -0.02)],
		[Vector2(0.053, 0.066), Vector2(0.078, 0.058), Vector2(0.037, 0.039),
			Vector2(0.029, 0.036), Vector2(0.044, 0.030)], Color(0.136, 0.135, 0.157, 0.0), 4.13)
	for finger in range(4):
		var start := Vector3(0.475 + finger * 0.02, -0.765 - finger * 0.012, -0.041)
		Rig.append_loft(surface, [start, start + Vector3(0.028, -0.078, -0.039), start + Vector3(0.005, -0.159, -0.071)],
			[Vector2(0.015, 0.012), Vector2(0.009, 0.011), Vector2(0.002, 0.001)], BONE.darkened(0.31), finger + 4.1)


static func _echo_body(surface: SurfaceTool) -> void:
	var cloth := Color(0.34, 0.52, 0.53, 0.80)
	Rig.append_loft(surface, [
		Vector3(0, 0.37, 0.016), Vector3(0.04, 0.69, 0.012),
		Vector3(0.025, 1.10, 0.04), Vector3(0, 1.56, 0.043), Vector3(-0.014, 1.86, 0.029), Vector3(0.04, 2.01, -0.016)],
		[Vector2(0.268, 0.19), Vector2(0.34, 0.16), Vector2(0.21, 0.14), Vector2(0.16, 0.10),
			Vector2(0.34, 0.125), Vector2(0.079, 0.059)], cloth, 9.81)
	Rig.append_loft(surface, [
		Vector3(0.015, 1.87, -0.009), Vector3(0.027, 2.02, -0.042), Vector3(-0.02, 2.19, -0.059),
		Vector3(-0.025, 2.45, -0.049)],
		[Vector2(0.068, 0.051), Vector2(0.138, 0.115), Vector2(0.101, 0.09), Vector2(0.009, 0.009)],
		Color(0.62, 0.69, 0.66, 0.96), 2.65)
	for strip in range(7):
		var x := (strip - 3) * 0.103
		Rig.append_loft(surface, [
			Vector3(x, 0.81, 0.03), Vector3(x * 1.16, 0.43, -0.041 + sin(strip) * 0.12),
			Vector3(x * 1.35, 0.04 + (strip % 3) * 0.089, 0.04 - strip * 0.013)],
			[Vector2(0.074, 0.096), Vector2(0.051, 0.059), Vector2(0.005, 0.008)], cloth, strip * 1.07)


static func _wire_body(surface: SurfaceTool) -> void:
	var hide := Color(0.16, 0.125, 0.097, 0.0)
	for side: int in [-1, 1]:
		Rig.append_loft(surface, [
			Vector3(side * 0.14, 0.03, -0.057), Vector3(side * 0.20, 0.35, -0.023),
			Vector3(side * 0.13, 0.67, -0.087), Vector3(side * 0.066, 1.22, 0.114)],
			[Vector2(0.047, 0.059), Vector2(0.033, 0.039), Vector2(0.082, 0.059), Vector2(0.071, 0.059)], hide, side + 3.57)
	Rig.append_loft(surface, [
		Vector3(0, 0.98, 0.074), Vector3(0.025, 1.32, 0.109), Vector3(0.003, 1.53, 0.185),
		Vector3(-0.031, 1.83, 0.093), Vector3(-0.031, 2.11, -0.064), Vector3(-0.063, 2.29, -0.197)],
		[Vector2(0.11, 0.066), Vector2(0.136, 0.094), Vector2(0.100, 0.11), Vector2(0.222, 0.142),
			Vector2(0.136, 0.099), Vector2(0.044, 0.049)], hide, 3.21)
	for strip in range(6):
		var x := (strip - 2.5) * 0.072
		Rig.append_loft(surface, [
			Vector3(x, 1.899, -0.035), Vector3(x * 1.15, 1.59, 0.042),
			Vector3(x * 1.21, 1.07 - (strip % 2) * 0.16, -0.068)],
			[Vector2(0.057, 0.033), Vector2(0.045, 0.030), Vector2(0.001, 0.002)],
			Color(0.29, 0.24, 0.16, 0.0).darkened(strip * 0.027), strip * 2.02)


static func _wire_head(surface: SurfaceTool) -> void:
	Rig.append_loft(surface, [
		Vector3(0.01, -0.172, -0.103), Vector3(-0.045, -0.059, -0.054),
		Vector3(-0.01, 0.08, 0.021), Vector3(0.038, 0.214, 0.071)],
		[Vector2(0.013, 0.011), Vector2(0.097, 0.05), Vector2(0.084, 0.088), Vector2(0.012, 0.018)], BLACK.lightened(0.04), 7.77)
	for side: int in [-1, 1]:
		Rig.append_loft(surface, [
			Vector3(side * 0.022, -0.122, -0.106), Vector3(side * 0.095, -0.039, -0.078),
			Vector3(side * 0.072, 0.113, -0.04), Vector3(side * 0.115, 0.29 + side * 0.025, 0.068)],
			[Vector2(0.009, 0.011), Vector2(0.034, 0.021), Vector2(0.027, 0.027), Vector2(0.003, 0.004)],
			Color(0.49, 0.39, 0.224, 0.023), 1.11 + side)


static func _wire_arm(surface: SurfaceTool) -> void:
	var tendon := Color(0.21, 0.159, 0.112, 0.0)
	Rig.append_loft(surface, [
		Vector3(-0.051, 0.032, 0), Vector3(0.17, -0.28, -0.011), Vector3(0.208, -0.4, -0.102),
		Vector3(0.24, -0.49, -0.311), Vector3(0.28, -0.49, -0.546), Vector3(0.28, -0.50, -0.645)],
		[Vector2(0.071, 0.078), Vector2(0.064, 0.052), Vector2(0.041, 0.038),
			Vector2(0.035, 0.04), Vector2(0.027, 0.031), Vector2(0.033, 0.017)], tendon, 1.19)
	for finger in range(4):
		var start := Vector3(0.251 + finger * 0.019, -0.503, -0.64)
		Rig.append_loft(surface, [start, start + Vector3(0.006, -0.02, -0.073), start + Vector3(0.0, -0.074, -0.104)],
			[Vector2(0.009, 0.009), Vector2(0.007, 0.006), Vector2(0.0015, 0.002)], BONE.darkened(0.60), finger + 2.2)
