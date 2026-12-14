extends ColorRect

signal outside_pressed

const LOGO := preload("res://art/key0.svg")
var card := PanelContainer.new()
var motion: Tween
var closing := false

const Styles = preload("res://src/ui/drawer_theme.gd")
const INK := Color("#f1f6f3")
const TEAL := Color("#ffe4a8")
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
	stack.add_theme_constant_override("separation", 16)
	var header := HBoxContainer.new()
	stack.add_child(header)
	var emblem := TextureRect.new()
	emblem.texture = LOGO
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.custom_minimum_size = Vector2(36, 36)
	header.add_child(emblem)
	header.add_theme_constant_override("separation", 12)
	var title := _text("GenshinInst", 22, Styles.PAPER)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_text("v" + str(ProjectSettings.get_setting("application/config/version")), 15, TEAL))
	var close := TextureButton.new()
	close.texture_normal = preload("res://art/close.svg")
	close.ignore_texture_size = true
	close.custom_minimum_size = Vector2(40, 40)
	close.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	close.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	close.tooltip_text = "关闭（Esc）"
	close.pressed.connect(dismiss)
	header.add_child(close)
	stack.add_child(Styles.modal_rule())
	Styles.modal_scroll(scroll.get_v_scroll_bar())
	stack.add_child(scroll)
	scroll.custom_minimum_size = Vector2(544, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	scroll.add_child(body)
	body.add_child(_text("关于 GenshinInst", 18, TEAL))
	var author := HBoxContainer.new()
	author.add_theme_constant_override("separation", 5)
	body.add_child(author)
	author.add_child(_text("GenshinInst 是由 Bilibili", 16, INK))
	_link_button(author, "@西贝咕咕咕", "https://space.bilibili.com/323632218", true)
	author.add_child(_text("开发的玩家二次创作项目，", 16, INK))
	_paragraph(body, "灵感源自《原神》中的乐器演奏玩法。")
	_paragraph(body, "本项目为非官方作品，与米哈游（miHoYo / HoYoverse）不存在官方关联。")
	_paragraph(body, "如果你喜欢 GenshinInst，也一定不要错过《原神》中的精彩世界！")
	_paragraph(body, "本项目源代码采用 GNU General Public License v3.0（GPLv3）开源许可协议，并同步发布于以下平台：")
	_link(body, "GitHub", "CastoriX001/GenshinInst", "https://github.com/CastoriX001/GenshinInst")
	_link(body, "Gitee", "SibeiLinmu/genshin-inst", "https://gitee.com/SibeiLinmu/genshin-inst")
	var first_sample := load(preload("res://src/performance/instruments.gd").sample_path(0, 0))
	if first_sample and first_sample.get_meta("demo_tone", false):
		_paragraph(body, "当前使用本地合成的测试音。可按 README 的说明安装下方介绍的星宇音源。")
	_section(body, "演奏音源", "本项目内全部 10 件乐器及沃雅妮莎人声的演奏音源均来自星宇（StarryCosmosPiano）制作与维护的 Genshin Impact Instrument SoundFont 项目。")
	_paragraph(body, "特别感谢星宇在音源制作、整理与维护方面的贡献！")
	_link(body, "音源项目仓库", "Genshin-Impact-Instrument-SoundFont", "https://github.com/StarryCosmosPiano/Genshin-Impact-Instrument-SoundFont")
	_section(body, "素材来源与版权声明", "本项目使用的乐器图标、游戏介绍文字及原始音频来自《原神》（miHoYo / HoYoverse）。")
	_paragraph(body, "完整版的界面音效由开发者 @西贝咕咕咕 在《原神》中自行录制。界面字体为 SDK_SC_Web Heavy，默认背景取自《原神》官网。")
	_paragraph(body, "特别感谢以下社区项目在游戏素材整理与数据共享方面的贡献！")
	_credit(body, "Enka Network", "https://enka.network/", "部分乐器图标及沃雅妮莎的天赋图标。")
	_credit(body, "Yatta 原神数据库", "https://gi.yatta.moe/", "部分乐器图标、乐器中文介绍及沃雅妮莎的天赋说明。")
	_paragraph(body, "相关图像、文字、音频及表演等内容的权利均归各自权利人所有。")
	_paragraph(body, "本项目的 GPLv3 开源许可仅适用于受该许可约束的源代码，不涵盖上述第三方素材及其相关权利。")
	_section(body, "反馈与建议", "如果你在使用过程中遇到任何问题，或有新的功能建议，欢迎通过 Bilibili 评论区或私信与我联系。")
	_paragraph(body, "如相关内容涉及版权或其他权利问题，请及时联系开发者，我将尽快核实并妥善处理。")
	_paragraph(body, "感谢每一位使用、支持与关注 GenshinInst 的玩家。")
	_paragraph(body, "愿音乐伴随你的每一段旅程。")
	var link := _button("前往《原神》官方网站", func(): OS.shell_open("https://ys.mihoyo.com/"))
	link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(link)

func _credit(body: VBoxContainer, caption: String, url: String, description: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	_link_button(row, caption, url, true)
	row.get_child(0).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var detail := _text(description, 15, INK)
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(detail)

func _link(body: VBoxContainer, role: String, caption: String, url: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	body.add_child(row)
	row.add_child(_text(role, 14, Color("#c0d5df")))
	_link_button(row, caption, url)

func _link_button(row: HBoxContainer, caption: String, url: String, compact := false) -> void:
	var link := Button.new()
	link.text = caption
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
		var tint := Color("#a3eade") if state == "normal" else Color("#e0f5ff")
		var suffix: String = "" if state == "normal" else "_" + state
		link.add_theme_color_override("font" + suffix + "_color", tint)
		link.add_theme_color_override("icon_" + state + "_color", tint)
		var style := Styles.box(Color("#24586566") if state == "normal" else Color("#327c83aa"), 9, Color("#a3eade55"))
		style.content_margin_left = 6 if compact else 10
		style.content_margin_right = 6 if compact else 10
		link.add_theme_stylebox_override(state, style)
	link.pressed.connect(func():
		if OS.shell_open(url) != OK:
			OS.alert(url, tr("无法打开浏览器，请手动访问")))
	row.add_child(link)


func _text(value: String, points: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", points)
	return label

func _section(body: VBoxContainer, heading: String, copy: String) -> void:
	if body.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = 4
		body.add_child(gap)
	body.add_child(_text(heading, 18, TEAL))
	_paragraph(body, copy)

func _paragraph(body: VBoxContainer, copy: String) -> void:
	var text := _text(copy, 16, INK)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override("line_spacing", 5)
	body.add_child(text)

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
	if motion:
		motion.kill()
	closing = false
	scroll.scroll_vertical = 0
	modulate.a = 0.0
	show()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_property(self, "modulate:a", 1.0, 0.2)
	motion.tween_property(card, "scale", Vector2.ONE, 0.2).from(Vector2.ONE * 0.95)

func dismiss() -> void:
	if closing or not visible:
		return
	closing = true
	if motion:
		motion.kill()
	motion = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	motion.tween_property(self, "modulate:a", 0.0, 0.16)
	motion.tween_property(card, "scale", Vector2.ONE * 0.96, 0.16)
	motion.chain().tween_callback(hide)
