extends Node3D

const SPARK_COUNT := 13
var _random := RandomNumberGenerator.new()

func burst(at: Vector3, color: Color, force: float) -> void:
	var batch := Node3D.new()
	batch.name = "IncidentDebris"
	add_child(batch)
	batch.global_position = at
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.6
	var sliver := BoxMesh.new()
	sliver.size = Vector3(0.008, 0.065, 0.008) * clampf(force, 0.6, 2.0)
	var tween := batch.create_tween().set_parallel(true)
	for index in SPARK_COUNT:
		var shard := MeshInstance3D.new()
		shard.mesh = sliver
		shard.material_override = material
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.add_child(shard)
		var direction := Vector3(_random.randf_range(-1.0, 1.0), _random.randf_range(-0.75, 0.20),
				_random.randf_range(-1.0, 1.0)).normalized()
		shard.quaternion = Quaternion(Vector3.UP, direction)
		var duration := _random.randf_range(0.22, 0.66)
		tween.tween_property(shard, "position", direction * _random.randf_range(0.19, 0.92) * force,
				duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(shard, "scale", Vector3(0.01, 0.01, 0.01), duration)
	tween.chain().tween_callback(batch.queue_free)

func clear() -> void:
	for child in get_children():
		child.queue_free()
