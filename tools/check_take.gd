extends SceneTree
const Profiles = preload("res://src/app/key_profiles.gd")
const Take = preload("res://src/performance/take.gd")
const Parser = preload("res://src/score/text_score.gd")
const Banks = preload("res://src/performance/instruments.gd")

func _initialize() -> void:
	_run.call_deferred()

func _click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func _failed_take(p, blocker: String) -> Array:
	p.collection.close()
	p.take.folder = blocker # An existing file cannot serve as a writable directory.
	p.start_take()
	p._assign("recovery", 7)
	p.take.finish()
	assert(not p.take.recording and not p.take.pending_title.is_empty())
	assert(p.collection.visible and p.collection.recovery_row.visible and not p.collection.records_row.visible)
	assert(p.record_button.text == "录制待保存" and not p.practice_button.disabled)
	assert(p.take.events.back()[1] == "end" and p.take.events[-2][1] == "up")
	return p.take.events.duplicate(true)

func _check_recovery(p, folder: String, rows: Array) -> void:
	var ui = p.collection
	var t = p.take
	var blocker := folder.path_join("export.json")
	var original := _failed_take(p, blocker)
	var pending: String = t.pending_title
	ui.back()
	assert(not ui.visible)
	t.begin()
	assert(not t.recording and not p.play_take(rows))
	p.start_take()
	assert(ui.recovery_row.visible and not t.recording)
	ui._retry_take()
	assert(t.pending_title == pending and t.events == original)
	# A different recording may already own the original timestamp on retry.
	t.folder = folder
	var collision: String = t.path_for(pending)
	if not FileAccess.file_exists(collision):
		var existing := FileAccess.open(collision, FileAccess.WRITE)
		existing.store_string("existing")
		existing.close()
	var before := FileAccess.get_file_as_bytes(collision)
	ui._retry_take()
	assert(t.pending_title.is_empty() and not t.retry_save() and ui.records_row.visible)
	assert(t.events.is_empty() and t.notes == 0)
	assert(ui.selected != pending and t.read(ui.selected) == original)
	assert(FileAccess.get_file_as_bytes(collision) == before)
	assert(p.record_button.text == "演奏录制")
	original = _failed_take(p, blocker)
	ui._file_selected(collision)
	assert(t.events == original and not t.pending_title.is_empty())
	assert(FileAccess.get_file_as_bytes(collision) == before)
	ui._file_selected(folder.path_join("external"))
	assert(t.pending_title.is_empty() and ui.note.text.contains("external.take"))
	assert(t.events.is_empty())
	t.folder = folder
	assert(t.read("external") == original)
	original = _failed_take(p, blocker)
	assert(t.save_elsewhere() and t.pending_title.is_empty())
	assert(t.events.is_empty())
	assert(ui.selected in t.titles() and t.read(ui.selected) == original)
	assert(DirAccess.remove_absolute(t.path_for(ui.selected)) == OK)
	assert(DirAccess.remove_absolute(blocker + "_recovered") == OK)
	print("Failed recording, retry, collision, Save As and backup folder PASS")
	ui.close()
	p.start_take()
	p._assign("quit", 7)
	p._quit_game()
	assert(not p.quitting and not t.pending_title.is_empty() and ui.recovery_row.visible)
	ui._ask_discard()
	ui.back()
	assert(not t.pending_title.is_empty() and ui.recovery_row.visible)
	ui.back()
	p._quit_game()
	assert(not p.quitting and ui.visible and ui.recovery_row.visible)
	ui._ask_discard()
	ui._confirm()
	assert(t.pending_title.is_empty() and t.events.is_empty() and ui.records_row.visible)
	assert(p.record_button.text == "演奏录制")
	t.folder = folder
	print("Pending recording survives close and exit until explicit discard PASS")

