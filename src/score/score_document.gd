extends RefCounted

# A reversible view over the existing score text. The caller owns the undo
# stack and any import timestamps. Offsets always refer to the committed text.
const TextScore := preload("res://src/score/text_score.gd")
const Instruments := preload("res://src/performance/instruments.gd")
const MAX_SCORE_CHARS := 50000
const MAX_STEPS := 10000

var text := ""
var error := ""
var steps: Array = []
var sections: Array[Dictionary] = []
var bpm := 80
var grid := 1
var revision := 0
# Only valid relative to the immediately preceding revision.
var changed_from := 0
var _spaces := false
var _parser := TextScore.new()


func _fail(reason: String) -> bool:
	error = reason
	return false


func load_score(source: String, space_pause: bool, base_bpm: int, base_grid: int = 1) -> bool:
	if base_bpm < 30 or base_bpm > 300 or base_grid < 1 or base_grid > 16:
		return _fail("请检查速度和每拍格数。")
	if not _commit(source, space_pause):
		return false
	bpm = base_bpm
	grid = base_grid
	return true


# A valid parse alone is insufficient. Joining two tokens can change a
# neighbouring octave or swallow a space rest. Verify the expected notes too.
func _commit(source: String, spaces: bool, expected = null) -> bool:
	if source.length() > MAX_SCORE_CHARS:
		return _fail("谱面过长，请分段练习。")
	var parser := TextScore.new()
	var parsed := parser.parse(source, spaces, MAX_STEPS, true)
	if not parser.error.is_empty():
		return _fail(parser.error)
	if expected != null and parsed != expected:
		return _fail("请检查相邻音符和休止符。")
	error = ""
	_spaces = spaces
	text = source
	steps = parsed
	sections = parser.sections
	_parser = parser
	changed_from = 0
	revision += 1
	return true


func section_at(index: int) -> Dictionary:
	var result := {"bpm": bpm, "grid": grid, "transpose": 0, "volume": 100, "gate": 100, "hold": 0}
	if index >= 0 and index < steps.size():
		result.merge(sections[index], true)
	elif index == steps.size():
		result.merge(_parser.tail_section(), true)
	return result


func markers_count(index: int) -> int:
	return _parser.markers.get(index, []).size()


