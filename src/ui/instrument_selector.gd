extends ColorRect

signal confirmed(index: int)

const Instruments = preload("res://src/performance/instruments.gd")
const Styles = preload("res://src/ui/drawer_theme.gd")
const FRAME := preload("res://art/selector_frame.svg")
const ARROW := preload("res://art/selector_arrow.svg")
const FONT := preload("res://zh-cn.ttf")
const DESIGN_SIZE := Vector2(960, 540)
const CREAM := Color("#fff5df")
const MUTED := Color("#c1d5d5")
const GOLD := Color("#e5c68a")
const TITLE_SIZE := 30
const DRAG_STEP := 235.0
const DRAG_THRESHOLD := 12.0
const PAN_STEP := 2.0
const PAN_IDLE_MS := 180
const PAN_REPEAT_MS := 300

var stage := Control.new()
var description_panel := Panel.new()
var description: Label
var confirm_button := Button.new()
var icons: Array[Texture2D] = []
var offset := 0.0
var target := 0
var spin: Tween
var description_motion: Tween
var transition: Tween
var pan_total := 0.0
var pan_time := -1000
var pan_direction := 0
var pan_repeat_at := 0
var precise_wheel_until := 0
var pointer := -2 # -2 is idle, -1 is mouse, nonnegative is a touch index.
var origin := Vector2.ZERO
var start_offset := 0.0
var dragged := false
var closing := false
var title_cache := {}
var guide_start := -1
var guide_keyboard := false
var guide_english := false
var hint: Label
var rings: Array[Panel] = []
var pulse: Tween


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://shaders/about_blur.gdshader")
	material = blur

	var shade := ColorRect.new()
	shade.color = Color("#142e4896")
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(stage)
	stage.size = DESIGN_SIZE
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	stage.draw.connect(_draw_carousel)
	resized.connect(_layout_stage)
	_layout_stage()

	for spec in Instruments.BANKS:
		var file := "vocal.svg" if spec.id == "vocal" else "%s.png" % spec.id
		icons.append(load("res://art/instrument_icons/" + file) as Texture2D)

	var heading := _label("选择音源", 25, CREAM, Rect2(56, 32, 180, 40))
	stage.add_child(heading)
	_icon(preload("res://art/close.svg"), Vector2(890, 49), "返回演奏（Esc）", dismiss)
	_icon(ARROW, Vector2(85, 168), "上一个音源（Q）", step.bind(-1))
	_icon(ARROW, Vector2(875, 168), "下一个音源（E）", step.bind(1)).flip_h = true

	description_panel.position = Vector2(163, 325)
	description_panel.size = Vector2(634, 114)
	description_panel.mouse_filter = MOUSE_FILTER_IGNORE
	description_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	stage.add_child(description_panel)
	description = _label("", 16, CREAM, Rect2(12, 4, 610, 106))
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	description_panel.add_child(description)

	confirm_button.text = "使用音源"
	confirm_button.position = Vector2(379, 452)
	confirm_button.size = Vector2(202, 42)
	confirm_button.focus_mode = FOCUS_NONE
	confirm_button.add_theme_font_size_override("font_size", 18)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		confirm_button.add_theme_color_override(state, Color("#364358"))
	confirm_button.add_theme_stylebox_override("normal", Styles.box(CREAM, 21, GOLD))
	confirm_button.add_theme_stylebox_override("hover", Styles.box(Color.WHITE, 21, GOLD))
	confirm_button.add_theme_stylebox_override("pressed", Styles.box(GOLD, 21))
	confirm_button.add_theme_stylebox_override("disabled", Styles.box(Color("#fff5df34"), 21))
	confirm_button.pressed.connect(_confirm)
	stage.add_child(confirm_button)
	var hint_text := "左右滑动"
	if not OS.has_feature("mobile"):
		hint_text += "   ·   Q / E 切换   ·   空格确认"
	hint = _label(hint_text, 13, MUTED, Rect2(300, 500, 360, 22))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(hint)
	hide()


func _label(value: String, points: int, tint: Color, rect: Rect2) -> Label:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", tint)
	return label


func _icon(texture: Texture2D, center: Vector2, tooltip: String, action: Callable) -> TextureButton:
	var button := TextureButton.new()
	button.texture_normal = texture
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.size = Vector2(44, 44)
	button.position = center - button.size * 0.5
	button.tooltip_text = tooltip
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(action)
	stage.add_child(button)
	return button


