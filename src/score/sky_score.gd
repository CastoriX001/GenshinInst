extends RefCounted

# Ascending diatonic notes from the bottom row to the top row.
const SCALE := "ZXCVBNMASDFGHJQWERTYU"
var error := ""
var times := []


func convert(source: String) -> String:
	var document := JSON.new()
	if document.parse(source) != OK:
		error = tr("JSON 第 %d 行格式有误。") % document.get_error_line()
		return ""
	var song: Variant = document.data
	if song is Array:
		if song.size() != 1:
			error = "请一次导入一首 Sky 乐谱。"
			return ""
		song = song[0]
	if not song is Dictionary or not song.get("songNotes") is Array:
		error = "需要包含 songNotes 的 Sky Music JSON。"
		return ""
	if song.get("isEncrypted", false):
		error = "请导入未加密的 Sky 乐谱。"
		return ""
	var pattern := RegEx.new()
	pattern.compile("^[0-9]*Key([0-9]{1,2})$")
	var groups := {}
	for note in song.songNotes:
		if not note is Dictionary or not note.get("key") is String or typeof(note.get("time")) not in [TYPE_INT, TYPE_FLOAT]:
			error = "每个音符都需要 key 和数值型 time。"
			return ""
		var time := float(note.time)
		var key := pattern.search(note.key)
		if not is_finite(time) or time < 0 or key == null or key.get_string(1).to_int() >= SCALE.length():
			error = "仅支持非负时间和 Key0 至 Key20 的音符。"
			return ""
		var letter := SCALE[key.get_string(1).to_int()]
		if not groups.has(time):
			groups[time] = ""
		if letter not in groups[time]:
			groups[time] += letter
	times = groups.keys()
	times.sort()
	var score := PackedStringArray()
	for time in times:
		var keys: String = groups[time]
		score.append(keys if keys.length() == 1 else "[" + keys + "]")
	if score.is_empty():
		error = "songNotes 中没有音符。"
	return " ".join(score)
