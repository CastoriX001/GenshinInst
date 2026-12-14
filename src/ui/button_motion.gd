extends BaseButton

const HOVER_SCALE := Vector2.ONE * 1.045
const PRESS_SCALE := Vector2.ONE * 0.95
const PRESS_TIME := 0.055

var motion: Tween
var down := false
var pressed_at := 0


func connect_motion() -> void:
	# Text buttons already have hover/pressed styles. Keep their baselines still.
	if is_class("Button"):
		return
	_center_pivot()
	resized.connect(_center_pivot)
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
	down = false
	_animate()


func _animate() -> void:
	if not is_visible_in_tree():
		return
	if motion:
		motion.kill()
	motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if down and not disabled:
		motion.tween_property(self, "scale", PRESS_SCALE, PRESS_TIME)
	else:
		var remaining := PRESS_TIME - (Time.get_ticks_msec() - pressed_at) / 1000.0
		if remaining > 0.0 and not disabled:
			motion.tween_property(self, "scale", PRESS_SCALE, remaining)
		var target := HOVER_SCALE if is_hovered() and not disabled else Vector2.ONE
		motion.tween_property(self, "scale", target, 0.11)


func _reset_if_hidden() -> void:
	if not is_visible_in_tree():
		if motion:
			motion.kill()
		down = false
		pressed_at = 0
		scale = Vector2.ONE
