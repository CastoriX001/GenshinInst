# Run with Godot --headless --path . --script res://tools/check_score_document.gd
extends SceneTree

const Document := preload("res://src/score/score_document.gd")
const TextScore := preload("res://src/score/text_score.gd")


func _check_contextual_edits() -> void:
	# An insertion before a note inherits its section. An inline marker placed
	# on a note never changes a preceding implicit rest or its timing.
	var score := Document.new()
	for source in ["1-2", "1 -2", "A S D", "A ~S", "A(=90) S", "1(~40)-2", "-A2",
			"0 - 0", "[AZ]~ (=90)S", "（＋２）1 ２\n@4\n３", "@concert\nA\n@bpm 133",
			"A\n// 注释\n~S\n# 末尾注释", "A~ B(^-1)1-2 3~", "A (+2) S (!)\n@grid 16"]:
		for spaces in [false, true]:
			assert(score.load_score(source, spaces, 80))
			var count := score.steps.size()
			for i in count + 1:
				assert(score.load_score(source, spaces, 80))
				var original := score.section_at(i)
				var previous := score.section_at(i - 1)
				assert(score.insert(i, 2), str(source, spaces, i, score.error))
				assert(score.section_at(i).bpm == original.bpm and score.section_at(i).transpose == original.transpose)
				assert(score.load_score(source, spaces, 80))
				assert(score.set_marker(i, "bpm", 122), str(source, spaces, i, score.error))
				assert(score.section_at(i).bpm == 122 and score.section_at(i - 1) == previous)
				assert(score.load_score(source, spaces, 80))
				assert(score.set_marker(i, "concert", 1), str(source, spaces, i, score.error))
				assert(score.section_at(i).concert and score.section_at(i - 1) == previous)
				if i == count:
					continue
				assert(score.load_score(source, spaces, 80))
				assert(score.toggle(i, 2), str(source, spaces, i, score.error))
				assert(score.load_score(source, spaces, 80))
				assert(score.extend(i, 1), str(source, spaces, i, score.error))
				if original.hold > 0:
					assert(score.load_score(source, spaces, 80))
					assert(score.extend(i, -1), str(source, spaces, i, score.error))
				assert(score.load_score(source, spaces, 80))
				assert(score.erase(i), str(source, spaces, i, score.error))
	print("Context-sensitive note and marker edits PASS")


func _check_slash_comments() -> void:
	var score := Document.new()
	for spaces in [false, true]:
		assert(score.load_score("A//(=90)\nS", spaces, 80))
		assert(score.erase(0))
		assert(score.text == "|//(=90)\nS" and score.section_at(0).bpm == 90)
		assert(score.load_score("  /(=95)／(+2)\nS", spaces, 80))
		assert(score.remove_marker(0, 0))
		assert(score.text == "  |/／(+2)\nS" and score.section_at(0).transpose == 2)
		var source := "A~\r\n// 保留注释\r\n\t~／／(=120)\r\nS"
		assert(score.load_score(source, spaces, 80))
		assert(score.extend(0, -1))
		assert(score.text == source.replace("\t~", "\t|") and score.section_at(1).bpm == 120)
		assert(score.load_score(source, spaces, 80))
		assert(score.erase(0))
		assert(score.text == source.replace("A~", "").replace("\t~", "\t|"))
		assert(score.section_at(0).bpm == 120)
		assert(score.load_score("A\n~//(/4)", spaces, 80))
		assert(score.toggle(0, 7))
		assert(score.steps == [[], []] and score.section_at(2).grid == 4)
		assert(score.load_score("A\n／/ 末尾注释", spaces, 80))
		assert(score.insert(1, 8) and score.text.ends_with("\nS"))
	print("Slash separators and original comment lines survive deletion PASS")


func _check_marker_pages() -> void:
	var score := Document.new()
	assert(score.load_score("A" + "(^+1)(^-1)".repeat(4000) + "(=120)", false, 80))
	assert(score.markers_count(0) == 0 and score.markers_count(1) == 8001)
	assert(score.markers_count(-1) == 0 and score.markers_at(2).is_empty())
	var pair := [{"key": "key", "value": 1}, {"key": "key", "value": -1}]
	assert(score.markers_at(1, 0, 2) == pair)
	assert(score.markers_at(1, -1, 2) == pair)
	assert(score.markers_at(1, 7998, 2) == pair)
	assert(score.markers_at(1, 8000) == [{"key": "bpm", "value": 120}])
	assert(score.markers_at(1, 8000, 20) == score.markers_at(1, 8000))
	assert(score.markers_at(1, 1, 0).is_empty() and score.markers_at(1, 9000).is_empty())
	var last := score.markers_at(1, 8000, 1)
	last[0].value = 60
	assert(score.markers_at(1, 8000)[0].value == 120)
	assert(score.remove_marker(1, 7999))
	assert(score.markers_count(1) == 8000 and score.markers_at(1, 7999)[0].value == 120)
	print("Bounded marker reads including the end of a large score PASS")