func markers_at(index: int, offset := 0, limit := -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var markers: Array = _parser.markers.get(index, [])
	offset = clampi(offset, 0, markers.size())
	var count := markers.size() - offset
	if limit >= 0:
		count = mini(count, limit)
	for i in range(offset, offset + count):
		var marker: Dictionary = markers[i]
		result.append({"key": marker.key, "value": marker.value})
	return result


func _token(notes: Array) -> String:
	if notes.is_empty():
		return "0"
	var value := ""
	for pad in notes:
		value += TextScore.KEYS[Instruments.natural(pad)] + ("#" if pad >= 21 else "")
	return "[" + value + "]" if notes.size() > 1 else value


# Make only ambiguous rests touching the operation explicit. In "A (=90)S"
# the implicit rest follows the marker. In "1-2" the dash becomes an octave
# sign if its left neighbour changes. Ordinary spaces/comments stay intact.
func _context(index: int, include_next := false) -> Dictionary:
	var source := text
	for i in range(mini(steps.size() - 1, index + int(include_next)), maxi(-1, index - 2), -1):
		if not steps[i].is_empty():
			continue
		var span := _parser.spans[i]
		if span.x == span.y or (text[span.x] in "-－−﹣" and span.y < text.length() and text[span.y] in "1234567１２３４５６７"):
			source = source.left(span.x) + "0" + source.substr(span.y)
	var parser := _parser
	if source != text:
		parser = TextScore.new()
		if parser.parse(source, _spaces, MAX_STEPS, true) != steps or not parser.error.is_empty():
			_fail("请检查相邻音符和休止符。")
			return {}
	var end := source.length()
	var span := parser.spans[index] if index < steps.size() else Vector2i(end, end)
	return {"text": source, "parser": parser, "span": span}


func _starts_slash_comment(line: String) -> bool:
	return line.length() >= 2 and line[0] in "/／" and line[1] in "/／"


func _tail_prefix(source: String) -> String:
	var line := source.substr(source.rfind("\n") + 1).strip_edges()
	if line.is_empty():
		return ""
	if line[0] in "@＠#＃" or _starts_slash_comment(line):
		return "\n"
	return "|" if _spaces else " "


func insert(index: int, pad: int) -> bool:
	return insert_notes(index, [] if pad == -1 else [pad])


# A separator isolates an appended key from the preceding token. Expanding
# the last pitched token into a chord also leaves all earlier offsets intact.
# Only use this path when no hold, comment, marker or whitespace follows it.
func _write_tail(index: int, chord: Array) -> bool:
	var append := index == steps.size()
	var token := _token(chord)
	var prefix := text if append else text.left(_parser.spans[index].x)
	if append and not text.is_empty():
		prefix += "|" if _spaces else " "
	if index >= MAX_STEPS or prefix.length() + token.length() > MAX_SCORE_CHARS:
		return _fail("谱面过长，请分段练习。")
	# Validate only the new token with the same parser used by playback.
	var reader := TextScore.new()
	var parsed := reader.parse(token, false, 1, true)
	if not reader.error.is_empty():
		return _fail(reader.error)
	if parsed != [chord]:
		return _fail("请检查相邻音符和休止符。")
	error = ""
	text = prefix + token
	var span := Vector2i(prefix.length(), text.length())
	if append:
		steps.append(parsed[0])
		sections.append(_parser.tail_section())
		_parser.spans.append(span)
	else:
		steps[index] = parsed[0]
		_parser.spans[index] = span
	changed_from = index
	revision += 1
	return true


func insert_notes(index: int, chord: Array) -> bool:
	if index < 0 or index > steps.size() or chord.any(func(pad): return pad < 0 or pad >= Instruments.PAD_COUNT):
		return _fail("请选择有效的插入位置和琴键。")
	if index == steps.size() and (text.is_empty() or (index > 0 and _parser.spans[-1].y == text.length())):
		return _write_tail(index, chord)
	var ctx := _context(index)
	if ctx.is_empty():
		return false
	var expected := steps.duplicate()
	expected.insert(index, chord)
	var source: String = ctx.text
	if index == steps.size():
		return _commit(source + _tail_prefix(source) + _token(chord), _spaces, expected)
	var at: int = ctx.span.x
	var inserted := _token(chord) + ("" if _spaces else " ")
	var prefix := source.left(at)
	var suffix := source.substr(at)
	if _commit(prefix + inserted + suffix, _spaces, expected):
		return true
	return _commit(prefix + "|" + _token(chord) + "|" + suffix, _spaces, expected)


func toggle(index: int, pad: int) -> bool:
	return toggle_notes(index, [pad])


# Apply the entire chord before deciding whether a held step became rests.
func toggle_notes(index: int, pads: Array) -> bool:
	if index < 0 or index >= steps.size() or pads.is_empty() or pads.any(func(pad): return pad < 0 or pad >= Instruments.PAD_COUNT):
		return _fail("请选择有效的音格和琴键。")
	var chord: Array = steps[index].duplicate()
	for pad in pads:
		if pad in chord:
			chord.erase(pad)
		else:
			chord.append(pad)
	if index == steps.size() - 1 and not chord.is_empty() and not steps[index].is_empty() and _parser.spans[index].y == text.length():
		return _write_tail(index, chord)
	var expected := steps.duplicate()
	expected[index] = chord
	if chord.is_empty():
		# Rests cannot carry a hold. Retain the length as explicit rests.
		var count := int(sections[index].get("hold", 0)) + 1
		if count + steps.size() - 1 > MAX_STEPS:
			return _fail("谱面过长，请分段练习。")
		var rests := []
		rests.resize(count)
		rests.fill([])
		expected = steps.slice(0, index) + rests + steps.slice(index + 1)
		return _replace(index, "0".repeat(count), expected, true)
	return _replace(index, _token(chord), expected, false)


func erase(index: int) -> bool:
	if index < 0 or index >= steps.size():
		return _fail("请选择有效的音格。")
	var expected := steps.duplicate()
	expected.remove_at(index)
	return _replace(index, "", expected, true)


func _commit_removal(source: String, expected: Array) -> bool:
	# Deletions keep line breaks. A note or a hold on another line can expose
	# two separators as a comment, silently hiding tags even if notes match.
	if "/" in source or "／" in source:
		var before := text.split("\n")
		var lines := source.split("\n")
		var guarded := false
		for i in lines.size():
			if lines[i] == before[i]:
				continue
			var line := lines[i].strip_edges(true, false)
			if _starts_slash_comment(line):
				lines[i] = lines[i].insert(lines[i].length() - line.length(), "|")
				guarded = true
		if guarded:
			source = "\n".join(lines)
	return _commit(source, _spaces, expected)


func _replace(index: int, token: String, expected: Array, drop_holds: bool) -> bool:
	# Changing a note into another note does not usually disturb neighbouring
	# pauses. Keep their exact spelling unless reparsing proves otherwise.
	if not drop_holds and not steps[index].is_empty():
		var span := _parser.spans[index]
		if _commit(text.left(span.x) + token + text.substr(span.y), _spaces, expected):
			return true
	var ctx := _context(index, true)
	if ctx.is_empty():
		return false
	var source: String = ctx.text
	var prefix := source.left(ctx.span.x)
	var pos: int = ctx.span.y
	var suffix := ""
	# Holds may be separated by whitespace, directives or even comment lines.
	if drop_holds:
		for offset in ctx.parser.holds.get(index, []):
			suffix += source.substr(pos, offset - pos)
			pos = offset + 1
	suffix += source.substr(pos)
	if _commit_removal(prefix + token + suffix, expected):
		return true
	var fenced := "|" if token.is_empty() else "|" + token + "|"
	return _commit_removal(prefix + fenced + suffix, expected)


func extend(index: int, delta: int) -> bool:
	if index < 0 or index >= steps.size() or delta not in [1, -1]:
		return _fail("请选择有效的音格和时值。")
	if delta == 1:
		if steps[index].is_empty():
			return insert(index, -1)
		var at := _parser.spans[index].y
		if _commit(text.insert(at, "~"), _spaces, steps):
			return true
		# "1-2" needs an explicit rest here, since "1~-2" lowers the 2.
		var ctx := _context(index, true)
		return not ctx.is_empty() and _commit(ctx.text.insert(ctx.span.y, "~"), _spaces, steps)
	if not _parser.holds.has(index):
		return _fail("音符已是最短时值。")
	var last: int = _parser.holds[index].back()
	if _commit_removal(text.erase(last, 1), steps):
		return true
	# A hold clears a pending implicit rest, as in "A ~S". Removing that
	# hold must not make the preceding whitespace audible.
	return _commit(text.left(last) + "|" + text.substr(last + 1), _spaces, steps)


func _short(key: String, value: int) -> String:
	match key:
		"key": return "(^0)" if value == 0 else "(^%+d)" % value
		"bpm": return "(=%d)" % value
		"transpose": return "(%+d)" % value
		"grid": return "(/%d)" % value
		"volume": return "(%d%%)" % value
		"gate": return "(~%d)" % value
		"reset": return "(!)"
	return ""


func set_marker(index: int, key: String, value: int) -> bool:
	if index < 0 or index > steps.size():
		return _fail("请选择有效的标记位置。")
	if TextScore.LIMITS.has(key):
		var bounds: Array = TextScore.LIMITS[key]
		if value < bounds[0] or value > bounds[1]:
			return _fail(tr("%s 需要 %d 至 %d 的整数。") % [key, bounds[0], bounds[1]])
	elif key == "key":
		if value not in [-12, -1, 0, 1, 12]:
			return _fail("变调键可用 +1、-1、+12、-12 或 0。")
	elif key not in ["reset", "concert"]:
		return _fail(tr("未知标记 %s。") % key)
	var tag := _short(key, value)
	var markers: Array = _parser.markers.get(index, [])
	# A relative pitch press is an action. Keep every press and never replace
	# an earlier absolute pitch across a relative press or a reset.
	for i in range(markers.size() - 1, -1, -1):
		var marker: Dictionary = markers[i]
		if marker.key == key and key != "key":
			if key in ["reset", "concert"] or marker.value == value:
				error = ""
				return true
			var span: Vector2i = marker.span
			if text[span.x] in "@＠":
				tag = "@" + key + " " + str(value)
			return _commit(text.left(span.x) + tag + text.substr(span.y), _spaces, steps)
		if marker.key == "reset" or (key == "transpose" and marker.key == "key") or key == "reset":
			break
	var ctx := _context(index)
	if ctx.is_empty():
		return false
	var source: String = ctx.text
	var at: int = ctx.span.x
	if key == "concert":
		var prefix := "" if at == 0 or source[at - 1] == "\n" else "\n"
		tag = prefix + "@concert\n"
	elif index == steps.size():
		tag = _tail_prefix(source) + tag
	return _commit(source.insert(at, tag), _spaces, steps)


func remove_marker(index: int, marker_index: int) -> bool:
	var markers: Array = _parser.markers.get(index, [])
	if marker_index < 0 or marker_index >= markers.size():
		return _fail("请选择有效的标记。")
	var span: Vector2i = markers[marker_index].span
	var prefix := text.left(span.x)
	var suffix := text.substr(span.y)
	if _commit_removal(prefix + suffix, steps):
		return true
	return _commit(prefix + "|" + suffix, _spaces, steps)
