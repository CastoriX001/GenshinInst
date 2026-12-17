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
	panel.theme = theme

static func modal_card(card: PanelContainer) -> void:
	var paper := box(Color("#102f40d9"), 16, Color("#ffe4a850"))
	paper.set_content_margin_all(24)
	paper.content_margin_top = 14
	paper.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", paper)


static func modal_rule() -> Control:
	var rule := Control.new()
	rule.custom_minimum_size.y = 2
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.draw.connect(func():
		rule.draw_line(Vector2(0, 1), Vector2(rule.size.x, 1), Color("#ffe4a85c"), 1)
		rule.draw_line(Vector2(0, 1), Vector2(84, 1), Color("#ffe4a8"), 3))
	rule.resized.connect(rule.queue_redraw)
	return rule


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
