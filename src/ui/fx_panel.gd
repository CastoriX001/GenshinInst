extends VBoxContainer

signal edited
const Choice = preload("res://src/ui/glass_choice.gd")
const Rack = preload("res://src/performance/performance_fx.gd")
var rack: Rack
var group := 0
var master := Button.new()
var scenes := Choice.new()
var save := Button.new()
var tabs := TabBar.new()
var enabled := Button.new()
var local := Choice.new()
var sections: Array[VBoxContainer] = []
var controls := [[],[],[],[]]
var readings := [[],[],[],[]]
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
	tabs.focus_mode = FOCUS_NONE
	tabs.tab_alignment = TabBar.ALIGNMENT_CENTER
	tabs.add_theme_font_size_override("font_size", 16)
	for state in ["tab_selected", "tab_unselected", "tab_hovered"]:
		var tab := StyleBoxFlat.new()
		tab.bg_color = Color.TRANSPARENT
		tab.content_margin_left = 13
		tab.content_margin_right = 13
		tab.content_margin_top = 5
		tab.content_margin_bottom = 8
		tab.border_width_bottom = 2 if state == "tab_selected" else 1
		tab.border_color = Color("#ffe4a8") if state == "tab_selected" else Color("#ffffff55")
		tabs.add_theme_stylebox_override(state, tab)
	tabs.add_theme_color_override("font_selected_color", Color("#ffe4a8"))
	tabs.add_theme_color_override("font_unselected_color", Color("#d5e6eb"))
	tabs.add_theme_color_override("font_hovered_color", Color.WHITE)
	for caption in Rack.GROUPS:
		tabs.add_tab(tr(caption))
	tabs.tab_changed.connect(func(index):
		group = index
		refresh())
	add_child(tabs)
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
		tabs.set_tab_title(i, ("• " if s.on[i] else "") + tr(Rack.GROUPS[i]))
		sections[i].visible = i == group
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