func _check_tail_edits() -> void:
	var score := Document.new()
	for source in ["", "A", "1-2", "A (=130) S", "（＋２）1 ２", "A~", "S# 0", "@grid 3\nＡ", "A\n// tail", "A\n@volume 75", "A~\n(^-1)", "A  \r\n"]:
		for spaces in [false, true]:
			assert(score.load_score(source, spaces, 92))
			var i := score.steps.size()
			assert(score.insert(i, 7))
			assert(score.toggle_notes(i, [9, 26]))
			assert(score.changed_from == i)
			assert(score.insert(i + 1, -1))
			assert(score.insert_notes(i + 2, [0, 11]))
			var full := TextScore.new()
			assert(full.parse(score.text, spaces, Document.MAX_STEPS, true) == score.steps)
			assert(score.sections == full.sections and score._parser.spans == full.spans)
			assert(score._parser.holds == full.holds and score._parser.markers == full.markers)
			assert(score._parser.tail_section() == full.tail_section())
			# A general edit must still find the exact offsets written above.
			assert(score.extend(i, 1) and score.section_at(i).hold == 1)
			assert(score.erase(i + 2))
			assert(score.steps[i] == [7, 9, 26] and score.steps[i + 1].is_empty())
	var long := "A".repeat(Document.MAX_STEPS - 1)
	assert(score.load_score(long, false, 96))
	assert(score.insert(score.steps.size(), 7))
	assert(score.toggle(score.steps.size() - 1, 9))
	var version := score.revision
	assert(not score.insert(score.steps.size(), 11))
	assert(score.revision == version and score.text == long + " [AD]")
	var limit := " ".repeat(Document.MAX_SCORE_CHARS - 1) + "A"
	assert(score.load_score(limit, false, 96))
	assert(not score.toggle(0, 9) and score.text == limit)
	assert(not score.insert(1, 11) and score.steps == [[7]])
	assert(score.load_score("A", false, 96))
	assert(not score.insert_notes(1, [7, 7]) and score.text == "A")
	print("Tail edits match full parse, preserve offsets and respect score limits PASS")


