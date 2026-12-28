extends Control

const Styles = preload("res://src/ui/drawer_theme.gd")

signal tempo_changed(bpm: int)
signal follow_changed(enabled: bool)

var lesson
var clock
var icon := Button.new()
var caption := Button.new()
var panel := PanelContainer.new()
var slower := Button.new()
var faster := Button.new()
var action := Button.new()
var speed := Label.new()
var slider := HSlider.new()
var angle := -0.42
var swing: Tween
var direction := 1
var following := false


func _ready() -> void:
	clock = lesson.click
	clock.pulse.connect(_pulse)
	clock.running_changed.connect(refresh)
	position = Vector2(62, 0)
	size = Vector2(168, 50)
	mouse_filter = MOUSE_FILTER_IGNORE
	caption.position = Vector2(23, 4)
	caption.size = Vector2(145, 42)
	caption.focus_mode = FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var face := Styles.box(Color("#123d5470") if state == "normal" else Color("#225464cc"), 21, Color("#fffaf09c"))
		face.content_margin_left = 30
		face.content_margin_right = 24
		caption.add_theme_stylebox_override(state, face)
	caption.pressed.connect(_open_or_toggle)
	caption.draw.connect(_chevron)
	add_child(caption)
	icon.size = Vector2(50, 50)
	icon.focus_mode = FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		icon.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	icon.draw.connect(_draw_icon)
	icon.pressed.connect(toggle)
	icon.mouse_entered.connect(icon.queue_redraw)
	icon.mouse_exited.connect(icon.queue_redraw)
	add_child(icon)
	_build_panel()
	refresh()


func _button(parent: Control, button: Button, text: String, callback: Callable) -> void:
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(43, 38)
	button.add_theme_font_size_override("font_size", 16 if button == action else 21)
	Styles.modal_action(button, button == action, true, false, true)
	button.pressed.connect(callback)
	parent.add_child(button)
	button.set_script(preload("res://src/ui/button_motion.gd"))
	button.connect_motion()


func _build_panel() -> void:
	panel.position = Vector2(-62, 62)
	panel.custom_minimum_size.x = 244
	Styles.modal_card(panel, false, true, true)
	add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	panel.add_child(stack)
	var row := HBoxContainer.new()
	stack.add_child(row)
	_button(row, slower, "−", _adjust.bind(-1))
	speed.size_flags_horizontal = SIZE_EXPAND_FILL
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speed.add_theme_font_size_override("font_size", 21)
	row.add_child(speed)
	_button(row, faster, "+", _adjust.bind(1))
	slider.theme = Theme.new()
	Styles.slider_theme(slider.theme)
	slider.min_value = clock.MIN_BPM
	slider.max_value = clock.MAX_BPM
	slider.step = 1
	slider.value = clock.bpm
	slider.focus_mode = FOCUS_NONE
	slider.scrollable = false
	slider.custom_minimum_size.y = 32
	slider.value_changed.connect(func(value):
		clock.bpm = int(value)
		tempo_changed.emit(clock.bpm)
		refresh())
	stack.add_child(slider)
	_button(stack, action, "", toggle)
	panel.hide()


func _adjust(delta: int) -> void:
	slider.value += delta


func fit(available_width: float) -> void:
	# Keep the tempo panel aligned with the gear when safety margins shrink
	# the space to the left of the instrument switcher.
	var factor := clampf((available_width - 86.0) / size.x, 0.62, 1.0)
	scale = Vector2.ONE * factor
	position.y = (1.0 - factor) * 25.0
	panel.position = Vector2(-position.x, 62.0 - position.y) / factor


func contains(point: Vector2) -> bool:
	return is_visible_in_tree() and (get_global_rect().has_point(point) or
		(panel.visible and panel.get_global_rect().has_point(point)))


func _open_or_toggle() -> void:
	if following:
		toggle()
	else:
		panel.visible = not panel.visible
		caption.queue_redraw()


func set_locked(locked: bool) -> void:
	close()
	for button in [icon, caption]:
		button.mouse_filter = MOUSE_FILTER_IGNORE if locked else MOUSE_FILTER_STOP


