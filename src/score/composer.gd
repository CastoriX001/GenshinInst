extends Control

# Mounted on the existing stage, alongside the instrument selector and tuning
# buttons. Edits live here until Done. Free-play tuning is never overwritten.
const Styles = preload("res://src/ui/drawer_theme.gd")
const Texts = preload("res://src/app/local_text.gd")
const Document = preload("res://src/score/score_document.gd")
const Strip = preload("res://src/score/composer_strip.gd")
const Settings = preload("res://src/score/composer_settings.gd")
const HISTORY_LIMIT := 64
const CHORD_WINDOW_MS := 65

var player
var document := Document.new()
var strip: Strip
var settings: Settings
var cursor := 0
var selected := false
var at_start := false
var playback := -1
var elapsed := 0.0
var history: Array[Dictionary] = []
var _chord := {}
var original := ""
var original_bpm := 0
var original_times: Array = []
var original_sections: Array[Dictionary] = []
var preview_timed := false
var lead_in := false
var spaces := false
var timer: Timer
var message: Label
var prompt: ColorRect
var question: Label
var accept: Button
var pending := Callable()
var controls := {}
var shorter: Button
var longer: Button
var duration_label: Label
var built := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(960, 540)
	hide()
	set_process(false)


func _tool(key: String, caption: String, x: float, y: float, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = Vector2(x, y)
	button.size = Vector2(122, 42)
	button.focus_mode = FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, player.practice_button.get_theme_stylebox(state))
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.54))
	button.add_theme_font_size_override("font_size", 16)
	button.pressed.connect(action)
	add_child(button)
	button.set_script(preload("res://src/ui/button_motion.gd"))
	button.connect_motion()
	controls[key] = button
	return button


func _build() -> void:
	built = true
	duration_label = Label.new()
	question = Label.new()
	prompt = ColorRect.new()
	message = Label.new()
	timer = Timer.new()
	settings = Settings.new()
	strip = Strip.new()
	var leave: TextureButton = player._icon(self, "return", Vector2(40, 39), 44, back)
	leave.set_script(preload("res://src/ui/button_motion.gd"))
	leave.connect_motion()
	var label := Label.new()
	label.text = "琴键写谱"
	label.position = Vector2(70, 17)
	label.size = Vector2(139, 44)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_shadow_color", Color("#182c405c"))
	add_child(label)
	_tool("tempo", "BPM", 20, 72, open_settings.bind("bpm"))
	_tool("grid", "", 20, 126, open_settings.bind("grid"))
	_tool("rest", "休止", 20, 198, write.bind([-1]))
	_tool("hold", "延长", 20, 251, extend.bind(1))
	shorter = _tool("shorter", "−", 20, 198, extend.bind(-1))
	longer = _tool("longer", "＋", 102, 198, extend.bind(1))
	for button in [shorter, longer]:
		button.size.x = 40
		for state in ["normal", "hover", "pressed", "disabled"]:
			var face := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			face.set_corner_radius_all(19)
			button.add_theme_stylebox_override(state, face)
	duration_label.position = Vector2(60, 198)
	duration_label.size = Vector2(42, 42)
	duration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duration_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	duration_label.add_theme_font_size_override("font_size", 15)
	duration_label.add_theme_color_override("font_shadow_color", Color("#18304aaa"))
	add_child(duration_label)
	_tool("resume", "接着写", 20, 251, resume_writing)
	_tool("done", "完成写谱", 818, 18, finish)
	_tool("listen", "试听", 818, 72, preview)
	_tool("undo", "撤销", 818, 126, undo)
	_tool("settings", "谱面设置", 818, 198, open_settings.bind(""))
	_tool("erase", "退格", 818, 251, erase)
	strip.position = Vector2(162, 194)
	strip.size = Vector2(636, 104)
	strip.step_pressed.connect(select_step)
	strip.insert_at_start.connect(_insert_at.bind(0))
	strip.marker_pressed.connect(_edit_mark)
	add_child(strip)
	settings.composer = self
	settings.position = Vector2(66, Settings.DEFAULT_TOP)
	settings.custom_minimum_size = Vector2(828, 0)
	add_child(settings)
	message.position = Vector2(114, 507)
	message.size = Vector2(732, 31)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 15)
	message.add_theme_color_override("font_shadow_color", Color("#152d47cc"))
	message.mouse_filter = MOUSE_FILTER_IGNORE
	message.hide()
	add_child(message)
	timer.one_shot = true
	timer.timeout.connect(message.hide)
	add_child(timer)
	_build_prompt()


