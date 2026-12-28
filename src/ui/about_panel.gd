extends ColorRect

signal outside_pressed

const LOGO := preload("res://art/APP_ICON.svg")
var card := PanelContainer.new()
var motion: Tween
var closing := false

const Styles = preload("res://src/ui/drawer_theme.gd")
const INK := Styles.PAPER
const COPY := "res://ABOUT-V2.0.2-游戏内原文.md"
var body := VBoxContainer.new()
var language := ""
var scroll := ScrollContainer.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://shaders/about_blur.gdshader")
	material = blur
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.resized.connect(func(): card.pivot_offset = card.size / 2)
	center.add_child(card)
	Styles.modal_card(card)
	var stack := VBoxContainer.new()
	card.add_child(stack)
	stack.add_theme_constant_override("separation", 12)
	stack.add_child(Styles.modal_header("", dismiss, preload("res://art/boot/about_title.svg")))
	Styles.modal_scroll(scroll.get_v_scroll_bar(), true)
	stack.add_child(scroll)
	scroll.custom_minimum_size = Vector2(596, 292)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_right", 14)
	scroll.add_child(inset)
	inset.add_child(body)
	var link := _button("前往《原神》官方网站", func(): OS.shell_open("https://ys.mihoyo.com/"))
	link.add_theme_font_size_override("font_size", 14)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	stack.add_child(footer)
	var emblem := TextureRect.new()
	emblem.texture = LOGO
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size.x = 30
	footer.add_child(emblem)
	footer.add_child(_text("GenshinInst", 16, INK))
	var version := _text("v" + str(ProjectSettings.get_setting("application/config/version")), 14, Styles.MODAL_ACCENT)
	version.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(version)
	footer.add_child(link)

func _populate() -> void:
	if language == TranslationServer.get_locale():
		return
	language = TranslationServer.get_locale()
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var source := FileAccess.get_file_as_string(COPY).replace("\r", "")
	source = source.replace("，\n\n灵感源自", "，灵感源自")
	var links := RegEx.new()
	links.compile(r"\[([^\]]+)\]\((https://[^)]+)\)")
	for raw in source.split("\n", false):
		var line := raw.strip_edges()
		if line.is_empty() or line.begins_with("# ") or line.begins_with("[前往《原神》官方网站]"):
			continue
		if line.begins_with("## "):
			body.add_child(Styles.modal_section(line.substr(3)))
			continue
		var translated := tr(line)
		var link := links.search(translated)
		if link:
			if link.get_string(2).begins_with("https://space.bilibili.com/"):
				_author_line(translated, link)
				continue
			var row := HBoxContainer.new()
			body.add_child(row)
			var prefix := translated.left(link.get_start()).strip_edges()
			var suffix := translated.substr(link.get_end()).strip_edges()
			row.add_theme_constant_override("separation", 12)
			if link.get_string(2) in ["https://enka.network/", "https://gi.yatta.moe/"]:
				_link_button(row, link.get_string(1), link.get_string(2), true)
				var site := row.get_child(0) as Button
				site.custom_minimum_size = Vector2(204, 40)
				site.size_flags_horizontal = SIZE_FILL
				var description := _text(suffix, 15, INK)
				description.size_flags_horizontal = SIZE_EXPAND_FILL
				description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				description.add_theme_constant_override("line_spacing", 4)
				row.add_child(description)
				continue
			if not prefix.is_empty():
				var label := _text(prefix, 16, INK)
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				label.custom_minimum_size.x = 150
				row.add_child(label)
			_link_button(row, link.get_string(1), link.get_string(2), not suffix.is_empty())
			translated = suffix
			if translated.is_empty():
				continue
		var paragraph := _text(translated, 16, INK)
		paragraph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		paragraph.add_theme_constant_override("line_spacing", 4)
		body.add_child(paragraph)

