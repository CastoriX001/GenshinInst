extends RefCounted

const INK := Color("#334959")
const TEAL := Color("#287872")
const PAPER := Color("#fffaf0")

# Shared roles and logical sizes. See docs/DESIGN_SYSTEM.md.
const GOLD := Color("#ffe4a8")
const HINT := Color("#ffe2a4")
const MUTED := Color("#c1dbe0")
const PRESS := Color("#226760")
const PROGRESS := Color("#f6d795")
const CONTROL := Color("#f4eedf")
const CONTROL_HOVER := Color("#e0f0e9")
const CONTROL_EDGE := Color("#ded2bb")
const CARD := Color("#102f40d9")
const CARD_EDGE := Color("#ffe4a850")
const OVERLAY_CARD := Color("#103444b8")
const FLOAT_INK := Color("#223f49")
const MODAL_MUTED := Color("#effaf6")
const MODAL_ACCENT := Color("#ffe7af")
const MODAL_RULE := Color("#ffeab875")
const FIELD := Color("#0e2b40aa")
const FIELD_EDGE := Color("#85a9b877")
const FOCUS := Color("#ffe5a6")
const DANGER := Color("#ffdbd2")
const RECORDING := Color("#933f42de")
const DISABLED_TEXT := Color("#e0eeed94")
const TITLE_SIZE := 20
const SECTION_SIZE := 18
const BODY_SIZE := 17
const CAPTION_SIZE := 14
const ACTION_HEIGHT := 42
const CLOSE_SIZE := 40
const CARD_RADIUS := 16
const ACTION_RADIUS := 10
const OPEN_TIME := 0.20
const CLOSE_TIME := 0.16
const CHILD_OPEN_TIME := 0.18
const CHILD_CLOSE_TIME := 0.14

class SelectedTab extends StyleBox:
	func _draw(canvas: RID, area: Rect2) -> void:
		var top := area.position
		var end := area.end
		var clear := Color("#ffe4a800")
		var gold := Color("#ffe4a842")
		RenderingServer.canvas_item_add_polygon(canvas, PackedVector2Array([
			top, Vector2(end.x, top.y), end, Vector2(top.x, end.y)
		]), PackedColorArray([clear, clear, gold, gold]))
		RenderingServer.canvas_item_add_rect(canvas,
			Rect2(top.x, end.y - 3, area.size.x, 3), Color("#ffe5a6"))


static func tab_style(selected: bool) -> StyleBox:
	if selected:
		return SelectedTab.new()
	var tab := box(Color.TRANSPARENT, 0)
	tab.border_width_bottom = 1
	tab.border_color = Color("#fffaf055")
	tab.content_margin_bottom = 0
	return tab


static func glass_panel(panel: Control, shade := 0.0, radius := 13.0, stacked := false) -> void:
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/dropdown_glass.gdshader")
	glass.set_shader_parameter("extent", panel.size)
	glass.set_shader_parameter("shade", shade)
	glass.set_shader_parameter("radius", radius)
	glass.set_shader_parameter("stacked", stacked)
	glass.set_shader_parameter("card", panel is PanelContainer)
	panel.resized.connect(func(): glass.set_shader_parameter("extent", panel.size))
	panel.material = glass

