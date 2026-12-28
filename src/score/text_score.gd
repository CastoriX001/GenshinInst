extends RefCounted

const Instruments := preload("res://src/performance/instruments.gd")
const KEYS := preload("res://src/app/preferences.gd").DEFAULT_KEYS
const PAIRS := {"(": ")", "[": "]", "{": "}", "【": "】", "〖": "〗"}
const ROWS := ["ZXCVBNM", "ASDFGHJ", "QWERTYU"]
const OCTAVE_MARKS := ["'", "’", "′", "̇", "̣"]
const LIMITS := {"bpm": [30, 300], "transpose": [-24, 24], "grid": [1, 16], "volume": [1, 100], "gate": [10, 200]}
var error_line := -1
var error_column := 0
var error_length := 1
var error := ""
# Each step references its immutable section, including rests and chords.
var sections: Array[Dictionary] = []
var _section := {}

# The visual editor needs offsets in the original, unnormalised string. Keep
# them opt-in so the playback/import path never builds a second representation.
var spans: Array[Vector2i] = []
var holds := {}
var markers := {}
var _editing := false
var _line_start := 0
var _tag_span := Vector2i.ZERO

func tail_section() -> Dictionary:
	return _section.duplicate()


func _mark(key: String, value: int) -> bool:
	if _editing:
		# All previous steps have been flushed before reading a directive.
		var index := sections.size()
		if not markers.has(index):
			markers[index] = []
		markers[index].append({"key": key, "value": value, "span": _tag_span})
	return true


func _directive(line: String, inline := false) -> bool:
	var fields := line.to_lower().replace("=", " ").replace("\t", " ").split(" ", false)
	if fields.size() == 1 and fields[0] == "@concert" and not inline:
		_section = _section.duplicate()
		_section["concert"] = true
		return _mark("concert", 1)
	if fields.size() == 1 and fields[0] == "@reset":
		_section = {}
		return _mark("reset", 0)
	if fields.size() == 1 and fields[0] == "@4":
		fields = PackedStringArray(["@grid", "4"])
	if not inline and fields.size() > 1:
		error_column = line.to_lower().rfind(fields[-1])
		error_length = fields[-1].length()
	if fields[0] == "@key":
		if fields.size() != 2 or fields[1] not in ["+1", "-1", "+12", "-12", "0"]:
			error = "变调键可用 +1、-1、+12、-12 或 0。"
			return false
		var delta := fields[1].to_int()
		_section = _section.duplicate()
		_section["pitch_button"] = delta
		_section["transpose"] = 0 if delta == 0 else clampi(int(_section.get("transpose", 0)) + delta, -24, 24)
		return _mark("key", delta)
	var key := fields[0].substr(1)
	if not LIMITS.has(key):
		if not inline:
			error_column = 0
			error_length = fields[0].length()
		error = tr("未知标记 %s。") % fields[0]
		return false
	var bounds: Array = LIMITS[key]
	if fields.size() != 2 or not fields[1].is_valid_int() or fields[1].length() > 4 or fields[1].to_int() < bounds[0] or fields[1].to_int() > bounds[1]:
		error = tr("%s 需要 %d 至 %d 的整数。") % [fields[0], bounds[0], bounds[1]]
		return false
	_section = _section.duplicate()
	if key == "transpose":
		_section.erase("pitch_button")
	_section[key] = fields[1].to_int()
	return _mark(key, _section[key])


# Signed numbers are transposition. Unsigned digits remain numbered chords.
func _short_tag(token: String) -> String:
	if token.is_empty():
		return ""
	if token.begins_with("^"):
		return "@key " + token.substr(1)
	if token == "!":
		return "@reset"
	if token[0] in "+-" and token.is_valid_int():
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