func _build_prompt() -> void:
	prompt.color = Color("#112c405c")
	prompt.hide()
	add_child(prompt)
	player.resized.connect(_fit_prompt, CONNECT_DEFERRED)
	var center := CenterContainer.new()
	prompt.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := PanelContainer.new()
	center.add_child(card)
	Styles.modal_card(card, true)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 18)
	card.add_child(stack)
	question.custom_minimum_size = Vector2(452, 54)
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.add_theme_color_override("font_color", Styles.PAPER)
	stack.add_child(question)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	stack.add_child(row)
	accept = player.practice._button("确定", _accept)
	row.add_child(accept)
	row.add_child(player.practice._button("继续编辑", _cancel_prompt, true))


func _fit_prompt() -> void:
	prompt.position = -player.toolbar.position / player.toolbar.scale
	prompt.size = player.size / player.toolbar.scale


func _ask(text: String, action: String, callback: Callable) -> void:
	end_chord()
	question.text = text
	accept.text = action
	pending = callback
	message.hide()
	_fit_prompt()
	prompt.show()


func _cancel_prompt() -> void:
	prompt.hide()
	pending = Callable()


func _accept() -> void:
	var run := pending
	_cancel_prompt()
	if run.is_valid():
		run.call()


func notice(text: String) -> void:
	message.text = text
	message.show()
	timer.start(3.0)


func present() -> void:
	if visible or player.take.recording or player.take.replaying:
		return
	var lesson = player.practice
	var source: String = lesson.editor.text
	var sky := preload("res://src/score/sky_score.gd").new()
	if source.to_utf8_buffer().size() > lesson.MAX_BYTES:
		lesson.message.text = "谱面过长，请分段练习。"
		return
	if not source.strip_edges().is_empty():
		source = lesson._read_score(source, sky)
		if source.is_empty():
			return
	original_times = sky.times
	if original_times.is_empty() and lesson.editor.text == lesson.imported_text:
		original_times = lesson.imported_times
	spaces = lesson.space_pause.button_pressed and original_times.is_empty()
	original_bpm = int(lesson.tempo.value)
	# Materialize implicit defaults in the working copy only. A no-op or
	# a tempo-only edit still returns the user's exact source.
	if source == lesson.example_score and Texts.content.get("example", {}).get("concert", false):
		source = "@concert\n" + source
	if not document.load_score(source, spaces, original_bpm):
		lesson.message.text = document.error
		return
	if not document.steps.is_empty() and document.steps == lesson.example_steps and not document.sections[0].has("grid"):
		source = "@grid 4\n" + source
		if not document.load_score(source, spaces, original_bpm):
			lesson.message.text = document.error
			return
	if original_times.is_empty() and lesson._has_take_timing() and not spaces and document.steps.size() == lesson.imported_times.size():
		original_times = lesson.imported_times
	# The document extends its section array in place when typing at the end.
	# Its individual sections are immutable, so only copy the timed index.
	if not original_times.is_empty():
		original_sections = document.sections.duplicate()
	original = source
	if not built:
		_build()
	history.clear()
	at_start = false
	selected = false
	cursor = document.steps.size()
	if lesson.motion:
		lesson.motion.kill()
	lesson.set_process(false)
	lesson.hide()
	player._release_inputs()
	player._stop_voices()
	player._stop_preview()
	_stage(true)
	refresh()
	if original_times.is_empty():
		notice("同时按键写和弦，点音格修改。变调从当前格起生效。")
	else:
		notice("使用原始节奏。改写后可能转为按拍演奏。")


func _stage(active: bool) -> void:
	visible = active
	for control in [player.settings_toggle, player.metronome, player.pedal, player.performance_lock, player.record_button, player.practice_button]:
		control.visible = not active
	player._layout()
	player._refresh_pitch_label()


func target() -> int:
	return 0 if at_start else cursor


func section(index: int) -> Dictionary:
	return document.section_at(index)


func pitch() -> int:
	return player._score_pitch(section(playback if playback >= 0 else target()))


func highlighted(pad: int) -> bool:
	var index := playback if playback >= 0 else cursor
	return (playback >= 0 or selected) and index < document.steps.size() and pad in document.steps[index]


