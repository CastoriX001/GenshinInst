extends Control

signal picture_changed

const Styles = preload("res://src/ui/drawer_theme.gd")
const FILE := "user://background.png"
const MAX_FILE_BYTES := 32 * 1024 * 1024
const MAX_PIXELS := 24_000_000
const MAX_HEADER_BYTES := 1024 * 1024
var picture: ImageTexture
var photo_path := "user://picked-background.png"
var waiting := false
var poll_delay := 0.0
var waited := 0.0
var picker := FileDialog.new()
var warning := CanvasLayer.new()
var warning_message := Label.new()
var warning_ok := Button.new()
var previous_focus: Control

func _ready() -> void:
	set_process(false)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; 图片"])
	picker.title = "选择背景"
	picker.use_native_dialog = true
	picker.file_selected.connect(import_picture)
	add_child(picker)
	_build_warning()
	if FileAccess.file_exists(FILE):
		var image := _load_checked(FILE)
		if image != null:
			picture = ImageTexture.create_from_image(image)

func choose() -> void:
	if OS.has_feature("mobile"):
		if waiting:
			return
		var ios := OS.get_name() == "iOS"
		if ios:
			var native_dir := OS.get_environment("GENSHININST_PICKER_DIR")
			if native_dir.is_empty():
				show_error("无法打开系统相册，请重试。")
				return
			photo_path = native_dir.path_join("picked-background.png")
		for suffix in ["", ".cancel", ".error", ".unavailable"]:
			_remove_temp(photo_path + suffix)
		var folder := ProjectSettings.globalize_path(photo_path).get_base_dir()
		if ios or FileAccess.file_exists(folder.path_join(".photo-ready")):
			var request := FileAccess.open(folder.path_join(".photo-request"), FileAccess.WRITE)
			if request:
				request.close()
				_wait_for_photo()
				return
		if ios:
			show_error("无法打开系统相册，请重试。")
			return
	picker.popup_centered_ratio(0.8)


func _wait_for_photo() -> void:
	waiting = true
	waited = 0.0
	poll_delay = 0.0
	set_process(true)


func _process(delta: float) -> void:
	poll_delay -= delta
	if poll_delay > 0:
		return
	poll_delay = 0.15
	waited += poll_delay
	if waited > 300:
		waiting = false
		set_process(false)
		return
	if OS.get_name() == "iOS" and waited > 3.0:
		var pending := photo_path.get_base_dir().path_join(".photo-request")
		if FileAccess.file_exists(pending):
			_remove_temp(pending)
			waiting = false
			set_process(false)
			show_error("无法打开系统相册，请重试。")
			return
	for suffix in ["", ".cancel", ".error", ".unavailable"]:
		if not FileAccess.file_exists(photo_path + suffix):
			continue
		waiting = false
		set_process(false)
		if suffix.is_empty():
			import_picture(photo_path)
		elif suffix == ".unavailable":
			show_error("无法打开系统相册，请重试。")
		elif suffix == ".error":
			show_error("无法读取图片，请选择 PNG、JPEG 或 WebP。")
		_remove_temp(photo_path + suffix)
		return

func import_picture(path: String) -> void:
	var problem := _image_problem(path)
	if not problem.is_empty():
		show_error(problem)
		return
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		show_error("无法读取图片，请选择 PNG、JPEG 或 WebP。")
		return
	var ratio := 2560.0 / maxi(image.get_width(), image.get_height())
	if ratio < 1.0:
		image.resize(maxi(1, roundi(image.get_width()*ratio)), maxi(1, roundi(image.get_height()*ratio)))
	var temp := "user://background.tmp.png"
	_remove_temp(temp)
	if image.save_png(temp) != OK or DirAccess.rename_absolute(temp, FILE) != OK:
		_remove_temp(temp)
		show_error("背景保存失败，请检查存储空间。")
		return
	picture = ImageTexture.create_from_image(image)
	picture_changed.emit()
	queue_redraw()

