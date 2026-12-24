extends VBoxContainer

signal edited
const Choice = preload("res://src/ui/glass_choice.gd")
const Rack = preload("res://src/performance/performance_fx.gd")
var rack: Rack
# Display order only. Saved effects retain their original group IDs.
const TAB_ORDER := [0, 1, 3, 4, 2, 5]
var group: int = TAB_ORDER[0]
var master := Button.new()
var scenes := Choice.new()
var save := Button.new()
const Styles = preload("res://src/ui/drawer_theme.gd")
var tab_styles := [Styles.tab_style(false), Styles.tab_style(true)]
var tabs := HBoxContainer.new()
var modules: Array[Button] = []
var enabled := Button.new()
var local := Choice.new()
var sections: Array[VBoxContainer] = []
var controls := []
var readings := []
var sync := Choice.new()
var tempo := Label.new()
var cap_note: Label
var notice := Timer.new()

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	return row

func _button(parent: Control, b: Button, caption: String, width := 0) -> void:
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(width,42)
	if width == 0:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",16)
	if not b is Choice:
		b.text = caption
	parent.add_child(b)

func _label(parent: Control, caption: String, width := 0) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size",16)
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label

func build(model: Rack) -> void:
	rack = model
	add_theme_constant_override("separation",15)
	var top := _row(self)
	_button(top,master,"",96)
	_button(top,scenes,"",0)
	_button(top,save,"保存",78)
	master.toggle_mode = true
	master.pressed.connect(func():
		if master.button_pressed and not rack.state.on.has(true):
			rack.choose_scene(1)
		else:
			rack.state.master = master.button_pressed
			rack.commit()
		_changed())
	scenes.item_selected.connect(func(index):
		rack.choose_scene(index)
		_changed())
	notice.one_shot = true
	add_child(notice)
	notice.timeout.connect(func(): save.text = "保存")
	save.tooltip_text = "保存到全局「我的预设」"
	save.pressed.connect(func():
		rack.config.set_value("fx_user",rack.bank_id,rack.state.duplicate(true))
		_changed()
		save.text = "已保存"
		notice.start(1.2))
	tabs.add_theme_constant_override("separation", 0)
	tabs.draw.connect(_draw_module_bar)
	tabs.sort_children.connect(tabs.queue_redraw)
	add_child(tabs)
	for i in Rack.GROUPS.size():
		var tab := Button.new()
		tab.focus_mode = FOCUS_NONE
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 42
		tab.add_theme_font_size_override("font_size", 14)
		tab.pressed.connect(_select_group.bind(i))
		tabs.add_child(tab)
		modules.append(tab)
		controls.append([])
		readings.append([])
	for position in TAB_ORDER.size():
		tabs.move_child(modules[TAB_ORDER[position]], position)
	var sub := _row(self)
	_button(sub,enabled,"",96)
	enabled.toggle_mode = true
	enabled.pressed.connect(func():
		rack.enable(group,enabled.button_pressed)
		_changed())
	_button(sub,local,"")
	local.item_selected.connect(func(index):
		rack.choose_local(group,index)
		_changed())
	for i in Rack.GROUPS.size():
		var section := VBoxContainer.new()
		section.add_theme_constant_override("separation",9)
		sections.append(section)
		add_child(section)
		var eq_row := _row(section) if i == 2 else null
		for j in Rack.FIELDS[i].size():
			var spec: Array = Rack.FIELDS[i][j]
			var slider: Slider
			var reading: Label
			if i == 2:
				var col := VBoxContainer.new()
				col.size_flags_horizontal = SIZE_EXPAND_FILL
				eq_row.add_child(col)
				reading = _label(col,"")
				slider = VSlider.new()
				slider.custom_minimum_size = Vector2(44,176)
				col.add_child(slider)
				_label(col,spec[0])
			else:
				var line := _row(section)
				var title := _label(line,spec[0],116)
				title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				slider = HSlider.new()
				slider.custom_minimum_size.y = 40
				slider.size_flags_horizontal = SIZE_EXPAND_FILL
				line.add_child(slider)
				reading = _label(line,"",76)
				reading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			reading.add_theme_color_override("font_color",Color("#ffe2a4"))
			slider.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			slider.min_value = spec[1]
			slider.max_value = spec[2]
			slider.step = spec[3]
			slider.focus_mode = FOCUS_NONE
			slider.value_changed.connect(_adjust.bind(i,j))
			controls[i].append(slider)
			readings[i].append(reading)
	var timing := _row(sections[1])
	_label(timing,"节拍同步")
	_button(timing,sync,"")
	timing.add_child(tempo)
	tempo.add_theme_font_size_override("font_size",16)
	for caption in Rack.SYNC:
		sync.add_item(caption)
	sync.item_selected.connect(func(index):
		rack.state.sync = index
		rack.state.local[1] = -1
		rack.enable(1,true)
		_changed())
	cap_note = _label(sections[1],"* 回声间隔上限为 1500 ms")
	_label(sections[2],"增益 dB   ·   频率 Hz")
	_label(sections[0],"衰减时间为估算值")
	_label(sections[4],"仅对混响尾音升高八度")
	_label(sections[5],"声道延迟为零时保留左右声道同步")