func refresh() -> void:
	# Moving the cursor, changing instruments, undoing or editing a marker
	# breaks a gesture. Only a successful note press can resume it below.
	end_chord()
	cursor = clampi(cursor, 0, document.steps.size())
	selected = selected and cursor < document.steps.size()
	var playing := playback >= 0
	var index := playback if playing else target()
	var cfg := section(index)
	strip.set_instrument(player.bank, player._piano_active(), player.transpose, player.live_pitch)
	strip.refresh(document, target(), selected or settings.visible, playback)
	controls.tempo.text = "%d BPM" % cfg.bpm
	controls.grid.text = tr("每拍 %d 格") % cfg.grid
	controls.listen.text = "停止试听" if playing else "试听"
	controls.erase.text = "删除" if selected else "退格"
	controls.erase.disabled = not selected and cursor == 0
	controls.hold.disabled = cursor == 0
	controls.listen.disabled = document.steps.is_empty()
	controls.done.disabled = playing
	controls.undo.disabled = playing or history.is_empty()
	for key in ["tempo", "grid", "settings"]:
		controls[key].disabled = playing
	for key in ["rest", "hold"]:
		controls[key].visible = not selected and not playing and not settings.visible
	for node in [shorter, longer, duration_label, controls.resume]:
		node.visible = selected and not playing and not settings.visible
	controls.erase.visible = not playing and not settings.visible
	if selected:
		var length := 1 + int(document.sections[cursor].get("hold", 0))
		duration_label.text = str(length)
		shorter.disabled = length <= 1
	if settings.visible:
		settings.refresh()
	player._refresh_pitch_label()
	player.queue_redraw()


func _snapshot() -> Dictionary:
	return {"text": document.text, "bpm": document.bpm, "cursor": cursor, "selected": selected}


func _restore(before: Dictionary) -> void:
	document.load_score(before.text, spaces, before.bpm)
	cursor = before.cursor
	selected = before.selected
	refresh()


func _changed(before: Dictionary, ok: bool, remember := true) -> void:
	if not ok:
		var error := document.error
		_restore(before)
		notice(error if not error.is_empty() else "无法写入此标记。")
		return
	if remember and (before.text != document.text or before.bpm != document.bpm):
		history.append(before)
		if history.size() > HISTORY_LIMIT:
			history.pop_front()
	refresh()


func undo() -> void:
	if playback >= 0:
		return
	if settings.visible:
		settings.finish_input()
	if history.is_empty():
		return
	_restore(history.pop_back())


func _sound(index: int, seconds := -1.0, skip: Array = []) -> void:
	if index >= document.steps.size():
		return
	var notes: Array = document.steps[index]
	if not skip.is_empty():
		notes = notes.filter(func(pad): return pad not in skip)
	var cfg := section(index)
	var length := 1 + int(cfg.get("hold", 0))
	if seconds < 0.0:
		seconds = length * 60.0 / (cfg.bpm * cfg.grid)
	var gate: float = seconds * (length - 1 + cfg.gate / 100.0) / length
	player._preview_step(notes)
	player._play_step(notes, gate, cfg)


func end_chord() -> void:
	_chord = {}


func release_input(source: String) -> void:
	if not _chord.is_empty():
		_chord.held.erase(source)
		if _chord.held.is_empty():
			end_chord()


func _can_join(pads: Array, now: int) -> bool:
	if _chord.is_empty() or now - _chord.start > CHORD_WINDOW_MS:
		return false
	# Two fingers on the same pad are one note. Re-striking a released
	# pad while another finger stays down starts a new step.
	for pad in pads:
		if pad in _chord.pads and not _chord.held.values().any(func(notes): return pad in notes):
			return false
	return true


func write(pads: Array, source := "") -> void:
	if pads.is_empty() or playback >= 0 or settings.visible or prompt.visible:
		return
	# Commit and sound the first press immediately. Only overlapping presses
	# within the original window can join it, even when events share a frame.
	var now := Time.get_ticks_msec()
	var joining := source != "" and _can_join(pads, now)
	var before := _snapshot()
	var group := _chord if joining else {"start": now, "held": {}, "pads": [], "before": before}
	group.held[source] = pads
	var added: Array = []
	for pad in pads:
		if pad not in group.pads and pad not in added:
			added.append(pad)
	if added.is_empty():
		return
	var index: int = group.before.cursor
	var previous: Array = document.steps[index] if joining else []
	group.pads.append_array(added)
	var ok: bool
	if joining and selected and previous.is_empty():
		# The first press may have removed the last note of a held chord,
		# expanding it to rests. Apply the whole edit to the original step.
		ok = document.load_score(group.before.text, spaces, group.before.bpm) and document.toggle_notes(index, group.pads)
	elif joining or selected:
		ok = document.toggle_notes(index, added)
	else:
		ok = document.insert_notes(index, [] if added == [-1] else added)
		if ok:
			cursor += 1
	_changed(before, ok, not joining)
	if not ok:
		return
	if source != "":
		_chord = group
	_sound(index, -1.0, previous)


