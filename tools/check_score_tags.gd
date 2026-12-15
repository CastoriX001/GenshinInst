# Run with Godot --headless --path . --script res://tools/check_score_tags.gd
extends SceneTree

var played := []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var parser := preload("res://src/score/text_score.gd").new()
	assert(parser.parse("+1 1 -1 +7-7", false) == [[0],[7],[14],[6],[20]])
	assert(parser.parse("＋１－２ [-1 1 +1] 1 -2", false) == [[0],[15],[14,7,0],[7],[15]])
	assert(parser.parse("1̇1̣ (+1)+1~(-1)-1", false) == [[0],[14],[0],[14]])
	assert(parser.sections[2].transpose == 1 and parser.sections[2].hold == 1 and parser.sections[3].transpose == -1)
	assert(parser.parse("A[SD]~～F〜G", false) == [[7],[8,9],[10],[11]])
	assert(parser.sections == [{},{"hold":2},{"hold":1},{}])
	for invalid in ["~A", "A-~", "[A~S]"]:
		assert(parser.parse(invalid, false).is_empty())
	assert(parser.parse("@4\n[AS] 1-2", false) == [[7, 8], [7], [], [8]])
	assert(parser.sections[3].grid == 4)
	assert(parser.parse("@BPM=120\nA D\n@reset\nF", true).size() == 4)
	assert(parser.sections[1].bpm == 120 and parser.sections[3].is_empty())
	for pair in ["()", "（）", "[]", "［］", "【】", "〖〗", "{}", "｛｝"]:
		var tag: String = pair[0] + "＋２" + pair[1]
		assert(parser.parse("A" + tag + "【ＳＤ】（－３）F(+0)(2)", false) == [[7],[8,9],[10],[8]])
		assert(parser.sections[0].is_empty() and parser.sections[1].transpose == 2)
		assert(parser.sections[2].transpose == -3 and parser.sections[3].transpose == 0)
	assert(parser.parse("（＝１２０）【／４】(75%)（～５０）(12)【！】A", false) == [[7,8],[7]])
	assert(parser.sections[0] == {"bpm":120, "grid":4, "volume":75, "gate":50})
	assert(parser.sections[1].is_empty())
	assert(parser.parse("A (+2) S", true) == [[7],[],[8]])
	assert(parser.parse("A【+25】S", false).is_empty())
	assert(parser.parse("A（-2】S", false).is_empty())
	for bad in ["@bpm 0", "@transpose 25", "@transpose -25", "@grid 0", "@volume 101", "@gate -1", "@typo", "@reset 1"]:
		assert(parser.parse("A\n" + bad + "\nS", false).is_empty())
		assert("2" in parser.error)
	assert(parser.parse("【＋２】（＝１１０）[ZA]D GJ QJ GD | [XS]F HJ", false).size() == 12)
	var score := preload("res://src/score/practice.gd").new()
	root.add_child(score)
	score.pads = range(21)
	score.editor.text = "\n  AS\n  Q？Z"
	score._start(true)
	assert(score.editor.get_selected_text() == "？" and score.editor.get_caret_line() == 2)
	assert(parser.parse("(^+12)A(^-1)D(^0)F\n@key -12\nZ", false).size() == 4)
	assert(parser.sections.map(func(s): return s.transpose) == [12,11,0,-12])
	assert(parser.parse("  @bpm 900", false).is_empty() and parser.error_column == 7)
	score.pads = [7]
	score.editor.text = "[AS]S"
	score._start(false)
	assert(score.steps == [[7,8],[8]] and score.remaining == [7])
	score.stop()
	score.pads = range(21)
	score.tempo.value = 90
	score.audio_delay = 0.4
	score.play_step.connect(func(notes, duration, section): played.append([notes, duration, section]))
	score.editor.text = "@bpm 120\n@grid 2\n(~50)[AS]~~D"
	score._start(true)
	assert(is_equal_approx(score.step_duration(), 0.75))
	score._process(0.41)
	assert(played.size() == 1 and is_equal_approx(played[0][1], 0.625))
	score.stop()
	played.clear()
	score.editor.text = "@bpm 120\n@grid 2\n@transpose +2\n@volume 80\n@gate 50\n[AS]\n@reset\nD"
	score._start(true)
	assert(score.step_duration() == 0.25)
	score._process(0.0)
	score._process(0.25)
	assert(score.current_section().is_empty() and played.is_empty())
	score.toggle_pause()
	score._process(1.0)
	assert(played.is_empty())
	score.toggle_pause()
	score._process(0.16)
	assert(played[0][0] == [7,8] and played[0][1] == 0.125)
	assert(played[0][2].transpose == 2 and played[0][2].volume == 80)
	score._process(0.25)
	assert(played[1][2].is_empty() and is_equal_approx(played[1][1], 60.0 / 90))
	score.restart()
	assert(score.current_section().transpose == 2)
	score.stop()
	assert(score.current_section().is_empty())
	score.editor.text = "@bpm 60\n- A\n@bpm 120\n- S"
	score._start(false)
	assert(score.time_left == 1.0)
	score._process(1.0)
	score.strike(7)
	assert(score.time_left == 0.5)
	score.stop()
	score.base_pitch = 1
	score.editor.text = "【＋２】[AS](-1)D(!)F"
	score._start(false)
	score.strike(7)
	assert(score.remaining == [7,8] and score.target_pitch() == 3)
	score.played_pitch = 3
	score.strike(7)
	score.played_pitch = 2
	score.strike(8)
	assert(score.remaining == [8])
	score.played_pitch = 3
	score.strike(8)
	assert(score.target_pitch() == 0)
	score.played_pitch = 0
	score.strike(9)
	assert(score.target_pitch() == 1)
	score.restart()
	assert(score.played_pitch == 1)
	score.queue_free()
	await process_frame
	print("Score tags PASS")
	quit()