func _check_recording_edges(t: Take) -> void:
	# The second attack is shifted to t=1 in the score. Its chord window must
	# still end at the recorded t=35, even when an earlier key is released.
	var rows := [[10, "down", 7], [10, "up", 7], [10, "down", 7],
		[45, "down", 8], [46, "down", 9]]
	var score := Take.to_score(rows)
	assert(score.times == [0, 1, 36])
	assert(Parser.new().parse(score.text, false) == [[7], [7, 8], [9]])
	var long_take := []
	for i in Take.MAX_SCORE_STEPS:
		long_take.append([i * 70, "down", 7])
		long_take.append([i * 70 + 1, "up", 7])
	assert(Take.to_score(long_take).times.size() == Take.MAX_SCORE_STEPS)
	long_take.append([Take.MAX_SCORE_STEPS * 70, "down", 7])
	assert(Take.to_score(long_take).is_empty())
	print("Recorded attack time, 35 ms chord boundary and score size limit PASS")

	# A valid note in one bank or keyboard mode may be invalid in the next.
	var path := t.path_for("switch")
	for change in [[3, "bank", "juju"], [3, "piano", false]]:
		var tape := [[0, "bank", "lyre"], [0, "piano", true], [0, "pitch", 0], [0, "pedal", false],
			[1, "down", 21], [2, "up", 21], change, [4, "down", 21], [5, "up", 21], [6, "end", 0]]
		for valid in [false, true]:
			if valid:
				tape[7][2] = 7
				tape[8][2] = 7
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(JSON.stringify({"version":1, "events":tape}))
			file.close()
			assert(t.read("switch") == (tape if valid else []))
	assert(DirAccess.remove_absolute(path) == OK)
	print("Recorded key validation after bank and piano changes PASS")

