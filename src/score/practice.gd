extends ColorRect

signal beat(remaining_beats: int)
signal changed
signal pitch_changed(previous: int, target: int)
signal preview_step(notes: Array)
signal play_step(notes: Array, duration: float, section: Dictionary)
signal compose_requested

const Styles = preload("res://src/ui/drawer_theme.gd")
const Library = preload("res://src/score/score_library.gd")
const Texts = preload("res://src/app/local_text.gd")
var example_score := Texts.example()
var example_bpm := int(Texts.content.get("example", {}).get("bpm", 90))
const MAX_BYTES := 1048576
const MAX_SCORE_CHARS := 50000
const MAX_STEPS := 10000
const MAX_AUTOMATIC_STEPS_PER_FRAME := 64

var keyboard_height := -1.0
var ios_folder := ""
var score_waiting := false
var score_started := 0
var ios_poll := 0.0
var keyboard_ratio := -1.0
var last_view := Vector2.ZERO
var score_row := HBoxContainer.new()
var footer := HBoxContainer.new()
var score_done: Button
var status_row := HBoxContainer.new()
var clear_score: Button
var undo_replace: Button
var replacement_version := -1
var tempo_done: Button
var editing_tempo := false
var compact_hide: Array[Control] = []
var center := CenterContainer.new()
var card := PanelContainer.new()
var motion: Tween
var closing := false
var editor := TextEdit.new()
var marked_line := -1
var message := Label.new()
var picker := FileDialog.new()
var pads: Array
var steps: Array = []
var position_in_score := 0
var remaining: Array = []
var metronome_enabled := false:
	set(value):
		metronome_enabled = value
		if steps.is_empty() or position_in_score >= steps.size() or count_left > 0:
			return
		# Automatic playback keeps time even when the click is muted.
		if not automatic:
			beats_until_tick = 0.0
		if not value:
			click.stop()
		set_process(automatic or remaining.is_empty() or value)
var count_in := CheckBox.new()
var count_left := 0
var beats_until_tick := 0.0
var click := preload("res://src/performance/metronome.gd").new()
var space_pause := CheckBox.new()
var tempo := SpinBox.new()
var audio_delay := 0.0
var scheduled_delay := 0.0
var audio_clock := 0.0
var required_pads := {}
var incompatible := false
var pending_audio: Array[Dictionary] = []
var automatic := false
var paused := false
var sections: Array[Dictionary] = []
var base_bpm := 90.0
var base_grid := 1
var markers := preload("res://src/ui/glass_choice.gd").new()
const MARKERS := ["@bpm 120", "@transpose +2", "@grid 4", "@volume 75", "@gate 50", "@key +12", "@reset"]
const SHORT_MARKERS := ["(=120)", "(+2)", "(/4)", "(75%)", "(~50)", "(^+12)", "(!)"]
const MARKER_NAMES := ["速度", "移调（半音）", "每拍格数", "音量 (%)", "音长 (%)", "变调键", "重置标记"]
var time_left := 0.0
var timestamps: Array = []
var imported_times: Array = []
var imported_text := ""
var current_bank := 0
signal jumped
var dragging := false
var speed := 1.0
var looping := false
var loop_a := 0
var loop_b := 0
var midi_bytes := PackedByteArray()
var library_dir := "user://scores"
const LIBRARY_SIZE := Vector2(590, 458)
var library_layer := ColorRect.new()
var library_center := CenterContainer.new()
var library_motion: Tween
var library_closing := false
var library := PanelContainer.new()
var library_body := VBoxContainer.new()
var library_empty := Label.new()
var library_header: VBoxContainer
var library_heading: Label
var name_done: Button
var archive_actions: Array[Button] = []
var titles := ItemList.new()
var entry := LineEdit.new()
var search := LineEdit.new()
var filters := HBoxContainer.new()
var field := HBoxContainer.new()
var actions := HBoxContainer.new()
var favorites_only: Button
var favorite: Button
var rename_button: Button
var rename_source := ""
var records := {}
var only_stars := false
var progress := preload("res://src/score/practice_progress.gd").new()
var history := preload("res://src/score/score_history.gd").new()
var replacing := false
var after_save := Callable()
var search_done: Button
var practice_start: Button
var compose_button: Button
var from_start: Button
var current_title := ""
var more: Button
var keep_draft: Button
var confirm := VBoxContainer.new()
var question := Label.new()
var accept_action: Button
var pending_action: Callable
var strict_chords := false
var base_pitch := 0
var played_pitch := 0
const TextScore = preload("res://src/score/text_score.gd")
const Fingering := preload("res://src/score/chromatic_fingering.gd")
const MidiScore = preload("res://src/score/midi_score.gd")
var midi: MidiScore
var midi_bank := -1
var midi_chromatic := false
var started := false
var example_steps := TextScore.new().parse(example_score, false)