static func box(color: Color, radius: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	if border.a > 0:
		style.set_border_width_all(1)
		style.border_color = border
	return style

static func press_feedback(button: Button) -> void:
	if button.flat or button is CheckBox or button is CheckButton:
		return
	var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
	if normal == null:
		return
	var active := normal.duplicate() as StyleBoxFlat
	active.bg_color = PRESS
	active.border_color = Color("#bde8db")
	for state in ["pressed","hover_pressed"]:
		button.add_theme_stylebox_override(state, active)
		button.add_theme_color_override("font_" + state + "_color", Color.WHITE)
		button.add_theme_color_override("icon_" + state + "_color", Color.WHITE)

static func apply(panel: Panel) -> void:
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var theme := Theme.new()
	theme.default_font = preload("res://zh-cn.ttf")
	theme.default_font_size = BODY_SIZE
	theme.set_color("font_shadow_color", "Label", Color("#11384caa"))
	theme.set_constant("shadow_outline_size", "Label", 2)
	theme.set_constant("shadow_offset_x", "Label", 0)
	theme.set_constant("shadow_offset_y", "Label", 1)
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", TEAL)
	theme.set_color("font_pressed_color", "Button", PAPER)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_stylebox("normal", "Button", box(CONTROL, 12, CONTROL_EDGE))
	theme.set_stylebox("hover", "Button", box(CONTROL_HOVER, 12, TEAL))
	theme.set_stylebox("pressed", "Button", box(TEAL, 12, TEAL))
	theme.set_stylebox("focus", "Button", box(Color.TRANSPARENT, 12, TEAL))
	for state in ["normal", "hover", "pressed"]:
		var picker := theme.get_stylebox(state, "Button").duplicate() as StyleBoxFlat
		picker.content_margin_left = 17
		picker.content_margin_right = 17
		theme.set_stylebox(state, "OptionButton", picker)
	theme.set_constant("arrow_margin", "OptionButton", 15)
	theme.set_constant("modulate_arrow", "OptionButton", 1)
	var page := StyleBoxEmpty.new()
	page.content_margin_top = 24
	theme.set_stylebox("panel", "TabContainer", page)
	for state in ["tab_selected", "tab_unselected", "tab_hovered"]:
		var tab := tab_style(state == "tab_selected")
		tab.content_margin_left = 17
		tab.content_margin_right = 17
		tab.content_margin_top = 7
		tab.content_margin_bottom = 10
		theme.set_stylebox(state, "TabContainer", tab)
	theme.set_constant("h_separation", "TabContainer", 7)
	theme.set_color("font_selected_color", "TabContainer", Color("#ffe5a6"))
	theme.set_color("font_unselected_color", "TabContainer", Color("#edf5f5"))
	theme.set_color("font_hovered_color", "TabContainer", GOLD)
	slider_theme(theme)
	panel.theme = theme

static func slider_theme(theme: Theme) -> void:
	for state in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := box(Color("#ffffff52") if state == "slider" else PROGRESS, 3)
		track.content_margin_top = 3
		track.content_margin_bottom = 3
		theme.set_stylebox(state, "HSlider", track)
		var vertical := box(track.bg_color,3)
		vertical.content_margin_left = 3
		vertical.content_margin_right = 3
		theme.set_stylebox(state,"VSlider",vertical)
	# Preserve the slider geometry while supplying high-density SVG artwork.
	var thumb := ImageTexture.create_from_image(preload("res://art/thumb.svg").get_image())
	thumb.set_size_override(Vector2i(22, 22))
	for state in ["grabber", "grabber_highlight"]:
		theme.set_icon(state, "HSlider", thumb)
		theme.set_icon(state, "VSlider", thumb)

static func modal_card(card: PanelContainer, stacked := false, compact := false, floating := false) -> void:
	var paper := box(OVERLAY_CARD, CARD_RADIUS) if floating else box(OVERLAY_CARD, 20, Color("#fff4ca75"))
	paper.shadow_color = Color("#12364536") if not stacked else Color("#102a405c")
	paper.shadow_size = 10 if not stacked else 16
	paper.shadow_offset = Vector2(0, 4)
	paper.set_content_margin_all(24)
	paper.content_margin_top = 14
	paper.content_margin_bottom = 18
	if compact:
		paper.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", paper)
	if floating:
		glass_panel(card, 0.0, CARD_RADIUS, stacked)
	var theme := Theme.new()
	theme.default_font = preload("res://zh-cn.ttf")
	var ink := FLOAT_INK if floating else PAPER
	theme.set_color("font_color", "Label", ink)
	theme.set_color("default_color", "RichTextLabel", ink)
	for direction in ["up", "down"]:
		theme.set_color(direction + "_icon_modulate", "SpinBox", ink)
		theme.set_color(direction + "_hover_icon_modulate", "SpinBox", GOLD)
		theme.set_color(direction + "_pressed_icon_modulate", "SpinBox", INK)
		theme.set_color(direction + "_disabled_icon_modulate", "SpinBox", DISABLED_TEXT)
	card.theme = theme


static func modal_header(title: String, dismiss: Callable, artwork: Texture2D = null, actions: HBoxContainer = null) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12 if artwork else 8)
	var row := HBoxContainer.new()
	stack.add_child(row)
	row.add_theme_constant_override("separation", 10)
	if artwork:
		var balance := Control.new()
		balance.custom_minimum_size.x = CLOSE_SIZE
		row.add_child(balance)
		var wordmark := TextureRect.new()
		wordmark.texture = artwork
		wordmark.self_modulate = PAPER
		wordmark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wordmark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		wordmark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wordmark.custom_minimum_size.y = 86
		wordmark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		row.add_child(wordmark)
	else:
		var heading := Label.new()
		heading.text = title
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.custom_minimum_size.y = CLOSE_SIZE
		heading.add_theme_font_size_override("font_size", TITLE_SIZE)
		heading.add_theme_color_override("font_color", PAPER)
		row.add_child(heading)
		if actions:
			row.add_child(actions)
	var close := TextureButton.new()
	close.name = "ModalClose"
	close.texture_normal = preload("res://art/close.svg")
	close.ignore_texture_size = true
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if artwork else Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size = Vector2(CLOSE_SIZE, CLOSE_SIZE)
	close.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	close.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	close.focus_mode = Control.FOCUS_NONE
	close.tooltip_text = "关闭（Esc）"
	close.pressed.connect(dismiss)
	row.add_child(close)
	close.set_script(load("res://src/ui/button_motion.gd"))
	close.connect_motion()
	var divider := ColorRect.new()
	divider.color = MODAL_RULE
	divider.custom_minimum_size.y = 1
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(divider)
	return stack