func _run() -> void:
	var p = load("res://lyre.tscn").instantiate()
	root.add_child(p)
	p.ready_to_save = false
	var folder := "user://test_take_" + str(Time.get_ticks_usec())
	var ui = p.collection
	var t = p.take
	var score = p.practice
	score.library_dir = folder
	ui.profiles.folder = folder
	t.folder = folder
	await create_timer(0.3).timeout
	p._select_bank(0,true)
	p._set_pitch(2)
	p.piano_button.button_pressed = true
	p.delay_ms = 0
	_click(p.record_button)
	assert(ui.visible and not ui.keys_mode)
	await create_timer(0.23).timeout
	_click(ui.records_row.get_child(3))
	assert(t.recording)
	p._assign("one",7)
	p._assign("two",26)
	p._assign("second_7",7)
	p._assign("one",-1)
	p.pedal.button_pressed = true
	await create_timer(0.09).timeout
	p._assign("second_7",-1)
	p._assign("two",-1)
	p.pedal.button_pressed = false
	p._set_pitch(-2)
	p._select_bank(1,true)
	p._assign("three",9)
	await create_timer(0.09).timeout
	_click(p.record_button)
	assert(not t.recording and ui.visible and ui.selected != "")
	assert(t.events.is_empty() and t.notes == 0)
	var title: String = ui.selected
	var rows := t.read(title) as Array
	assert(rows.size() >= 14)
	assert(rows.filter(func(e): return e[1] == "down").size() == 3)
	assert(rows.filter(func(e): return e[1] == "up").size() == 3)
	assert(rows.filter(func(e): return e[1] == "pedal").size() == 3)
	var converted := Take.to_score(rows)
	assert(not converted.is_empty())
	var parser := Parser.new()
	assert(parser.parse(converted.text,false) == [[7,26],[9]])
	assert(parser.sections[0].transpose == 2 and parser.sections[1].transpose == -2)
	assert(converted.times.size() == 2 and converted.times[0] == 0 and converted.times[1] > 0)
	print("Capture, duplicate input, pedal, chord and transposition PASS")
	p._set_pitch(4)
	p.piano_button.button_pressed = false
	p.pedal_latched = true
	p.pedal.button_pressed = true
	await create_timer(0.23).timeout
	_click(ui.records_row.get_child(2))
	assert(t.replaying and not ui.visible)
	var pedal_time: int = rows.filter(func(e): return e[1] == "pedal" and e[2])[0][0]
	t.advance(pedal_time)
	assert(p.bank == 0 and p.transpose == 2 and p.held[7] and p.held[26] and p.pedal.button_pressed)
	t.advance(rows.filter(func(e): return e[1] == "down")[2][0])
	assert(p.bank == 1 and p.transpose == -2 and p.held[9] and not p.pedal.button_pressed)
	t.advance(100000)
	assert(not t.replaying and not p.replay_cover.visible and p.owners.is_empty())
	assert(t.events.is_empty() and t.cursor == 0 and not rows.is_empty())
	assert(p.bank == 1 and p.transpose == 4 and p.pedal_latched and not p.piano_button.button_pressed)
	assert(p.play_take(rows))
	t.advance(pedal_time)
	p._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not t.replaying and p.bank == 1 and p.transpose == 4)
	assert(t.events.is_empty() and not rows.is_empty())
	assert(p.play_take(rows))
	t.advance(pedal_time)
	_click(p.replay_stop)
	assert(not t.replaying and p.bank == 1 and p.transpose == 4)
	print("Playback, stop, interruption and state restoration PASS")
	# Replaying while another bank loads must cancel that selection. A cached
	# bank may already have become active before replay starts.
	p._select_bank(3)
	var bank_before_replay: int = p.bank
	assert(p.play_take(rows) and p.loading_index == -1)
	t.advance(100000)
	for frame in 300:
		if not p.pending_banks.has(3):
			break
		await process_frame
	assert(not p.pending_banks.has(3))
	assert(not t.replaying and p.bank == bank_before_replay and p.transpose == 4)
	p._select_bank(1, true)
	print("Replay supersedes pending instrument selection PASS")
	p.piano_button.button_pressed = true
	ui.present(false,title)
	ui._convert()
	assert(ui.confirm_row.visible)
	ui._confirm()
	assert(score.visible and score.editor.text == converted.text)
	assert(score.imported_times == converted.times)
	score.editor.text = score.editor.text.replace("(-2)D","(-2)F")
	assert(score.editor.text != converted.text)
	var edited := folder.path_join("edited.score")
	assert(score._archive("保存","edited",edited))
	score._start(true)
	assert(score.base_pitch == 0 and score.steps.size() == 2 and score.sections[0].concert)
	assert(score.timestamps == converted.times)
	score.stop()
	await create_timer(0.3).timeout
	assert(score._archive("读取","edited",edited) and score.imported_times == converted.times)
	# The editor can be closed with a draft. Conversion must not replace it.
	score.tempo.value = 134
	var before_text: String = score.editor.text
	var before_count: int = score.Library.titles(folder).size()
	ui.present(false,title)
	ui._convert()
	assert(ui.accept.text == "仅存入乐谱库")
	ui._confirm()
	assert(ui.visible and not score.visible and score.Library.titles(folder).size() == before_count + 1)
	assert(score.editor.text == before_text and score.tempo.value == 134)
	assert(score.imported_times == converted.times and score.progress.path == edited)
	ui.close()
	print("Conversion keeps closed editor draft and timing PASS")
	score.editor.text += " A"
	assert(score._archive("保存","edited",edited))
	assert(score._archive("读取","edited",edited) and score.imported_times.is_empty())
	assert(t.read(title) == rows)
	print("Converted score library and editor PASS")
	var prefs = p.prefs
	prefs.keys[0] = KEY_A
	prefs.bank_keys = PackedInt32Array([KEY_F7,KEY_F8])
	prefs.direct_enabled = false
	ui.present(true)
	ui.entry.text = "Test"
	ui._save_keys()
	assert(ui.selected == "Test")
	var path := folder.path_join("export.json")
	ui.exporting = true
	ui._file_selected(path)
	assert(FileAccess.file_exists(path))
	ui.exporting = false
	ui._file_selected(path)
	assert(ui.selected == "Test (2)")
	var data := Profiles.decode(FileAccess.get_file_as_string(path),prefs)
	assert(data.notes[0] == KEY_A and not data.direct)
	prefs.keys[0] = KEY_Q
	prefs.direct_enabled = true
	ui._apply_keys()
	assert(prefs.keys[0] == KEY_A and not prefs.direct_enabled and prefs.bank_code(1) == KEY_F8)
	assert(ui.profiles.entries(prefs).size() == 3)
	data.notes[21] = KEY_A
	assert(Profiles.decode(JSON.stringify(data),prefs).is_empty())
	assert(Profiles.decode("{}",prefs).is_empty())
	assert(Profiles.decode("bad",prefs).is_empty())
	print("Key profile save, import, export, backup, validation PASS")
	t.begin()
	t.finish()
	assert(t.titles().size() == 1 and t.events.is_empty())
	_check_recording_edges(t)
	_check_recovery(p, folder, rows)
	p._stop_voices()
	await create_timer(0.2).timeout
	p.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(folder):
		assert(DirAccess.remove_absolute(folder.path_join(file)) == OK)
	assert(DirAccess.remove_absolute(folder) == OK)
	quit()
