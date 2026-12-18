extends RefCounted

const ROOT := "res://assets/runtime/materials/"
const STONE := "concrete_wall_004"
const ENAMEL := "painted_concrete"
const BOARDS := "brown_planks_03"
const TABLE := "wood_table_worn"
const STEEL := "rusty_metal_05"
const CLOTH := "hessian_230"

static func surface(source: String, tint: String, texels: float, relief: float, metal := 0.0, world_uv := true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var base := ROOT + source
	mat.resource_name = source
	mat.albedo_color = Color(tint)
	mat.albedo_texture = load(base + "_albedo.jpg") as Texture2D
	mat.normal_enabled = true
	mat.normal_scale = relief
	mat.normal_texture = load(base + "_normal.jpg") as Texture2D
	mat.roughness_texture = load(base + "_roughness.jpg") as Texture2D
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.roughness = 0.91
	mat.metallic = metal
	mat.uv1_triplanar = world_uv
	mat.uv1_world_triplanar = world_uv
	mat.uv1_triplanar_sharpness = 6.0
	mat.uv1_scale = Vector3.ONE * texels
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat
