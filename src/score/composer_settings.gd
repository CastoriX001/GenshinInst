extends PanelContainer

# Settings share the same insertion point as the note strip. Only BPM has a
# default outside the text. The other "start" values are tags on the first step.
const Styles = preload("res://src/ui/drawer_theme.gd")
const Parser = preload("res://src/score/text_score.gd")
const PAGE_SIZE := 12
const DEFAULT_TOP := 306.0
const CAPTIONS := {"bpm": "速度", "transpose": "移调（半音）", "grid": "每拍格数",
	"volume": "音量 (%)", "gate": "音长 (%)"}

var composer
var fields := {}
var start: Button
var here: Button
var done: Button
var concert: Button
var reset: Button
var chromatic: Button
var tags := HBoxContainer.new()
var scroll := ScrollContainer.new()
var previous: Button
var next: Button
var offset := 0
var marker_index := -1
var changing := false


func _button(parent: Control, text: String, action: Callable, main := false) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(102, 36)
	Styles.modal_action(button, main, true)
	button.add_theme_font_size_override("font_size", 15)
	button.pressed.connect(action)
	parent.add_child(button)
	button.set_script(preload("res://src/ui/button_motion.gd"))
	button.connect_motion()
	return button


func _ready() -> void:
	Styles.modal_card(self)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	start = _button(row, "曲首设置", _scope.bind(true))
	here = _button(row, "从这里起", _scope.bind(false))
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(spacer)
	chromatic = _button(row, "12 键模式", _toggle_piano)
	done = _button(row, "返回琴键", close, true)
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 14)
	column.add_child(group)
	for key: String in CAPTIONS:
		var field := VBoxContainer.new()
		field.size_flags_horizontal = SIZE_EXPAND_FILL
		group.add_child(field)
		var caption := Label.new()
		caption.text = CAPTIONS[key]
		caption.add_theme_color_override("font_color", Styles.PAPER)
		caption.add_theme_font_size_override("font_size", 15)
		field.add_child(caption)
		var spin := SpinBox.new()
		var limits: Array = Parser.LIMITS[key]
		spin.min_value = limits[0]
		spin.max_value = limits[1]
		spin.step = 1
		spin.custom_minimum_size = Vector2(108, 38)
		var edit := spin.get_line_edit()
		Styles.modal_entry(edit, true)
		edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
		edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
		spin.value_changed.connect(_set_value.bind(key))
		field.add_child(spin)
		fields[key] = spin
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	column.add_child(bottom)
	previous = _button(bottom, "‹", _page.bind(-PAGE_SIZE))
	previous.custom_minimum_size.x = 38
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 48
	bottom.add_child(scroll)
	scroll.add_child(tags)
	tags.add_theme_constant_override("separation", 5)
	next = _button(bottom, "›", _page.bind(PAGE_SIZE))
	next.custom_minimum_size.x = 38
	concert = _button(bottom, "原调基准", _mark.bind("concert"))
	reset = _button(bottom, "重置标记", _mark.bind("reset"))
	hide()
	set_process(false)


func present(key: String, at_start: bool) -> void:
	composer.stop_preview()
	composer.message.hide()
	marker_index = -1
	show()
	set_process(OS.has_feature("mobile"))
	_scope(at_start)
	if fields.has(key) and not OS.has_feature("mobile"):
		var edit: LineEdit = fields[key].get_line_edit()
		edit.grab_focus()
		edit.select_all()


func _process(_delta: float) -> void:
	var screen: Transform2D = composer.get_screen_transform()
	var height := (DisplayServer.virtual_keyboard_get_height() / maxf(0.01, screen.get_scale().y))
	var bottom: float = (composer.player.size.y - composer.player.toolbar.position.y) / composer.player.toolbar.scale.y
	position.y = clampf(bottom - height - size.y - 8, 4, DEFAULT_TOP)


