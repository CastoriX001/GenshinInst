extends Control

const Styles = preload("res://src/ui/drawer_theme.gd")
const GOLD := Color("#ffe4a8")
const MINT := Color("#a3eade")
const TITLES := [
	["欢迎来到 GenshinInst", "Welcome to GenshinInst"],
	["拨动琴弦", "Play your first notes"],
	["选择乐器", "Choose an instrument"],
	["移调与延音", "Transpose and sustain"],
	["乐谱演奏", "Play from a score"],
	["塑造音色", "Shape your sound"],
	["你的舞台", "Make it yours"],
	["准备好了吗？", "Ready to play?"]
]
var player
var step := 0
var english := false
var mobile := OS.has_feature("mobile")
var keyboard := not mobile
var taps := 0
var pitch := 0
var closing := false
var previous_page := 0
var previous_group := 0
var previous_process := false
var original_fx: Dictionary
var sound_demo := false
var pedal_slot := -1
var demo_focus := false
var restore_shown := false
var playing: Tween
var movement: Tween
var card_motion: Tween
var layout_motion: Tween
var spotlight := ShaderMaterial.new()
var panel := PanelContainer.new()
var floating_style := StyleBoxEmpty.new()
var fingers := {}
var replay := false
var linked_intro := false
var stack := VBoxContainer.new()
var brand := TextureRect.new()
var heading := Label.new()
var counter := Label.new()
var body := Label.new()
var action := Button.new()
var skip := Button.new()
var back := Button.new()
var forward := Button.new()
var progress := HBoxContainer.new()
var auditioned := false
var focus_a := Rect2()
var focus_b := Rect2()
var destination_a := Rect2()
var destination_b := Rect2()

func _ready() -> void:
	player = get_parent()
	english = TranslationServer.get_locale().begins_with("en")
	previous_page = player.pages.current_tab
	previous_group = player.fx_page.group
	previous_process = player.practice.is_processing()
	player.practice.set_process(false)
	original_fx = player.rack.state.duplicate(true)
	pitch = player._manual_pitch()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 50
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	var background := ColorRect.new()
	spotlight.shader = preload("res://shaders/tutorial.gdshader")
	background.material = spotlight
	background.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build_card()
	resized.connect(_position.call_deferred)
	player.instrument_selector.visibility_changed.connect(_wheel_changed)
	_page(1 if replay else 0)
	modulate.a = 0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.22)


func _t(zh: String, en: String) -> String:
	return en if english else zh


func _build_card() -> void:
	add_child(panel)
	panel.add_theme_stylebox_override("panel", floating_style)
	floating_style.set_content_margin_all(10)
	for label in [heading, body, counter]:
		label.add_theme_color_override("font_shadow_color",Color("#021522ce"))
		label.add_theme_constant_override("shadow_offset_y",2)
		label.add_theme_constant_override("shadow_outline_size",3)
	panel.mouse_filter = MOUSE_FILTER_STOP
	stack.add_theme_constant_override("separation", 12)
	panel.add_child(stack)
	brand.texture = preload("res://art/boot/about_title.svg")
	brand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	brand.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	brand.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	brand.custom_minimum_size.y = 96
	stack.add_child(brand)
	var titles := HBoxContainer.new()
	stack.add_child(titles)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_theme_font_size_override("font_size", 23)
	heading.add_theme_color_override("font_color", GOLD)
	titles.add_child(heading)
	counter.add_theme_font_size_override("font_size", 15)
	counter.add_theme_color_override("font_color", MINT)
	titles.add_child(counter)
	progress.add_theme_constant_override("separation", 5)
	stack.add_child(progress)
	for i in 6:
		var segment := Panel.new()
		segment.size_flags_horizontal = SIZE_EXPAND_FILL
		segment.custom_minimum_size.y = 7
		segment.size_flags_vertical = SIZE_SHRINK_END
		progress.add_child(segment)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", Color("#edf6f4"))
	body.add_theme_font_size_override("font_size", 17)
	body.add_theme_constant_override("line_spacing", 4)
	stack.add_child(body)
	_button(stack, action, _try_action)
	action.add_theme_color_override("font_color", MINT)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	stack.add_child(buttons)
	_button(buttons, skip, _finish.bind(false))
	skip.add_theme_color_override("font_color", Color("#c3d4d8"))
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	buttons.add_child(gap)
	_button(buttons, back, _previous)
	_button(buttons, forward, _next, true)


