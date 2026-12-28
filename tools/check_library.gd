extends SceneTree

const Practice = preload("res://src/score/practice.gd")
const Library = preload("res://src/score/score_library.gd")
var folder := "user://scores_test_" + str(Time.get_ticks_usec())

func _initialize() -> void:
	run.call_deferred()

func create_lesson() -> Control:
	var lesson := Practice.new()
	root.add_child(lesson)
	lesson.library_dir = folder
	lesson.pads = range(21)
	return lesson

func check_drafts() -> void:
	var lesson = create_lesson()
	var editor: TextEdit = lesson.editor
	var path := Library.path_for(folder, "Draft")
	lesson.present(range(21))
	assert(not lesson.has_draft() and not editor.has_undo())
	editor.text = "AS\nDF"
	lesson.space_pause.button_pressed = true
	lesson.tempo.value = 110
	assert(lesson._archive("保存", "Draft", path))
	lesson.tempo.value = 134
	assert(lesson.has_draft() and lesson.progress.matches(lesson))
	lesson._open_library()
	lesson.entry.text = "Draft"
	lesson._request_action("读取")
	assert(lesson.confirm.visible and lesson.keep_draft.visible)
	lesson.back()
	lesson.back()
	await create_timer(0.21).timeout
	editor.set_caret_line(1)
	editor.set_caret_column(1)
	editor.insert_text_at_caret("G")
	await process_frame
	editor.select(1, 0, 1, 2)
	var draft := editor.text
	lesson._action(&"example")
	assert(lesson.confirm.visible and not lesson.field.visible and editor.text == draft)
	lesson.back()
	await create_timer(0.21).timeout
	assert(not lesson.library.visible and lesson.visible and lesson.tempo.value == 134)
	assert(editor.text == draft and lesson.progress.path == path)
	lesson._action(&"example")
	lesson.accept_action.pressed.emit()
	await create_timer(0.21).timeout
	assert(lesson.undo_replace.visible and editor.text == lesson.example_score)
	assert(not lesson.space_pause.button_pressed and lesson.progress.path.is_empty())
	editor.undo()
	await process_frame
	assert(lesson.tempo.value == 134 and lesson.space_pause.button_pressed)
	assert(editor.text == draft and editor.get_caret_line() == 1 and editor.get_caret_column() == 2)
	assert(editor.get_selected_text() == "DG")
	assert(lesson.progress.path == path and lesson.current_title == "Draft")
	assert(lesson.progress.snapshot == "AS\nDF" and not lesson.progress.matches(lesson))
	editor.redo()
	await process_frame
	assert(lesson.tempo.value == lesson.example_bpm and lesson.progress.path.is_empty())
	editor.undo()
	await process_frame
	editor.insert_text_at_caret("Q")
	await process_frame
	assert(not editor.has_redo() and lesson.progress.path == path and lesson.tempo.value == 134)
	var bad := folder.path_join("bad.txt")
	var file := FileAccess.open(bad, FileAccess.WRITE)
	file.store_string("A?")
	file.close()
	var unchanged := editor.text
	lesson._load_file(bad)
	assert(editor.text == unchanged and lesson.progress.path == path and not lesson.library.visible)
	assert(not lesson.message.text.is_empty())
	assert(DirAccess.remove_absolute(bad) == OK)
	print("Draft guard, cancel, BPM-only edit, native undo/redo, branch and failed import PASS")
	# A library entry can have the same text as the example, but different metadata.
	editor.text = lesson.example_score
	assert(lesson._archive("保存", "Draft", path))
	lesson._action(&"example")
	assert(not lesson.library.visible and lesson.progress.path.is_empty())
	lesson.undo_replace.pressed.emit()
	assert(lesson.tempo.value == 134 and lesson.progress.path == path and lesson.space_pause.button_pressed)
	assert(lesson.progress.matches(lesson) and not lesson.has_draft())
	var sky := folder.path_join("sky.json")
	file = FileAccess.open(sky, FileAccess.WRITE)
	file.store_string('{"songNotes":[{"key":"Key0","time":0},{"key":"Key1","time":237}]}')
	file.close()
	lesson.tempo.value = 150
	lesson._load_file(sky)
	assert(lesson.confirm.visible)
	assert(DirAccess.remove_absolute(sky) == OK)
	lesson.keep_draft.pressed.emit()
	lesson.entry.text = "Before import"
	lesson._request_action("保存")
	await create_timer(0.21).timeout
	assert(lesson.imported_times == [0.0, 237.0] and lesson.progress.path.is_empty())
	lesson._action(&"example")
	lesson.keep_draft.pressed.emit()
	assert(lesson.library_body.visible and lesson.field.visible and lesson.entry.editable)
	lesson.entry.text = "Before example"
	lesson._request_action("保存")
	await create_timer(0.21).timeout
	assert(editor.text == lesson.example_score and not lesson.library.visible)
	lesson.undo_replace.pressed.emit()
	assert(lesson.imported_times == [0.0, 237.0] and editor.text == lesson.imported_text)
	var saved := Library.path_for(folder, "Before example")
	assert(lesson.progress.path == saved and FileAccess.file_exists(saved))
	assert(lesson._archive("删除", "Before example", saved))
	assert(lesson._archive("删除", "Draft", path))
	assert(lesson._archive("删除", "Before import", Library.path_for(folder, "Before import")))
	editor.undo()
	await process_frame
	assert(editor.text == lesson.example_score and lesson.tempo.value == 150)
	assert(lesson.progress.path.is_empty())
	print("Identical text, deleted archive, picker lifetime, Save first and Sky timing recovery PASS")
	lesson.queue_free()
	await process_frame

