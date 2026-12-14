extends Control

const BACKGROUND := Color(0.047, 0.108, 0.12)
const TRACK := Color(1.0, 1.0, 1.0, 0.14)
const FILL := Color(0.39, 0.91, 0.88)

var loaded := false
var target := 0.0
var shown := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	resized.connect(queue_redraw)
	set_process(true)

func set_progress(value: float) -> void:
	target = clampf(maxf(target, value), 0.0, 1.0)

func finish_loading() -> void:
	loaded = true
	target = 1.0
	shown = 1.0
	queue_redraw()
	if DisplayServer.get_name() == "headless":
		queue_free()
		return
	# Keep the filled bar on screen for two presented frames, then get out of the way.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		queue_free()

func _process(delta: float) -> void:
	if loaded:
		return
	var weight := 1.0 - exp(-delta * 14.0)
	shown = lerpf(shown, target, weight)
	if absf(target - shown) < 0.002:
		shown = target
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	var width := clampf(size.x * 0.34, 180.0, 320.0)
	var bar := Rect2((size.x - width) * 0.5, (size.y - 4.0) * 0.5, width, 4.0)
	draw_rect(bar, TRACK)
	if shown > 0.0:
		draw_rect(Rect2(bar.position, Vector2(maxf(4.0, bar.size.x * shown), bar.size.y)), FILL)