func _button(parent: Control, button: Button, callback: Callable, primary := false) -> void:
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(118 if primary else 86, 42)
	button.add_theme_font_size_override("font_size", 16)
	Styles.modal_action(button, primary)
	button.pressed.connect(callback)
	parent.add_child(button)


func _page(index: int) -> void:
	if closing:
		return
	_stop_demo()
	step = index
	spotlight.set_shader_parameter("dim", 0.48 if step == 6 else 0.72)
	stack.add_theme_constant_override("separation", 13 if step == 0 else 9)
	if step == 3:
		pitch = player._manual_pitch()
	if step in [5,6]:
		player.pages.current_tab = 4 if step == 5 else 0
		if step == 6:
			player.general_scroll.scroll_vertical = 0
		if step == 5:
			player.fx_page._select_group(4)
		if not player.panel_open:
			player._toggle_settings()
	elif player.panel_open:
		player._toggle_settings()
	brand.visible = step in [0,7]
	progress.visible = not brand.visible
	counter.visible = progress.visible
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if brand.visible else HORIZONTAL_ALIGNMENT_LEFT
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if brand.visible else HORIZONTAL_ALIGNMENT_LEFT
	heading.text = ("" if brand.visible else "✦  ") + TITLES[step][int(english)]
	for i in 6:
		var segment := progress.get_child(i)
		var style := Styles.tab_style(i == step - 1)
		if i < step - 1:
			style = Styles.box(Color("#ffe4a899"), 1)
			segment.custom_minimum_size.y = 3
		else:
			segment.custom_minimum_size.y = 7
		segment.add_theme_stylebox_override("panel", style)
	skip.visible = step != 7
	skip.text = _t("直接演奏", "Play now") if step == 0 else _t("跳过", "Skip")
	back.visible = step > 0
	back.text = _t("上一步", "Back")
	forward.text = _t("下一步  ›", "Next  ›")
	if step == 0:
		forward.text = _t("开始引导", "Start guide")
	elif step == 6:
		forward.text = _t("完成", "Finish")
	elif step == 7:
		forward.text = _t("开始演奏", "Play now")
	_copy()
	if card_motion:
		card_motion.kill()
	_position()
	for segment in progress.get_children():
		segment.scale = Vector2.ONE
	card_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var delay := 0.51 if linked_intro else 0.0
	for item in stack.get_children():
		if linked_intro and item == brand:
			continue
		if not item.visible:
			item.modulate.a = 1.0
			continue
		item.modulate.a = 0.0
		card_motion.tween_property(item, "modulate:a", 1.0, 0.35 if brand.visible else 0.2).set_delay(delay)
		delay += 0.075 if brand.visible else 0.022
	if linked_intro:
		linked_intro = false
	elif brand.visible:
		brand.pivot_offset = Vector2(panel.custom_minimum_size.x * 0.5 - 10, 48)
		card_motion.tween_property(brand, "scale", Vector2.ONE, 0.55).from(Vector2.ONE * 0.88)
	else:
		var bar := progress.get_child(step - 1)
		card_motion.tween_property(bar, "scale:x", 1.0, 0.32).from(0.05)
	# Recheck the wrapped text and drawer geometry only while this page is alive.
	if layout_motion:
		layout_motion.kill()
	layout_motion = create_tween()
	layout_motion.tween_interval(0.04)
	layout_motion.tween_callback(_position)
	if step in [5,6]:
		layout_motion.tween_interval(0.2)
		layout_motion.tween_callback(_position)


func _key(index: int) -> String:
	return player.prefs.key_label(player.prefs.keys[index])


