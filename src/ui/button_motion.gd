extends BaseButton

const HOVER_SCALE := Vector2.ONE * 1.045
const PRESS_SCALE := Vector2.ONE * 0.95
const PRESS_TIME := 0.055

# Animate only our own tint. Text buttons may already use a custom shader.
var press_tint: ShaderMaterial
var motion: Tween
var down := false
var pressed_at := 0


func connect_motion() -> void:
	var control: BaseButton = self
	if control is Button:
		preload("res://src/ui/drawer_theme.gd").press_feedback(control)
	if OS.has_feature("mobile") and is_class("Button"):
		add_theme_stylebox_override("hover", StyleBoxEmpty.new() if get("flat") else get_theme_stylebox("normal"))
		add_theme_color_override("font_hover_color", get_theme_color("font_color"))
	if control is CheckBox or control is CheckButton:
		return
	if control is TextureButton and material == null:
		press_tint = ShaderMaterial.new()
		press_tint.shader = preload("res://shaders/button_press.gdshader")
		material = press_tint
		_tint(0.0)
	_center_pivot()
	resized.connect(_center_pivot)
	if is_class("TextureButton"):
		mouse_entered.connect(_animate, CONNECT_DEFERRED)
		mouse_exited.connect(_animate, CONNECT_DEFERRED)
	button_down.connect(_press)
	button_up.connect(_release)
	visibility_changed.connect(_reset_if_hidden)


func _has_point(point: Vector2) -> bool:
	# Undo the visual scale so the interactive area stays at its layout size.
	var layout_point := pivot_offset + (point - pivot_offset) * scale
	return Rect2(Vector2.ZERO, size).has_point(layout_point)


func _center_pivot() -> void:
	pivot_offset = size * 0.5


func _press() -> void:
	down = true
	pressed_at = Time.get_ticks_msec()
	_animate()


func _release() -> void:
	if down and press_tint != null:
		_tint(1.0)
	down = false
	_animate()


func _animate() -> void:
	if not is_visible_in_tree():
		return
	if motion:
		motion.kill()
	motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if press_tint != null:
		var amount: float = press_tint.get_shader_parameter("pressed_mix")
		var pressed := down and not disabled
		motion.set_parallel(true)
		motion.tween_method(_tint, amount, 1.0 if pressed else 0.0, 0.045 if pressed else 0.13)
	if down and not disabled:
		motion.tween_property(self, "scale", PRESS_SCALE, PRESS_TIME)
	else:
		var remaining := PRESS_TIME - (Time.get_ticks_msec() - pressed_at) / 1000.0
		if remaining > 0.0 and not disabled:
			motion.tween_property(self, "scale", PRESS_SCALE, remaining)
		var target := HOVER_SCALE if is_class("TextureButton") and not OS.has_feature("mobile") and is_hovered() and not disabled else Vector2.ONE
		motion.tween_property(self, "scale", target, 0.11).set_delay(maxf(0.0,remaining))


func _tint(amount: float) -> void:
	press_tint.set_shader_parameter("pressed_mix",amount)

func _reset_if_hidden() -> void:
	if not is_visible_in_tree():
		if motion:
			motion.kill()
		if press_tint != null:
			_tint(0.0)
		down = false
		pressed_at = 0
		scale = Vector2.ONE