func finish_input() -> void:
	for spin: SpinBox in fields.values():
		if spin.get_line_edit().has_focus():
			spin.apply()
			spin.get_line_edit().release_focus()
	if OS.has_feature("mobile"):
		DisplayServer.virtual_keyboard_hide()


func close() -> void:
	finish_input()
	set_process(false)
	position.y = DEFAULT_TOP
	hide()
	composer.at_start = false
	composer.refresh()


func _scope(first: bool) -> void:
	finish_input()
	composer.at_start = first
	composer.refresh()


func _set_value(value: float, key: String) -> void:
	# SpinBox normally refreshes its text next frame. Switching scope or
	# pressing Done in the same frame must not reapply the previous value.
	var edit: LineEdit = fields[key].get_line_edit()
	if edit.has_focus() and edit.text != str(int(value)):
		edit.text = str(int(value))
	if not changing and visible:
		composer.set_value(key, int(value))


func _toggle_piano() -> void:
	finish_input()
	var toggle: CheckButton = composer.player.piano_button
	toggle.button_pressed = not toggle.button_pressed


func _mark(key: String) -> void:
	finish_input()
	composer.set_value(key, 1)


func _page(delta: int) -> void:
	offset += delta
	scroll.scroll_horizontal = 0
	refresh()


func _caption(marker: Dictionary) -> String:
	match marker.key:
		"bpm": return "%d BPM" % marker.value
		"grid": return tr("每拍 %d 格") % marker.value
		"volume": return "%s %d%%" % [tr("音量"), marker.value]
		"gate": return "%s %d%%" % [tr("音长"), marker.value]
		"key": return "%s %+d" % [tr("变调键"), marker.value]
		"transpose": return "%s %+d" % [tr("移调"), marker.value]
		"concert": return tr("原调基准")
		_: return tr("重置")


func refresh() -> void:
	var initial: bool = composer.at_start
	var index: int = composer.target()
	var doc = composer.document
	var section: Dictionary = doc.section_at(index)
	Styles.modal_action(start, initial, true)
	Styles.modal_action(here, not initial, true)
	here.text = tr("从第 %d 格起") % (composer.cursor + 1) if composer.cursor < doc.steps.size() else tr("从下一音起")
	here.custom_minimum_size.x = 158
	changing = true
	for key: String in fields:
		var spin: SpinBox = fields[key]
		var global_tempo := initial and key == "bpm"
		spin.value = doc.bpm if global_tempo else section[key]
		if not spin.get_line_edit().has_focus():
			spin.get_line_edit().text = str(int(spin.value))
		spin.get_parent().get_child(0).text = "基础速度" if global_tempo else CAPTIONS[key]
	changing = false
	chromatic.disabled = composer.player.Instruments.BANKS[composer.player.bank].has("hits")
	Styles.modal_action(chromatic, composer.player._piano_active(), true)
	for control in tags.get_children():
		tags.remove_child(control)
		control.queue_free()
	var count: int = doc.markers_count(index)
	if marker_index != index:
		marker_index = index
		offset = 0
		scroll.scroll_horizontal = 0
	offset = clampi(offset, 0, floori(maxi(0, count - 1) / float(PAGE_SIZE)) * PAGE_SIZE)
	previous.visible = count > PAGE_SIZE
	previous.disabled = offset == 0
	next.visible = count > PAGE_SIZE
	next.disabled = offset + PAGE_SIZE >= count
	var marks: Array = doc.markers_at(index, offset, PAGE_SIZE)
	for i in marks.size():
		var chip := _button(tags, _caption(marks[i]) + "  ×", composer.remove_marker.bind(offset + i))
		chip.custom_minimum_size.x = 0
		chip.tooltip_text = "移除此标记"
	if marks.is_empty():
		var inherited := Label.new()
		inherited.text = "此处无标记" if initial else "沿用前面的设置"
		inherited.add_theme_color_override("font_color", Styles.MODAL_MUTED)
		tags.add_child(inherited)
	concert.disabled = section.get("concert", false)
	reset.disabled = count > 0 and doc.markers_at(index, count - 1, 1)[0].key == "reset"
