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
	score.stop()
	const Banks := preload("res://src/performance/instruments.gd")
	score.pads = Banks.playable(0, true)
	score.base_pitch = 0
	var original := "A(^+1)A(^0)A(+2)[AS]~~"
	score.editor.text = original
	score._start(false)
	assert(score.editor.text == original and score.steps == [[7],[26],[7],[8,9]])
	assert(score.sections[3].hold == 2)
	for note in [7,26,7,8,9]:
		assert(score.target_pitch() == 0 and note in score.remaining)
		score.strike(note)
	assert(not score.guiding())
	score.stop()
	score.editor.text = "(-1)A(+1)J(^0)A"
	score._start(true)
	assert(score.steps == [[20],[0],[7]])
	assert(score.sections.all(func(section): return section.get("transpose",0) == 0))
	score.stop()
	score.editor.text = "(+3)U"
	score._start(false)
	assert(score.target_pitch() == 12 and score.remaining == [1])
	score.stop()
	# Spanning both edges may require two different voice registers.
	score.editor.text = "(+1)[ZU]~~(-1)[ZU](+2)U(-2)Z"
	var raw := parser.parse(score.editor.text, false)
	for base in [-24, -17, 0, 7, 23, 24]:
		score.base_pitch = base
		score._start(true)
		assert(score.sections[0].hold == 2)
		for i in raw.size():
			var section: Dictionary = score.sections[i]
			var shift: int = section.transpose
			assert(shift % 12 == 0 and absi(base + shift) <= 24)
			var source_shift := clampi(base + parser.sections[i].transpose, -24, 24)
			var seen := {}
			for j in raw[i].size():
				var key: int = score.steps[i][j]
				assert(not seen.has(key))
				seen[key] = true
				var correction: int = section.get("voice_offsets", {}).get(key, 0)
				assert(correction % 12 == 0)
				assert(Banks.target_midi(Banks.BANKS[0],key) + base + shift + correction == Banks.target_midi(Banks.BANKS[0],raw[i][j]) + source_shift)
		score.stop()
	score.base_pitch = 0
	score.current_bank = Banks.saved_index("ukulele")
	score.pads = Banks.playable(score.current_bank, true)
	score.editor.text = "(+1)[QA](!)A"
	score._start(false)
	assert(score.target_pitch() == 1 and score.remaining == [0,7])
	score.stop()
	score._start(true)
	assert(score.steps[0] == [0,26] and score.sections[0].transpose == 0)
	assert(score.sections[0].voice_offsets[0] == 1)
	score.stop()
	print("Octave-only auto play, extreme tuning and chord voices PASS")
	const Fingering := preload("res://src/score/chromatic_fingering.gd")
	assert(Fingering._presses(7,1) == 2 and Fingering.next_button(7,1) == 0)
	for start in range(-24,25):
		var distance := {start: 0}
		var frontier := [start]
		while frontier.size():
			var at: int = frontier.pop_front()
			for step in [0, 1, -1, 12, -12]:
				var dest := 0 if step == 0 else clampi(at + step, -24, 24)
				if not distance.has(dest):
					distance[dest] = distance[at] + 1
					frontier.append(dest)
		for target in range(-24,25):
			assert(Fingering._presses(start, target) == distance[target])
			var pitch := start
			for tap in Fingering._presses(start, target):
				var button := Fingering.next_button(pitch, target)
				pitch = 0 if button == 0 else clampi(pitch + button, -24, 24)
				assert(absi(pitch) <= 24)
			assert(pitch == target)
	print("Chromatic practice, timing, register edges and dedicated chords PASS")
	score.audio_delay = 0
	score.editor.text = "(=300)(/16)" + "A".repeat(80)
	score._start(true)
	played.clear()
	score._process(0)
	for frame in 60:
		score._process(1.0 / 60)
	assert(played.size() == 80)
	print("Dense score catch-up PASS")
	score.editor.text = "ASD"
	score._start(true)
	score._process(0)
	var left: float = score.time_left
	score.set_speed(2)
	assert(is_equal_approx(score.time_left, left / 2))
	score.seek(1)
	score.set_boundary(true)
	score.toggle_loop()
	score.seek(2)
	score._process(0)
	score._process(score.time_left)
	assert(score.position_in_score == 1)
	score.toggle_pause()
	score.seek(0)
	assert(score.paused and not score.looping and score.pending_audio.is_empty())
	score._start(false)
	score.seek(1)
	score.set_boundary(true)
	score.set_boundary(false)
	score.toggle_loop()
	score.strike(8)
	assert(score.remaining == [8] and score.position_in_score == 1)
	score.library_dir = "user://test_scores_" + str(Time.get_ticks_usec())
	var file := score.library_dir.path_join("test.score")
	score.imported_text = score.editor.text
	score.imported_times = [0, 100, 500]
	assert(score._archive("保存", "test", file))
	score.editor.text = ""
	score.imported_times = []
	assert(score._archive("读取", "test", file))
	assert(score.editor.text == "ASD" and score.imported_times == [0, 100, 500])
	score.stop()
	score.set_speed(1)
	score.editor.text = '{"songNotes":[{"key":"Key0","time":0},{"key":"Key1","time":137},{"key":"Key2","time":519}]}'
	assert(score._archive("保存", "test", file))
	var legacy := ConfigFile.new()
	assert(legacy.load(file) == OK)
	legacy.erase_section_key("score", "version")
	assert(legacy.save(file) == OK)
	score.editor.text = "A"
	assert(score._archive("读取", "test", file))
	score._start(true)
	assert(score.timestamps == [0.0, 137.0, 519.0] and is_equal_approx(score.step_duration(), 0.137))
	score.stop()
	score.editor.text = "ASD"
	legacy.erase_section_key("score", "text")
	assert(legacy.save(file) == OK)
	assert(not score._archive("读取", "test", file) and score.editor.text == "ASD")
	legacy.set_value("score", "text", "AS")
	for bad in [[1, 0], [0], "bad", [0, "wrong"]]:
		legacy.set_value("score", "times", bad)
		assert(legacy.save(file) == OK)
		assert(not score._archive("读取", "test", file) and score.editor.text == "ASD")
	print("Legacy Sky timing and invalid archive isolation PASS")
	score.tempo.value = 240
	score.audio_delay = 0.8
	played.clear()
	score._start(true)
	score._process(0)
	score.audio_delay = 0
	score._process(0.26)
	assert(score.pending_audio.size() == 2)
	assert(is_equal_approx(score.pending_audio[1].wait - score.pending_audio[0].wait, 0.25))
	for frame in 120:
		var count := played.size()
		score._process(1.0 / 60)
		assert(played.size() <= count + 1)
	assert(played.size() == 3 and played[0][0] == [7] and played[2][0] == [9])
	print("Live delay adjustment PASS")
	assert(score._archive("删除", "test", file))
	DirAccess.remove_absolute(score.library_dir)
	print("Library, speed, seek and repeat PASS")
	score.stop()
	# The headless driver may not mix audio. Simulate all beat events in one frame.
	assert(is_equal_approx(score.click.stream.get_length(), 0.05))
	assert(score.click.bus == &"Effects" and score.beat.is_connected(score._play_click))
	score.beat.disconnect(score._play_click)
	var ticks := []
	score.beat.connect(func(left): ticks.append(left))
	score.editor.text = "(=120)ASD"
	score.set_speed(1)
	score.count_in.button_pressed = true
	score.metronome_enabled = true
	score._start(true)
	played.clear()
	score._process(0)
	score.toggle_pause()
	score._process(1)
	assert(ticks == [4] and played.is_empty())
	score.toggle_pause()
	for i in 3:
		score._process(0.5)
	assert(ticks == [4,3,2,1] and played.is_empty())
	score._process(0.5)
	assert(ticks.back() == 0 and played.size() == 1)
	score.set_speed(2)
	score._process(0.25)
	assert(ticks.size() == 6 and played.size() == 2)
	score.seek(0)
	assert(score.count_left == 0)
	score.stop()
	ticks.clear()
	score._start(false)
	score._process(0)
	score.strike(7)
	assert(score.position_in_score == 0)
	for i in 6:
		score._process(0.25)
	assert(ticks == [4,3,2,1,0,0,0] and score.position_in_score == 0)
	score.strike(7)
	assert(score.position_in_score == 1)
	score.stop()
	score.metronome_enabled = false
	score._start(false)
	score._process(0)
	for i in 4:
		score._process(0.25)
	assert(not score.is_processing() and score.count_left == 0)
	score.stop()
	print("Count-in, metronome, pause, speed, seek and manual waiting PASS")
	ticks.clear()
	played.clear()
	score.metronome_enabled = true
	score.editor.text = "(=300)(/2)ASDFG"
	score._start(true)
	# At 2x each beat lasts 100 ms. The last frame spans two count-in
	# boundaries and only its final 18 ms belong to actual playback.
	for delta in [0.0, 0.099, 0.099, 0.100, 0.120]:
		score._process(delta)
	assert(ticks == [4,3,2,0] and played.size() == 1 and score.position_in_score == 0)
	assert(is_equal_approx(score.time_left, 0.032))
	score.stop()
	score.count_in.button_pressed = false
	score.set_speed(1)
	ticks.clear()
	score.editor.text = "(=60)0 (=120)A S"
	score._start(false)
	score._process(0)
	score._process(1.25)
	assert(score.position_in_score == 1 and is_equal_approx(score.beats_until_tick, 0.5))
	score._process(0.25)
	assert(ticks == [0,0,0] and score.position_in_score == 1)
	score.stop()
	score.metronome_enabled = false
	score.set_speed(2)
	score.editor.text = "(=300)(/16)" + "0".repeat(9999) + "A"
	score._start(false)
	var updates := []
	var observe := func(): updates.append(score.position_in_score)
	score.changed.connect(observe)
	score._process(0.126)
	score.changed.disconnect(observe)
	assert(score.steps.size() == 10000 and updates == [20])
	score.stop()
	print("Count-in overshoot, manual tempo boundary and batched rest progress PASS")
	# Dense imported timestamps can leave many notes pending for the entire
	# latency interval. A pause must freeze all of their deadlines.
	score.editor.text = "A".repeat(1800)
	score.imported_text = score.editor.text
	score.imported_times = range(1800)
	score.set_speed(1)
	score.audio_delay = 0.8
	score._start(true)
	played.clear()
	var start := Time.get_ticks_usec()
	score._process(0)
	for i in 790:
		score._process(0.001)
	assert(played.is_empty() and score.pending_audio.size() > 780)
	score.toggle_pause()
	score._process(1)
	assert(played.is_empty())
	score.toggle_pause()
	for i in 1812:
		score._process(0.001)
	assert(played.size() == 1800 and score.pending_audio.is_empty())
	print("Dense timestamp queue and pause PASS, time (us) ", Time.get_ticks_usec() - start)
	score.stop()
	score.queue_free()
	await process_frame
	print("Score tags PASS")
	quit()