func _copy() -> void:
	counter.text = "%02d  /  06" % step
	action.visible = true
	match step:
		0:
			body.text = _t("用一分钟，弹出第一段旋律。\n随时可以在「演奏设置 → 教程」中重看。", "Play your first notes in about a minute.\nReplay this guide anytime in Settings → Guide.")
			action.text = "简体中文" if english else "English"
		1:
			var keys := PackedStringArray()
			for pad in player.active_pads:
				if pad >= 21:
					continue
				var key := _key(pad)
				if key not in keys:
					keys.append(key)
				if keys.size() == 3:
					break
			counter.text = "%d / 3    ·    01 / 06" % taps
			body.text = _t("轻触三个琴键，也可以按住滑过琴键，试试连奏。", "Tap three notes or slide across the pads to play a phrase.")
			if not player.slide_button.button_pressed:
				body.text = _t("依次轻触三个琴键。想滑奏，可在「常规」开启。", "Tap three pads. Enable Slide to play in General for glissandos.")
			if keyboard:
				body.text = _t("试着按 %s，或点三个琴键。可在「键盘映射」里改键。", "Try %s or click three pads. Change your keys in Bindings.") % "  ·  ".join(keys)
			if player._piano_active():
				body.text = _t("试弹三个音。按住 Shift 加原键，弹右侧半音。", "Play three notes. Hold Shift with a mapped key to play the semitone to its right.") if keyboard else _t("试弹三个音。每排按半音排列，do# 和 re♭ 是同一个音。", "Tap three notes. Each row moves in semitones. C# and D♭ are the same pitch.")
			if taps >= 3:
				body.text = _t("弹得好！你可以继续试奏，或前往下一步。", "Nicely played! Keep playing or go to the next step.")
			action.visible = mobile
			if taps < 3 and keyboard and player._piano_active() and player.prefs.direct_enabled:
				body.text = _t("半音可直接按标注的键，也可按 Shift 加原键。可在「键盘映射」里改键。", "Use the assigned semitone keys or Shift + a note. Customize them in Bindings.")
			action.text = _t("切换到触屏提示", "Show touch tips") if keyboard else _t("我接了实体键盘", "Using a physical keyboard")
		2:
			body.text = _t("轻点上方乐器名称，左右滑动轮盘，选一件乐器试听。", "Tap the name above, swipe the wheel and choose an instrument to preview.")
			if keyboard:
				body.text = _t("点开上方乐器名称，用 ← → 浏览，空格确认试听。教程不会更换当前乐器。", "Open the instrument wheel. Browse with ← → and press Space to preview the sound without changing instruments.")
			if auditioned:
				body.text = _t("听到新音色了吗？可以再选一件试听。当前乐器保持不变。", "Hear the difference? Try another sound anytime. Your instrument stays the same.")
			action.visible = false
		3:
			body.text = _t("内侧加减号调半音，外侧箭头调八度。看琴键音符随调变化，点中间复原，点「延音」延长尾音。", "Watch the notes change. Use −/+ for semitones, arrows for octaves, center to reset and Sustain for longer notes.")
			if keyboard:
				body.text = _t("半音　降低「%s」　升高「%s」\n八度　降低「%s」　升高「%s」\n按「%s」归零，按住「%s」延长尾音。", "Semitone    Down  %s     Up  %s\nOctave         Down  %s     Up  %s\nPress %s to reset. Hold %s for sustain.") % [_key(22),_key(24),_key(21),_key(25),_key(23),_key(26)]
			action.visible = false
		4:
			body.text = _t("点右侧按钮试听。导入乐谱后，可先听自动演奏，再跟着亮起的琴键练习。", "Tap the button on the right to listen. After importing a score, try Auto Play or follow the lit notes.")
			if mobile:
				if keyboard:
					body.text += _t(" 编辑时按键用于输入文字，退出编辑器后再用实体键盘弹奏。", " While editing, keys enter text. Close the editor to play on your physical keyboard.")
				else:
					body.text += _t(" 编辑乐谱或 BPM 时，点键盘上方的「确定」收起软键盘。", " Tap Done above the on-screen keyboard after editing a score or BPM.")
			else:
				body.text += _t(" 支持粘贴键位谱，也可导入 MIDI。", " Paste key notation or import a MIDI file.")
			action.visible = false
		5:
			body.text = _t("点左侧亮框，对比「星海微光」和原声。听听最后一个音之后，高八度的余韵。", "Tap the highlight to alternate between Starlight and the dry sound. Listen for the higher octave as the last note fades.")
			action.text = _t("试听星海微光", "Preview Starlight")
		6:
			body.text = _t("在「常规」切换 12 键和滑奏，上下滑动查看更多设置。开启纯净演奏后，轻点右上方空白处，再点「恢复界面」。", "Toggle 12-key mode and Slide to play in General. Scroll for more settings. In Focus Mode, tap the empty upper right, then Show Controls.")
			if keyboard:
				body.text = _t("在「常规」切换 12 键和滑奏，上下滑动查看更多设置。按 Esc 切换设置，也可退出纯净演奏。", "Toggle 12-key mode and Slide to play in General. Scroll for more settings. Esc toggles settings or exits Focus Mode.")
			action.text = _t("体验纯净演奏", "Try Focus Mode")
		7:
			body.text = _t("愿音乐伴随你的每一段旅程。", "May music follow you on every journey.")
			action.visible = false