func select_step(index: int) -> void:
	if playback >= 0:
		return
	if settings.visible:
		settings.finish_input()
	elif selected and cursor == index:
		resume_writing()
		return
	at_start = false
	cursor = index
	selected = cursor < document.steps.size()
	refresh()
	if selected and not settings.visible:
		_sound(cursor)
		notice("点亮起的键取消，点其他键加音。左侧调整格数。")


func resume_writing() -> void:
	_insert_at(cursor + 1)


func _insert_at(index: int) -> void:
	if playback >= 0:
		return
	if settings.visible:
		settings.close()
	cursor = index
	selected = false
	at_start = false
	refresh()


func extend(delta: int) -> void:
	var index := cursor if selected else cursor - 1
	if index < 0:
		return
	var before := _snapshot()
	var rest: bool = document.steps[index].is_empty()
	var ok := document.extend(index, delta)
	if ok and rest:
		if selected:
			cursor += 1
		else:
			cursor += delta
	_changed(before, ok)


func erase() -> void:
	if not selected and not cursor:
		return
	var before := _snapshot()
	if not selected:
		cursor -= 1
	selected = false
	_changed(before, document.erase(cursor))


func open_settings(key: String) -> void:
	if settings.visible:
		settings.close()
		return
	settings.present(key, not selected and cursor == document.steps.size() and document.markers_count(cursor) == 0)


func _edit_mark(index: int) -> void:
	settings.finish_input()
	cursor = index
	selected = cursor < document.steps.size()
	settings.present("", false)


func set_value(key: String, value: int) -> void:
	var before := _snapshot()
	if key == "bpm" and at_start:
		document.bpm = value
		_changed(before, true)
	else:
		_changed(before, document.set_marker(target(), key, value))


func remove_marker(index: int) -> void:
	var before := _snapshot()
	_changed(before, document.remove_marker(target(), index))


func shift_button(delta: int) -> void:
	if playback >= 0 or prompt.visible:
		return
	if settings.visible:
		settings.finish_input()
	var old := pitch()
	var desired := 0 if delta == 0 else clampi(old + delta, -24, 24)
	if desired == old:
		return
	var before := _snapshot()
	var index := target()
	var ok := document.set_marker(index, "key", delta)
	# In a transposed free-play session the centre key must still mean C+0.
	# Keep the user's saved tuning unchanged and pin this section to concert C.
	if ok and pitch() != desired:
		ok = document.set_marker(index, "concert", 1)
		if ok and pitch() != desired:
			ok = document.set_marker(index, "transpose", desired)
	_changed(before, ok)
	if ok:
		player._flash_pitch(old, pitch(), delta)
		if selected and index == cursor:
			_sound(cursor)


func _uses_original_time() -> bool:
	if original_times.is_empty() or original_times.size() != document.steps.size():
		return false
	if document.bpm != original_bpm:
		return false
	if document.text == original:
		return true
	var lesson = player.practice
	if not lesson._has_take_timing() or lesson.space_pause.button_pressed or not document.text.begins_with("@concert\n"):
		return false
	# Same-length changes to a take may still alter its rhythm. Compare
	# timing once before preview/commit, never on each playback frame.
	for i in document.steps.size():
		var old := original_sections[i]
		var now := document.sections[i]
		if old.get("hold", 0) != now.get("hold", 0) or old.get("grid", 1) != now.get("grid", 1) or old.get("bpm", original_bpm) != now.get("bpm", document.bpm):
			return false
	return true


func preview() -> void:
	if playback >= 0:
		stop_preview()
		return
	if document.steps.is_empty():
		return
	var index := target() if selected else 0
	if settings.visible:
		settings.close()
	for i in range(index, document.steps.size()):
		for pad in document.steps[i]:
			if pad >= 21 and pad not in player.active_pads:
				notice("请开启 12 键模式并选择对应音区的旋律乐器。")
				return
	player._stop_voices()
	playback = index
	preview_timed = _uses_original_time()
	lead_in = preview_timed and not selected and original_times[0] > 0
	elapsed = original_times[0] / 1000.0 if lead_in else 0.0
	set_process(true)
	if lead_in:
		refresh()
	else:
		_play_next()


func _play_next() -> void:
	var cfg := section(playback)
	var duration: float = 60.0 * (1 + int(cfg.get("hold", 0))) / (cfg.bpm * cfg.grid)
	if preview_timed and playback + 1 < original_times.size():
		duration = (original_times[playback + 1] - original_times[playback]) / 1000.0
	elapsed += duration
	refresh()
	_sound(playback, duration)


func _process(delta: float) -> void:
	elapsed -= delta
	var budget := 64
	while elapsed <= 0 and budget > 0 and playback >= 0:
		budget -= 1
		if lead_in:
			lead_in = false
		else:
			playback += 1
		if playback >= document.steps.size():
			stop_preview(false)
			break
		_play_next()