func _initialize() -> void:
	_check_contextual_edits()
	_check_slash_comments()
	_check_marker_pages()
	_check_tail_edits()
	var score := Document.new()
	var player := TextScore.new()
	assert(score.load_score("", false, 80))
	assert(score.insert(0, -1))
	assert(score.steps == [[]] and score.section_at(0).grid == 1)
	assert(player.parse(score.text, false).is_empty() and not player.error.is_empty())
	assert(score.extend(0, 1) and score.steps == [[], []])
	assert(score.erase(1) and score.erase(0))
	assert(score.set_marker(0, "grid", 2) and score.section_at(0).grid == 2)
	assert(score.insert(0, 7) and score.toggle(0, 26))
	assert(score.steps == [[7, 26]] and score.section_at(0).grid == 2)
	assert(score.extend(0, 1) and score.extend(0, 1))
	assert(score.section_at(0).hold == 2)
	assert(score.toggle(0, 7) and score.steps == [[26]] and score.section_at(0).hold == 2)
	assert(score.toggle(0, 26) and score.steps == [[], [], []])
	assert(score.toggle(2, 8) and score.steps == [[], [], [8]])
	assert(player.parse(score.text, false) == score.steps)

	var raw := "  // 保留排版🎶\r\n  @4\r\n  Ａ 【ＳＤ】~ //  \n  # 不改这里\n  〜 1′ 2̣ Ｓ♭\n@bpm 133\n"
	assert(score.load_score(raw, false, 87, 4))
	assert(score.text == raw and score.steps == [[7], [8, 9], [0], [15], [26]])
	assert(score.section_at(1).hold == 2 and score.section_at(1).grid == 4)
	assert(score.markers_at(0) == [{"key": "grid", "value": 4}])
	assert(score.section_at(5).bpm == 133 and score.section_at(5).hold == 0)
	assert(score.set_marker(5, "bpm", 172))
	assert(score.text == raw.replace("@bpm 133", "@bpm 172"))
	assert(score.toggle(1, 11))
	assert(score.text == raw.replace("@bpm 133", "@bpm 172").replace("【ＳＤ】", "[SDG]"))
	assert(score.extend(1, -1) and score.section_at(1).hold == 1)
	assert(score.erase(1))
	assert(score.text == raw.replace("@bpm 133", "@bpm 172").replace("【ＳＤ】~", "").replace("〜", ""))
	assert(score.insert(4, 20) and score.section_at(4).bpm == 172)
	assert(player.parse(score.text, false) == score.steps and player.sections == score.sections)

	assert(score.load_score("A S - D~ [AG]~", false, 80))
	assert(score.set_marker(3, "bpm", 96) and score.set_marker(3, "transpose", 2))
	assert(score.text == "A S - (=96)(+2)D~ [AG]~")
	assert(score.set_marker(3, "bpm", 120))
	assert(score.set_marker(3, "key", -1))
	assert(score.set_marker(3, "key", 12))
	assert(score.markers_at(3).size() == 4)
	assert(score.section_at(2).bpm == 80 and score.section_at(3).bpm == 120)
	assert(score.section_at(4).transpose == 13 and score.section_at(4).pitch_button == 12)
	assert(score.set_marker(3, "transpose", 0) and score.section_at(3).transpose == 0)
	assert(not score.section_at(3).has("pitch_button"))
	assert(score.remove_marker(3, 4) and score.section_at(3).transpose == 13)
	assert(score.set_marker(4, "volume", 60) and score.set_marker(4, "gate", 125))
	assert(score.set_marker(4, "concert", 0))
	assert(score.section_at(4).concert and score.section_at(4).volume == 60 and score.section_at(4).gate == 125)
	assert(score.set_marker(4, "reset", 0))
	assert(score.section_at(4).bpm == 80 and score.section_at(4).volume == 100)
	assert(score.section_at(4).hold == 1 and not score.section_at(4).has("concert"))
	assert(score.set_marker(5, "key", 12) and score.set_marker(5, "key", 12))
	assert(score.section_at(5).transpose == 24)
	assert(score.set_marker(5, "key", 0) and score.section_at(5).transpose == 0)
	assert(score.insert(5, 0) and score.section_at(5).pitch_button == 0)
	assert(player.parse(score.text, false) == score.steps and player.sections == score.sections)

	assert(score.load_score("A (=96) S D", true, 80))
	assert(score.steps == [[7], [], [8], [], [9]] and score.section_at(1).bpm == 96)
	assert(score.toggle(2, 9) and score.text == "A (=96) [SD] D")
	assert(score.toggle(2, 9) and score.text == "A (=96) S D")
	assert(score.set_marker(2, "bpm", 102))
	assert(score.section_at(1).bpm == 96 and score.section_at(2).bpm == 102)
	assert(score.insert(2, 6) and score.steps == [[7], [], [6], [8], [], [9]])
	assert(score.erase(3) and score.steps == [[7], [], [6], [], [9]])
	assert(score.toggle(1, 14) and score.steps == [[7], [14], [6], [], [9]])
	assert(score.load_score("A S D", true, 80))
	assert(score.set_marker(0, "bpm", 95) and score.text == "(=95)A S D")
	assert(score.load_score("1-2 -2", false, 80))
	assert(score.toggle(0, 0) and score.steps == [[7, 0], [], [8], [15]])
	assert(score.load_score("1(+2)-2", false, 80))
	assert(score.remove_marker(1, 0) and score.steps == [[7], [15]])
	assert(score.load_score("A //\n# 保留末尾注释", false, 80))
	assert(score.insert(1, 9) and score.text.ends_with("\nD"))
	assert(score.set_marker(2, "bpm", 99) and score.insert(2, 12))
	assert(score.section_at(2).bpm == 99)
	var before := score.text
	var version := score.revision
	assert(not score.load_score("[QQ]", false, 120))
	assert(not score.set_marker(1, "key", 2) and not score.set_marker(0, "grid", 0))
	assert(not score.set_marker(1, "unknown", 1) and not score.remove_marker(8, 9))
	assert(not score.extend(0, -1) and not score.erase(5))
	assert(not score.insert(0, 36) and not score.toggle(-1, 12))
	assert(score.text == before and score.revision == version and score.bpm == 80)
	assert(score.load_score("A".repeat(Document.MAX_STEPS), false, 80))
	assert(not score.insert(0, 1) and score.steps.size() == Document.MAX_STEPS)
	assert(not score.load_score(" ".repeat(Document.MAX_SCORE_CHARS + 1), false, 80))
	print("Score document round trips, holds, markers, rests and atomic failures PASS")
	quit()