func _select_group(index: int) -> void:
	group = index
	refresh()


func _draw_module_bar() -> void:
	if modules.is_empty() or rack.state.is_empty():
		return
	if rack.state.master:
		for i in modules.size():
			if rack.state.on[i]:
				var point := Vector2(modules[i].get_rect().get_center().x, 5)
				tabs.draw_circle(point, 2.4, Color("#94ffe3"), true, -1, true)


func _style_module(index: int) -> void:
	var tab := modules[index]
	tab.text = tr(Rack.GROUPS[index])
	var selected := index == group
	for key in ["normal", "hover", "pressed", "hover_pressed"]:
		tab.add_theme_stylebox_override(key, tab_styles[int(selected)])
	tab.add_theme_color_override("font_color", Color("#ffe4a8") if selected else Color("#d5e6eb"))
	tab.add_theme_color_override("font_hover_color", Color("#fff0c8") if selected else Color.WHITE)
	tab.add_theme_color_override("font_pressed_color", Color("#ffe4a8"))


func _changed() -> void:
	refresh()
	edited.emit()

func _adjust(value: float, i: int, j: int) -> void:
	var already_custom: bool = rack.state.master and rack.state.on[i] and rack.state.local[i] == -1 and scenes.selected == Rack.SCENES.size()+1
	rack.state.values[i][j] = value
	rack.state.local[i] = -1
	rack.enable(i,true)
	if already_custom:
		_update_readings()
		edited.emit()
	else:
		_changed()

func double_click(point: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	for j in controls[group].size():
		var slider: Slider = controls[group][j]
		if slider.editable and slider.get_global_rect().has_point(point):
			slider.value = Rack.PRESETS[group].values()[0][j]
			return true
	return false

func refresh() -> void:
	if rack.bank_id.is_empty():
		return
	var s := rack.state
	master.set_pressed_no_signal(s.master)
	master.text = "FX 开" if s.master else "FX 关"
	enabled.set_pressed_no_signal(s.on[group])
	enabled.text = "已启用" if s.on[group] else "已关闭"
	scenes.clear()
	for caption in Rack.SCENES:
		scenes.add_item(tr(caption))
	scenes.add_item(tr("我的预设"))
	var saved = rack.config.get_value("fx_user",rack.bank_id,{})
	var has_saved := rack.valid(saved)
	scenes.set_item_disabled(Rack.SCENES.size(),not has_saved)
	scenes.add_item(tr("自定义"))
	scenes.set_item_disabled(Rack.SCENES.size()+1,true)
	scenes.select(Rack.SCENES.size() if has_saved and saved == s else (s.scene if s.scene >= 0 else Rack.SCENES.size()+1))
	local.clear()
	for caption in Rack.PRESETS[group]:
		local.add_item(tr(caption))
	local.add_item(tr("自定义"))
	local.set_item_disabled(local.item_count-1,true)
	local.select(s.local[group] if s.local[group] >= 0 else local.item_count-1)
	for i in Rack.GROUPS.size():
		_style_module(i)
		sections[i].visible = i == group
	tabs.queue_redraw()
	_update_readings()

func _update_readings() -> void:
	var s := rack.state
	for j in controls[group].size():
		var spec: Array = Rack.FIELDS[group][j]
		var value: float = s.values[group][j]
		controls[group][j].set_value_no_signal(value)
		readings[group][j].text = ("+" if group == 2 and value > 0 else "") + String.num(value,0 if spec[3] >= 1 else 1) + spec[4]
	if group == 1:
		cap_note.visible = rack.interval() > 1500
		controls[1][1].set_block_signals(true)
		sync.select(s.sync)
		tempo.text = "%d BPM" % rack.bpm
		controls[1][1].editable = s.sync == 0
		if s.sync:
			var ms := rack.interval()
			controls[1][1].max_value = 1500
			controls[1][1].step = 1
			controls[1][1].set_value_no_signal(minf(1500,ms))
			readings[1][1].text = "1500 ms*" if ms > 1500 else "%d ms" % ms
		else:
			controls[1][1].max_value = 1000
			controls[1][1].step = 5
		controls[1][1].set_block_signals(false)
