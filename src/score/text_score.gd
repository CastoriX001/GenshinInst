extends RefCounted

const KEYS := preload("res://src/app/preferences.gd").DEFAULT_KEYS
const PAIRS := {"(": ")", "[": "]", "{": "}", "【": "】", "〖": "〗"}
const ROWS := ["ZXCVBNM", "ASDFGHJ", "QWERTYU"]
const OCTAVE_MARKS := ["'", "’", "′", "̇", "̣"]
const LIMITS := {"bpm": [30, 300], "transpose": [-24, 24], "grid": [1, 16], "volume": [1, 100], "gate": [10, 200]}
var error := ""
# Each step references its immutable section, including rests and chords.
var sections: Array[Dictionary] = []
var _section := {}

func _directive(line: String) -> bool:
	var fields := line.to_lower().replace("=", " ").replace("\t", " ").split(" ", false)
	if fields.size() == 1 and fields[0] == "@reset":
		_section = {}
		return true
	if fields.size() == 1 and fields[0] == "@4":
		fields = PackedStringArray(["@grid", "4"])
	var key := fields[0].substr(1)
	if not LIMITS.has(key):
		error = tr("未知标记 %s。") % fields[0]
		return false
	var bounds: Array = LIMITS[key]
	if fields.size() != 2 or not fields[1].is_valid_int() or fields[1].length() > 4 or fields[1].to_int() < bounds[0] or fields[1].to_int() > bounds[1]:
		error = tr("%s 需要 %d 至 %d 的整数。") % [fields[0], bounds[0], bounds[1]]
		return false
	_section = _section.duplicate()
	_section[key] = fields[1].to_int()
	return true


# Signed numbers are transposition. Unsigned digits remain numbered chords.
func _short_tag(token: String) -> String:
	if token.is_empty():
		return ""
	if token == "!":
		return "@reset"
	if token[0] in "+-":
		return "@transpose " + token
	if token[0] == "=":
		return "@bpm " + token.substr(1)
	if token.ends_with("BPM"):
		return "@bpm " + token.trim_suffix("BPM")
	if token[0] == "/":
		return "@grid " + token.substr(1)
	if token.ends_with("%"):
		return "@volume " + token.trim_suffix("%")
	if token[0] == "~":
		return "@gate " + token.substr(1)
	return ""


func _normalize(line: String) -> String:
	if line.is_empty():
		return ""
	var chars := line.to_utf32_buffer()
	for i in range(0, chars.size(), 4):
		var code := chars.decode_u32(i)
		if code >= 0xff01 and code <= 0xff5e:
			chars.encode_u32(i, code - 0xfee0)
	return chars.get_string_from_utf32().replace("−", "-").replace("﹣", "-").replace("﹢", "+").to_upper()


func _record_steps(steps: Array) -> void:
	while sections.size() < steps.size():
		sections.append(_section)


func parse(source: String, space_pause: bool, max_steps := 0) -> Array:
	error = ""
	sections.clear()
	_section = {}
	var steps := []
	var line_number := 0
	for raw in source.split("\n"):
		line_number += 1
		var line := _normalize(raw.strip_edges())
		if line.is_empty() or line.begins_with("#") or line.begins_with("//"):
			continue
		var valid := _directive(line) if line.begins_with("@") else _line(line, space_pause, steps, max_steps)
		if not valid:
			error = tr("第 %d 行 · %s") % [line_number, tr(error)]
			return []
		_record_steps(steps)
	if not steps.any(func(step): return not step.is_empty()):
		error = "乐谱中至少需要一个音。"
		return []
	return steps


func _line(line: String, space_pause: bool, steps: Array, max_steps: int) -> bool:
	var chord := []
	var closing := ""
	var gap := false
	var can_pause := false
	var pos := 0
	while pos < line.length():
		if max_steps > 0 and steps.size() >= max_steps:
			error = "谱面过长，请分段练习。"
			return false
		var c := line[pos]
		pos += 1
		if closing.is_empty() and PAIRS.has(c):
			var end := line.find(PAIRS[c], pos)
			if end == -1:
				error = tr("缺少右括号 %s。") % PAIRS[c]
				return false
			var tag := _short_tag(line.substr(pos, end - pos).strip_edges())
			if not tag.is_empty():
				_record_steps(steps)
				if not _directive(tag):
					return false
				pos = end + 1
				continue
		if c in " \t\r　 ":
			gap = space_pause and can_pause and closing.is_empty()
			continue
		if c in "/|,，、;":
			gap = false
			can_pause = false
			continue
		if c in "-0—–":
			if not closing.is_empty():
				error = "休止符请写在和弦外。"
				return false
			steps.append([])
			gap = false
			can_pause = false
			continue
		if gap:
			if max_steps > 0 and steps.size() + 1 >= max_steps:
				error = "谱面过长，请分段练习。"
				return false
			steps.append([])
			gap = false
		if PAIRS.has(c) and closing.is_empty():
			closing = PAIRS[c]
			continue
		if c == closing and chord.size() >= 1:
			steps.append(chord)
			chord = []
			closing = ""
			can_pause = true
			continue
		if c in "1234567":
			var row := 1
			if pos < line.length() and line[pos] in OCTAVE_MARKS:
				row = 0 if line[pos] == "̣" else 2
				pos += 1
			c = ROWS[row][int(c) - 1]
		var pad := KEYS.find(c)
		if pad < 0:
			error = tr("无法识别「%s」，请检查符号或和弦括号。") % c
			return false
		if closing.is_empty():
			steps.append([pad])
			can_pause = true
		elif pad in chord:
			error = tr("和弦中重复了 %s 键。") % c
			return false
		else:
			chord.append(pad)
	if not closing.is_empty():
		error = tr("缺少右括号 %s。") % closing
		return false
	return true
