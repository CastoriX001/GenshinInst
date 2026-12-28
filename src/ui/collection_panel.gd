extends ColorRect

const Styles = preload("res://src/ui/drawer_theme.gd")
const Profiles = preload("res://src/app/key_profiles.gd")
const Library = preload("res://src/score/score_library.gd")
const Take = preload("res://src/performance/take.gd")
var player
const Banks = preload("res://src/performance/instruments.gd")
var profiles := Profiles.new()
var keys_mode := false
var saved := {}
var selected := ""
var pending := Callable()
var center := CenterContainer.new()
var card := PanelContainer.new()
var body := VBoxContainer.new()
var title_row: VBoxContainer
var list := ItemList.new()
var note := Label.new()
var name_row := HBoxContainer.new()
var entry := LineEdit.new()
var done: Button
var records_row := HBoxContainer.new()
var recovery_row := HBoxContainer.new()
var keys_row := HBoxContainer.new()
var transfer_row := HBoxContainer.new()
var confirm_row := HBoxContainer.new()
var picker := FileDialog.new()
var accept: Button
var motion: Tween
var exporting := false
var actions: Array[Button] = []

func _ready() -> void:
	player = get_parent()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://shaders/about_blur.gdshader")
	material = blur
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	center.add_child(card)
	card.mouse_filter = MOUSE_FILTER_STOP
	Styles.modal_card(card)
	card.resized.connect(func(): card.pivot_offset = card.size / 2)
	card.add_child(body)
	body.add_theme_constant_override("separation", 12)
	title_row = Styles.modal_header("演奏录制", back)
	body.add_child(title_row)
	list.size_flags_vertical = SIZE_EXPAND_FILL
	Styles.modal_list(list, true)
	list.fixed_icon_size = Vector2i(28,28)
	list.item_selected.connect(_select)
	body.add_child(list)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.y = 44
	note.add_theme_font_size_override("font_size", 15)
	note.add_theme_color_override("font_color", Styles.MODAL_ACCENT)
	body.add_child(note)
	for row in [name_row, records_row, recovery_row, keys_row, transfer_row, confirm_row]:
		row.add_theme_constant_override("separation", 10)
		body.add_child(row)
	entry.size_flags_horizontal = SIZE_EXPAND_FILL
	entry.max_length = 40
	entry.placeholder_text = "输入预设名称"
	entry.custom_minimum_size.y = 44
	Styles.modal_entry(entry, true)
	entry.text_changed.connect(func(_s):
		list.deselect_all()
		selected = ""
		_update_buttons())
	entry.text_submitted.connect(func(_s): _finish_input())
	name_row.add_child(entry)
	done = _button(name_row, "确定", _finish_input)
	done.size_flags_horizontal = SIZE_SHRINK_END
	_button(name_row, "保存当前键位", _save_keys, true).size_flags_horizontal = SIZE_SHRINK_END
	_button(records_row, "删除", _delete, false, true)
	_button(records_row, "转为乐谱", _convert, false, true)
	_button(records_row, "回放", _replay, false, true)
	_button(records_row, "开始录制", _record, true)
	_button(keys_row, "删除", _delete, false, true)
	_button(keys_row, "应用预设", _apply_keys, true, true)
	var mobile := OS.has_feature("mobile")
	_button(recovery_row, "放弃录制", _ask_discard)
	_button(recovery_row, "另存到备用目录" if mobile else "另存为", _save_as_take)
	_button(recovery_row, "重试保存", _retry_take, true)
	if not mobile:
		_button(transfer_row, "导入文件", _file.bind(false))
		_button(transfer_row, "导出文件", _file.bind(true), false, true)
	_button(transfer_row, "粘贴导入", _paste_keys)
	_button(transfer_row, "复制导出", _copy_keys, false, true)
	_button(confirm_row, "取消", back)
	accept = _button(confirm_row, "确定", _confirm, true)
	add_child(picker)
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.use_native_dialog = true
	picker.file_selected.connect(_file_selected)
	resized.connect(_layout)
	hide()
	set_process(false)