func _layout_stage() -> void:
	var factor := minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	stage.scale = Vector2.ONE * factor
	stage.position = (size - DESIGN_SIZE * factor) * 0.5


func begin_guide(keyboard: bool, english: bool) -> void:
	guide_keyboard = keyboard
	guide_english = english
	hint.hide()
	confirm_button.text = "Preview" if english else "试听"
	for rect in [Rect2(49,132,72,72), Rect2(839,132,72,72), Rect2(372,445,216,56)]:
		var ring := Panel.new()
		ring.mouse_filter = MOUSE_FILTER_IGNORE
		ring.position = rect.position
		ring.size = rect.size
		ring.add_theme_stylebox_override("panel", Styles.box(Color.TRANSPARENT, 24, GOLD))
		stage.add_child(ring)
		rings.append(ring)
	pulse = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	for alpha in [0.35, 1.0]:
		pulse.tween_method(func(value: float):
			for ring in rings:
				ring.modulate.a = value, 1.35 - alpha, alpha, 0.65)


func end_guide() -> void:
	if pulse:
		pulse.kill()
	for ring in rings:
		ring.queue_free()
	rings.clear()
	guide_start = -1
	hint.show()
	confirm_button.text = "使用音源"
	description.remove_theme_color_override("font_color")


func _guide_selection() -> void:
	var changed := target != guide_start
	for i in rings.size():
		rings[i].visible = (i == 2) == changed
	description.add_theme_color_override("font_color", GOLD)
	if changed:
		if guide_keyboard:
			description.text = "Press Space or Enter to hear the instrument. Your instrument stays the same." if guide_english else "按空格或回车试听音色。教程会保留原来的乐器。"
		else:
			description.text = "Tap Preview to hear the instrument. Your instrument stays the same." if guide_english else "轻点「试听」，听听音色。教程会保留原来的乐器。"
	elif guide_keyboard:
		description.text = "Use ← → or Q and E to choose another instrument. You can also drag or click the arrows." if guide_english else "按方向键 ← → 或 Q、E 换一件乐器。也可以拖动轮盘或点击两侧箭头。"
	else:
		description.text = "Swipe left or right, or tap either arrow to choose another instrument." if guide_english else "左右滑动轮盘，或轻点两侧箭头，选一件不同的乐器。"


func present(index: int) -> void:
	pan_total = 0.0
	pan_time = -1000
	pan_direction = 0
	precise_wheel_until = 0
	guide_start = -1 if rings.is_empty() else index
	if transition:
		transition.kill()
	closing = false
	pointer = -2
	dragged = false
	target = index
	_set_offset(float(index))
	show()
	modulate.a = 0.0
	_set_description_blend(0.0)
	_reveal_description()
	transition = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	transition.tween_property(self, "modulate:a", 1.0, 0.18)


func warm_up(index: int) -> void:
	# Prime the carousel fonts, icon textures and blur shader before first open.
	if visible:
		return
	target = index
	_set_offset(float(index))
	description.text = Instruments.BANKS[index].description.replace("\n", "")
	_set_description_blend(1.0)
	confirm_button.disabled = target == guide_start
	modulate.a = 0.001
	show()
	await get_tree().process_frame
	await get_tree().process_frame
	if transition != null:
		return
	hide()
	modulate.a = 1.0
	_set_description_blend(0.0)


func dismiss() -> void:
	if closing:
		return
	closing = true
	pointer = -2
	if spin:
		spin.kill()
	if transition:
		transition.kill()
	transition = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	transition.tween_property(self, "modulate:a", 0.0, 0.16)
	transition.tween_callback(hide)