func parse(source: String, space_pause: bool, max_steps := 0, editing := false) -> Array:
	error = ""
	error_line = -1
	sections.clear()
	_editing = editing
	spans.clear()
	holds.clear()
	markers.clear()
	_section = {}
	var steps := []
	var line_number := 0
	var offset := 0
	for raw in source.split("\n"):
		line_number += 1
		var stripped := raw.strip_edges()
		var line := _normalize(stripped)
		if _editing:
			_line_start = offset + raw.find(stripped)
			_tag_span = Vector2i(_line_start, _line_start + stripped.length())
			offset += raw.length() + 1
		if line.is_empty() or line.begins_with("#") or line.begins_with("//"):
			continue
		error_column = 0
		error_length = line.length()
		var valid := _directive(line) if line.begins_with("@") else _line(line, space_pause, steps, max_steps)
		if not valid:
			error_line = line_number - 1
			error_column += raw.find(raw.strip_edges())
			error = tr("第 %d 行，第 %d 列 · %s") % [line_number, error_column + 1, tr(error)]
			return []
		_record_steps(steps)
	if not _editing and not steps.any(func(step): return not step.is_empty()):
		error = "乐谱中至少需要一个音。"
		return []
	return steps


func _line(line: String, space_pause: bool, steps: Array, max_steps: int) -> bool:
	var chord := []
	var chord_start := 0
	var closing := ""
	var gap := false
	var can_pause := false
	var plain_digit_end := -1
	var pos := 0
	while pos < line.length():
		error_column = pos
		error_length = 1
		if line[pos] in "~～〜":
			if not closing.is_empty() or steps.is_empty() or steps.back().is_empty():
				error = "请在音符或和弦后使用延音符。"
				return false
			_record_steps(steps)
			if not sections[-1].has("hold"):
				sections[-1] = sections[-1].duplicate()
			sections[-1]["hold"] = int(sections[-1].get("hold", 0)) + 1
			if _editing:
				var index := steps.size() - 1
				if not holds.has(index):
					holds[index] = []
				holds[index].append(_line_start + pos)
			pos += 1
			gap = false
			continue
		if max_steps > 0 and steps.size() >= max_steps:
			error = "谱面过长，请分段练习。"
			return false
		var start := _line_start + pos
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
				error_length = end - pos + 2
				if _editing:
					_tag_span = Vector2i(start, _line_start + end + 1)
				if not _directive(tag, true):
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
		# Keep legacy 1-2 as a rest. A separated sign or a sign after a
		# prefixed note starts a new octave token, including inside chords.
		var octave := 1
		if c in "+-" and pos < line.length() and line[pos] in "1234567":
			if c == "+" or not closing.is_empty() or plain_digit_end != pos - 1:
				octave = 2 if c == "+" else 0
				c = line[pos]
				pos += 1
				error_length = 2
		if c in "-0—–":
			if not closing.is_empty():
				error = "休止符请写在和弦外。"
				return false
			steps.append([])
			if _editing:
				spans.append(Vector2i(start, _line_start + pos))
			gap = false
			can_pause = false
			continue
		if gap:
			if max_steps > 0 and steps.size() + 1 >= max_steps:
				error = "谱面过长，请分段练习。"
				return false
			steps.append([])
			if _editing:
				# An implicit rest belongs just before the next token, after
				# any inline markers in the intervening whitespace.
				spans.append(Vector2i(start, start))
			gap = false
		if PAIRS.has(c) and closing.is_empty():
			closing = PAIRS[c]
			chord_start = start
			continue
		if c == closing and chord.size() >= 1:
			steps.append(chord)
			if _editing:
				spans.append(Vector2i(chord_start, _line_start + pos))
			chord = []
			closing = ""
			can_pause = true
			continue
		if c in "1234567":
			var row := octave
			if octave == 1:
				plain_digit_end = pos
			if octave == 1 and pos < line.length() and line[pos] in OCTAVE_MARKS:
				row = 0 if line[pos] == "̣" else 2
				pos += 1
			c = ROWS[row][int(c) - 1]
		var pad := KEYS.find(c)
		if pad >= 0 and pos < line.length() and line[pos] in ["#", "♯", "♭"]:
			var flat := line[pos] == "♭"
			c += line[pos]
			pos += 1
			error_length += 1
			pad = Instruments.sharp_for(pad - int(flat)) if not flat or pad % 7 > 0 else -1
		if pad < 0:
			error = tr("无法识别「%s」，请检查符号或和弦括号。") % c
			return false
		if closing.is_empty():
			steps.append([pad])
			if _editing:
				spans.append(Vector2i(start, _line_start + pos))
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