func _pad_bounds() -> Rect2:
	if player._piano_active():
		return player.piano.bounds.grow(8)
	var bounds := Rect2(player.centers[player.active_pads[0]], Vector2.ZERO)
	for pad in player.active_pads:
		bounds = bounds.expand(player.centers[pad])
	bounds = bounds.grow(player.radius + 10)
	bounds.size.y += minf(13, maxf(0, size.y - bounds.end.y - 3))
	return bounds


func _position() -> void:
	if not is_inside_tree() or closing:
		return
	spotlight.set_shader_parameter("viewport", size)
	if demo_focus:
		_focus_layout()
		return
	var a := Rect2()
	var b := Rect2()
	var bounds := Rect2(Vector2(12, 12), size - Vector2(24, 24))
	var space := bounds
	match step:
		1:
			a = _pad_bounds()
			space.size.y = a.position.y - 20
		2:
			a = player.instrument_name.get_global_rect().grow(9)
		3:
			a = player.pitch_buttons[-12].get_global_rect().merge(player.pitch_buttons[12].get_global_rect()).grow(10)
			b = player.pedal.get_global_rect().grow(7)
			a.size.y += 13
			b.size.y += 7
		4:
			a = player.practice_button.get_global_rect().grow_individual(8, 3, 8, 8)
			if playing and playing.is_running():
				b = _pad_bounds()
		5,6:
			a = player.fx_page.scenes.get_global_rect().merge(player.fx_page.tabs.get_global_rect()) if step == 5 else player.piano_button.get_global_rect().merge(player.slide_button.get_global_rect())
			# Use the drawer's final location even during its opening animation.
			a.position.x += player.safe_margin - player.drawer.position.x
			a = a.grow(7)
			var left: float = player.safe_margin + 480 * player.panel_scale + 16
			space = Rect2(left, 14, size.x - left - 16, size.y - 28)
			if step == 6:
				b = player.performance_lock.get_global_rect().grow(8)
				space.position.y = b.end.y + 12
				space.size.y = size.y - space.position.y - 12
	if step == 4:
		space.size.x = a.position.x - 28
		space.size.y = maxf(175, _pad_bounds().position.y - 22)
	elif step in [2,3]:
		var top := maxf(a.end.y,b.end.y) + 14
		space = Rect2(16, top, size.x - 32, size.y - top - 14)
	if a != destination_a or b != destination_b:
		_move_light(a, b)
	panel.custom_minimum_size.x = 512 if step in [0,7] else 462
	panel.reset_size()
	var scale_factor := minf(1.0, minf(space.size.x / panel.size.x, space.size.y / panel.size.y))
	panel.scale = Vector2.ONE * maxf(0.1, scale_factor)
	panel.position = (space.get_center() - panel.size * panel.scale / 2).round()
	_shade_copy()


func _shade_copy() -> void:
	var rect := panel.get_global_rect()
	var center := rect.get_center()
	spotlight.set_shader_parameter("copy_area", Vector4(center.x, center.y, rect.size.x * 0.63, rect.size.y * 0.7))


func _move_light(a: Rect2, b: Rect2) -> void:
	destination_a = a
	destination_b = b
	if movement:
		movement.kill()
	var start_a := focus_a if focus_a.has_area() else a
	var start_b := focus_b if focus_b.has_area() else b
	if a.has_area() and a != start_a:
		movement = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		movement.tween_method(func(t: float):
			_light(_blend(start_a, a, t), _blend(start_b, b, t) if b.has_area() else b), 0.0, 1.0, 0.24)
	else:
		_light(a,b)


func _blend(from: Rect2, to: Rect2, t: float) -> Rect2:
	return Rect2(from.position.lerp(to.position, t), from.size.lerp(to.size, t))


func _light(a: Rect2, b: Rect2) -> void:
	focus_a = a
	focus_b = b
	spotlight.set_shader_parameter("focus_a", Vector4(a.position.x,a.position.y,a.size.x,a.size.y))
	spotlight.set_shader_parameter("focus_b", Vector4(b.position.x,b.position.y,b.size.x,b.size.y))


func _previous() -> void:
	_page(maxi(0,step - 1))


