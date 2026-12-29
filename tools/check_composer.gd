extends SceneTree

var player
var lesson
var stage
var images := false
var folder := "res://build/checks/composer/"

func _initialize() -> void:
	run.call_deferred()

func shot(label: String) -> void:
	if not images:
		return
	await create_timer(0.32).timeout
	var image := root.get_texture().get_image()
	assert(image.save_png(folder + label + ".png") == OK)

func click(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func key(code: int, shifted := false) -> void:
	for down in [true, false]:
		key_event(code, down, shifted)

func key_event(code: int, down: bool, shifted := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.shift_pressed = shifted
	event.pressed = down
	root.push_input(event, true)

func touch(finger: int, pad: int, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = player.centers[pad]
	event.pressed = down
	event.canceled = canceled
	root.push_input(event, true)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/checks/composer/home"))
	images = DisplayServer.get_name() != "headless"
	if images and root.size.x < 900:
		folder += "narrow/"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	player = load("res://lyre.tscn").instantiate()
	root.add_child(player)
	player.ready_to_save = false
	player._select_bank(0, true)
	player.piano_button.button_pressed = false
	player._set_pitch(0)
	player.prefs.keys = player.prefs.letter_codes(player.prefs.DEFAULT_KEYS + player.prefs.PITCH_DEFAULTS)
	player.prefs.bank_keys = PackedInt32Array([KEY_LEFT, KEY_RIGHT])
	player.prefs.direct_enabled = false
	player.label_mode = player.LabelMode.SOLFEGE
	for option in player.prefs.options:
		player.prefs.values[option] = player.prefs.options[option][3]
	player._layout()
	TranslationServer.set_locale("zh_CN")
	player._apply_language()
	lesson = player.practice
	stage = player.composer
	lesson.library_dir = "res://build/checks/composer/home"
	var first := "// 和弦练习\n@grid 2\nA S - (=96)D~ [AG]~"
	var path: String = lesson.library_dir + "/test.score"
	lesson._install_score({"text": first, "tempo": 80, "space": false}, "和弦练习", path)
	player._toggle_practice()
	await process_frame
	await process_frame
	await shot("entry")
	lesson.markers.open()
	await shot("dropdown")
	lesson.markers.close()
	await process_frame
	click(lesson.compose_button.get_global_rect().get_center())
	await process_frame
	assert(stage.visible and not lesson.visible)
	assert(stage.cursor == 5 and stage.document.text == first)
	await shot("stage")
	click(stage.strip.get_global_transform() * Vector2(73, 17))
	assert(stage.settings.visible and stage.selected and stage.cursor == 0)
	key(KEY_ESCAPE)
	assert(stage.visible and not stage.settings.visible)
	key(KEY_LEFT, true)
	assert(not stage.selected and stage.cursor == 0)
	key(KEY_W)
	assert(stage.document.steps.front() == [1])
	stage.undo()
	key(KEY_END)
	assert(stage.cursor == 5 and stage.document.text == first)
	click(player.pitch_buttons[1].get_global_rect().get_center())
	assert(stage.pitch() == 1 and player.pitch_label.text == "C♯+0")
	assert(player.transpose == 0 and stage.document.steps.size() == 5)
	click(player.centers[7])
	assert(stage.document.steps.back() == [7] and stage.cursor == 6)
	key(KEY_BRACKETRIGHT)
	assert(stage.pitch() == 13 and player.transpose == 0)
	click(player.pitch_label.get_global_rect().get_center())
	assert(stage.pitch() == 0 and stage.section(6).bpm == 96)
	key(KEY_Z)
	assert(stage.document.steps.back() == [14])
	stage.select_step(5)
	key(KEY_D)
	assert(stage.document.steps[5] == [7, 9])
	stage.extend(1)
	assert(stage.section(5).hold == 1)
	await shot("pitch")
	stage.open_settings("bpm")
	await process_frame
	stage.settings.fields.bpm.value = 132
	stage.settings.fields.volume.value = 64
	assert(stage.section(4).bpm == 96 and stage.section(5).bpm == 132)
	assert(stage.section(6).volume == 64)
	await shot("settings")
	stage.settings._scope(true)
	stage.settings.fields.bpm.value = 85
	assert(stage.document.bpm == 85 and stage.section(5).bpm == 132)
	stage.settings.close()
	stage.preview()
	assert(stage.playback == 5)
	var text: String = stage.document.text
	key(KEY_D)
	assert(stage.document.text == text)
	stage.stop_preview()
	stage.finish()
	await process_frame
	assert(lesson.visible and not stage.visible and lesson.editor.text == text)
	assert(lesson.tempo.value == 85 and lesson.progress.path == path)
	assert(lesson.undo_replace.visible)
	lesson._undo_replacement()
	assert(lesson.editor.text == first and lesson.tempo.value == 80 and lesson.progress.matches(lesson))
	assert(player.pitch_label.text == "C+0")
	lesson._request_composer()
	key(KEY_A)
	stage.back()
	assert(stage.prompt.visible)
	await shot("discard")
	stage._accept()
	assert(not stage.visible and lesson.editor.text == first)
	lesson._request_composer()
	stage.open_settings("bpm")
	assert(stage.at_start)
	stage.settings.fields.bpm.get_line_edit().text = "100"
	stage.settings.fields.bpm.apply()
	assert(stage.document.bpm == 100)
	stage.finish()
	assert(lesson.tempo.value == 100)
	lesson._undo_replacement()
	assert(lesson.tempo.value == 80 and lesson.editor.text == first)
	await process_frame
	lesson._install_score({"text": "", "tempo": 95, "space": true})
	lesson._request_composer()
	assert(stage.document.steps.is_empty())
	await shot("empty")
	await check_chords()
	key(KEY_Q)
	key(KEY_W)
	assert(stage.document.steps == [[0], [1]])
	stage.finish()
	lesson._undo_replacement()
	assert(lesson.editor.text.is_empty() and lesson.space_pause.button_pressed)
	var timed := {"text":"A S", "tempo":100, "space":false, "times":[0,400]}
	lesson._install_score(timed, "Timed", path)
	lesson._request_composer()
	key(KEY_D)
	stage.finish()
	assert(stage.prompt.visible)
	stage._accept()
	assert(lesson.progress.path.is_empty() and lesson.imported_times.is_empty())
	lesson._undo_replacement()
	assert(lesson.imported_times == [0,400] and lesson.progress.path == path)
	lesson._install_score({"text":"@concert\nA S", "space":false, "times":[0,430]})
	lesson._request_composer()
	stage.select_step(1)
	key(KEY_D)
	assert(stage._uses_original_time())
	stage.finish()
	assert(lesson._has_take_timing() and lesson.imported_times == [0,430])
	check_timing(path)
	check_tail_layout()
	check_edits()
	check_tuning()
	TranslationServer.set_locale("en")
	player._apply_language()
	lesson._install_score({"text":first, "tempo":80, "space":false})
	await shot("entry-en")
	lesson._request_composer()
	player.piano_button.button_pressed = true
	for i in player.active_pads:
		assert(player.centers[i].y - player.radius >= stage.strip.get_global_rect().end.y)
	await shot("piano-en")
	stage.open_settings("")
	await shot("settings-en")
	stage.settings.close()
	stage.back()
	lesson._install_score({"text":first, "tempo":80, "space":false})
	lesson._request_composer()
	player.piano_button.button_pressed = false
	player.label_mode = player.LabelMode.KEYS
	player.prefs.values.diameter = 96
	player.prefs.values.y = -160
	player._layout()
	for i in player.active_pads:
		assert(player.centers[i].y - player.radius >= stage.strip.get_global_rect().end.y)
	stage.back()
	# Match normal shutdown so the audio thread can release held samples.
	player._stop_voices()
	await create_timer(0.15).timeout
	player.queue_free()
	await process_frame
	print("Composer stage, pitch, tags, timing, undo and narrow layout PASS")
	quit()


func check_chords() -> void:
	key_event(KEY_A, true)
	assert(stage.cursor == 1 and stage.document.steps == [[7]])
	player.pulses[7] = 0.0
	key_event(KEY_D, true)
	key_event(KEY_G, true)
	assert(player.pulses[7] == 0.0 and player.pulses[9] == 1.0)
	assert(stage.cursor == 1 and stage.history.size() == 1)
	assert(stage.document.text == "[ADG]" and stage.document.steps == [[7, 9, 11]])
	for code in [KEY_A, KEY_D, KEY_G]:
		key_event(code, false)
	key(KEY_Q)
	assert(stage.document.steps == [[7, 9, 11], [0]])
	stage.undo()
	stage.select_step(0)
	await shot("chord")
	stage.undo()
	assert(stage.document.steps.is_empty() and stage.cursor == 0 and not stage.selected)

	# Touch IDs have independent lifetimes, including duplicate pads and cancel.
	touch(2, 7, true)
	touch(3, 7, true)
	touch(2, 7, false)
	touch(5, 8, true)
	touch(3, 7, false, true)
	touch(5, 8, false)
	assert(stage.document.steps == [[7, 8]] and stage.history.size() == 1)
	touch(3, 9, true)
	touch(3, 9, false, true)
	key(KEY_G)
	assert(stage.document.steps == [[7, 8], [9], [11]])
	for i in 3:
		stage.undo()

	key_event(KEY_D, true)
	key(KEY_S)
	key(KEY_S)
	key_event(KEY_D, false)
	assert(stage.document.steps == [[9, 8], [8]])
	stage.undo()
	stage.undo()

	# Expiration is measured from the first press. Long legato, navigation,
	# non-note commands and losing focus must all break the chord.
	key_event(KEY_A, true)
	var start: int = stage._chord.start
	key_event(KEY_S, true)
	assert(stage._chord.start == start)
	stage._chord.start -= stage.CHORD_WINDOW_MS + 1
	key_event(KEY_D, true)
	key(KEY_HOME)
	key_event(KEY_G, true)
	player._release_inputs()
	key_event(KEY_Q, true)
	stage.write([-1])
	key(KEY_W)
	for code in [KEY_A, KEY_S, KEY_D, KEY_G, KEY_Q]:
		key_event(code, false)
	assert(stage.document.steps == [[11], [0], [], [1], [7, 8], [9]])
	while not stage.history.is_empty():
		stage.undo()
	assert(stage.document.steps.is_empty())
	click(player.centers[7])
	click(player.centers[8])
	assert(stage.document.steps == [[7], [8]])
	stage.undo()
	stage.undo()
	print("Keyboard and multitouch chords, immediate attack, single undo and separate taps PASS")


func check_timing(path: String) -> void:
	var timed := {"text":"@concert\nA S", "tempo":100, "space":false, "times":[1000,1430]}
	lesson._install_score(timed, "Timed", path)
	lesson._request_composer()
	key(KEY_D)
	assert(not stage._uses_original_time() and stage.original_sections.size() == 2)
	stage.undo()
	assert(stage._uses_original_time())
	stage.preview()
	assert(stage.lead_in and stage.elapsed == 1.0)
	stage._process(1.0)
	assert(is_equal_approx(stage.elapsed, 0.43))
	stage.stop_preview()
	stage.select_step(0)
	stage.extend(1)
	stage.set_value("bpm", 40)
	assert(not stage._uses_original_time())
	stage.preview()
	assert(is_equal_approx(stage.elapsed, 3.0))
	stage.stop_preview()
	stage.undo()
	stage.undo()
	assert(stage._uses_original_time())
	stage.open_settings("bpm")
	stage.settings._scope(true)
	stage.settings.fields.bpm.value = 85
	stage.finish()
	assert(stage.prompt.visible)
	stage._accept()
	assert(lesson.imported_times.is_empty() and lesson.tempo.value == 85)
	lesson._undo_replacement()
	assert(lesson.imported_times == timed.times and lesson.progress.path == path and lesson.tempo.value == 100)
	timed.space = true
	lesson._install_score(timed, "Timed", path)
	lesson._request_composer()
	stage.select_step(1)
	key(KEY_D)
	assert(not stage._uses_original_time())
	stage.finish()
	assert(stage.prompt.visible)
	stage._accept()
	assert(not lesson.space_pause.button_pressed and lesson.imported_times.is_empty())
	lesson._undo_replacement()
	assert(lesson.space_pause.button_pressed and lesson.imported_times == timed.times)


func check_tail_layout() -> void:
	var source := "@grid 4\nA~ S"
	lesson._install_score({"text": source, "space": false})
	lesson._request_composer()
	var strip = stage.strip
	var edges: PackedFloat32Array = strip._edges.duplicate()
	assert(strip._beats == PackedFloat64Array([0, 0.5, 0.75]))
	key_event(KEY_A, true)
	key(KEY_D)
	key_event(KEY_A, false)
	assert(stage.document.text == source + " [AD]")
	assert(strip._beats == PackedFloat64Array([0, 0.5, 0.75, 1]))
	assert(strip._edges[-1] == edges[-1] + strip.SLOT)
	stage.undo()
	assert(strip._edges == edges and stage.document.text == source)
	# Multiple revisions between refreshes invalidate the entire prefix.
	assert(stage.document.extend(0, 1))
	assert(stage.document.insert(2, 9))
	stage.refresh()
	assert(strip._beats == PackedFloat64Array([0, 0.75, 1, 1.25]))
	assert(strip._edges[-1] == edges[-1] + 2 * strip.SLOT)
	stage.back()
	stage._accept()
	print("Incremental strip positions, multi-revision fallback and chord undo PASS")


func check_edits() -> void:
	lesson._install_score({"text":"A#", "space":false})
	lesson._request_composer()
	stage.preview()
	assert(stage.playback == -1 and stage.message.visible)
	stage.open_settings("")
	stage.settings.chromatic.pressed.emit()
	assert(player._piano_active())
	stage.preview()
	assert(stage.playback == 0)
	stage.stop_preview()
	stage.back()
	player.piano_button.button_pressed = false
	lesson._install_score({"text":"A~", "space":false})
	lesson._request_composer()
	stage.select_step(0)
	key_event(KEY_A, true)
	key_event(KEY_D, true)
	key_event(KEY_A, false)
	key_event(KEY_D, false)
	assert(stage.document.steps == [[9]] and stage.section(0).hold == 1)
	assert(stage.history.size() == 1 and stage.selected)
	stage.undo()
	assert(stage.document.text == "A~" and stage.selected and stage.cursor == 0)
	stage.write([7, 9])
	assert(stage.document.steps == [[9]] and stage.section(0).hold == 1)
	stage.finish()
	lesson._install_score({"text":"{AS}\n// verse: 1", "space":false})
	lesson._request_composer()
	assert(stage.visible and stage.document.steps == [[7, 8]])
	stage.back()
	lesson._install_score({"text":"(^+1)".repeat(1000) + "A", "space":false})
	lesson._request_composer()
	stage._edit_mark(0)
	assert(stage.settings.tags.get_child_count() == stage.settings.PAGE_SIZE)
	stage.settings.next.pressed.emit()
	assert(stage.settings.offset == stage.settings.PAGE_SIZE)
	stage.settings.tags.get_child(0).pressed.emit()
	assert(stage.document.markers_count(0) == 999)
	stage.settings.close()
	stage.undo()
	stage.back()


func check_tuning() -> void:
	player._set_pitch(4)
	lesson._install_score({"text":lesson.example_score, "space":false, "example":true})
	lesson._request_composer()
	assert(stage.section(0).get("concert", false))
	stage.back()
	assert(lesson.editor.text == lesson.example_score)
	lesson._install_score({"text":"A S", "space":false})
	lesson._request_composer()
	stage.select_step(1)
	stage.shift_button(0)
	assert(stage.pitch() == 0)
	stage.finish()
	assert(player.transpose == 4)
	lesson.count_in.button_pressed = false
	lesson.metronome_enabled = false
	for reverse in [false, true]:
		if reverse:
			lesson._install_score({"text":"@concert\nA (!)S", "space":false})
		lesson.present(player.active_pads, player.bank, player.transpose)
		lesson._start(false, true)
		assert(lesson.target_pitch() == (0 if reverse else 4))
		lesson.seek(1)
		assert(lesson.target_pitch() == (4 if reverse else 0))
		assert(lesson.target_pitch() == player._score_pitch(lesson.current_section()))
		lesson.stop()
	player._set_pitch(0)
	lesson.present(player.active_pads, player.bank, player.transpose)
