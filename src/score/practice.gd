extends ColorRect

signal changed
signal pitch_changed(previous: int, target: int)
signal preview_step(notes: Array)
signal play_step(notes: Array, duration: float, section: Dictionary)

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
var space_pause := CheckBox.new()
var tempo := SpinBox.new()
var audio_delay := 0.0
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
const LIBRARY_SIZE := Vector2(508, 372)
var library_layer := ColorRect.new()
var library_center := CenterContainer.new()
var library_motion: Tween
var library_closing := false
var library := PanelContainer.new()
var library_body := VBoxContainer.new()
var library_empty := Label.new()
var library_header: VBoxContainer
var name_done: Button
var archive_actions: Array[Button] = []
var titles := ItemList.new()
var entry := LineEdit.new()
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
	if OS.get_name() == "iOS":
		ios_folder = OS.get_environment("GENSHININST_PICKER_DIR")
	set_process(false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://shaders/about_blur.gdshader")
	material = blur
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	var styles := preload("res://src/ui/drawer_theme.gd")
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	card.mouse_filter = MOUSE_FILTER_STOP
	card.custom_minimum_size = Vector2(676, 442)
	card.resized.connect(func(): card.pivot_offset = card.size / 2)
	center.add_child(card)
	styles.modal_card(card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	card.add_child(content)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	var heading := styles.modal_header("乐谱演奏", dismiss, null, header)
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
	var help := Label.new()
	help.text = "字母或数字 1–7 依次弹，(AS)、[AS]、〖AS〗合奏。每个 ~ 延长一格。\n+1 升八度，-1 降八度。1-2 中间休止一格，1 -2 接低音 2。"
	help.add_theme_constant_override("line_spacing", 3)
	help.add_theme_color_override("font_color", Color("#d2e4e5"))
	content.add_child(help)
	compact_hide.assign([heading, help, status_row])

	var field := styles.box(Color("#0e2b40aa"), 12, Color("#85a9b877"))
	field.set_content_margin_all(15)
	var editor_field := field.duplicate() as StyleBoxFlat
	editor_field.content_margin_top = 10
	editor_field.content_margin_bottom = 0
	editor_field.content_margin_right = 6
	editor.add_theme_stylebox_override("normal", editor_field)
	editor.add_theme_stylebox_override("focus", styles.box(Color.TRANSPARENT, 12, Color("#f2d397")))
	styles.modal_scroll(editor.get_v_scroll_bar())
	editor.add_theme_constant_override("line_spacing", 4)
	var edges := ShaderMaterial.new()
	edges.shader = preload("res://shaders/score_edges.gdshader")
	editor.material = edges
	editor.resized.connect(func(): edges.set_shader_parameter("height", editor.size.y))
	editor.add_theme_color_override("selection_color", Color("#bb4959"))
	editor.scroll_smooth = true
	editor.scroll_v_scroll_speed = 22.0
	editor.clip_contents = true
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.size_flags_vertical = SIZE_EXPAND_FILL
	editor.placeholder_text = "粘贴键位谱或 Sky Music JSON"
	editor.text = example_score
	editor.add_theme_font_size_override("font_size", 18)
	editor.text_changed.connect(_show_score_info)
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
	message.add_theme_color_override("font_color", Color("#ffcf99"))
	content.add_child(status_row)
	message.size_flags_horizontal = SIZE_EXPAND_FILL
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_row.add_child(message)
	clear_score = _button("清空", _clear_input)
	clear_score.tooltip_text = "清空乐谱"
	clear_score.add_theme_color_override("font_color", Color("#bad8dc"))
	clear_score.add_theme_color_override("font_disabled_color", Color("#bad8dc80"))
	clear_score.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	clear_score.custom_minimum_size = Vector2(84, 38)
	clear_score.add_theme_font_size_override("font_size", 16)
	clear_score.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	status_row.add_child(clear_score)
	status_row.add_child(_button("存档", _open_library))
	_setup_library()
	_update_clear_button()
	footer.add_theme_constant_override("separation", 16)
	content.add_child(footer)
	var speed_label := Label.new()
	speed_label.text = "BPM"
	footer.add_child(speed_label)
	var tempo_field := tempo.get_line_edit()
	tempo_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	tempo_field.add_theme_stylebox_override("normal", field)
	tempo_field.add_theme_stylebox_override("focus", styles.box(Color.TRANSPARENT, 12, Color("#f2d397")))
	tempo.min_value = 30
	tempo.step = 1
	tempo.max_value = 300
	tempo.value = example_bpm
	tempo.custom_minimum_size.x = 100
	footer.add_child(tempo)
	space_pause.toggled.connect(func(_on): _show_score_info())
	space_pause.text = "空格停顿"
	space_pause.focus_mode = FOCUS_NONE
	footer.add_child(space_pause)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(spacer)
	footer.add_child(_button("自动演奏", _start.bind(true)))
	footer.add_child(_button("开始跟练", _start, true))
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


func _style_action(button: Button, primary: bool) -> void:
	preload("res://src/ui/drawer_theme.gd").modal_action(button, primary)
	if not primary:
		for state in ["normal", "hover", "pressed", "focus"]:
			var frame := button.get_theme_stylebox(state) as StyleBoxFlat
			frame.set_border_width_all(1)
			frame.border_color = Color("#f8e6b897") if state == "normal" else Color("#ffe4a8")


func _button(caption: String, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(146 if primary else 100, 42)
	_style_action(button, primary)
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
	_update_clear_button()
	_clear_error()
	if editor.text == imported_text and not imported_times.is_empty():
		if midi != null:
			message.text = tr("MIDI · 自动变调 · 折叠 %d 音 · 近似 %d 音 · 编辑后等间隔") % [midi.folded, midi.approximated]
		else:
			message.text = "已保留原曲时间，编辑键位后按等间隔演奏。"
		return
	message.text = Texts.description("example", "zh_CN", "示例练习   ·   每拍四格") if not space_pause.button_pressed and editor.text == example_score else ""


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
	_marker_menu()
	keyboard_height = -1.0
	set_process(true)
	base_pitch = pitch
	pads = active
	current_bank = bank
	if midi != null and editor.text == imported_text and (midi_bank != bank or midi_chromatic != _chromatic()):
		_apply_midi(midi)
	else:
		_show_score_info()
	if motion:
		motion.kill()
	closing = false
	modulate.a = 0.0
	show()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(self, "modulate:a", 1.0, 0.2)
	motion.tween_property(card, "scale", Vector2.ONE, 0.2).from(Vector2.ONE * 0.95)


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
	set_process(false)
	if OS.has_feature("mobile"):
		DisplayServer.virtual_keyboard_hide()
	editor.release_focus()
	tempo.get_line_edit().release_focus()
	if motion:
		motion.kill()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_property(self, "modulate:a", 0.0, 0.16)
	motion.tween_property(card, "scale", Vector2.ONE * 0.96, 0.16)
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
		space_pause.button_pressed = false
		midi = null
		imported_text = ""
		imported_times = []
		editor.text = example_score
		editor.scroll_vertical = 0
		tempo.value = example_bpm
		_show_score_info()


func _apply_midi(source: MidiScore) -> void:
	var converted: String = source.arrange(current_bank, MAX_SCORE_CHARS, _chromatic())
	if converted.is_empty():
		message.text = source.error
		return
	midi = source
	midi_bank = current_bank
	midi_chromatic = _chromatic()
	imported_times = source.times
	imported_text = converted
	editor.text = converted
	editor.scroll_vertical = 0
	_show_score_info()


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
		var source := MidiScore.new()
		if not source.parse(data, MAX_STEPS):
			message.text = source.error
			return
		_apply_midi(source)
		if midi == source:
			midi_bytes = data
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
		var probe := TextScore.new()
		var parsed := probe.parse(score, false, MAX_STEPS)
		if parsed.is_empty():
			if probe.error_line >= 0 and sky.times.is_empty() and score.length() <= MAX_SCORE_CHARS:
				editor.text = score
				_show_error(probe)
			else:
				message.text = probe.error
			return
		midi = null
		imported_text = score
		imported_times = sky.times
		editor.text = score
		editor.scroll_vertical = 0
		_show_score_info()


func _read_score(source: String, sky: RefCounted) -> String:
	var text := source.trim_prefix("\ufeff").strip_edges()
	if (text.begins_with("{") and ":" in text) or (text.begins_with("[") and text.substr(1).strip_edges().begins_with("{")):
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


func _start(auto_play := false) -> void:
	if closing:
		return
	if midi != null and editor.text == imported_text and (midi_bank != current_bank or midi_chromatic != _chromatic()):
		message.text = midi.error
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
	var times: Array = imported_times if editor.text == imported_text else sky.times
	var parser := TextScore.new()
	var parsed := parser.parse(score, space_pause.button_pressed and times.is_empty(), MAX_STEPS)
	if parsed.is_empty():
		_show_error(parser)
		return
	if parsed.size() > MAX_STEPS:
		message.text = "谱面过长，请分段练习。"
		return
	for notes in parsed:
		for pad in notes:
			if pad >= 21 and pad not in pads:
				message.text = "请开启 12 键模式并选择对应音区的旋律乐器。"
				return
	base_grid = 4 if parsed == example_steps else 1
	sections = parser.sections
	# The included arrangement starts in concert pitch regardless of saved tuning.
	if score == example_score and Texts.content.get("example", {}).get("concert", false):
		base_pitch = 0
		for section in sections:
			section["concert"] = true
	var arranged := midi != null and editor.text == imported_text and base_pitch == 0
	if (auto_play or not arranged) and _chromatic() and sections.any(func(s): return s.get("transpose", 0) != 0):
		Fingering.adapt(current_bank, parsed, sections, base_pitch, auto_play)
	# Keep the timing of missing notes, including imported Sky timestamps.
	if tempo.get_line_edit().has_focus():
		tempo.apply()
	base_bpm = tempo.value
	automatic = auto_play
	timestamps = times
	steps = parsed
	looping = false
	loop_a = 0
	loop_b = steps.size() - 1
	dismiss()
	restart()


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

func seek(index: int, lead_in := false) -> void:
	if steps.is_empty():
		return
	position_in_score = clampi(index, 0, steps.size() - 1)
	if position_in_score < loop_a or position_in_score > loop_b:
		looping = false
	pending_audio.clear()
	started = false
	remaining = [] if automatic else steps[position_in_score].filter(func(pad): return pad in pads)
	time_left = 0.0
	if automatic and lead_in and not timestamps.is_empty():
		time_left = timestamps[0] / (1000.0 * speed)
	elif not automatic and remaining.is_empty():
		time_left = step_duration()
	set_process(automatic or remaining.is_empty())
	jumped.emit()
	changed.emit()


func toggle_pause() -> void:
	if position_in_score == steps.size():
		restart()
	else:
		paused = not paused
		changed.emit()


func stop() -> void:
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
		remaining = steps[position_in_score].filter(func(note): return note in pads)
		changed.emit()

func release_note(pad: int) -> void:
	if not strict_chords or not guiding():
		return
	var chord: Array = steps[position_in_score]
	if chord.size() > 1 and pad in chord and pad in pads and pad not in remaining:
		remaining.append(pad)
		changed.emit()

func strike(pad: int) -> void:
	if automatic or pad not in remaining or played_pitch != target_pitch():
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
		remaining = steps[position_in_score].filter(func(pad): return pad in pads)
		if remaining.is_empty():
			time_left += step_duration()
		set_process(remaining.is_empty())


func current_section() -> Dictionary:
	return sections[position_in_score] if position_in_score < sections.size() else {}


func step_duration() -> float:
	if automatic and position_in_score + 1 < timestamps.size():
		return (timestamps[position_in_score + 1] - timestamps[position_in_score]) / (1000.0 * speed)
	var section := current_section()
	return (1 + int(section.get("hold", 0))) * 60.0 / (section.get("bpm", base_bpm) * section.get("grid", base_grid) * speed)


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
	if visible or paused or dragging or steps.is_empty():
		return
	# The score clock freezes both the cursor and queued audio during pause.
	for item in pending_audio:
		item.wait -= delta
	time_left -= delta
	# Carry frame overshoot into the next interval to avoid accumulating drift.
	var advanced := 0
	while time_left <= 0.0 and position_in_score < steps.size():
		if not automatic:
			if advanced >= MAX_AUTOMATIC_STEPS_PER_FRAME:
				return
			advanced += 1
			_advance()
			changed.emit()
			if not remaining.is_empty():
				return
			continue
		if started:
			if advanced >= MAX_AUTOMATIC_STEPS_PER_FRAME:
				break
			if not looping and position_in_score == steps.size() - 1 and not pending_audio.is_empty():
				break
			_advance()
			if position_in_score == steps.size():
				changed.emit()
				return
		var pitch := int(current_section().get("transpose", 0))
		if played_pitch != base_pitch + pitch:
			pitch_changed.emit(played_pitch - base_pitch, pitch)
			played_pitch = base_pitch + pitch
		started = true
		advanced += 1
		var notes: Array = steps[position_in_score]
		if not notes.is_empty():
			preview_step.emit(notes)
			# Include any overshoot so dense chords retain their original spacing.
			var section := current_section()
			var hold := int(section.get("hold", 0))
			pending_audio.append({"notes": notes, "section": section,
				"duration": step_duration() * (hold + section.get("gate", 100) / 100.0) / (1 + hold), "wait": audio_delay + time_left})
		time_left += step_duration()
	if advanced > 0:
		changed.emit()
	while not pending_audio.is_empty() and pending_audio[0].wait <= 0:
		var item: Dictionary = pending_audio.pop_front()
		play_step.emit(item.notes, item.duration, item.section)

func _setup_library() -> void:
	var styles := preload("res://src/ui/drawer_theme.gd")
	add_child(library_layer)
	library_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	library_layer.color = Color("#04172299")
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
	styles.modal_card(library)
	var surface := library.get_theme_stylebox("panel") as StyleBoxFlat
	surface.bg_color = Color("#102f40")
	surface.shadow_color = Color("#02132080")
	surface.shadow_size = 16
	library.custom_minimum_size = LIBRARY_SIZE
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	library.add_child(content)
	library_header = styles.modal_header("乐谱存档", back)
	content.add_child(library_header)
	var field := HBoxContainer.new()
	content.add_child(field)
	entry.placeholder_text = "输入存档名称"
	entry.max_length = 40
	entry.size_flags_horizontal = SIZE_EXPAND_FILL
	entry.custom_minimum_size.y = 46
	entry.add_theme_color_override("font_uneditable_color", styles.PAPER)
	for state in ["normal", "focus", "read_only"]:
		var frame := styles.box(Color("#0e2b40aa"), 12, Color("#f2d397") if state == "focus" else Color("#85a9b877"))
		frame.content_margin_left = 14
		frame.content_margin_right = 14
		entry.add_theme_stylebox_override(state, frame)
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
	library_body.add_child(styles.modal_section("已存乐谱"))
	titles.custom_minimum_size.y = 94
	titles.size_flags_vertical = SIZE_EXPAND_FILL
	var inset := styles.box(Color.TRANSPARENT, 0)
	inset.content_margin_left = 8
	inset.content_margin_right = 14
	titles.add_theme_stylebox_override("panel", inset)
	titles.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		titles.add_theme_stylebox_override(state, styles.box(Color("#287872"), 9))
	titles.add_theme_stylebox_override("hovered", styles.box(Color("#ffffff18"), 9))
	titles.add_theme_constant_override("icon_margin", 10)
	titles.add_theme_constant_override("v_separation", 10)
	styles.modal_scroll(titles.get_v_scroll_bar())
	library_body.add_child(titles)
	entry.focus_next = entry.get_path_to(titles)
	entry.focus_previous = entry.focus_next
	titles.focus_next = titles.get_path_to(entry)
	titles.focus_previous = titles.focus_next
	library_empty.text = "暂无存档，输入名称后即可保存"
	library_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	library_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	library_empty.add_theme_color_override("font_color", Color("#c1dbe0"))
	library_empty.size_flags_vertical = SIZE_EXPAND_FILL
	library_body.add_child(library_empty)
	titles.item_selected.connect(func(i):
		entry.text = titles.get_item_text(i)
		_update_actions())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	library_body.add_child(actions)
	for caption in ["删除", "读取", "保存"]:
		var button := _button(caption, _request_action.bind(caption), caption == "保存")
		if caption == "删除":
			button.add_theme_color_override("font_color", Color("#ffb7a6"))
		else:
			button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_stylebox_override("disabled", styles.box(Color("#ffffff12"), 10))
		button.add_theme_color_override("font_disabled_color", Color("#bed0d377"))
		archive_actions.append(button)
		actions.add_child(button)
	content.add_child(confirm)
	confirm.hide()
	confirm.size_flags_vertical = SIZE_EXPAND_FILL
	confirm.add_child(styles.modal_section("确认操作"))
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	question.size_flags_vertical = SIZE_EXPAND_FILL
	question.add_theme_color_override("font_color", styles.PAPER)
	confirm.add_child(question)
	var choices := HBoxContainer.new()
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.add_theme_constant_override("separation", 16)
	confirm.add_child(choices)
	choices.add_child(_button("取消", back))
	accept_action = _button("确定", _accept_archive, true)
	choices.add_child(accept_action)

func _accept_archive() -> void:
	if pending_action.is_valid() and not library_closing:
		pending_action.call()

func _layout_library(height: float) -> void:
	var compact := height >= 1 and not confirm.visible
	library_header.visible = not compact
	library_body.visible = not compact and not confirm.visible
	name_done.visible = compact
	library.custom_minimum_size.y = 0 if compact else LIBRARY_SIZE.y
	var available := size.y - height
	var factor := minf(1.0, minf(size.x / (LIBRARY_SIZE.x + 32), available / (94.0 if compact else LIBRARY_SIZE.y + 32)))
	library_center.scale = Vector2.ONE * factor
	library_center.offset_right = size.x / factor - size.x
	library_center.offset_top = maxf(0, available - 94 * factor) if compact else 0.0
	library_center.offset_bottom = library_center.offset_top + (available - library_center.offset_top) / factor - size.y

func _finish_name() -> void:
	entry.release_focus()
	_finish_input()

func _update_actions() -> void:
	var title := entry.text.strip_edges()
	var exists := FileAccess.file_exists(library_dir.path_join(title.sha256_text() + ".score"))
	archive_actions[0].disabled = not exists
	archive_actions[1].disabled = not exists
	archive_actions[2].text = "覆盖保存" if exists else "保存"
	archive_actions[2].disabled = title.is_empty() or editor.text.strip_edges().is_empty()

func back() -> void:
	if library_closing:
		return
	if not library.visible:
		dismiss()
	elif confirm.visible:
		confirm.hide()
		pending_action = Callable()
		entry.editable = true
		library_body.show()
	elif name_done.visible:
		_finish_name()
	else:
		_close_library()

func _close_library() -> void:
	if library_closing:
		return
	library_closing = true
	pending_action = Callable()
	entry.release_focus()
	titles.release_focus()
	if OS.has_feature("mobile"):
		DisplayServer.virtual_keyboard_hide()
	library.process_mode = Node.PROCESS_MODE_DISABLED
	if library_motion:
		library_motion.kill()
	library_motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	library_motion.tween_property(library_layer, "modulate:a", 0.0, 0.14)
	library_motion.tween_property(library, "scale", Vector2.ONE * 0.97, 0.14)
	library_motion.chain().tween_callback(func():
		library_layer.hide()
		library.hide()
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
	titles.clear()
	entry.clear()
	if DirAccess.dir_exists_absolute(library_dir):
		for file in DirAccess.get_files_at(library_dir):
			if file.ends_with(".score"):
				var data := ConfigFile.new()
				if data.load(library_dir.path_join(file)) == OK:
					var title := str(data.get_value("score", "title", ""))
					if file == title.sha256_text() + ".score":
						titles.add_item(title, preload("res://art/key0.svg"))
	titles.sort_items_by_text()
	titles.get_v_scroll_bar().value = 0
	titles.fixed_icon_size = Vector2i(26, 26)
	titles.visible = titles.item_count > 0
	library_empty.visible = not titles.visible
	_update_actions()
	library_layer.modulate.a = 0
	library_layer.show()
	library.show()
	_layout_library(0)
	library_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	library_motion.tween_property(library_layer, "modulate:a", 1.0, 0.18)
	library_motion.tween_property(library, "scale", Vector2.ONE, 0.18).from(Vector2.ONE * 0.96)

func _request_action(action: String) -> void:
	if library_closing or confirm.visible:
		return
	var title := entry.text.strip_edges()
	var path := library_dir.path_join(title.sha256_text() + ".score")
	var exists := FileAccess.file_exists(path)
	if title.is_empty() or (not exists and action != "保存"):
		entry.grab_focus()
		return
	var run := func():
		_close_library()
		if not _archive(action, title, path):
			message.text = "存档操作失败，请检查文件和存储空间。"
		elif action != "读取":
			message.text = tr(action) + " ✓  " + title
	if exists:
		_finish_name()
		entry.editable = false
		library_body.hide()
		question.text = {"保存": "覆盖同名存档？", "读取": "读取后将替换编辑中的乐谱，继续吗？", "删除": "删除此存档？此操作无法撤销。"}[action]
		accept_action.text = "覆盖保存" if action == "保存" else action
		pending_action = run
		confirm.show()
		create_tween().tween_property(confirm, "modulate:a", 1.0, 0.14).from(0.0)
	else:
		run.call()

func _archive(action: String, title: String, path: String) -> bool:
	if action == "删除":
		return DirAccess.remove_absolute(path) == OK
	var data := ConfigFile.new()
	if action == "保存":
		if editor.text.strip_edges().is_empty() or editor.text.to_utf8_buffer().size() > MAX_BYTES:
			return false
		if DirAccess.make_dir_recursive_absolute(library_dir) != OK:
			return false
		data.set_value("score", "title", title)
		data.set_value("score", "text", editor.text)
		data.set_value("score", "tempo", tempo.value)
		data.set_value("score", "space", space_pause.button_pressed)
		if editor.text == imported_text:
			data.set_value("score", "times", imported_times)
			if midi != null:
				data.set_value("score", "midi", midi_bytes)
		var temp := path + ".part"
		return data.save(temp) == OK and DirAccess.rename_absolute(temp, path) == OK
	if data.load(path) != OK:
		return false
	var raw: PackedByteArray = data.get_value("score", "midi", PackedByteArray())
	if not raw.is_empty():
		var source := MidiScore.new()
		if not source.parse(raw, MAX_STEPS):
			return false
		_apply_midi(source)
		if midi != source:
			return false
		midi_bytes = raw
	else:
		midi = null
		imported_text = data.get_value("score", "text", "")
		imported_times = data.get_value("score", "times", [])
		editor.text = imported_text
	tempo.value = data.get_value("score", "tempo", 90)
	space_pause.button_pressed = data.get_value("score", "space", false)
	_show_score_info()
	return true