static func modal_section(caption: String, on_dark := false) -> HBoxContainer:
	var section := HBoxContainer.new()
	section.add_theme_constant_override("separation", 12)
	section.custom_minimum_size.y = 34
	for text in ["✦", caption]:
		var label := Label.new()
		label.text = text
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", GOLD if on_dark else MODAL_ACCENT)
		label.add_theme_font_size_override("font_size", CAPTION_SIZE if text == "✦" else SECTION_SIZE)
		section.add_child(label)
	var rule := ColorRect.new()
	rule.color = Color("#ffe4a845") if on_dark else MODAL_RULE
	rule.custom_minimum_size.y = 1
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_child(rule)
	return section

static func modal_action(button: Button, primary: bool, outlined := false, destructive := false, floating := false) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var light: bool = primary or state in ["hover", "focus"]
		var secondary := Color("#eafff644") if floating else Color("#254c61")
		var fill := Color("#fffaf0ed") if light else (secondary if outlined else Color.TRANSPARENT)
		var ink := PRESS if light else (FLOAT_INK if floating else PAPER)
		if destructive:
			ink = Color("#923e39") if light else DANGER
		if state == "pressed":
			fill = PRESS
			ink = PAPER
		var edge := Color("#fff4cf55") if outlined else Color.TRANSPARENT
		var style := box(fill, ACTION_RADIUS if floating else 21, edge)
		if state == "focus":
			style.set_border_width_all(2)
			style.border_color = FOCUS
		style.content_margin_left = 12
		style.content_margin_right = 12
		button.add_theme_stylebox_override(state, style)
		var suffix: String = "" if state == "normal" else "_" + state
		button.add_theme_color_override("font" + suffix + "_color", ink)
	button.add_theme_stylebox_override("disabled", box(Color("#1738483b"), ACTION_RADIUS))
	button.add_theme_color_override("font_disabled_color", DISABLED_TEXT)


static func modal_text(entry: Control) -> void:
	for key in ["font_color", "font_uneditable_color", "font_readonly_color", "caret_color"]:
		entry.add_theme_color_override(key, PAPER)
	entry.add_theme_color_override("font_placeholder_color", Color("#bad0d6"))
	entry.add_theme_color_override("selection_color", Color("#216c73"))
	entry.add_theme_color_override("font_selected_color", PAPER)
	entry.add_theme_color_override("clear_button_color", PAPER)
	entry.add_theme_color_override("clear_button_color_pressed", GOLD)