func _remove_temp(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func _load_checked(path: String) -> Image:
	if not _image_problem(path).is_empty():
		return null
	var image := Image.load_from_file(path)
	return image if image != null and not image.is_empty() else null

func _image_problem(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return "无法读取图片，请选择 PNG、JPEG 或 WebP。"
	var length := file.get_length()
	if length <= 0:
		return "无法读取图片，请选择 PNG、JPEG 或 WebP。"
	if length > MAX_FILE_BYTES:
		return "图片文件过大（超过 32 MB）。"
	var header := file.get_buffer(mini(length, MAX_HEADER_BYTES))
	var dimensions := _image_dimensions(header)
	if dimensions.x <= 0 or dimensions.y <= 0:
		return "无法识别的图片格式，请选择 PNG、JPEG 或 WebP。"
	if dimensions.x * dimensions.y > MAX_PIXELS:
		return "图片尺寸过大（超过 2400 万像素）。"
	return ""

func _image_dimensions(data: PackedByteArray) -> Vector2i:
	if data.size() >= 24 and data[0] == 0x89 and data[1] == 0x50 \
			and data[2] == 0x4E and data[3] == 0x47:
		return Vector2i(_be32(data, 16), _be32(data, 20))
	if data.size() >= 4 and data[0] == 0xFF and data[1] == 0xD8:
		var p := 2
		while p + 4 <= data.size():
			if data[p] != 0xFF:
				p += 1
				continue
			var marker := data[p + 1]
			if marker in [0xD8, 0xD9, 0x01] or marker >= 0xD0 and marker <= 0xD7:
				p += 2
				continue
			var length := (data[p + 2] << 8) | data[p + 3]
			if length < 2 or p + 2 + length > data.size():
				break
			if length >= 7 and marker in [0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, \
					0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF]:
				return Vector2i((data[p + 7] << 8) | data[p + 8],
					(data[p + 5] << 8) | data[p + 6])
			p += 2 + length
		return Vector2i.ZERO
	if data.size() >= 30 and data[0] == 0x52 and data[1] == 0x49 \
			and data[2] == 0x46 and data[3] == 0x46 \
			and data[8] == 0x57 and data[9] == 0x45 \
			and data[10] == 0x42 and data[11] == 0x50:
		var kind := data.slice(12, 16).get_string_from_ascii()
		if kind == "VP8X":
			return Vector2i(_be24(data, 24) + 1, _be24(data, 27) + 1)
		if kind == "VP8 " and data[23] == 0x9D and data[24] == 0x01 and data[25] == 0x2A:
			return Vector2i(((data[27] << 8) | data[26]) & 0x3FFF,
				((data[29] << 8) | data[28]) & 0x3FFF)
		if kind == "VP8L" and data[20] == 0x2F and data.size() >= 25:
			var bits := data[21] | (data[22] << 8) | (data[23] << 16) | (data[24] << 24)
			return Vector2i((bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1)
	return Vector2i.ZERO

func _be32(data: PackedByteArray, offset: int) -> int:
	return (data[offset] << 24) | (data[offset + 1] << 16) \
		| (data[offset + 2] << 8) | data[offset + 3]

func _be24(data: PackedByteArray, offset: int) -> int:
	return (data[offset] << 16) | (data[offset + 1] << 8) | data[offset + 2]

func reset() -> void:
	if FileAccess.file_exists(FILE) and DirAccess.remove_absolute(FILE) != OK:
		show_error("无法重置背景。")
		return
	picture = null
	picture_changed.emit()
	queue_redraw()

func _build_warning() -> void:
	# The backdrop draws behind the stage. Errors must also cover open choices (layer 20).
	warning.layer = 30
	warning.hide()
	add_child(warning)
	var capture := BackBufferCopy.new()
	capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	warning.add_child(capture)
	var shade := ColorRect.new()
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://shaders/about_blur.gdshader")
	shade.material = blur
	shade.mouse_filter = MOUSE_FILTER_STOP
	warning.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := PanelContainer.new()
	Styles.modal_card(card, true)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(Styles.modal_header("提示", dismiss_warning))
	warning_message.custom_minimum_size = Vector2(384, 64)
	warning_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warning_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(warning_message)
	warning_ok.text = "确定"
	warning_ok.custom_minimum_size = Vector2(150, Styles.ACTION_HEIGHT)
	warning_ok.size_flags_horizontal = SIZE_SHRINK_CENTER
	Styles.modal_action(warning_ok, true)
	warning_ok.pressed.connect(dismiss_warning)
	column.add_child(warning_ok)

func show_error(message: String) -> void:
	warning_message.text = message
	if not warning.visible:
		previous_focus = get_viewport().gui_get_focus_owner()
		warning.show()
	warning_ok.grab_focus()

func dismiss_warning() -> void:
	warning.hide()
	if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
		previous_focus.grab_focus()
	previous_focus = null

func current_texture() -> Texture2D:
	return picture if picture else preload("res://art/5c125a1.png")

func _draw() -> void:
	var texture := current_texture()
	var extent := texture.get_size()
	extent *= maxf(size.x / extent.x, size.y / extent.y)
	draw_texture_rect(texture, Rect2((size - extent) / 2, extent), false)
	if picture:
		return
	var corners := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)])
	var shade := Color("#0d20359c")
	draw_polygon(corners, PackedColorArray([Color.TRANSPARENT, Color.TRANSPARENT, shade, shade]))
