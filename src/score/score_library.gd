extends RefCounted

const TextScore = preload("res://src/score/text_score.gd")
const VERSION := 1

static func titles(folder: String) -> PackedStringArray:
	var result := PackedStringArray()
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".score"):
				continue
			var title := _read_title(folder.path_join(file))
			if not title.is_empty() and file == title.sha256_text() + ".score":
				result.append(title)
	result.sort()
	return result

# Both released formats put the title before the potentially large MIDI payload.
# Parse only complete header lines, falling back for reordered legacy files.
static func _read_title(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var data := ConfigFile.new()
	for i in 5:
		if file.eof_reached():
			break
		var line := file.get_line()
		if line.begins_with("title=") and line.ends_with('"'):
			if data.parse("[score]\n" + line) == OK:
				var title = data.get_value("score", "title", "")
				if title is String:
					return title
			break
	if data.load(path) == OK:
		var title = data.get_value("score", "title", "")
		if title is String:
			return title
	return ""

static func save(path: String, fields: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir()) != OK:
		return false
	var data := ConfigFile.new()
	data.set_value("score", "version", VERSION)
	for field in fields:
		data.set_value("score", field, fields[field])
	var temp := path + ".part"
	return data.save(temp) == OK and DirAccess.rename_absolute(temp, path) == OK

# Validate a complete snapshot before touching the live editor. Version zero
# is the unversioned 2.1.3 format. Untimed text may be an unfinished draft.
static func read(path: String, title: String, max_bytes: int, max_steps: int) -> Dictionary:
	var data := ConfigFile.new()
	if data.load(path) != OK or data.get_value("score", "version", 0) not in [0, VERSION]:
		return {}
	if data.get_value("score", "title", "") != title:
		return {}
	for field in ["text", "tempo", "space"]:
		if not data.has_section_key("score", field):
			return {}
	var text = data.get_value("score", "text")
	var tempo = data.get_value("score", "tempo")
	var space = data.get_value("score", "space")
	var times = data.get_value("score", "times", [])
	var raw = data.get_value("score", "midi", PackedByteArray())
	if not text is String or text.strip_edges().is_empty() or text.to_utf8_buffer().size() > max_bytes:
		return {}
	if typeof(tempo) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(tempo) or tempo < 30 or tempo > 300:
		return {}
	if not space is bool or not raw is PackedByteArray or raw.size() > max_bytes:
		return {}
	if not times is Array or times.size() > max_steps:
		return {}
	if raw.is_empty() and not times.is_empty():
		var previous := -1.0
		for time in times:
			if typeof(time) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(time) or time < 0 or time <= previous:
				return {}
			previous = time
		if TextScore.new().parse(text, false, max_steps).size() != times.size():
			return {}
	return {"text": text, "tempo": tempo, "space": space, "times": times, "midi": raw}

static func path_for(folder: String, title: String) -> String:
	return folder.path_join(title.sha256_text() + ".score")

# Keep small, frequently updated records separate from the original score/MIDI.
static func state(path: String) -> Dictionary:
	var data := ConfigFile.new()
	if not FileAccess.file_exists(path + ".state") or data.load(path + ".state") != OK:
		return {}
	var favorite = data.get_value("library", "favorite", false)
	var result := {"favorite": favorite is bool and favorite}
	var progress = data.get_value("library", "progress", {})
	if progress is Dictionary and valid_progress(progress):
		result.progress = progress
	return result

static func valid_progress(p: Dictionary) -> bool:
	for key in ["step", "total", "first", "last"]:
		if not p.get(key) is int:
			return false
	if not p.get("loop") is bool or typeof(p.get("speed")) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	return p.total > 0 and p.step >= 0 and p.step <= p.total and p.first >= 0 and p.first <= p.last \
		and p.last < p.total and p.speed >= 0.25 and p.speed <= 2.0

static func write_state(path: String, record: Dictionary) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data := ConfigFile.new()
	data.set_value("library", "favorite", record.get("favorite", false))
	if record.has("progress"):
		data.set_value("library", "progress", record.progress)
	var target := path + ".state"
	return data.save(target + ".part") == OK and DirAccess.rename_absolute(target + ".part", target) == OK

static func remove(path: String) -> bool:
	if DirAccess.remove_absolute(path) != OK:
		return false
	if FileAccess.file_exists(path + ".state"):
		DirAccess.remove_absolute(path + ".state")
	return true

static func rename_score(old: String, title: String) -> bool:
	var target := path_for(old.get_base_dir(), title)
	if title.is_empty() or FileAccess.file_exists(target):
		return false
	var data := ConfigFile.new()
	if data.load(old) != OK or not data.has_section_key("score", "text"):
		return false
	# Keep unknown fields and the original format. Remove the source last.
	data.set_value("score", "title", title)
	var temp := target + ".part"
	if data.save(temp) != OK or DirAccess.rename_absolute(temp, target) != OK:
		return false
	if FileAccess.file_exists(old + ".state") and DirAccess.copy_absolute(old + ".state", target + ".state") != OK:
		remove(target)
		return false
	if not remove(old):
		remove(target)
		return false
	return true
