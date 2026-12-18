extends Button

signal item_selected(index: int)
const Styles = preload("res://src/ui/drawer_theme.gd")
var action_caption := ""
var popup_width := 222.0
var entries := PackedStringArray()
var inactive := {}
var selected := -1
var item_count: int:
	get: return entries.size()
var layer: CanvasLayer
var shade: Control
var drag_distance := 0.0
var scroll_origin := 0
var dragging := false

func _ready() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	clip_text = true
	for state in ["normal", "hover", "pressed"]:
		var source: String = "normal" if state == "hover" and OS.has_feature("mobile") else state
		var style := get_theme_stylebox(source, "OptionButton").duplicate()
		if not action_caption.is_empty():
			style = Styles.box(Color("#f4eedf") if state == "normal" else Color("#e0f0e9"), 12, Color("#ded2bb"))
			style.content_margin_left = 12
			add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Styles.INK)
		style.content_margin_right = 34
		add_theme_stylebox_override(state, style)
	Styles.press_feedback(self)
	pressed.connect(open)
	visibility_changed.connect(close)
	get_viewport().size_changed.connect(close)

func _draw() -> void:
	var point := Vector2(size.x - 20, size.y / 2)
	draw_polyline(PackedVector2Array([point + Vector2(-5,-2), point + Vector2(0,3), point + Vector2(5,-2)]), Color.WHITE if is_pressed() else Styles.TEAL, 2, true)

func clear() -> void:
	close()
	entries.clear()
	inactive.clear()
	select(-1)

func add_item(caption: String) -> void:
	entries.append(caption)
	if selected < 0:
		select(0)

func set_item_text(index: int, caption: String) -> void:
	entries[index] = caption
	if selected == index:
		text = caption

func set_item_disabled(index: int, off: bool) -> void:
	inactive[index] = off

func select(index: int) -> void:
	selected = index
	if not action_caption.is_empty():
		selected = -1
		text = action_caption
		return
	text = entries[index] if index >= 0 else ""

func close() -> void:
	if layer:
		shade.remove_from_group("choice_overlay")
		shade = null
		dragging = false
		layer.hide()
		layer.queue_free()
		layer = null

# Button captures the pointer until release, including touch-emulated mouse events.
func _row_input(event: InputEvent, scroll: ScrollContainer) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_distance = 0.0
			scroll_origin = scroll.scroll_vertical
			dragging = false
		else:
			_clear_drag.call_deferred()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		drag_distance -= event.relative.y
		var distance := drag_distance
		if dragging or absf(distance) >= scroll.scroll_deadzone:
			dragging = true
			scroll.scroll_vertical = scroll_origin + roundi(distance)


func _clear_drag() -> void:
	dragging = false


func _choose(index: int) -> void:
	if dragging:
		return
	close()
	select(index)
	item_selected.emit(index)

func open() -> void:
	if layer or entries.is_empty() or not is_visible_in_tree():
		return
	layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	shade = Control.new()
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.add_to_group("choice_overlay")
	shade.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			shade.accept_event()
			close())
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	shade.add_child(copy)
	var panel := ColorRect.new()
	shade.add_child(panel)
	var scale_factor := get_global_transform().get_scale().x
	var view := get_viewport_rect().size / scale_factor
	var anchor := get_global_rect()
	var start := anchor.position / scale_factor
	var below := start.y + size.y + 5
	var room := view.y - below - 8
	var above := start.y - 13
	var height := minf(mini(item_count, 10) * 42 + 14, maxf(room, above))
	var width := minf(view.x - 16, maxf(size.x, popup_width))
	var y := below if room >= height else start.y - height - 5
	panel.position = Vector2(clampf(start.x, 8, view.x - width - 8), y) * scale_factor
	panel.size = Vector2(width, height)
	panel.scale = Vector2.ONE * scale_factor
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/dropdown_glass.gdshader")
	glass.set_shader_parameter("extent", panel.size)
	panel.material = glass
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = not OS.has_feature("mobile")
	scroll.scroll_deadzone = 8
	panel.add_child(scroll)
	scroll.position = Vector2(6, 6)
	scroll.size = panel.size - Vector2(12, 12)
	Styles.modal_scroll(scroll.get_v_scroll_bar())
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	scroll.add_child(list)
	for i in item_count:
		var row := Button.new()
		row.gui_input.connect(_row_input.bind(scroll))
		if OS.has_feature("mobile"):
			row.focus_mode = Control.FOCUS_NONE
		row.text = entries[i]
		row.alignment = alignment
		row.disabled = inactive.get(i, false)
		row.clip_text = true
		if i != selected:
			row.add_theme_color_override("font_shadow_color", Color("#143244ab"))
			row.add_theme_constant_override("shadow_outline_size", 2)
		row.custom_minimum_size.y = 42
		row.add_theme_font_override("font", preload("res://zh-cn.ttf"))
		row.add_theme_font_size_override("font_size", 16)
		row.add_theme_stylebox_override("normal", Styles.box(Color("#fffaf0c9") if i == selected else Color.TRANSPARENT, 8))
		row.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		for state in ["hover", "pressed", "focus"]:
			row.add_theme_stylebox_override(state, Styles.box(Color("#fffaefe6"), 8))
			row.add_theme_color_override("font_" + state + "_color", Styles.TEAL)
		row.add_theme_color_override("font_color", Styles.TEAL if i == selected else Styles.PAPER)
		row.add_theme_color_override("font_disabled_color", Color(Styles.PAPER, 0.55))
		for state in ["normal","hover","pressed","disabled","focus"]:
			row.get_theme_stylebox(state).content_margin_left = 11
		Styles.press_feedback(row)
		row.pressed.connect(_choose.bind(i))
		list.add_child(row)
		if i == selected:
			scroll.ensure_control_visible.call_deferred(row)
			if not row.disabled and not OS.has_feature("mobile"):
				row.grab_focus.call_deferred()