func _button(row: HBoxContainer, caption: String, action: Callable, primary := false, needs_selection := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(80, Styles.ACTION_HEIGHT)
	button.focus_mode = FOCUS_NONE
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",16)
	Styles.modal_action(button, primary, true, caption in ["删除", "放弃录制"])
	button.pressed.connect(action)
	row.add_child(button)
	button.set_script(preload("res://src/ui/button_motion.gd"))
	button.connect_motion()
	if needs_selection:
		actions.append(button)
	return button

func present(keys: bool, focus_title := "", info := "") -> void:
	keys_mode = keys
	pending = Callable()
	title_row.get_child(0).get_child(0).text = "键位预设" if keys else ("录制待保存" if _recovering() else "演奏录制")
	entry.clear()
	_reload(focus_title)
	if not info.is_empty():
		note.text = tr(info) + ("  ·  " + note.text if not focus_title.is_empty() else "")
	show()
	_layout()
	set_process(OS.has_feature("mobile"))
	if motion:
		motion.kill()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(card,"scale",Vector2.ONE,0.17).from(Vector2.ONE * 0.96)
	motion.tween_property(card,"modulate:a",1.0,0.17).from(0.0)

func _process(_delta: float) -> void:
	_layout()

func _layout() -> void:
	if not visible or size.y < 1:
		return
	var keyboard := DisplayServer.virtual_keyboard_get_height() / maxf(0.01,get_screen_transform().get_scale().y) if entry.has_focus() else 0.0
	var compact := keyboard > 0
	var browsing := not pending.is_valid() and not compact
	var recovering := _recovering()
	title_row.visible = not compact
	list.visible = browsing and not recovering
	note.visible = not compact
	name_row.visible = keys_mode and not pending.is_valid()
	done.visible = compact
	name_row.get_child(2).visible = not compact
	records_row.visible = not keys_mode and browsing and not recovering
	recovery_row.visible = browsing and recovering
	keys_row.visible = keys_mode and browsing
	transfer_row.visible = keys_row.visible
	confirm_row.visible = pending.is_valid()
	var h := 84.0 if compact else (238.0 if pending.is_valid() else (440.0 if keys_mode else 386.0))
	if recovering:
		h = 196.0
	card.custom_minimum_size = Vector2(580,h)
	var available := maxf(1, size.y-keyboard)
	var factor := minf(1.0,minf(size.x/612, available/(h+20)))
	center.scale = Vector2.ONE*factor
	center.offset_right = size.x/factor-size.x
	center.offset_bottom = available/factor-size.y

func _finish_input() -> void:
	entry.release_focus()
	if OS.has_feature("mobile"):
		DisplayServer.virtual_keyboard_hide()
	_layout()

func close() -> void:
	_finish_input()
	set_process(false)
	hide()

func back() -> void:
	if picker.visible:
		return
	if entry.has_focus():
		_finish_input()
	elif pending.is_valid():
		pending = Callable()
		_reload(selected)
		_layout()
	else:
		close()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		back()

func _reload(target := "") -> void:
	list.clear()
	selected = ""
	if _recovering():
		_recovery_note()
		_update_buttons()
		return
	var names: PackedStringArray
	if keys_mode:
		saved = profiles.entries(player.prefs)
		names = PackedStringArray(saved.keys())
		names.sort()
		note.text = "保存当前映射，或导入预设。应用前会备份原键位。"
	else:
		names = player.take.titles()
		note.text = "记录按键、移调、延音与换琴。停止时自动保存到本机。"
	for title in names:
		var i := list.add_item(title,preload("res://art/key0.svg"))
		if title == target or (target.is_empty() and i == 0 and not keys_mode):
			list.select(i)
			_select(i)
	if names.is_empty():
		list.add_item("暂无键位预设" if keys_mode else "暂无录制")
		list.set_item_disabled(0,true)
	_update_buttons()

func _select(i: int) -> void:
	selected = list.get_item_text(i)
	if keys_mode:
		entry.text = selected
	else:
		var rows: Array = player.take.read(selected)
		if rows.is_empty():
			note.text = "录制文件损坏，无法读取。"
		else:
			var seconds := ceili(rows.back()[0] / 1000.0)
			var bank := Banks.saved_index(rows[0][2])
			note.text = "%s  ·  %02d:%02d" % [tr(Banks.BANKS[bank].name), seconds/60, seconds%60]
	_update_buttons()

func _update_buttons() -> void:
	for button in actions:
		button.disabled = selected.is_empty()

func _ask(text: String, caption: String, action: Callable) -> void:
	_finish_input()
	pending = action
	note.text = text
	accept.text = caption
	_layout()

func _confirm() -> void:
	var action := pending
	pending = Callable()
	_layout()
	if action.is_valid():
		action.call()

func _error() -> void:
	note.text = "操作失败，请检查文件格式或存储空间。"

func _record() -> void:
	close()
	player.start_take()

func _recovering() -> bool:
	return not keys_mode and not player.take.pending_title.is_empty()

func _recovery_note(reason := "录制保存失败，请检查存储空间。") -> void:
	note.text = tr(reason) + "\n" + tr("录制暂存在内存中，退出应用后会丢失。")

func _ask_discard() -> void:
	_ask(tr("放弃这次录制？此操作无法撤销。"), "放弃录制", player.discard_take)

func _retry_take() -> void:
	if _recovering() and not player.take.retry_save():
		_recovery_note()

func _save_as_take() -> void:
	if not _recovering():
		return
	if OS.has_feature("mobile"):
		if not player.take.save_elsewhere():
			_recovery_note()
		return
	picker.filters = PackedStringArray(["*.take ; GenshinInst"])
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	picker.current_file = player.take.pending_title + ".take"
	picker.title = "另存为"
	picker.popup_centered_ratio(0.8)

func _replay() -> void:
	var rows: Array = player.take.read(selected)
	if not player.play_take(rows):
		_error()
		return
	close()

func _convert() -> void:
	if player.practice.has_draft():
		_ask(tr("当前乐谱尚未保存。新谱仅存入乐谱库，编辑区保持不变。换琴和踏板效果保留在原录制中。"), "仅存入乐谱库", _make_score)
		return
	_ask(tr("转谱保留音符、起音时间与移调，按当前乐器演奏。踏板、松键和换琴保留在原录制中。新谱存入乐谱库，打开后将替换编辑区。"), "转为乐谱", _make_score)

func _make_score() -> void:
	var fields := Take.to_score(player.take.read(selected))
	if fields.is_empty():
		note.text = "录制无效或过长，无法转谱。"
		return
	var lesson = player.practice
	var base := tr("录制") + " " + selected
	var title := base
	var i := 1
	while FileAccess.file_exists(Library.path_for(lesson.library_dir,title)):
		i += 1
		title = base + " (%d)" % i
	fields.title = title
	var path := Library.path_for(lesson.library_dir,title)
	if not Library.save(path,fields):
		_error()
		return
	if lesson.has_draft():
		note.text = tr("已存入乐谱库") + "  ·  " + title
		return
	if not lesson._archive("读取",title,path):
		_error()
		return
	close()
	lesson.present(player.active_pads,player.bank,player.transpose)

func _delete() -> void:
	_ask(tr("删除此存档？此操作无法撤销。") + "\n" + selected, "删除", _remove_selected)

func _remove_selected() -> void:
	var ok: bool = DirAccess.remove_absolute(profiles.path_for(selected)) == OK if keys_mode else DirAccess.remove_absolute(player.take.path_for(selected)) == OK
	if not ok:
		_error()
		return
	entry.clear()
	_reload()

func _save_keys() -> void:
	_finish_input()
	var title := entry.text.strip_edges()
	if title.is_empty():
		entry.grab_focus()
	elif FileAccess.file_exists(profiles.path_for(title)):
		_ask(tr("覆盖同名存档？") + "\n" + title, "覆盖保存", _write_keys.bind(title))
	else:
		_write_keys(title)

func _write_keys(title: String) -> void:
	var data := Profiles.snapshot(player.prefs,title)
	if Profiles.write(profiles.path_for(title),data):
		_reload(title)
		note.text = "已保存"
	else:
		_error()

func _apply_keys() -> void:
	var prefs = player.prefs
	var backup := Profiles.snapshot(prefs,tr("上次应用前"))
	var target: Dictionary = saved[selected]
	if Profiles.snapshot(prefs,selected) != target:
		var backed_up := false
		for title in saved:
			if Profiles.snapshot(prefs,title) == saved[title]:
				backed_up = true
				break
		if not backed_up and profiles.import_new(backup).is_empty():
			_error()
			return
		player._release_inputs()
		Profiles.apply(target,prefs)
		player.direct_toggle.set_pressed_no_signal(prefs.direct_enabled)
		player._listen(-1)
		player._save()
	close()

func _file(save: bool) -> void:
	_finish_input()
	exporting = save
	picker.filters = PackedStringArray(["*.json ; JSON"])
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
	picker.current_file = "GenshinInst-keys.json" if save else ""
	picker.title = "导出文件" if save else "导入文件"
	picker.popup_centered_ratio(0.8)

func _file_selected(path: String) -> void:
	if not keys_mode:
		if not _recovering():
			return
		if not path.to_lower().ends_with(".take"):
			path += ".take"
		if FileAccess.file_exists(path):
			_recovery_note("文件已存在，请换一个名称。")
		elif player.take.save_elsewhere(path):
			note.text = tr("录制已另存至 %s") % path
		else:
			_recovery_note()
		return
	if exporting:
		if not path.to_lower().ends_with(".json"):
			path += ".json"
			if FileAccess.file_exists(path):
				_error()
				return
		if Profiles.write(path,saved[selected]):
			note.text = "已导出"
		else:
			_error()
	else:
		_import(profiles.read(path,player.prefs))

func _paste_keys() -> void:
	_import(Profiles.decode(DisplayServer.clipboard_get(),player.prefs))

func _copy_keys() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		_error()
		return
	DisplayServer.clipboard_set(JSON.stringify(saved[selected]))
	note.text = "已复制，可在其他设备粘贴导入。"

func _import(data: Dictionary) -> void:
	var title := profiles.import_new(data)
	if title.is_empty():
		_error()
		return
	_reload(title)
	note.text = "已导入，应用后生效。"