static func modal_entry(entry: LineEdit, compact := false) -> void:
	modal_text(entry)
	for state in ["normal", "focus", "read_only"]:
		var frame := box(Color.TRANSPARENT if state == "focus" else FIELD, 10 if compact else 12, FOCUS if state == "focus" else FIELD_EDGE)
		frame.content_margin_left = 12 if compact else 14
		frame.content_margin_right = frame.content_margin_left
		entry.add_theme_stylebox_override(state, frame)


static func modal_list(list: ItemList, inset := false) -> void:
	var panel := box(Color("#10394b4a"), 10, MODAL_RULE) if inset else box(Color.TRANSPARENT, 0)
	if not inset:
		panel.content_margin_left = 8
		panel.content_margin_right = 14
	list.add_theme_stylebox_override("panel", panel)
	list.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, 10, FOCUS))
	list.add_theme_color_override("font_color", PAPER)
	list.add_theme_color_override("font_hovered_color", MODAL_ACCENT)
	list.add_theme_color_override("font_selected_color", TEAL)
	list.add_theme_color_override("font_hovered_selected_color", TEAL)
	list.add_theme_font_size_override("font_size", BODY_SIZE)
	list.add_theme_constant_override("v_separation", 12 if inset else 10)
	list.add_theme_constant_override("icon_margin", 12 if inset else 10)
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		list.add_theme_stylebox_override(state, box(Color("#fffaf0ed"), 9))
	list.add_theme_stylebox_override("hovered", box(Color("#13425178"), 9))
	modal_scroll(list.get_v_scroll_bar(), true)


static func modal_scroll(scroll: VScrollBar, on_dark := false) -> void:
	var track := box(Color("#091f3170") if on_dark else Color("#34585c20"), 4)
	track.content_margin_left = 4
	track.content_margin_right = 4
	scroll.add_theme_stylebox_override("scroll", track)
	scroll.add_theme_stylebox_override("scroll_focus", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var normal := Color("#e8d3a2") if on_dark else Color("#537d7cbb")
		var active := PAPER if on_dark else TEAL
		var thumb := box(normal if state == "grabber" else active, 4)
		thumb.content_margin_top = 12
		thumb.content_margin_bottom = 12
		scroll.add_theme_stylebox_override(state, thumb)


static func setting_switch(toggle: CheckButton, title: String, detail: String) -> void:
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.custom_minimum_size.y = 68
	toggle.tooltip_text = title
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		var fill := Color("#21615faa") if active else Color("#12334999")
		var face := box(fill, 14, Color("#8edec694") if active else Color("#b3d6db45"))
		face.content_margin_right = 16
		toggle.add_theme_stylebox_override(state, face)
	var lines := VBoxContainer.new()
	toggle.add_child(lines)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.offset_left = 16
	lines.offset_right = -72
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 2:
		var label := Label.new()
		label.text = title if i == 0 else detail
		label.clip_text = true
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", BODY_SIZE if i == 0 else CAPTION_SIZE)
		label.add_theme_color_override("font_color", PAPER if i == 0 else MUTED)
		lines.add_child(label)


static func binding_face(button: Button) -> void:
	button.custom_minimum_size = Vector2(40, 64)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	# Leave the upper band transparent so the note sits above the keycap.
	var colors := {"normal": PAPER, "hover": Color("#d6f3eb"),
		"pressed": TEAL, "disabled": Color("#b6c6c84d")}
	for state in colors:
		var cap := box(colors[state], 9)
		cap.expand_margin_top = -25
		cap.content_margin_top = 25
		button.add_theme_stylebox_override(state, cap)
	var note := Label.new()
	note.name = "Note"
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 15)
	note.add_theme_color_override("font_color", HINT)
	button.add_child(note)
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	note.offset_bottom = 24