func run() -> void:
	await check_drafts()
	var lesson = create_lesson()
	var path := Library.path_for(folder, "Alpha")
	var other := Library.path_for(folder, "测试")
	lesson.editor.text = "ASDF"
	assert(lesson._archive("保存", "测试", other))
	assert(lesson._archive("保存", "Alpha", path))
	var legacy := ConfigFile.new()
	assert(legacy.load(path) == OK)
	legacy.erase_section_key("score", "version")
	assert(legacy.save(path) == OK)
	var original := FileAccess.get_file_as_string(path)
	lesson._start(false)
	lesson.strike(7)
	assert(lesson.position_in_score == 1)
	lesson.set_speed(0.75)
	lesson.set_boundary(true)
	lesson.toggle_loop()
	await create_timer(0.8).timeout
	assert(Library.state(path).progress.step == 1)
	lesson.strike(8)
	lesson.progress._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(Library.state(path).progress.step == 2)
	lesson.stop()
	lesson.queue_free()
	await process_frame
	lesson = create_lesson()
	assert(lesson._archive("读取", "Alpha", path))
	lesson._start(true)
	assert(lesson.position_in_score == 0)
	lesson.stop()
	lesson._start(false)
	assert(lesson.position_in_score == 2 and lesson.remaining == [9])
	assert(lesson.looping and lesson.loop_a == 1 and lesson.loop_b == 3 and lesson.speed == 0.75)
	lesson.stop()
	lesson._start(false, true)
	assert(lesson.position_in_score == 0 and not lesson.looping)
	lesson.seek(1)
	lesson.set_boundary(true)
	lesson.toggle_loop()
	lesson.seek(2)
	lesson.stop()
	lesson.editor.text = "AAAA"
	lesson._start(false)
	assert(lesson.position_in_score == 0)
	lesson.stop()
	assert(Library.state(path).progress.step == 2)
	print("Background flush, fresh instance resume, playback and edit isolation PASS")
	lesson._open_library()
	lesson.search.text = "PhA"
	lesson.search.text_changed.emit(lesson.search.text)
	assert(lesson.titles.item_count == 1)
	lesson.titles.item_selected.emit(0)
	lesson.favorite.pressed.emit()
	assert(Library.state(path).favorite and FileAccess.get_file_as_string(path) == original)
	lesson.search.clear()
	lesson.search.text_changed.emit("")
	lesson.favorites_only.pressed.emit()
	assert(lesson.titles.item_count == 1 and lesson.titles.get_item_metadata(0) == "Alpha")
	lesson._request_action("保存")
	assert(lesson.confirm.visible and lesson.keep_draft.visible and lesson.question.text.contains("Alpha"))
	lesson.back()
	lesson.rename_button.pressed.emit()
	lesson.entry.text = "测试"
	lesson.entry.text_changed.emit("测试")
	assert(lesson.accept_action.disabled and not Library.rename_score(path, "测试"))
	lesson.entry.text = "练习"
	lesson.entry.text_changed.emit("练习")
	lesson.accept_action.pressed.emit()
	var renamed := Library.path_for(folder, "练习")
	assert(not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".state"))
	assert(Library.state(renamed).favorite and Library.state(renamed).progress.step == 2)
	assert(lesson._archive("读取", "练习", renamed))
	lesson._start(false)
	assert(lesson.position_in_score == 2)
	lesson.toggle_loop()
	lesson.strike(9)
	lesson.strike(10)
	assert(Library.state(renamed).progress.step == 4)
	lesson.stop()
	lesson._start(false)
	assert(lesson.position_in_score == 0)
	lesson.stop()
	lesson.editor.text = "SD"
	assert(lesson._archive("保存", "练习", renamed))
	assert(Library.state(renamed).favorite and not Library.state(renamed).has("progress"))
	assert(lesson._archive("删除", "练习", renamed))
	assert(lesson._archive("删除", "测试", other))
	assert(DirAccess.remove_absolute(folder) == OK)
	print("Search, favorite, rename, collision, completion, overwrite and delete PASS")
	lesson.queue_free()
	await process_frame
	quit()
