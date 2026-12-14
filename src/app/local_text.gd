extends RefCounted

# Optional, untracked text for locally licensed descriptions and a practice piece.
const PATH := "res://local_content.json"
static var content := _read()

static func _read() -> Dictionary:
	if FileAccess.file_exists(PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary:
			return parsed
		push_warning("Invalid local_content.json. Using the built-in demo.")
	return {}

static func description(id: String, locale: String, fallback: String) -> String:
	var entry = content.get(id)
	if entry is Dictionary and entry.get(locale) is String and not entry[locale].is_empty():
		return entry[locale]
	return fallback

static func example() -> String:
	return description("example", "score", "A-S- D-F- G--- [AD]--- | G-F- D-S- A--- ---- |")
