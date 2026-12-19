extends SceneTree
## Run with --headless and check the engine log for SHADER ERROR as well as the exit status.
var count := 0
var failures := 0

func _initialize() -> void:
	for base in ["res://shaders", "res://scripts", "res://assets/runtime"]:
		_compile(base)
	print("SHADERS: ", count, " loaded, ", failures, " failures")
	quit(1 if failures else 0)

func _compile(folder: String) -> void:
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() == "gdshader":
			var shader := load(folder.path_join(name)) as Shader
			if not shader:
				failures += 1
			else:
				shader.get_shader_uniform_list()
				count += 1
	for child in DirAccess.get_directories_at(folder):
		if not child.begins_with("."):
			_compile(folder.path_join(child))