func close() -> void:
	if panel.visible:
		panel.hide()
		caption.queue_redraw()


func toggle() -> void:
	if following:
		lesson.metronome_enabled = not lesson.metronome_enabled
		follow_changed.emit(lesson.metronome_enabled)
		refresh()
	elif clock.running:
		clock.stop_free()
	else:
		clock.start_free()


func _enabled() -> bool:
	return lesson.metronome_enabled if following else clock.running


func refresh() -> void:
	following = not lesson.steps.is_empty()
	var finished: bool = following and lesson.position_in_score >= lesson.steps.size()
	if following:
		close()
	var active := _enabled() and not finished
	var bpm: float = lesson.current_section().get("bpm", lesson.base_bpm) * lesson.speed if following else clock.bpm
	caption.text = "%d BPM" % roundi(bpm) if active else tr("节拍器")
	caption.add_theme_font_size_override("font_size", 13 if TranslationServer.get_locale() == "en" and not active else 16)
	caption.add_theme_color_override("font_color", Styles.GOLD if active else Styles.PAPER)
	caption.tooltip_text = "跟随谱面 BPM 和倍率" if following else "调整节拍器速度"
	icon.tooltip_text = "停止打拍" if active else "开始打拍"
	icon.disabled = finished
	caption.disabled = finished
	if finished:
		icon.tooltip_text = "重新演奏后可继续打拍"
		caption.tooltip_text = icon.tooltip_text
	action.text = "停止打拍" if clock.running else "开始打拍"
	speed.text = "%d BPM" % clock.bpm
	slower.disabled = clock.bpm <= clock.MIN_BPM
	faster.disabled = clock.bpm >= clock.MAX_BPM
	if not active:
		if swing:
			swing.kill()
			swing = null
		angle = -0.42
		direction = 1
	icon.queue_redraw()
	caption.queue_redraw()


func _pulse() -> void:
	if not _enabled() or not is_visible_in_tree():
		return
	if swing:
		swing.kill()
	swing = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var bpm: float = lesson.current_section().get("bpm", lesson.base_bpm) * lesson.speed if following else clock.bpm
	swing.tween_method(_swing_to, angle, 0.52 * direction, minf(0.35, 42.0 / bpm))
	direction *= -1


func _swing_to(value: float) -> void:
	angle = value
	icon.queue_redraw()


func _chevron() -> void:
	if following:
		return
	var y := 3 if panel.visible else -3
	var c := Vector2(130, 21)
	caption.draw_polyline(PackedVector2Array([c + Vector2(-5, y), c - Vector2(0, y), c + Vector2(5, y)]), Styles.PAPER, 2.5, true)


func _draw_icon() -> void:
	var center := Vector2(25, 25)
	var active := _enabled() and not icon.disabled
	var ink := Styles.PAPER if active else Color("#388e8d")
	var fill := Styles.TEAL if active else Color("#fff9ef")
	icon.draw_circle(center, 24.8, fill, true, -1, true)
	icon.draw_arc(center, 21, 0, TAU, 56, Styles.GOLD if active else Color("#efe8d8"), 1.7, true)
	var body := PackedVector2Array([Vector2(14, 36), Vector2(21, 14), Vector2(29, 14), Vector2(36, 36), Vector2(14, 36)])
	icon.draw_polyline(body, ink, 2.8, true)
	var base := Vector2(25, 32)
	var axis := Vector2.UP.rotated(angle)
	icon.draw_line(base, base + axis * 23, fill, 5, true)
	icon.draw_line(base, base + axis * 23, ink, 2.6, true)
	var weight := base + axis * 16
	icon.draw_line(weight - axis.orthogonal() * 4, weight + axis.orthogonal() * 4, Styles.GOLD if active else ink, 4, true)
	if icon.is_hovered() and not OS.has_feature("mobile"):
		icon.draw_arc(center, 24, 0, TAU, 56, Styles.GOLD, 2, true)