func _ready() -> void:
	add_child(progress)
	if OS.get_name() == "iOS":
		ios_folder = OS.get_environment("GENSHININST_PICKER_DIR")
	set_process(false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://shaders/about_blur.gdshader")
	material = blur
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	card.mouse_filter = MOUSE_FILTER_STOP
	card.custom_minimum_size = Vector2(676, 442)
	card.resized.connect(func(): card.pivot_offset = card.size / 2)
	center.add_child(card)
	Styles.modal_card(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	card.add_child(content)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	var heading := Styles.modal_header("乐谱演奏", dismiss, null, header)
	content.add_child(heading)
	markers.text = "标记"
	markers.flat = false
	markers.focus_mode = FOCUS_NONE
	markers.custom_minimum_size = Vector2(80, 42)
	markers.tooltip_text = "在光标处插入标记，从下一个音符开始生效。"
	markers.action_caption = "标记"
	markers.popup_width = 302
	header.add_child(markers)
	markers.item_selected.connect(_insert_marker)
	header.add_child(_button("示例", _action.bind(&"example")))
	header.add_child(_button("导入乐谱", _action.bind(&"import")))
	compose_button = _button("琴键写谱", _request_composer)
	header.add_child(compose_button)
	var help := Label.new()
	help.text = "字母或数字 1–7 依次弹，(AS)、[AS]、〖AS〗合奏。每个 ~ 延长一格。\n+1 升八度，-1 降八度。1-2 中间休止一格，1 -2 接低音 2。"
	help.add_theme_constant_override("line_spacing", 3)
	help.add_theme_color_override("font_color", Styles.MODAL_MUTED)
	content.add_child(help)
	compact_hide.assign([heading, help, status_row])

	var field := Styles.box(Styles.FIELD, 12, Styles.FIELD_EDGE)
	field.set_content_margin_all(15)
	field.content_margin_top = 8
	field.content_margin_bottom = 8
	var editor_field := field.duplicate() as StyleBoxFlat
	editor_field.content_margin_top = 10
	editor_field.content_margin_bottom = 0
	editor_field.content_margin_right = 6
	editor.add_theme_stylebox_override("normal", editor_field)
	editor.add_theme_stylebox_override("focus", Styles.box(Color.TRANSPARENT, 12, Styles.FOCUS))
	Styles.modal_scroll(editor.get_v_scroll_bar(), true)
	editor.add_theme_constant_override("line_spacing", 4)
	var edges := ShaderMaterial.new()
	edges.shader = preload("res://shaders/score_edges.gdshader")
	editor.material = edges
	editor.resized.connect(func(): edges.set_shader_parameter("height", editor.size.y))
	Styles.modal_text(editor)
	editor.scroll_smooth = true
	editor.scroll_v_scroll_speed = 22.0
	editor.clip_contents = true
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.size_flags_vertical = SIZE_EXPAND_FILL
	editor.placeholder_text = "粘贴键位谱或 Sky Music JSON"
	editor.text = example_score
	editor.clear_undo_history()
	editor.add_theme_font_size_override("font_size", 18)
	editor.text_changed.connect(func():
		history.sync(self)
		if editor.get_version() != replacement_version:
			undo_replace.hide()
		_show_score_info())
	editor.text_set.connect(func():
		_clear_error()
		_update_clear_button())
	score_row.size_flags_vertical = SIZE_EXPAND_FILL
	score_row.add_theme_constant_override("separation", 12)
	content.add_child(score_row)
	editor.size_flags_horizontal = SIZE_EXPAND_FILL
	score_row.add_child(editor)
	score_done = _button("确定", _finish_input, true)
	score_done.custom_minimum_size.x = 100
	score_done.hide()
	score_row.add_child(score_done)
	message.custom_minimum_size.y = 22
	message.clip_text = true
	message.add_theme_color_override("font_color", Styles.MODAL_ACCENT)
	content.add_child(status_row)
	message.size_flags_horizontal = SIZE_EXPAND_FILL
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_row.add_child(message)
	var mobile := OS.has_feature("mobile")
	var status_height := 40 if mobile else 36
	clear_score = _button("清空", _clear_input)
	clear_score.tooltip_text = "清空乐谱"
	clear_score.add_theme_color_override("font_color", Styles.MODAL_MUTED)
	clear_score.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	clear_score.custom_minimum_size = Vector2(84, status_height)
	clear_score.add_theme_font_size_override("font_size", 16)
	clear_score.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	from_start = _button("从头开始", _start.bind(false, true), false, status_height)
	from_start.hide()
	status_row.add_child(from_start)
	undo_replace = _button("撤销替换", _undo_replacement, false, status_height)
	undo_replace.hide()
	status_row.add_child(undo_replace)
	status_row.add_child(clear_score)
	status_row.add_child(_button("乐谱库", _open_library, false, status_height))
	_setup_library()
	_update_clear_button()
	var rhythm := HBoxContainer.new()
	rhythm.add_theme_constant_override("separation", 10)
	content.add_child(rhythm)
	compact_hide.append(rhythm)
	count_in.text = "起奏倒计时（4 拍）"
	for option in [space_pause, count_in]:
		option.focus_mode = FOCUS_NONE
		option.custom_minimum_size.y = 38 if mobile else 34
		option.size_flags_horizontal = SIZE_EXPAND_FILL
		option.alignment = HORIZONTAL_ALIGNMENT_CENTER
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var active: bool = state in ["pressed", "hover_pressed"]
			var face := Styles.box(Styles.TEAL if active else Styles.FIELD, 10, Styles.FOCUS if active else Styles.FIELD_EDGE)
			var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
			option.add_theme_color_override(key, Styles.PAPER if active else Styles.MODAL_MUTED)
			face.content_margin_left = 10
			face.content_margin_right = 10
			option.add_theme_stylebox_override(state, face)
		option.tooltip_text = "开始演奏前先数四拍" if option == count_in else ""
		rhythm.add_child(option)
	add_child(click)
	beat.connect(_play_click)
	footer.add_theme_constant_override("separation", 16)
	content.add_child(footer)
	var speed_label := Label.new()
	speed_label.text = "BPM"
	footer.add_child(speed_label)
	var tempo_field := tempo.get_line_edit()
	Styles.modal_text(tempo_field)
	tempo_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	tempo_field.add_theme_stylebox_override("normal", field)
	tempo_field.add_theme_stylebox_override("focus", Styles.box(Color.TRANSPARENT, 12, Styles.FOCUS))
	tempo.min_value = 30
	tempo.step = 1
	tempo.max_value = 300
	tempo.value = example_bpm
	tempo.custom_minimum_size.x = 100
	footer.add_child(tempo)
	tempo.value_changed.connect(func(_value): undo_replace.hide())
	space_pause.toggled.connect(func(_on):
		undo_replace.hide()
		_show_score_info())
	space_pause.text = "空格停顿"
	space_pause.focus_mode = FOCUS_NONE
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(spacer)
	var footer_height := Styles.ACTION_HEIGHT if mobile else 38
	footer.add_child(_button("自动演奏", _start.bind(true), false, footer_height))
	practice_start = _button("开始跟练", _start, true, footer_height)
	footer.add_child(practice_start)
	tempo_done = _button("确定", _finish_input, true)
	tempo_done.custom_minimum_size.x = 100
	tempo_done.hide()
	footer.add_child(tempo_done)
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	update_filters()
	picker.use_native_dialog = true
	picker.title = "导入乐谱"
	picker.file_selected.connect(_load_file)
	add_child(picker)


func _request_composer() -> void:
	if closing or library_layer.visible or picker.visible or score_waiting:
		return
	markers.close()
	if tempo.get_line_edit().has_focus():
		tempo.apply()
	_finish_input()
	history.sync(self)
	compose_requested.emit()


# A visual edit is a single native undo step. The existing file stays attached
# until the user explicitly converts a timestamped source into a metered copy.
func apply_composition(source: String, bpm: int, copy: bool) -> void:
	if copy:
		_install_score({"text": source, "tempo": bpm, "space": false})
	else:
		history.replace(self, source)
		tempo.value = bpm
	replacement_version = editor.get_version()
	undo_replace.show()
	_show_score_info()


func _marker_menu() -> void:
	var popup := markers
	popup.clear()
	for i in MARKERS.size():
		var tag: String = MARKERS[i]
		var key := tag.get_slice(" ", 0).substr(1)
		var bounds: Array = TextScore.LIMITS.get(key, [])
		var hint := "" if bounds.is_empty() else "  %d–%d" % bounds
		if key == "key":
			hint = "  ±1 / ±12 / 0"
		popup.add_item("%s%s    %s" % [tr(MARKER_NAMES[i]), hint, SHORT_MARKERS[i]])
	popup.add_item(tr("延音") + "    ~")


func _insert_marker(index: int) -> void:
	var line := editor.get_caret_line()
	var column := editor.get_caret_column()
	var token: String = "~" if index == SHORT_MARKERS.size() else SHORT_MARKERS[index]
	editor.grab_focus()
	editor.remove_secondary_carets()
	editor.deselect()
	editor.insert_text_at_caret(token)
	if index < SHORT_MARKERS.size() - 1:
		var start := 1 if index == 3 else 2
		var end := token.length() - (2 if index == 3 else 1)
		editor.select(line, column + start, line, column + end)


func _button(caption: String, action: Callable, primary := false, height := Styles.ACTION_HEIGHT) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(146 if primary else 100, height)
	Styles.modal_action(button, primary, true, caption == "删除")
	if caption == "导入乐谱":
		button.tooltip_text = "导入 TXT、Sky JSON 或 MIDI，转换为可编辑的键位谱。"
	button.pressed.connect(action)
	button.set_script(preload("res://src/ui/button_motion.gd"))
	button.connect_motion()
	return button


func update_filters() -> void:
	picker.filters = PackedStringArray(["*.txt,*.json,*.mid,*.midi ; " + tr("乐谱文件"), "*.mid,*.midi ; MIDI", "*.txt,*.json ; " + tr("键位谱与 Sky Music")])


func _clear_error() -> void:
	if marked_line >= 0 and marked_line < editor.get_line_count():
		editor.set_line_background_color(marked_line, Color.TRANSPARENT)
	marked_line = -1


func _update_clear_button() -> void:
	clear_score.disabled = editor.text.is_empty()


func _clear_input() -> void:
	if editor.text.is_empty():
		return
	_clear_error()
	editor.begin_complex_operation()
	editor.remove_secondary_carets()
	editor.select_all()
	editor.delete_selection()
	editor.end_complex_operation()
	editor.scroll_vertical = 0
	_show_score_info()


func _show_score_info() -> void:
	var saved: Dictionary = Library.state(progress.path).get("progress", {}) if progress.matches(self) else {}
	var resume: bool = not saved.is_empty() and saved.step < saved.total
	practice_start.text = "继续跟练" if resume else "开始跟练"
	from_start.visible = resume
	message.tooltip_text = ""
	_update_clear_button()
	_clear_error()
	if not progress.path.is_empty() and not editor.text.is_empty():
		if not progress.matches(self):
			message.text = tr("已修改 · 原进度保留")
		elif resume:
			var bounds := " · %d–%d" % [saved.first + 1, saved.last + 1] if saved.loop else ""
			message.text = "%s  ·  %d/%d  ·  %.2f×%s" % [current_title.left(10), saved.step + 1, saved.total, saved.speed, bounds]
		else:
			message.text = current_title
		message.tooltip_text = current_title
		if _has_take_timing():
			message.tooltip_text += "\n" + tr("步数不变时保留录制节奏，增减步数后按 BPM 演奏。")
		elif editor.text == imported_text and not imported_times.is_empty():
			message.tooltip_text += "\n" + tr("已保留原曲时间，编辑键位后按等间隔演奏。")
		return
	if editor.text == imported_text and not imported_times.is_empty():
		if midi != null:
			message.text = tr("MIDI · 自动变调 · 折叠 %d 音 · 近似 %d 音 · 编辑后等间隔") % [midi.folded, midi.approximated]
		else:
			message.text = "已保留原曲时间，编辑键位后按等间隔演奏。"
		return
	message.text = Texts.description("example", "zh_CN", "示例练习   ·   每拍四格") if not space_pause.button_pressed and editor.text == example_score else ""


func _has_take_timing() -> bool:
	return midi == null and not imported_times.is_empty() and imported_text.begins_with("@concert\n") and editor.text.begins_with("@concert\n")

func warm_up() -> void:
	if visible:
		return
	modulate.a = 0.001
	show()
	await get_tree().process_frame
	await get_tree().process_frame
	if not motion:
		hide()
		modulate.a = 1.0


func _finish_input() -> void:
	if editing_tempo:
		tempo.apply()
	editor.release_focus()
	tempo.get_line_edit().release_focus()
	if OS.has_feature("mobile"):
		DisplayServer.virtual_keyboard_hide()
	_layout_editor(0)


func _fit_keyboard() -> void:
	var height := DisplayServer.virtual_keyboard_get_height() / maxf(0.01, get_screen_transform().get_scale().y)
	if keyboard_ratio >= 0:
		height = keyboard_ratio * size.y
	_layout_editor(height)

func _layout_editor(height: float) -> void:
	if size.y < 1 or size.x < 1:
		return
	height = clampf(height, 0, size.y * 0.90)
	var compact := height >= 1
	if library_layer.visible:
		_layout_library(height)
		return
	var bpm := compact and tempo.get_line_edit().has_focus()
	if is_equal_approx(keyboard_height, height) and size == last_view and bpm == editing_tempo:
		return
	last_view = size
	keyboard_height = height
	editing_tempo = bpm
	for item in compact_hide:
		item.visible = not compact
	score_row.visible = not bpm
	score_done.visible = compact and not bpm
	var host := score_row if score_done.visible else status_row
	if clear_score.get_parent() != host:
		clear_score.reparent(host, false)
		if host == score_row:
			score_row.move_child(clear_score, score_done.get_index())
	footer.visible = not compact or bpm
	for item in footer.get_children():
		item.visible = not compact or item == tempo
	tempo_done.visible = bpm
	tempo.size_flags_horizontal = SIZE_EXPAND_FILL if bpm else SIZE_FILL
	var available := size.y - height
	# Grow only the keyboard layout. Keep the regular score dialog unchanged.
	footer.size_flags_vertical = SIZE_EXPAND_FILL if bpm else SIZE_FILL
	editor.add_theme_font_size_override("font_size", 21 if compact else 18)
	if bpm:
		tempo.get_line_edit().add_theme_font_size_override("font_size", 21)
	else:
		tempo.get_line_edit().remove_theme_font_size_override("font_size")
	var bar_height := 100.0 if bpm else 134.0
	var factor := minf(1.0, minf(size.x / 692.0, available / (bar_height if compact else 458.0)))
	center.scale = Vector2.ONE * factor
	center.offset_right = size.x / factor - size.x
	center.offset_top = maxf(0, available - bar_height * factor) if compact else 0.0
	center.offset_bottom = center.offset_top + (available - center.offset_top) / factor - size.y
	var width := clampf(size.x / factor - 48.0, 676.0, 824.0) if compact else 676.0
	card.custom_minimum_size = Vector2(width, bar_height if compact else 442.0)
	editor.adjust_viewport_to_caret.call_deferred()


func _chromatic() -> bool:
	return pads.any(func(p): return p >= 21)

func present(active: Array, bank := 0, pitch := 0) -> void:
	click.stop_free()
	_marker_menu()
	keyboard_height = -1.0
	set_process(true)
	base_pitch = pitch
	pads = active
	current_bank = bank
	if _refresh_midi():
		_show_score_info()
	if motion:
		motion.kill()
	closing = false
	modulate.a = 0.0
	show()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(self, "modulate:a", 1.0, Styles.OPEN_TIME)
	motion.tween_property(card, "scale", Vector2.ONE, Styles.OPEN_TIME).from(Vector2.ONE * 0.95)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not card.get_global_rect().has_point(event.global_position):
			accept_event()
			if OS.has_feature("mobile"):
				_finish_input()
			else:
				dismiss()


func dismiss() -> void:
	if closing or not visible:
		return
	closing = true
	undo_replace.hide()
	set_process(false)
	if OS.has_feature("mobile"):
		DisplayServer.virtual_keyboard_hide()
	editor.release_focus()
	tempo.get_line_edit().release_focus()
	if motion:
		motion.kill()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_property(self, "modulate:a", 0.0, Styles.CLOSE_TIME)
	motion.tween_property(card, "scale", Vector2.ONE * 0.96, Styles.CLOSE_TIME)
	motion.chain().tween_callback(hide)


func _action(action: StringName) -> void:
	if action == &"import":
		editor.release_focus()
		tempo.get_line_edit().release_focus()
		if OS.has_feature("mobile"):
			DisplayServer.virtual_keyboard_hide()
		if OS.get_name() == "iOS":
			ios_folder = OS.get_environment("GENSHININST_PICKER_DIR")
			if ios_folder.is_empty():
				message.text = "无法打开系统文件选择器，请重试。"
				return
			if score_waiting:
				return
			_poll_score(false)
			var request := FileAccess.open(ios_folder.path_join(".score-request"), FileAccess.WRITE)
			if request:
				request.close()
				score_started = Time.get_ticks_msec()
				score_waiting = true
			else:
				message.text = "无法打开系统文件选择器，请重试。"
			return
		picker.popup_centered_ratio(0.8)
	else:
		if progress.path.is_empty() and editor.text == example_score and not has_draft():
			return
		_offer_score({"text":example_score, "tempo":example_bpm, "space":false, "example":true}, "打开示例")


func has_draft() -> bool:
	history.sync(self)
	if editor.text.strip_edges().is_empty():
		return false
	if progress.path.is_empty():
		return editor.text != example_score or space_pause.button_pressed or tempo.value != example_bpm or not imported_times.is_empty()
	# BPM affects the draft, but a tempo change alone never invalidates practice progress.
	return not progress.matches(self) or tempo.value != progress.saved_bpm


func _offer_score(data: Dictionary, caption: String) -> void:
	if library_layer.visible or closing:
		return
	if tempo.get_line_edit().has_focus():
		tempo.apply()
	if not has_draft():
		_install_score(data)
		return
	# Keep the parsed data, not a temporary iOS file that is released after picking.
	_open_library()
	replacing = true
	library_heading.text = caption
	keep_draft.text = "先保存当前谱"
	keep_draft.show()
	question.text = "当前乐谱有未保存的修改，要替换吗？"
	accept_action.text = caption
	pending_action = func():
		_close_library()
		_install_score(data)
	_layout_library(0)


func _install_score(data: Dictionary, title := "", path := "") -> void:
	var can_undo := not editor.text.is_empty() and (not progress.path.is_empty() or has_draft())
	history.replace(self, data.text)
	midi = data.get("source")
	midi_bytes = data.get("midi", PackedByteArray())
	midi_bank = current_bank
	midi_chromatic = _chromatic()
	imported_text = "" if data.get("example", false) else editor.text
	imported_times = data.get("times", [])
	tempo.value = data.get("tempo", tempo.value)
	space_pause.set_pressed_no_signal(data.get("space", space_pause.button_pressed))
	current_title = title
	progress.attach(path, self)
	replacement_version = editor.get_version()
	undo_replace.visible = can_undo
	_show_score_info()


func _undo_replacement() -> void:
	undo_replace.hide()
	editor.undo()
	history.sync(self)
	_show_score_info()


func _prepare_midi(data: Dictionary) -> bool:
	var source := MidiScore.new()
	if not source.parse(data.midi, MAX_STEPS):
		message.text = source.error
		return false
	var converted := source.arrange(current_bank, MAX_SCORE_CHARS, _chromatic())
	if converted.is_empty():
		message.text = source.error
		return false
	data.text = converted
	data.times = source.times
	data.source = source
	return true


func _refresh_midi() -> bool:
	# Undo can bring back a MIDI score after the player changed instruments.
	if midi == null or editor.text != imported_text or (midi_bank == current_bank and midi_chromatic == _chromatic()):
		return true
	var bound := progress.matches(self)
	var converted := midi.arrange(current_bank, MAX_SCORE_CHARS, _chromatic())
	if converted.is_empty():
		message.text = midi.error
		return false
	if converted != editor.text:
		history.replace(self, converted)
	midi_bank = current_bank
	midi_chromatic = _chromatic()
	imported_text = converted
	if bound:
		progress.snapshot = converted
	return true


func _poll_score(accept: bool) -> void:
	for ext in ["mid","midi","txt","json","cancel","error","unavailable"]:
		var path := ios_folder.path_join(".picked-score." + ext)
		if not FileAccess.file_exists(path):
			continue
		score_waiting = false
		if accept and ext != "cancel":
			if ext == "unavailable":
				message.text = "无法打开系统文件选择器，请重试。"
			elif ext == "error":
				message.text = "请选择不超过 1 MB 的 TXT、JSON 或 MIDI 文件。"
			else:
				_load_file(path)
		DirAccess.remove_absolute(path)
	if accept and score_waiting and Time.get_ticks_msec() - score_started > 3000:
		var pending := ios_folder.path_join(".score-request")
		if FileAccess.file_exists(pending):
			DirAccess.remove_absolute(pending)
			score_waiting = false
			message.text = "无法打开系统文件选择器，请重试。"

func _load_file(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		message.text = "请选择不超过 1 MB 的 TXT、JSON 或 MIDI 文件。"
		return
	var data := file.get_buffer(file.get_length())
	if path.get_extension().to_lower() in ["mid", "midi"] or data.slice(0, 4) == "MThd".to_ascii_buffer():
		var fields := {"midi":data}
		if _prepare_midi(fields):
			_offer_score(fields, "导入乐谱")
		return
	var score := ""
	if data.size() >= 2 and data[0] == 0xFE and data[1] == 0xFF:
		message.text = "仅支持 UTF-8 或带 BOM 的 UTF-16LE 文本文件。"
		return
	if data.size() >= 2 and data[0] == 255 and data[1] == 254:
		score = data.slice(2).get_string_from_utf16()
	else:
		score = data.get_string_from_utf8().trim_prefix("\ufeff")
	if score.strip_edges().is_empty():
		message.text = "文件中没有可读取的谱面。"
		return
	var sky := preload("res://src/score/sky_score.gd").new()
	score = _read_score(score, sky)
	if not score.is_empty():
		if score.length() > MAX_SCORE_CHARS:
			message.text = "谱面过长，请分段练习。"
			return
		var probe := TextScore.new()
		var parsed := probe.parse(score, false, MAX_STEPS)
		if parsed.is_empty():
			message.text = probe.error
			return
		_offer_score({"text":score, "times":sky.times}, "导入乐谱")


func _read_score(source: String, sky: RefCounted) -> String:
	var text := source.trim_prefix("\ufeff").strip_edges()
	# Curly braces also delimit chords. A colon in a later comment does
	# not turn a text score into a Sky Music file.
	var object := text.substr(1).strip_edges() if text.begins_with("[") else text
	if object.begins_with("{") and object.substr(1).strip_edges().begins_with("\""):
		var converted: String = sky.convert(text)
		message.text = sky.error
		return converted
	if text.is_empty():
		message.text = "请输入键位谱。"
	return "" if text.is_empty() else source.trim_prefix("\ufeff")


func _show_error(parser: TextScore) -> void:
	_clear_error()
	message.text = parser.error
	if parser.error_line >= 0:
		var line := parser.error_line
		marked_line = line
		editor.set_line_background_color(line, Color("#f8726138"))
		var col := parser.error_column + int(line == 0 and editor.text.begins_with("\ufeff"))
		editor.remove_secondary_carets()
		editor.set_caret_line(line)
		editor.set_caret_column(col)
		editor.select(line, col, line, col + parser.error_length)
		editor.center_viewport_to_caret()
		editor.center_viewport_to_caret.call_deferred()


func _start(auto_play := false, fresh := false) -> void:
	if closing:
		return
	history.sync(self)
	if not _refresh_midi():
		return
	var score := editor.text
	if score.to_utf8_buffer().size() > MAX_BYTES:
		message.text = "谱面过长，请分段练习。"
		return
	var sky := preload("res://src/score/sky_score.gd").new()
	score = _read_score(score, sky)
	if score.is_empty():
		return
	if score.length() > MAX_SCORE_CHARS or score.to_utf8_buffer().size() > MAX_BYTES:
		message.text = "谱面过长，请分段练习。"
		return
	var times: Array = imported_times if sky.times.is_empty() and editor.text == imported_text else sky.times
	var parser := TextScore.new()
	var parsed := parser.parse(score, space_pause.button_pressed and times.is_empty(), MAX_STEPS)
	if parsed.is_empty():
		_show_error(parser)
		return
	if parsed.size() > MAX_STEPS:
		message.text = "谱面过长，请分段练习。"
		return
	if _has_take_timing() and not space_pause.button_pressed and parsed.size() == imported_times.size():
		times = imported_times
	for notes in parsed:
		for pad in notes:
			if pad >= 21 and pad not in pads:
				message.text = "请开启 12 键模式并选择对应音区的旋律乐器。"
				return
	sections = parser.sections
	base_grid = 4 if parsed == example_steps and not sections[0].has("grid") else 1
	# The included arrangement starts in concert pitch regardless of saved tuning.
	if score == example_score and Texts.content.get("example", {}).get("concert", false):
		for section in sections:
			section["concert"] = true
	# Pitch guides, fingering and playback share one origin. A later
	# @concert or @reset may switch the origin within this score.
	var tuning := base_pitch
	var concert: bool = sections[0].get("concert", false)
	if concert:
		base_pitch = 0
	for i in sections.size():
		var local_concert: bool = sections[i].get("concert", false)
		if concert != local_concert:
			var adjusted := sections[i].duplicate()
			var origin := 0 if local_concert else tuning
			adjusted.transpose = clampi(origin + int(adjusted.get("transpose", 0)), -24, 24) - base_pitch
			adjusted.concert = concert
			sections[i] = adjusted
	var arranged := midi != null and editor.text == imported_text and base_pitch == 0
	if (auto_play or not arranged) and _chromatic() and sections.any(func(s): return s.get("transpose", 0) != 0):
		Fingering.adapt(current_bank, parsed, sections, base_pitch, auto_play)
	# Keep the timing of missing notes, including imported Sky timestamps.
	if tempo.get_line_edit().has_focus():
		tempo.apply()
	base_bpm = tempo.value
	click.stop_free()
	automatic = auto_play
	timestamps = times
	steps = parsed
	required_pads.clear()
	incompatible = false
	if not automatic:
		for chord in steps:
			for note in chord:
				if note in pads:
					required_pads[note] = true
	looping = false
	loop_a = 0
	loop_b = steps.size() - 1
	dismiss()
	if not progress.resume(self, fresh):
		restart()
	else:
		_prepare_count()


func set_speed(value: float) -> void:
	var previous := speed
	speed = clampf(snappedf(value, 0.05), 0.25, 2.0)
	time_left *= previous / speed
	changed.emit()

func set_boundary(first: bool) -> void:
	var at := mini(position_in_score, steps.size() - 1)
	if first:
		loop_a = at
		loop_b = maxi(loop_b, at)
	else:
		loop_b = at
		loop_a = mini(loop_a, at)
	changed.emit()

func reset_range() -> void:
	loop_a = 0
	loop_b = maxi(0, steps.size() - 1)
	changed.emit()

func toggle_loop() -> void:
	looping = not looping
	if looping and (position_in_score < loop_a or position_in_score > loop_b):
		seek(loop_a)
	else:
		changed.emit()

func restart() -> void:
	played_pitch = base_pitch
	paused = false
	seek(loop_a if looping else 0, not looping)
	_prepare_count()

func _available_notes() -> Array:
	# Keep the original targets even during a seek on an incompatible bank.
	return steps[position_in_score].filter(func(pad): return pad in required_pads if incompatible else pad in pads)

func seek(index: int, lead_in := false) -> void:
	if steps.is_empty():
		return
	count_left = 0
	beats_until_tick = 0.0
	position_in_score = clampi(index, 0, steps.size() - 1)
	if position_in_score < loop_a or position_in_score > loop_b:
		looping = false
	pending_audio.clear()
	started = false
	remaining = [] if automatic else _available_notes()
	time_left = 0.0
	if automatic and lead_in and not timestamps.is_empty():
		time_left = timestamps[0] / (1000.0 * speed)
	elif not automatic and remaining.is_empty():
		time_left = step_duration()
	set_process(automatic or remaining.is_empty() or metronome_enabled)
	jumped.emit()
	changed.emit()


func toggle_pause() -> void:
	if position_in_score == steps.size():
		restart()
	else:
		paused = not paused
		changed.emit()


func change_instrument(index: int, active: Array) -> void:
	current_bank = index
	pads = active
	incompatible = required_pads.keys().any(func(note): return note not in active)
	if not steps.is_empty():
		changed.emit()

func stop() -> void:
	count_left = 0
	click.stop()
	progress.finish()
	required_pads.clear()
	incompatible = false
	dragging = false
	pending_audio.clear()
	set_process(false)
	automatic = false
	paused = false
	steps.clear()
	sections.clear()
	remaining.clear()
	position_in_score = 0
	changed.emit()


func guiding() -> bool:
	return not automatic and position_in_score < steps.size()


func target_pitch() -> int:
	return clampi(base_pitch + int(current_section().get("transpose", 0)), -24, 24)


func reset_chord() -> void:
	if guiding() and steps[position_in_score].size() > 1:
		remaining = _available_notes()
		changed.emit()

func release_note(pad: int) -> void:
	if not strict_chords or not guiding():
		return
	var chord: Array = steps[position_in_score]
	if chord.size() > 1 and pad in chord and pad in pads and pad not in remaining:
		remaining.append(pad)
		changed.emit()

func strike(pad: int) -> void:
	if count_left > 0 or incompatible or dragging or automatic or pad not in remaining or played_pitch != target_pitch():
		return
	remaining.erase(pad)
	if remaining.is_empty():
		time_left = 0.0
		_advance()
	changed.emit()


func _advance() -> void:
	position_in_score = loop_a if looping and position_in_score >= loop_b else position_in_score + 1
	remaining = []
	if position_in_score == steps.size():
		set_process(false)
	elif not automatic:
		remaining = _available_notes()
		if remaining.is_empty():
			time_left += step_duration()
		set_process(remaining.is_empty() or metronome_enabled)


func current_section() -> Dictionary:
	return sections[position_in_score] if position_in_score < sections.size() else {}


func step_duration() -> float:
	if automatic and position_in_score + 1 < timestamps.size():
		return (timestamps[position_in_score + 1] - timestamps[position_in_score]) / (1000.0 * speed)
	var section := current_section()
	return (1 + int(section.get("hold", 0))) * 60.0 / (section.get("bpm", base_bpm) * section.get("grid", base_grid) * speed)


func _prepare_count() -> void:
	if count_in.button_pressed:
		count_left = 4
		set_process(true)
		changed.emit()

func _play_click(left: int) -> void:
	click.tick(left == 4)

# Fractional beats keep the phase continuous when the speed changes.
func _rhythm(delta: float) -> float:
	var period := 60.0 / (float(current_section().get("bpm", base_bpm)) * speed)
	if count_left > 0:
		var first := beats_until_tick == 0.0
		if first:
			beats_until_tick = 1.0
		beats_until_tick -= delta / period
		if beats_until_tick > 0.000001:
			if first:
				beat.emit(count_left)
			return 0.0
		# A frame may cross several count-in beats. Only the time after
		# the final beat belongs to the score. Never replay missed clicks.
		var overdue := maxf(0.0, -beats_until_tick)
		var elapsed := 1 + floori(overdue + 0.000001)
		if elapsed < count_left:
			count_left -= elapsed
			beats_until_tick = elapsed - overdue
			beat.emit(count_left)
			changed.emit()
			return 0.0
		delta = maxf(0.0, overdue - (count_left - 1)) * period
		count_left = 0
		beats_until_tick = 0.0
		set_process(automatic or remaining.is_empty() or metronome_enabled)
		changed.emit()
	beats_until_tick -= delta / period
	return delta


func _advance_timed_step() -> void:
	# Only the overshoot belongs to the new tempo. Preserve it before
	# _advance adds the next rest's duration during manual practice.
	var overshoot := time_left
	var previous_bpm: float = current_section().get("bpm", base_bpm)
	_advance()
	if position_in_score < steps.size():
		var next_bpm: float = current_section().get("bpm", base_bpm)
		beats_until_tick += overshoot * (next_bpm - previous_bpm) * speed / 60.0


func _emit_due_beat() -> void:
	if beats_until_tick <= 0.000001:
		beats_until_tick += 1.0 + floorf(-beats_until_tick + 0.000001)
		if metronome_enabled:
			beat.emit(0)

func _process(delta: float) -> void:
	if visible and OS.has_feature("mobile"):
		if not ios_folder.is_empty():
			ios_poll -= delta
			if ios_poll <= 0:
				ios_poll = 0.09
				var frame := ios_folder.path_join(".keyboard-ratio")
				if FileAccess.file_exists(frame):
					keyboard_ratio = FileAccess.get_file_as_string(frame).to_float()
				if score_waiting:
					_poll_score(true)
		_fit_keyboard()
	if visible or paused or dragging or incompatible or steps.is_empty():
		return
	if position_in_score >= steps.size():
		return
	if automatic or count_left > 0 or metronome_enabled:
		delta = _rhythm(delta)
	if count_left > 0:
		return
	if not automatic:
		# Multiple rests can end in one frame. Only the final cursor needs
		# to be drawn or saved, and the first playable note must still wait.
		var skipped := 0
		if remaining.is_empty():
			time_left -= delta
			while time_left <= 0.0 and position_in_score < steps.size() and skipped < MAX_AUTOMATIC_STEPS_PER_FRAME:
				_advance_timed_step()
				skipped += 1
				if not remaining.is_empty():
					break
		if metronome_enabled and position_in_score < steps.size():
			_emit_due_beat()
		if skipped > 0:
			changed.emit()
		return
	# One clock for the queue, instead of decrementing every note each frame.
	# A delay change moves the clock at most half a frame either way.
	if pending_audio.is_empty():
		audio_clock = 0.0
		scheduled_delay = audio_delay
	else:
		var previous_delay := scheduled_delay
		scheduled_delay = move_toward(scheduled_delay, audio_delay, delta * 0.5)
		audio_clock += delta + previous_delay - scheduled_delay
	time_left -= delta
	# Carry frame overshoot into the next interval to avoid accumulating drift.
	var advanced := 0
	while time_left <= 0.0 and position_in_score < steps.size():
		if started:
			if advanced >= MAX_AUTOMATIC_STEPS_PER_FRAME:
				break
			if not looping and position_in_score == steps.size() - 1 and not pending_audio.is_empty():
				break
			_advance_timed_step()
			if position_in_score == steps.size():
				changed.emit()
				return
		var pitch := target_pitch()
		if played_pitch != pitch:
			pitch_changed.emit(played_pitch, pitch)
			played_pitch = pitch
		started = true
		advanced += 1
		var duration := step_duration()
		var notes: Array = steps[position_in_score]
		if not notes.is_empty():
			preview_step.emit(notes)
			# Include any overshoot so dense chords retain their original spacing.
			var section := current_section()
			var hold := int(section.get("hold", 0))
			pending_audio.append({"notes": notes, "section": section, "wait": audio_clock + scheduled_delay + time_left,
				"duration": duration * (hold + section.get("gate", 100) / 100.0) / (1 + hold)})
		time_left += duration
	_emit_due_beat()
	if advanced > 0:
		changed.emit()
	while not pending_audio.is_empty() and pending_audio[0].wait <= audio_clock + 0.000001:
		var item: Dictionary = pending_audio.pop_front()
		play_step.emit(item.notes, item.duration, item.section)

func _setup_library() -> void:
	add_child(library_layer)
	library_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	library_layer.color = Color("#17334280")
	library_layer.mouse_filter = MOUSE_FILTER_STOP
	library_layer.hide()
	library_layer.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			library_layer.accept_event()
			back())
	library_layer.add_child(library_center)
	library_center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	library_center.mouse_filter = MOUSE_FILTER_IGNORE
	library_center.add_child(library)
	library.mouse_filter = MOUSE_FILTER_STOP
	library.resized.connect(func(): library.pivot_offset = library.size / 2)
	library.hide()
	Styles.modal_card(library, true)
	library.custom_minimum_size = LIBRARY_SIZE
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	library.add_child(content)
	library_header = Styles.modal_header("乐谱库", back)
	library_heading = library_header.get_child(0).get_child(0)
	content.add_child(library_header)
	content.add_child(filters)
	filters.add_theme_constant_override("separation", 10)
	search.placeholder_text = "搜索乐谱"
	search.clear_button_enabled = true
	search.size_flags_horizontal = SIZE_EXPAND_FILL
	search.custom_minimum_size.y = 44
	search.text_changed.connect(func(_text): _refresh_titles())
	search.text_submitted.connect(func(_text): _finish_name())
	filters.add_child(search)
	favorites_only = _button("只看收藏", _toggle_filter)
	filters.add_child(favorites_only)
	search_done = _button("确定", _finish_name, true)
	search_done.hide()
	filters.add_child(search_done)
	entry.placeholder_text = "输入存档名称"
	entry.max_length = 40
	entry.size_flags_horizontal = SIZE_EXPAND_FILL
	entry.custom_minimum_size.y = 46
	Styles.modal_entry(entry)
	Styles.modal_entry(search)
	entry.text_submitted.connect(func(_text): _finish_name())
	entry.text_changed.connect(func(_text):
		titles.deselect_all()
		_update_actions())
	field.add_child(entry)
	name_done = _button("确定", _finish_name, true)
	name_done.hide()
	field.add_child(name_done)
	content.add_child(library_body)
	library_body.size_flags_vertical = SIZE_EXPAND_FILL
	library_body.add_theme_constant_override("separation", 12)
	library_body.add_child(Styles.modal_section("已存乐谱"))
	Styles.modal_list(titles)
	titles.custom_minimum_size.y = 94
	titles.size_flags_vertical = SIZE_EXPAND_FILL
	library_body.add_child(titles)
	library_empty.text = "暂无存档，输入名称后即可保存"
	library_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	library_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	library_empty.add_theme_color_override("font_color", Styles.MODAL_MUTED)
	library_empty.size_flags_vertical = SIZE_EXPAND_FILL
	library_body.add_child(library_empty)
	titles.item_selected.connect(func(i):
		entry.text = titles.get_item_metadata(i)
		_update_actions())
	content.add_child(field)
	search.focus_next = search.get_path_to(titles)
	titles.focus_previous = titles.get_path_to(search)
	titles.focus_next = titles.get_path_to(entry)
	entry.focus_previous = entry.get_path_to(titles)
	entry.focus_next = entry.get_path_to(search)
	search.focus_previous = search.get_path_to(entry)
	field.add_theme_constant_override("separation", 10)
	rename_button = _button("重命名", _begin_rename)
	field.add_child(rename_button)
	favorite = _button("收藏", _toggle_favorite)
	field.add_child(favorite)
	actions.add_theme_constant_override("separation", 12)
	content.add_child(actions)
	for caption in ["删除", "读取", "保存"]:
		var button := _button(caption, _request_action.bind(caption), caption == "读取")
		if caption != "删除":
			button.size_flags_horizontal = SIZE_EXPAND_FILL
		archive_actions.append(button)
		actions.add_child(button)
	actions.move_child(archive_actions[1], -1)
	more = _button("更多", _toggle_more)
	actions.add_child(more)
	actions.move_child(more, 0)
	archive_actions[0].hide()
	content.add_child(confirm)
	confirm.hide()
	confirm.size_flags_vertical = SIZE_EXPAND_FILL
	confirm.add_child(Styles.modal_section("确认操作"))
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	question.size_flags_vertical = SIZE_EXPAND_FILL
	question.add_theme_color_override("font_color", Styles.PAPER)
	confirm.add_child(question)
	var choices := HBoxContainer.new()
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation", 16)
	confirm.add_child(choices)
	choices.add_child(_button("取消", back))
	keep_draft = _button("先保存当前谱", _save_first)
	keep_draft.hide()
	choices.add_child(keep_draft)
	accept_action = _button("确定", _accept_archive, true)
	choices.add_child(accept_action)

func _save_first() -> void:
	if keep_draft.text == "先保存当前谱":
		after_save = pending_action
	replacing = false
	library_heading.text = "先保存当前谱" if after_save.is_valid() else "乐谱库"
	back()
	entry.clear()
	titles.deselect_all()
	_update_actions()
	entry.grab_focus()

func _toggle_more() -> void:
	var show_delete := not archive_actions[0].visible
	archive_actions[0].visible = show_delete
	more.text = "收起" if show_delete else "更多"
	archive_actions[2].visible = not show_delete

func _accept_archive() -> void:
	if pending_action.is_valid() and not library_closing and not accept_action.disabled:
		pending_action.call()

func _layout_library(height: float) -> void:
	var compact := height >= 1 and (not pending_action.is_valid() or not rename_source.is_empty())
	var searching := compact and search.has_focus()
	var browsing := not compact and not pending_action.is_valid()
	confirm.visible = pending_action.is_valid() and not compact
	confirm.get_child(0).visible = not replacing
	library_header.visible = not compact
	library_body.visible = browsing
	actions.visible = browsing
	filters.visible = browsing or searching
	favorites_only.visible = not compact
	search_done.visible = searching
	field.visible = not searching and not replacing
	favorite.visible = browsing
	rename_button.visible = browsing
	name_done.visible = compact and not searching
	library.custom_minimum_size.y = 0 if compact else (300 if confirm.visible else LIBRARY_SIZE.y)
	if replacing:
		library.custom_minimum_size.y = 218
	var available := size.y - height
	var factor := minf(1.0, minf(size.x / (LIBRARY_SIZE.x + 32), available / (94.0 if compact else LIBRARY_SIZE.y + 32)))
	library_center.scale = Vector2.ONE * factor
	library_center.offset_right = size.x / factor - size.x
	library_center.offset_top = maxf(0, available - 94 * factor) if compact else 0.0
	library_center.offset_bottom = library_center.offset_top + (available - library_center.offset_top) / factor - size.y

func _finish_name() -> void:
	search.release_focus()
	entry.release_focus()
	_finish_input()

func _update_actions() -> void:
	var title := entry.text.strip_edges()
	var exists := records.has(title)
	favorite.disabled = not exists
	rename_button.disabled = not exists
	favorite.text = "取消收藏" if records.get(title, {}).get("favorite", false) else "收藏"
	if not rename_source.is_empty():
		accept_action.disabled = title.is_empty() or exists
		question.text = "名称已存在" if exists and title != rename_source else "输入新的乐谱名称"
	more.disabled = not exists
	if not exists and archive_actions[0].visible:
		_toggle_more()
	archive_actions[1].text = "打开"
	archive_actions[0].disabled = not exists
	archive_actions[1].disabled = not exists
	archive_actions[2].text = "保存当前谱"
	archive_actions[2].disabled = editor.text.strip_edges().is_empty()

func back() -> void:
	if library_closing:
		return
	if not library.visible:
		dismiss()
	elif name_done.visible or search_done.visible:
		_finish_name()
	elif replacing:
		_close_library()
	elif confirm.visible:
		if not rename_source.is_empty():
			entry.text = rename_source
			entry.release_focus()
		keep_draft.hide()
		confirm.hide()
		pending_action = Callable()
		entry.editable = true
		rename_source = ""
		accept_action.disabled = false
		_layout_library(0)
		_update_actions()
	else:
		_close_library()

func _close_library() -> void:
	if library_closing:
		return
	library_closing = true
	pending_action = Callable()
	after_save = Callable()
	search.release_focus()
	entry.release_focus()
	titles.release_focus()
	if OS.has_feature("mobile"):
		DisplayServer.virtual_keyboard_hide()
	library.process_mode = Node.PROCESS_MODE_DISABLED
	if library_motion:
		library_motion.kill()
	library_motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	library_motion.tween_property(library_layer, "modulate:a", 0.0, Styles.CHILD_CLOSE_TIME)
	library_motion.tween_property(library, "scale", Vector2.ONE * 0.97, Styles.CHILD_CLOSE_TIME)
	library_motion.chain().tween_callback(func():
		library_layer.hide()
		library.hide()
		replacing = false
		keep_draft.hide()
		library_heading.text = "乐谱库"
		confirm.hide()
		entry.editable = true
		card.process_mode = Node.PROCESS_MODE_INHERIT
		library_closing = false)

func _open_library() -> void:
	if library_layer.visible or closing:
		return
	_finish_input()
	markers.close()
	card.process_mode = Node.PROCESS_MODE_DISABLED
	library.process_mode = Node.PROCESS_MODE_INHERIT
	entry.clear()
	search.clear()
	rename_source = ""
	favorites_only.text = "只看收藏"
	only_stars = false
	_reload_records()
	library_layer.modulate.a = 0
	library_layer.show()
	library.show()
	_layout_library(0)
	library_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	library_motion.tween_property(library_layer, "modulate:a", 1.0, Styles.CHILD_OPEN_TIME)
	library_motion.tween_property(library, "scale", Vector2.ONE, Styles.CHILD_OPEN_TIME).from(Vector2.ONE * 0.96)

func _request_action(action: String) -> void:
	if library_closing or confirm.visible:
		return
	var title := entry.text.strip_edges()
	var path := Library.path_for(library_dir, title)
	var exists := FileAccess.file_exists(path)
	if title.is_empty() or (not exists and action != "保存"):
		entry.grab_focus()
		return
	var run := func():
		var next := after_save
		_close_library()
		if not _archive(action, title, path):
			message.text = "存档操作失败，请检查文件和存储空间。"
		elif action == "保存" and next.is_valid():
			next.call()
		elif action != "读取":
			message.text = tr(action) + " ✓  " + title
	if exists and (action != "读取" or has_draft()):
		_finish_name()
		entry.editable = false
		keep_draft.visible = action in ["保存", "读取"]
		keep_draft.text = "另存为" if action == "保存" else "先保存当前谱"
		question.text = {"保存": "覆盖同名存档？", "读取": "读取后将替换编辑中的乐谱，继续吗？", "删除": "删除此存档？此操作无法撤销。"}[action]
		question.text = "「" + title + "」\n" + tr(question.text)
		accept_action.text = "覆盖保存" if action == "保存" else ("打开" if action == "读取" else action)
		pending_action = run
		confirm.show()
		_layout_library(0)
		create_tween().tween_property(confirm, "modulate:a", 1.0, 0.14).from(0.0)
	else:
		run.call()

func _archive(action: String, title: String, path: String) -> bool:
	if action == "删除":
		if not Library.remove(path):
			return false
		history.update_path(path)
		if path == progress.path:
			progress.path = ""
			current_title = ""
			_show_score_info()
		return true
	if action == "保存":
		if editor.text.strip_edges().is_empty() or editor.text.to_utf8_buffer().size() > MAX_BYTES:
			return false
		var fields := {"title": title, "text": editor.text, "tempo": tempo.value, "space": space_pause.button_pressed}
		if editor.text == imported_text:
			fields.times = imported_times
			if midi != null:
				fields.midi = midi_bytes
		elif _has_take_timing() and not space_pause.button_pressed:
			if TextScore.new().parse(editor.text, false, MAX_STEPS).size() == imported_times.size():
				fields.times = imported_times
		var same := path == progress.path and progress.matches(self) and FileAccess.file_exists(path)
		if not Library.save(path, fields):
			return false
		history.update_path(path)
		undo_replace.hide()
		if not same and FileAccess.file_exists(path + ".state"):
			Library.write_state(path, {"favorite": Library.state(path).get("favorite", false)})
		current_title = title
		progress.attach(path, self)
		_show_score_info()
		return true
	var data := Library.read(path, title, MAX_BYTES, MAX_STEPS)
	if data.is_empty():
		return false
	if not data.midi.is_empty() and not _prepare_midi(data):
		return false
	_install_score(data, title, path)
	return true

func _reload_records() -> void:
	records.clear()
	for title in Library.titles(library_dir):
		records[title] = Library.state(Library.path_for(library_dir, title))
	_refresh_titles()

func _refresh_titles() -> void:
	var query := search.text.strip_edges()
	var selected := entry.text.strip_edges()
	titles.clear()
	for starred in [true, false]:
		if only_stars and not starred:
			break
		for title: String in records:
			var record: Dictionary = records[title]
			if record.get("favorite", false) != starred or (not query.is_empty() and title.findn(query) < 0):
				continue
			var caption := title
			var p: Dictionary = record.get("progress", {})
			if not p.is_empty():
				caption += "    ·    " + (tr("已完成") if p.step == p.total else tr("第 %d / %d 步") % [p.step + 1, p.total])
			var i := titles.add_item(("★  " if starred else "") + caption, preload("res://art/key0.svg"))
			titles.set_item_metadata(i, title)
			titles.set_item_tooltip(i, caption)
			if title == selected:
				titles.select(i)
	if records.has(selected) and not titles.is_anything_selected():
		entry.clear()
	titles.get_v_scroll_bar().value = 0
	titles.fixed_icon_size = Vector2i(26, 26)
	titles.visible = titles.item_count > 0
	library_empty.visible = not titles.visible
	library_empty.text = "暂无存档，输入名称后即可保存" if records.is_empty() else ("还没有收藏" if query.is_empty() else "没有匹配的乐谱")
	_update_actions()

func _toggle_filter() -> void:
	only_stars = not only_stars
	favorites_only.text = "显示全部" if only_stars else "只看收藏"
	_refresh_titles()

func _toggle_favorite() -> void:
	var title := entry.text.strip_edges()
	if not records.has(title):
		return
	var record: Dictionary = records[title].duplicate()
	record.favorite = not record.get("favorite", false)
	if Library.write_state(Library.path_for(library_dir, title), record):
		records[title] = record
		_refresh_titles()
	else:
		_close_library()
		message.text = "存档操作失败，请检查文件和存储空间。"

func _begin_rename() -> void:
	rename_source = entry.text.strip_edges()
	if not records.has(rename_source):
		rename_source = ""
		return
	keep_draft.hide()
	accept_action.text = "重命名"
	pending_action = _rename_selected
	confirm.show()
	_layout_library(0)
	_update_actions()
	entry.grab_focus()
	entry.select_all()

func _rename_selected() -> void:
	var title := entry.text.strip_edges()
	if title.is_empty() or records.has(title):
		return
	var old := Library.path_for(library_dir, rename_source)
	if not Library.rename_score(old, title):
		question.text = "存档操作失败，请检查文件和存储空间。"
		return
	history.update_path(old, Library.path_for(library_dir, title), title)
	if progress.path == old:
		progress.path = Library.path_for(library_dir, title)
		current_title = title
		_show_score_info()
	rename_source = ""
	_finish_name()
	back()
	search.clear()
	_reload_records()
	titles.ensure_current_is_visible()
