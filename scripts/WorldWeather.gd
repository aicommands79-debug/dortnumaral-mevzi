extends RefCounted

const GLASS := preload("res://shaders/WorldGlass.gdshader")
const RAIN := preload("res://shaders/WorldRain.gdshader")
const FOLIAGE := preload("res://shaders/WorldFoliage.gdshader")

var leaves := ShaderMaterial.new()
var _glass: Array[ShaderMaterial] = []
var _sheets: MultiMeshInstance3D
var _env: Environment
var _moon: DirectionalLight3D
var _road: ShaderMaterial
var _wind := 0.0
var _wind_transition: Tween


static func weather_for_night(number: int) -> String:
	if number <= 3:
		return ["damp", "rain", "mist"][clampi(number - 1, 0, 2)]
	var rng := RandomNumberGenerator.new()
	rng.seed = number ^ 0x4d495354
	return ["damp", "rain", "mist"][rng.randi_range(0, 2)]


func install(yard: Node3D, env: Environment, moon: DirectionalLight3D, road: ShaderMaterial) -> void:
	_env = env
	_moon = moon
	_road = road
	leaves.shader = FOLIAGE
	_sheets = _build_rain()
	yard.add_child(_sheets)


func apply_night(number: int) -> void:
	var weather := weather_for_night(number)
	var raining := weather == "rain"
	var mist := weather == "mist"
	_sheets.visible = raining
	_wind = 1.1 if raining else (0.22 if mist else 0.64)
	if is_instance_valid(_wind_transition):
		_wind_transition.kill()
	leaves.set_shader_parameter("wind", _wind)
	_moon.light_energy = 0.16 if raining else (0.21 if mist else 0.26)
	_moon.light_color = Color("#9daece") if raining else Color("#a0c5d8")
	_env.fog_light_color = Color("#2c474b") if mist else Color("#213544" if raining else "#203643")
	_env.fog_density = 0.023 if mist else (0.016 if raining else 0.012)
	_env.volumetric_fog_density = 0.013 if mist else (0.009 if raining else 0.007)
	_env.volumetric_fog_albedo = Color("#6f8185") if mist else Color("#536c79")
	_env.ambient_light_color = Color("#8199ae") if raining else Color("#8ca9b0")
	_env.background_color = _env.fog_light_color.darkened(0.28)
	_road.set_shader_parameter("roughness", 0.26 if raining else (0.42 if mist else 0.58))
	for material in _glass:
		material.set_shader_parameter("rain", 1.0 if raining else 0.0)
		material.set_shader_parameter("condensation", 0.45 if mist else 0.26)


func still_forest(active: bool) -> void:
	if is_instance_valid(_wind_transition):
		_wind_transition.kill()
	_wind_transition = _sheets.create_tween()
	_wind_transition.tween_property(leaves, "shader_parameter/wind", 0.0 if active else _wind, 1.6)


func pane(size: Vector2) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GLASS
	material.set_shader_parameter("pane_size", size)
	material.set_shader_parameter("seed_offset", _glass.size() * 17.13)
	_glass.append(material)
	return material


func _build_rain() -> MultiMeshInstance3D:
	# One draw for the yard. The shader scrolls each streak in place on the GPU.
	var shape := QuadMesh.new()
	shape.size = Vector2(0.006, 0.16)
	var material := ShaderMaterial.new()
	material.shader = RAIN
	shape.material = material
	var rain := MultiMesh.new()
	rain.transform_format = MultiMesh.TRANSFORM_3D
	rain.use_custom_data = true
	rain.mesh = shape
	rain.instance_count = 3400
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5241494e
	for i in rain.instance_count:
		var x := rng.randf_range(-11.0, 14.9)
		var z := rng.randf_range(-16.5, 6.5)
		if absf(x) < 1.5 and absf(z) < 1.45:
			z -= 3.0
		var at := Vector3(x, rng.randf_range(0.0, 7.0), z)
		rain.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		rain.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 1.0))
	var node := MultiMeshInstance3D.new()
	node.name = "Sağanak"
	node.multimesh = rain
	node.custom_aabb = AABB(Vector3(-12, -0.25, -17), Vector3(28, 7.5, 24))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