func _author_line(line: String, match_link: RegExMatch) -> void:
	var paragraph := RichTextLabel.new()
	paragraph.fit_content = true
	paragraph.scroll_active = false
	paragraph.mouse_filter = MOUSE_FILTER_PASS
	paragraph.meta_underlined = false
	paragraph.add_theme_font_override("normal_font", preload("res://zh-cn.ttf"))
	paragraph.add_theme_font_size_override("normal_font_size", 16)
	paragraph.add_theme_constant_override("line_separation", 4)
	paragraph.add_theme_color_override("default_color", INK)
	body.add_child(paragraph)
	paragraph.add_text(line.left(match_link.get_start()))
	paragraph.push_meta(match_link.get_string(2))
	paragraph.push_color(Styles.MODAL_ACCENT)
	paragraph.add_text(match_link.get_string(1))
	paragraph.pop()
	paragraph.pop()
	paragraph.add_text(line.substr(match_link.get_end()))
	paragraph.meta_clicked.connect(_open_link)


func _open_link(url: String) -> void:
	if OS.shell_open(url) != OK:
		OS.alert(url, tr("无法打开浏览器，请手动访问"))


func _link_button(row: HBoxContainer, caption: String, url: String, compact := false) -> void:
	var link := Button.new()
	link.text = caption
	link.mouse_filter = Control.MOUSE_FILTER_PASS
	link.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	link.size_flags_horizontal = SIZE_EXPAND_FILL
	link.tooltip_text = url
	link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	link.custom_minimum_size.y = 25 if compact else 36
	link.add_theme_font_size_override("font_size", 14 if compact else 15)
	link.add_theme_constant_override("h_separation", 7)
	if not compact:
		var icon := Image.new()
		icon.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18" viewBox="0 0 18 18"><path fill="none" stroke="white" stroke-linejoin="round" stroke-linecap="round" stroke-width="1.5" d="M3 14V4a2 2 0 0 1 2-2h10v11H5a1.5 1.5 0 0 0 0 3h2m5 0h3v-3M6 5v5M9 13v3"/></svg>', 2.0)
		link.icon = ImageTexture.create_from_image(icon)
		link.add_theme_constant_override("icon_max_width", 18)
	for state in ["normal", "hover", "pressed", "focus"]:
		var tint := Styles.PAPER if state == "normal" else Styles.TEAL
		var suffix: String = "" if state == "normal" else "_" + state
		link.add_theme_color_override("font" + suffix + "_color", tint)
		link.add_theme_color_override("icon_" + state + "_color", tint)
		var style := Styles.box(Styles.FIELD if state == "normal" else Styles.PAPER, 9, Styles.FIELD_EDGE)
		style.content_margin_left = 6 if compact else 10
		style.content_margin_right = 6 if compact else 10
		link.add_theme_stylebox_override(state, style)
	Styles.press_feedback(link)
	link.pressed.connect(_open_link.bind(url))
	row.add_child(link)

func _text(value: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", points)
	return label

func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(204, 38)
	Styles.modal_action(button, true)
	button.pressed.connect(action)
	return button

func _gui_input(event: InputEvent) -> void:
	if closing:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not card.get_global_rect().has_point(event.global_position):
			accept_event()
			outside_pressed.emit()
			dismiss()

func present() -> void:
	_populate()
	if motion:
		motion.kill()
	closing = false
	scroll.scroll_vertical = 0
	modulate.a = 0.0
	show()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(self, "modulate:a", 1.0, Styles.OPEN_TIME)
	motion.tween_property(card, "scale", Vector2.ONE, Styles.OPEN_TIME).from(Vector2.ONE * 0.95)

func dismiss() -> void:
	if closing or not visible:
		return
	closing = true
	if motion:
		motion.kill()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_property(self, "modulate:a", 0.0, Styles.CLOSE_TIME)
	motion.tween_property(card, "scale", Vector2.ONE * 0.96, Styles.CLOSE_TIME)
	motion.chain().tween_callback(hide)
