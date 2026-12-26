extends RefCounted

const INK := Color("#334959")
const TEAL := Color("#287872")
const PAPER := Color("#fffaf0")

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
	active.bg_color = Color("#489e96")
	active.border_color = Color("#bde8db")
	for state in ["pressed","hover_pressed"]:
		button.add_theme_stylebox_override(state, active)
		button.add_theme_color_override("font_" + state + "_color", Color.WHITE)
		button.add_theme_color_override("icon_" + state + "_color", Color.WHITE)

static func apply(panel: Panel) -> void:
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var theme := Theme.new()
	theme.default_font = preload("res://zh-cn.ttf")
	theme.default_font_size = 17
	theme.set_color("font_shadow_color", "Label", Color("#11384caa"))
	theme.set_constant("shadow_outline_size", "Label", 2)
	theme.set_constant("shadow_offset_x", "Label", 0)
	theme.set_constant("shadow_offset_y", "Label", 1)
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", TEAL)
	theme.set_color("font_pressed_color", "Button", PAPER)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_stylebox("normal", "Button", box(Color("#f4eedf"), 12, Color("#ded2bb")))
	theme.set_stylebox("hover", "Button", box(Color("#e0f0e9"), 12, TEAL))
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
	theme.set_color("font_hovered_color", "TabContainer", Color("#ffe4a8"))
	slider_theme(theme)
	panel.theme = theme

static func slider_theme(theme: Theme) -> void:
	for state in ["slider", "grabber_area", "grabber_area_highlight"]:
		var track := box(Color("#ffffff52") if state == "slider" else Color("#f6d795"), 3)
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

static func modal_card(card: PanelContainer) -> void:
	var paper := box(Color("#102f40d9"), 16, Color("#ffe4a850"))
	paper.set_content_margin_all(24)
	paper.content_margin_top = 14
	paper.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", paper)


static func modal_header(title: String, dismiss: Callable, artwork: Texture2D = null, actions: HBoxContainer = null) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12 if artwork else 8)
	var row := HBoxContainer.new()
	stack.add_child(row)
	row.add_theme_constant_override("separation", 10)
	if artwork:
		var balance := Control.new()
		balance.custom_minimum_size.x = 40
		row.add_child(balance)
		var wordmark := TextureRect.new()
		wordmark.texture = artwork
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
		heading.custom_minimum_size.y = 40
		heading.add_theme_font_size_override("font_size", 20)
		heading.add_theme_color_override("font_color", PAPER)
		row.add_child(heading)
		if actions:
			row.add_child(actions)
	var close := TextureButton.new()
	close.name = "ModalClose"
	close.texture_normal = preload("res://art/close.svg")
	close.ignore_texture_size = true
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if artwork else Control.SIZE_SHRINK_CENTER
	close.custom_minimum_size = Vector2(40, 40)
	close.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	close.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	close.focus_mode = Control.FOCUS_NONE
	close.tooltip_text = "关闭（Esc）"
	close.pressed.connect(dismiss)
	row.add_child(close)
	close.set_script(load("res://src/ui/button_motion.gd"))
	close.connect_motion()
	var divider := ColorRect.new()
	divider.color = Color("#ffe4a84d")
	divider.custom_minimum_size.y = 1
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(divider)
	return stack

static func modal_section(caption: String) -> HBoxContainer:
	var section := HBoxContainer.new()
	section.add_theme_constant_override("separation", 12)
	section.custom_minimum_size.y = 34
	for text in ["✦", caption]:
		var label := Label.new()
		label.text = text
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", Color("#ffe4a8"))
		label.add_theme_font_size_override("font_size", 14 if text == "✦" else 18)
		section.add_child(label)
	var rule := ColorRect.new()
	rule.color = Color("#ffe4a845")
	rule.custom_minimum_size.y = 1
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_child(rule)
	return section

static func modal_action(button: Button, primary: bool) -> void:
	var ink := INK if primary else PAPER
	for state in ["normal", "hover", "pressed", "focus"]:
		var fill := PAPER if primary else Color.TRANSPARENT
		if state == "hover" or state == "focus":
			fill = Color("#ffe4a8") if primary else Color("#fffaf01a")
		elif state == "pressed":
			fill = Color("#edd3a2") if primary else Color("#fffaf030")
		var style := box(fill, 10)
		style.content_margin_left = 12
		style.content_margin_right = 12
		button.add_theme_stylebox_override(state, style)
		var suffix: String = "" if state == "normal" else "_" + state
		button.add_theme_color_override("font" + suffix + "_color", ink)
	press_feedback(button)


static func modal_scroll(scroll: VScrollBar) -> void:
	var track := box(Color("#091f3170"), 4)
	track.content_margin_left = 4
	track.content_margin_right = 4
	scroll.add_theme_stylebox_override("scroll", track)
	scroll.add_theme_stylebox_override("scroll_focus", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var thumb := box(Color("#e8d3a2") if state == "grabber" else PAPER, 4)
		thumb.content_margin_top = 12
		thumb.content_margin_bottom = 12
		scroll.add_theme_stylebox_override(state, thumb)
