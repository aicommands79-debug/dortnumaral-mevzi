extends RefCounted

# Campaign and short story are independent. Version 1 only had night and trust.
const CAMPAIGN := "user://nobet.cfg"
const SHORT_STORY := "user://ikinci_bardak.cfg"
const VERSION := 2

static func read(path: String) -> Dictionary:
	for suffix: String in ["", ".bak", ".tmp"]:
		var config := ConfigFile.new()
		if config.load(path + suffix) != OK:
			continue
		if not config.has_section_key("watch", "night") or not config.has_section_key("watch", "trust"):
			continue
		var version: Variant = config.get_value("watch", "version", 1)
		var number: Variant = config.get_value("watch", "night", null)
		var trust: Variant = config.get_value("watch", "trust", null)
		if version is not int or version < 1 or version > VERSION:
			continue
		if number is not int or number < 1 or trust is not int:
			continue
		var data: Variant = config.get_value("watch", "evidence", {})
		return {"night": number, "trust": clampi(trust, 0, 100),
			"evidence": data if data is Dictionary else {}, "source": suffix}
	return {}

static func write(path: String, number: int, trust: int, evidence: Dictionary) -> Error:
	var file := ConfigFile.new()
	file.set_value("watch", "version", VERSION)
	file.set_value("watch", "night", number)
	file.set_value("watch", "trust", clampi(trust, 0, 100))
	file.set_value("watch", "evidence", evidence)
	return replace(file, path, read(path).get("source", "") == "")

static func replace(file: ConfigFile, path: String, rotate: bool) -> Error:
	var live := ProjectSettings.globalize_path(path)
	var backup := live + ".bak"
	var temp := live + ".tmp"
	var result := file.save(temp)
	if result != OK:
		return result
	var moved := rotate and FileAccess.file_exists(live)
	if moved:
		result = DirAccess.rename_absolute(live, backup)
		if result != OK:
			return result
	result = DirAccess.rename_absolute(temp, live)
	if result != OK and moved:
		DirAccess.rename_absolute(backup, live)
	return result