func handle_key(event: InputEventKey) -> void:
	if not event.pressed or event.echo or closing:
		return
	var key := event.physical_keycode if event.physical_keycode else event.keycode
	match key:
		KEY_Q, KEY_LEFT:
			step(-1)
		KEY_E, KEY_RIGHT:
			step(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not dragged and spin and spin.is_running():
				spin.kill()
				_settle()
			_confirm()
		KEY_ESCAPE:
			dismiss()


func step(direction: int) -> void:
	if not closing and pointer == -2:
		_snap_to(target + direction)


func _confirm() -> void:
	if not closing and not _moving() and target != guide_start:
		confirmed.emit(posmod(target, icons.size()))
		dismiss()


func _moving() -> bool:
	return dragged or (spin != null and spin.is_running())


func _snap_to(index: int) -> void:
	if spin:
		spin.kill()
	target = index
	_animate_description(false)
	confirm_button.disabled = true
	var distance := absf(float(target) - offset)
	spin = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	spin.tween_method(_set_offset, offset, float(target), clampf(0.16 + distance * 0.19, 0.18, 0.42))
	spin.tween_callback(_settle)


func _settle() -> void:
	target = posmod(target, icons.size())
	_set_offset(float(target))
	_reveal_description()


func _set_offset(value: float) -> void:
	offset = value
	stage.queue_redraw()


func _reveal_description() -> void:
	var spec: Dictionary = Instruments.BANKS[target]
	if guide_start >= 0:
		_guide_selection()
	else:
		description.text = spec.description.replace("\n", "")
	_animate_description(true)
	confirm_button.disabled = target == guide_start


func _animate_description(reveal: bool) -> void:
	if description_motion:
		description_motion.kill()
	description_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	description_motion.tween_method(_set_description_blend, description_panel.modulate.a,
		1.0 if reveal else 0.0, 0.23 if reveal else 0.12)


func _set_description_blend(blend: float) -> void:
	description_panel.modulate.a = blend
	description_panel.position.y = 325.0 + 17.0 * (1.0 - blend)


func _relative(slot: int) -> float:
	return float(slot) - offset


func _depth(relative: float) -> float:
	return smoothstep(1.45, 0.0, absf(relative))


func _center(relative: float) -> Vector2:
	return Vector2(480.0 + 323.0 * sin(relative * 0.93), 156.0 - 43.0 * (1.0 - _depth(relative)))


func _draw_carousel() -> void:
	if icons.is_empty():
		return
	_draw_turntable()
	stage.draw_colored_polygon(PackedVector2Array([Vector2(470, 322), Vector2(480, 318), Vector2(490, 322), Vector2(480, 326)]), GOLD)
	var center_slot := roundi(offset)
	var far_side := -1 if offset >= float(center_slot) else 1
	for slot in [center_slot + far_side, center_slot - far_side, center_slot]:
		_draw_instrument(slot)


func _draw_turntable() -> void:
	var rim := PackedVector2Array()
	var light := PackedColorArray()
	var glow := PackedColorArray()
	for segment in 97:
		var angle := PI * segment / 96.0
		var depth := sin(angle)
		var strength := smoothstep(0.0, 0.75, depth)
		rim.append(Vector2(480 + 355 * cos(angle), 225 + 97 * depth))
		light.append(Color(CREAM, 0.47 * strength))
		glow.append(Color(GOLD, 0.08 * strength))
	stage.draw_polyline_colors(rim, glow, 6.0, true)
	stage.draw_polyline_colors(rim, light, 1.2, true)


func _draw_instrument(slot: int) -> void:
	var relative := _relative(slot)
	var index := posmod(slot, icons.size())
	var depth := _depth(relative)
	var opacity := lerpf(0.66, 1.0, depth) * (1.0 - smoothstep(1.0, 1.5, absf(relative)))
	var zoom := lerpf(0.55, 1.0, depth)
	var center := _center(relative)
	var accent: Color = Instruments.BANKS[index].color
	stage.draw_set_transform(center, 0.0, Vector2.ONE * zoom)
	var enamel := Color("#182943").lerp(accent, 0.42)
	stage.draw_circle(Vector2(0, 5), 96, Color("#0c182b", opacity * 0.5), true, -1, true)
	stage.draw_circle(Vector2.ZERO, 96, Color(enamel, 1.0 - smoothstep(1.0, 1.5, absf(relative))), true, -1, true)
	stage.draw_texture_rect(FRAME, Rect2(-128, -128, 256, 256), false, Color(1, 1, 1, opacity))
	var icon := icons[index]
	if icon != null:
		var dimensions := icon.get_size()
		dimensions *= 149.0 / maxf(dimensions.x, dimensions.y)
		stage.draw_texture_rect(icon, Rect2(-dimensions * 0.5, dimensions), false, Color(1, 1, 1, opacity))
	stage.draw_set_transform(Vector2.ZERO)
	var english := TranslationServer.get_locale() == "en"
	var width := lerpf(268.0, 414.0, smoothstep(0.72, 1.0, depth))
	var caption_key := "%s:%d" % [TranslationServer.get_locale(), index]
	if not title_cache.has(caption_key):
		var title := tr(Instruments.BANKS[index].name)
		title_cache[caption_key] = [title, FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x]
	var caption: String = title_cache[caption_key][0]
	# Scale one raster size smoothly instead of generating glyphs at every step.
	var factor := lerpf(17.0, 24.0 if english else 30.0, depth) / TITLE_SIZE
	var measured: float = title_cache[caption_key][1]
	factor = minf(factor, width / maxf(1.0, measured))
	stage.draw_set_transform(center + Vector2(0, 8 + 140 * zoom), 0, Vector2.ONE * factor)
	stage.draw_string(FONT, Vector2(-measured * 0.5, 0), caption,
		HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, Color(CREAM, opacity))
	stage.draw_set_transform(Vector2.ZERO)


# One short swipe advances one card. Discard overshoot and momentum during the
# snap, but let a deliberate reversal take effect immediately.
func _scroll_precise(delta: float, now: int) -> void:
	var elapsed := now - pan_time
	pan_time = now
	if elapsed > PAN_IDLE_MS:
		pan_direction = 0
		pan_total = 0.0
	if pan_total * delta < 0.0:
		pan_total = 0.0
	var direction := int(signf(delta))
	var repeating := direction == pan_direction
	if repeating:
		if now < pan_repeat_at:
			return
		# Require sustained travel to repeat. Slow inertial tails fade away.
		pan_total *= 1.0 - float(elapsed) / PAN_IDLE_MS
	pan_total += delta
	if absf(pan_total) >= (PAN_STEP * 2.0 if repeating else PAN_STEP):
		pan_total = 0.0
		pan_direction = direction
		pan_repeat_at = now + PAN_REPEAT_MS
		step(direction)


func scroll_input(event: InputEvent, now := Time.get_ticks_msec()) -> bool:
	if closing or pointer != -2:
		return false
	if event is InputEventPanGesture:
		if absf(event.delta.x) <= maxf(0.04, absf(event.delta.y) * 1.35):
			return false
		_scroll_precise(event.delta.x, now)
		return true
	if event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		var direction: int
		match event.button_index:
			MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_UP:
				direction = -1
			MOUSE_BUTTON_WHEEL_RIGHT, MOUSE_BUTTON_WHEEL_DOWN:
				direction = 1
			_:
				return false
		# A precision scroll can briefly report exactly one notch mid-gesture.
		if event.factor <= 0.0 or (is_equal_approx(event.factor, 1.0) and now >= precise_wheel_until):
			step(direction)
		else:
			precise_wheel_until = now + PAN_IDLE_MS
			_scroll_precise(direction * event.factor * PAN_STEP, now)
		return true
	return false


func _gui_input(event: InputEvent) -> void:
	if closing:
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer_button(-1, event.position, event.pressed)
	elif event is InputEventMouseMotion:
		_pointer_drag(-1, event.position)
	elif event is InputEventScreenTouch:
		_pointer_button(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_pointer_drag(event.index, event.position)


func cancel_drag() -> void:
	if pointer != -2:
		_pointer_button(pointer, Vector2.ZERO, false, true)


func _pointer_button(id: int, point: Vector2, pressed: bool, canceled := false) -> void:
	var local := (point - stage.position) / stage.scale.x
	if pressed and not canceled and pointer == id:
		cancel_drag()
	if pressed and not canceled and pointer == -2 and Rect2(128, 60, 704, 258).has_point(local):
		pointer = id
		origin = local
		start_offset = offset
		dragged = false
	elif (not pressed or canceled) and pointer == id:
		pointer = -2
		if dragged:
			dragged = false
			var delta := offset - start_offset
			var destination := roundi(offset)
			if absf(delta) >= 0.16 and destination == roundi(start_offset):
				destination += 1 if delta > 0.0 else -1
			_snap_to(destination if not canceled else roundi(start_offset))
		elif not canceled and not _moving():
			_pick_card(local)


func _pointer_drag(id: int, point: Vector2) -> void:
	if pointer != id:
		return
	var distance := (point.x - stage.position.x) / stage.scale.x - origin.x
	if not dragged and absf(distance) >= DRAG_THRESHOLD:
		dragged = true
		if spin and spin.is_running():
			spin.kill()
			start_offset = offset
		_animate_description(false)
		confirm_button.disabled = true
	if dragged:
		_set_offset(start_offset - distance / DRAG_STEP)


func _pick_card(point: Vector2) -> void:
	for relative in [0, -1, 1]:
		var center := _center(relative)
		var extent := 100.0 * lerpf(0.55, 1.0, _depth(relative))
		if not Rect2(center - Vector2(extent, extent), Vector2(extent * 2.0, extent * 2.0 + 50.0)).has_point(point):
			continue
		if relative == 0:
			_confirm()
		else:
			step(relative)
		return