func _next() -> void:
	if step == 7:
		_finish(true)
	else:
		_page(step + 1)


func _try_action() -> void:
	if closing:
		return
	match step:
		0:
			player.language_picker.item_selected.emit(0 if english else 1)
			english = not english
			_page(0)
		1:
			keyboard = not keyboard
			_copy()
			_position.call_deferred()
		2:
			player.instrument_selector.begin_guide(keyboard, english)
			player._show_instrument_selector()
		4:
			_phrase()
			_position()
			playing.tween_callback(_end_phrase)
		5:
			sound_demo = not sound_demo
			player._stop_voices()
			var rack = player.rack
			rack.state = rack._scene(rack.SCENES.keys().find("星海微光") if sound_demo else 0)
			rack.apply(true)
			player.fx_page.refresh()
			action.text = _t("对比原声", "Compare dry signal") if sound_demo else _t("试听星海微光", "Preview Starlight")
			_phrase()
		6:
			_focus_preview(true)


func _focus_layout() -> void:
	var area := Rect2(size.x * 0.75, 10, size.x * 0.25 - 16, minf(player.mode_layer.position.y + 86 * player.toolbar.scale.y, size.y * 0.16) - 10)
	if restore_shown:
		area = player.performance_lock.get_global_rect().grow(6)
	destination_a = area
	destination_b = Rect2()
	_light(area, Rect2())
	panel.reset_size()
	panel.scale = Vector2.ONE * minf(1.0, (size.x * 0.7 - 24) / panel.size.x)
	panel.position = Vector2((size.x - panel.size.x * panel.scale.x) * 0.5, 18)
	_shade_copy()


func _focus_preview(active: bool) -> void:
	demo_focus = active
	restore_shown = false
	player.performance_lock.text = "恢复界面" if active else "纯净演奏"
	fingers.clear()
	spotlight.set_shader_parameter("dim", 0.12 if active else 0.48)
	if movement:
		movement.kill()
	player.toolbar.visible = not active
	player.mode_layer.visible = not active
	player.settings_anchor.visible = not active
	player.drawer.visible = not active
	if active:
		body.text = _t("轻点右上角高亮的空白处，找出恢复按钮。也可以按 Esc。", "Tap the highlighted upper right to reveal the button, or press Esc.")
		action.visible = false
		_focus_layout()
	else:
		_copy()
		_position()


func _wheel_changed() -> void:
	visible = not player.instrument_selector.visible
	if visible:
		player.instrument_selector.end_guide()
		_copy()
		_position.call_deferred()


func _note(pad: int, offset := 0, length := 0.35) -> void:
	if closing or pad not in player.active_pads:
		return
	var selection: Vector2i = player._selection(pad, offset)
	if player.samples[selection.x] == null:
		return
	var slot: int = player._strike(pad, player.samples[selection.x], pow(2.0, selection.y / 12.0), player.LEVEL)
	player._fade_voice(slot, 0.26, length)
	player.pulses[pad] = 1.0
	player.set_process(true)


func _end_phrase() -> void:
	playing = null
	_position()


func _phrase() -> void:
	if playing:
		playing.kill()
	playing = create_tween()
	var pads: Array = player.active_pads.filter(func(p): return p < 21)
	for n in [0, 2, 4, 2, 0]:
		var pad: int = pads[(pads.size() / 3 + n) % pads.size()]
		playing.tween_callback(_note.bind(pad, player._manual_pitch()))
		playing.tween_interval(0.25)


func _transpose(change: int) -> void:
	var old := pitch
	pitch = 0 if change == 0 else clampi(pitch + change, -24, 24)
	player.pitch_label.text = player._pitch_name(pitch)
	player._sync_shadow(player.pitch_label)
	player._flash_pitch(old,pitch,change)
	_note(player.active_pads[0], pitch)


func _touch_note(point: Vector2) -> void:
	var pad: int = player._pad_at(point)
	if pad >= 0:
		_strike(pad)


func _strike(pad: int) -> void:
	_note(pad, player._manual_pitch())
	if demo_focus or taps == 3:
		return
	taps += 1
	_copy()
	_position.call_deferred()