func stop_preview(cut_sound := true) -> void:
	if playback < 0:
		return
	set_process(false)
	playback = -1
	if cut_sound:
		player._stop_voices()
	refresh()


func _move_cursor(right: bool) -> void:
	var next := cursor + int(selected) if right else cursor - 1
	if next < 0 or next >= document.steps.size():
		_insert_at(clampi(next, 0, document.steps.size()))
	else:
		select_step(next)


func route(event: InputEvent) -> void:
	# Native controls receive their GUI events as usual. Only direct pad presses
	# and assigned shortcuts write notes. A swipe across keys never fills a bar.
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return
		if event.keycode == KEY_ESCAPE:
			back()
			get_viewport().set_input_as_handled()
			return
		if prompt.visible:
			return
		var focus := get_viewport().gui_get_focus_owner()
		if settings.visible and focus is LineEdit:
			return
		if event.is_command_or_control_pressed():
			if event.keycode == KEY_Z:
				undo()
				get_viewport().set_input_as_handled()
			return
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		var index: int = player.prefs.keys.find(code, 21)
		var notes: Array = player._keyboard_notes(code, event.shift_pressed)
		var arrow: bool = event.keycode in [KEY_LEFT, KEY_RIGHT]
		# Keep instrument, tuning and custom note bindings ahead of editing
		# shortcuts. Shift + arrows always moves within the strip.
		if playback >= 0:
			if event.keycode == KEY_SPACE:
				stop_preview()
		elif arrow and event.shift_pressed:
			_move_cursor(event.keycode == KEY_RIGHT)
		elif code and code in [player.prefs.bank_code(0), player.prefs.bank_code(1)]:
			player._switch_live(-1 if code == player.prefs.bank_code(0) else 1)
		elif index >= 21 and index < 26:
			shift_button(player.PITCH_STEPS[index - 21])
		elif not notes.is_empty():
			write(notes, "key%d" % code)
		elif event.keycode == KEY_SPACE:
			preview()
		elif event.keycode in [KEY_BACKSPACE, KEY_DELETE] and not settings.visible:
			erase()
		elif event.keycode in [KEY_HOME, KEY_END]:
			_insert_at(0 if event.keycode == KEY_HOME else document.steps.size())
		elif arrow:
			_move_cursor(event.keycode == KEY_RIGHT)
		get_viewport().set_input_as_handled()
		return
	if playback >= 0 or settings.visible or prompt.visible:
		return
	if event is InputEventMouseButton:
		if event.device == InputEvent.DEVICE_ID_EMULATION or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
			return
	elif not (event is InputEventScreenTouch and event.pressed and not event.canceled):
		return
	var pad: int = player._pad_at(event.position)
	if pad >= 0:
		write([pad], "touch%d" % event.index if event is InputEventScreenTouch else "mouse")
		get_viewport().set_input_as_handled()


func back() -> void:
	if prompt.visible:
		_cancel_prompt()
	elif playback >= 0:
		stop_preview()
	elif settings.visible:
		settings.close()
	elif original != document.text or document.bpm != original_bpm:
		_ask("放弃这次写谱修改？", "放弃修改", _leave)
	else:
		_leave()


func finish() -> void:
	if playback >= 0 or prompt.visible:
		return
	if settings.visible:
		settings.close()
	if document.text == original and document.bpm == original_bpm:
		_leave()
		return
	if not document.text.strip_edges().is_empty() and not document.steps.any(func(notes): return not notes.is_empty()):
		notice("乐谱中至少需要一个音。")
		return
	if not original_times.is_empty() and not _uses_original_time():
		_ask("本次修改会改用 BPM 计时。将结果放入新草稿，保留原存档？", "新建草稿", _commit.bind(true))
		return
	_commit(false)


func _commit(copy: bool) -> void:
	var lesson = player.practice
	var source: String = lesson.editor.text if not copy and document.text == original else document.text
	if source.length() > lesson.MAX_SCORE_CHARS and source != lesson.editor.text:
		notice("谱面过长，请分段练习。")
		return
	lesson.apply_composition(source, document.bpm, copy)
	_leave()


func _leave() -> void:
	stop_preview()
	player._stop_voices()
	player._release_inputs()
	message.hide()
	history.clear()
	original_sections = []
	original_times = []
	_stage(false)
	# Release the parser's token positions even if composition is never
	# reopened during this session.
	document.load_score("", false, 80)
	original = ""
	player.practice.present(player.active_pads, player.bank, player.transpose)
