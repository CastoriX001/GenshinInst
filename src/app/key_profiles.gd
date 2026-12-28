extends RefCounted

const Preferences = preload("res://src/app/preferences.gd")
var folder := "user://bindings"

static func snapshot(prefs: Preferences, title: String) -> Dictionary:
	return {"format":"GenshinInst.keys", "version":1, "title":title,
		"notes":Array(prefs.keys), "semitones":Array(prefs.sharp_keys),
		"instruments":Array(prefs.bank_keys), "direct":prefs.direct_enabled}

static func decode(text: String, prefs: Preferences) -> Dictionary:
	var json := JSON.new()
	if text.length() > 16384 or json.parse(text.trim_prefix("\ufeff")) != OK:
		return {}
	var data = json.data
	if not data is Dictionary or data.get("format") != "GenshinInst.keys" or data.get("version") != 1:
		return {}
	if not data.get("title") is String or not data.get("direct") is bool:
		return {}
	var title: String = data.title.strip_edges()
	if title.is_empty() or title.length() > 40 or "\n" in title or "\r" in title:
		return {}
	var sizes := {"notes":27, "semitones":15, "instruments":2}
	var result := {"format":"GenshinInst.keys", "version":1, "title":title, "direct":data.direct}
	for field in sizes:
		if not data.get(field) is Array or data[field].size() != sizes[field]:
			return {}
		var codes := []
		for value in data[field]:
			if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(value) or value < 0 or value > 0x7fffffff or value != int(value):
				return {}
			var code := int(value)
			if not prefs.valid_key(code) and not (field == "semitones" and code == 0):
				return {}
			if field == "semitones" and (code == KEY_SHIFT or (code != 0 and code in codes)):
				return {}
			if field == "instruments" and (code in [KEY_SHIFT, KEY_ALT, KEY_CTRL, KEY_META] or code in codes):
				return {}
			codes.append(code)
		result[field] = codes
	for i in range(21, 27):
		if result.notes.count(result.notes[i]) != 1:
			return {}
	return result

static func apply(data: Dictionary, prefs: Preferences) -> void:
	prefs.keys = PackedInt32Array(data.notes)
	prefs.sharp_keys = PackedInt32Array(data.semitones)
	prefs.bank_keys = PackedInt32Array(data.instruments)
	prefs.direct_enabled = data.direct

func path_for(title: String) -> String:
	return folder.path_join(title.sha256_text() + ".json")

func read(path: String, prefs: Preferences) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > 16384:
		return {}
	return decode(file.get_as_text(), prefs)

func entries(prefs: Preferences) -> Dictionary:
	var result := {}
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".json"):
				var path := folder.path_join(file)
				var data := read(path, prefs)
				if not data.is_empty() and path == path_for(data.title):
					result[data.title] = data
	return result

static func write(path: String, data: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return false
	var file := FileAccess.open(path + ".part", FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(data, "  "))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(path + ".part", path) == OK

func import_new(data: Dictionary) -> String:
	if data.is_empty():
		return ""
	var title: String = data.title
	var i := 1
	while FileAccess.file_exists(path_for(title)):
		i += 1
		title = data.title.left(28) + " (%d)" % i
	var copy := data.duplicate()
	copy.title = title
	return title if write(path_for(title), copy) else ""