func route(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		fingers.erase(event.index)
	if closing:
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		if not event.pressed:
			if code == player.prefs.keys[26] and pedal_slot >= 0:
				player._fade_voice(pedal_slot,0.22)
				pedal_slot = -1
			return
		if event.echo:
			return
		if demo_focus and code == KEY_ESCAPE:
			_focus_preview(false)
			return
		if code == KEY_ESCAPE:
			_finish(false)
			return
		if mobile and not keyboard and step in [1,2,3,4] and code not in [KEY_ENTER, KEY_KP_ENTER, KEY_LEFT, KEY_RIGHT]:
			keyboard = true
			_copy()
			_position.call_deferred()
		if step == 1 or demo_focus:
			var played := false
			for pad in player._keyboard_notes(code, event.shift_pressed):
				_strike(pad)
				played = true
			if played:
				return
		if step == 3:
			var slot: int = player.prefs.keys.find(code, 21)
			if slot == 26:
				var pad: int = player.active_pads[0]
				var selection: Vector2i = player._selection(pad, pitch)
				pedal_slot = player._strike(pad, player.samples[selection.x], pow(2.0,selection.y / 12.0), player.LEVEL)
				player.pulses[pad] = 1.0
				player.set_process(true)
				return
			if slot >= 21:
				_transpose(player.PITCH_STEPS[slot-21])
				return
		match code:
			KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT:
				_next()
			KEY_LEFT:
				_previous()
			KEY_SPACE:
				if step in [2,4,5]:
					_try_action()
				else:
					_next()
	elif event is InputEventScreenTouch:
		if event.pressed and not event.canceled and not panel.get_global_rect().has_point(event.position):
			if step == 1 or demo_focus:
				fingers[event.index] = player._pad_at(event.position)
			get_viewport().set_input_as_handled()
			_tap(event.position)
	elif event is InputEventScreenDrag and player.slide_button.button_pressed and fingers.has(event.index):
		var pad: int = player._pad_at(event.position)
		if pad != fingers[event.index]:
			fingers[event.index] = pad
			if pad >= 0:
				_strike(pad)


func _gui_input(event: InputEvent) -> void:
	if closing or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if event.device != InputEvent.DEVICE_ID_EMULATION:
		_tap(event.position)


func _tap(point: Vector2) -> void:
	# The glowing outline trails the controls while animating. Use the actual
	# destination for hit testing so a fast tap still reaches the new step.
	match step:
		1:
			_touch_note(point)
		2,4,5:
			if destination_a.has_point(point):
				_try_action()
		6:
			if demo_focus and (destination_a.has_point(point) or player.performance_lock.get_global_rect().has_point(point)):
				if restore_shown:
					if player.performance_lock.get_global_rect().has_point(point):
						_focus_preview(false)
				else:
					restore_shown = true
					player.mode_layer.show()
					body.text = _t("现在点「恢复界面」，回到演奏设置。", "Tap Show Controls to return to settings.")
					_focus_layout()
			elif demo_focus:
				_touch_note(point)
			elif destination_b.has_point(point):
				_focus_preview(true)
		3:
			for change in player.pitch_buttons:
				if player.pitch_buttons[change].get_global_rect().has_point(point):
					_transpose(change)
					return
			if destination_b.has_point(point):
				_note(player.active_pads[0], pitch, 1.8)


func cancel_input() -> void:
	fingers.clear()
	if pedal_slot >= 0:
		player._fade_voice(pedal_slot,0.15)
		pedal_slot = -1


func _stop_demo() -> void:
	cancel_input()
	if demo_focus:
		_focus_preview(false)
	player._stop_preview()
	if playing:
		playing.kill()
		playing = null
	if step in [1,3,4,5,6]:
		player._stop_voices()
	if step == 3:
		player._refresh_pitch_label()
	if step == 5:
		sound_demo = false
		player.rack.state = original_fx.duplicate(true)
		player.rack.apply(true)
		player.fx_page.refresh()


func _finish(completed: bool) -> void:
	if closing:
		return
	closing = true
	_stop_demo()
	if player.panel_open:
		player._toggle_settings()
	player.pages.current_tab = previous_page
	player.fx_page._select_group(previous_group)
	player.prefs.config.set_value("player","tutorial_seen",true)
	player._save()
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.2)
	fade.tween_callback(_leave.bind(completed))


func _leave(completed: bool) -> void:
	if previous_process:
		player.practice.set_process(true)
	player.tutorial = null
	if completed:
		var wave: Tween = player.create_tween()
		for pad in player.active_pads:
			wave.tween_callback(player._guide_glow.bind(pad))
			wave.tween_interval(0.03)
	queue_free()
