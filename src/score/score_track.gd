extends Control

const Instruments = preload("res://src/performance/instruments.gd")
const Pitch := preload("res://src/score/sounding_pitch.gd")
const FONT := preload("res://zh-cn.ttf")
const CLEFS := preload("res://art/clefs.svg")
# Batch heads, stems and ledger lines through a single small texture.
const GLYPHS := preload("res://art/score_marks.svg")
const GOLD := Color("#ffda79")
const SHADOW := Color("#163651")
const PAPER := Color("#fff9eb")
const CURSOR := 228.0
const SPACING := 36.0
const CENTER := 44.0
const HALF_LINE := 3.0
const Styles := preload("res://src/ui/drawer_theme.gd")
var transport := ColorRect.new()
var slider := HSlider.new()
var action := Button.new()
var previous := Button.new()
var forward := Button.new()
var preview := Label.new()
var restore_loop := Button.new()
var restore_timer := Timer.new()
var range_mark := ColorRect.new()
var rate := Button.new()
var slower := Button.new()
var faster := Button.new()
var range_button := Button.new()
var full_score := Button.new()
var point_a := Button.new()
var point_b := Button.new()
var repeat := Button.new()
var lesson: Control
var bank := 0
var staff_lines: Array[PackedVector2Array] = []
var staff_shadows: Array[PackedColorArray] = []
var staff_papers: Array[PackedColorArray] = []
var missing_pitches := []
var step_pitches: Array = []
var cache_bank := -1
var cache_chromatic := false
var cache_steps: Array = []
var cache_sections: Array = []
var cache_tuning := 0
var live_pitch := 0


func set_live_pitch(value: int) -> void:
	if live_pitch == value:
		return
	live_pitch = value
	cache_bank = -1
	queue_redraw()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(632, 90)
	transport.size = Vector2(230, 188)
	Styles.glass_panel(transport, 0.22)
	add_child(transport)
	_control(action, "重新练习", 137, 10, 84, func():
		if lesson.automatic:
			lesson.toggle_pause()
		else:
			lesson.restart())
	action.add_theme_font_size_override("font_size", 14)
	_control(previous, "‹", 10, 53, 36, func(): lesson.seek(lesson.position_in_score - 1))
	_control(forward, "›", 184, 53, 36, func(): lesson.seek(lesson.position_in_score + 1))
	_control(slower, "−", 10, 98, 46, func(): lesson.set_speed(lesson.speed - 0.05))
	_control(rate, "1×", 62, 98, 106, func(): lesson.set_speed(1))
	_control(faster, "+", 174, 98, 46, func(): lesson.set_speed(lesson.speed + 0.05))
	_control(repeat, "整曲循环", 10, 142, 134, func(): lesson.toggle_loop())
	repeat.toggle_mode = true
	_control(range_button, "区间", 150, 142, 70, _toggle_range)
	_control(point_a, "起点", 10, 98, 78, func(): lesson.set_boundary(true))
	_control(point_b, "终点", 94, 98, 78, func(): lesson.set_boundary(false))
	_control(full_score, "全曲", 178, 98, 42, func(): lesson.reset_range())
	full_score.tooltip_text = "恢复全曲范围"
	_show_range(false)
	point_a.tooltip_text = "设为循环起点"
	point_b.tooltip_text = "设为循环终点"
	rate.tooltip_text = "恢复原速"
	slider.theme = Theme.new()
	Styles.slider_theme(slider.theme)
	slider.position = Vector2(50, 53)
	slider.size = Vector2(130, 36)
	slider.drag_started.connect(func():
		lesson.dragging = true
		_preview_seek())
	slider.drag_ended.connect(func(_changed):
		if lesson.dragging:
			lesson.dragging = false
			preview.hide()
			_seek(int(slider.value)))
	slider.focus_mode = FOCUS_NONE
	slider.scrollable = false
	slider.step = 1
	slider.value_changed.connect(func(value):
		if lesson.dragging:
			_preview_seek()
		else:
			_seek(int(value)))
	transport.add_child(slider)
	range_mark.mouse_filter = MOUSE_FILTER_IGNORE
	slider.add_child(range_mark)
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview.size = Vector2(126, 42)
	preview.position = Vector2(6, 6)
	preview.add_theme_stylebox_override("normal", Styles.box(Color("#103748"), 10))
	preview.hide()
	transport.add_child(preview)
	_control(restore_loop, "已退出循环 · 恢复", 6, 6, 126, func():
		restore_loop.hide()
		if not lesson.looping:
			lesson.toggle_loop())
	restore_loop.add_theme_font_size_override("font_size", 14)
	restore_loop.add_theme_stylebox_override("normal", Styles.box(Color("#103748"), 10, GOLD))
	restore_loop.hide()
	restore_timer.one_shot = true
	restore_timer.wait_time = 2.5
	restore_timer.timeout.connect(restore_loop.hide)
	add_child(restore_timer)
	set_process(false)
	hide()
	for line in range(-2, 3):
		var y := CENTER + line * HALF_LINE * 2
		staff_lines.append(PackedVector2Array([
			Vector2(147, y), Vector2(177, y), Vector2(590, y), Vector2(632, y)]))
		staff_shadows.append(PackedColorArray([
			Color.TRANSPARENT, Color(SHADOW, 0.23), Color(SHADOW, 0.23), Color.TRANSPARENT]))
		staff_papers.append(PackedColorArray([
			Color(PAPER, 0), Color(PAPER, 0.65), Color(PAPER, 0.65), Color(PAPER, 0)]))


func _seek(step: int) -> void:
	var was_looping: bool = lesson.looping
	lesson.seek(step)
	if was_looping and not lesson.looping:
		restore_loop.show()
		restore_timer.start()

func _preview_seek() -> void:
	restore_loop.hide()
	preview.text = "%d / %d" % [int(slider.value) + 1, lesson.steps.size()]
	preview.show()

func cancel_seek() -> void:
	if lesson == null:
		return
	lesson.dragging = false
	preview.hide()
	slider.set_value_no_signal(lesson.position_in_score)

func _update_marks() -> void:
	range_mark.visible = lesson.steps.size() > 1 and (lesson.loop_a > 0 or lesson.loop_b < lesson.steps.size() - 1)
	if range_mark.visible:
		var unit: float = (slider.size.x - 20.0) / (lesson.steps.size() - 1)
		range_mark.position = Vector2(9 + lesson.loop_a * unit, 32)
		range_mark.size = Vector2(maxf(3, (lesson.loop_b - lesson.loop_a) * unit), 3)
		range_mark.color = GOLD if lesson.looping else Color("#ccd7dd")

func _toggle_range() -> void:
	_show_range(not point_a.visible)

func _show_range(editing: bool) -> void:
	for button in [slower, rate, faster]:
		button.visible = not editing
	for button in [point_a, point_b, full_score]:
		button.visible = editing
	range_button.text = "完成" if editing else "区间"

func fit_transport(top: float) -> void:
	# Keep the bottom aligned with the score and leave room for Settings.
	var factor := clampf((top - 76.0) / transport.size.y, 0.65, 1.0)
	transport.scale = Vector2.ONE * factor
	transport.position = Vector2(-114, 90 - transport.size.y * factor)

func _control(button: Button, caption: String, x: int, y: int, width: int, action: Callable) -> void:
	button.position = Vector2(x, y)
	button.size = Vector2(width, 36)
	button.text = caption
	button.focus_mode = FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13 if button in [point_a, point_b, full_score] else 16)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var down: bool = state in ["pressed", "hover_pressed"]
		var fill := Styles.TEAL if down else Color("#16404a85" if state == "hover" else "#12384855")
		if button == rate and not down:
			fill = Styles.PAPER
		var border := Color("#94e2ce") if down else Color("#fff4d688")
		button.add_theme_stylebox_override(state, Styles.box(fill, 12, border))
		var suffix: String = "" if state == "normal" else "_" + state
		button.add_theme_color_override("font" + suffix + "_color", Styles.INK if button == rate and not down else Styles.PAPER)
	button.pressed.connect(action)
	transport.add_child(button)

func refresh(index: int) -> void:
	bank = index
	visible = not lesson.steps.is_empty()
	if not visible or lesson.looping or (lesson.loop_a == 0 and lesson.loop_b == lesson.steps.size() - 1):
		restore_loop.hide()
	if visible:
		rate.text = "%.2f×" % lesson.speed
		point_a.text = tr("起点 %d") % (lesson.loop_a + 1)
		point_b.text = tr("终点 %d") % (lesson.loop_b + 1)
		var custom: bool = lesson.loop_a != 0 or lesson.loop_b != lesson.steps.size() - 1
		repeat.text = tr("区间循环" if custom else "整曲循环") + (" ✓" if lesson.looping else " ○")

		_update_marks()
		repeat.tooltip_text = "%d – %d" % [lesson.loop_a + 1, lesson.loop_b + 1]
		repeat.set_pressed_no_signal(lesson.looping)
		slider.set_block_signals(true)
		slider.max_value = lesson.steps.size() - 1
		if not lesson.dragging:
			slider.value = lesson.position_in_score
		slider.set_block_signals(false)
	else:
		cancel_seek()
		_show_range(false)
	set_process(visible and lesson.is_processing() and lesson.remaining.is_empty() and not lesson.paused)
	queue_redraw()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var current: int = lesson.position_in_score
	var count: int = lesson.steps.size()
	if count == 0:
		return
	var spec: Dictionary = Instruments.BANKS[bank]
	var percussion := spec.has("hits")
	var first := maxi(0, current - 2)
	var end := mini(count, current + 15)
	_ensure_step_cache(first, end)
	for line in staff_lines.size():
		draw_polyline_colors(staff_lines[line], staff_shadows[line], 2, true)
		draw_polyline_colors(staff_lines[line], staff_papers[line], 1, true)
	var symbol := 4 if percussion else 0
	var region := Rect2(symbol * 96 + 2, 0, 92, 144)
	draw_texture_rect_region(CLEFS, Rect2(145, 18.5, 32, 48), region, Color(SHADOW, 0.65))
	draw_texture_rect_region(CLEFS, Rect2(145, 17, 32, 48), region, PAPER)
	draw_line(Vector2(CURSOR, 10), Vector2(CURSOR, 82), Color(SHADOW, 0.35), 2.5, true)
	draw_line(Vector2(CURSOR, 10), Vector2(CURSOR, 82), GOLD, 1.2, true)
	draw_colored_polygon(PackedVector2Array([Vector2(CURSOR, 3), Vector2(CURSOR + 4, 9), Vector2(CURSOR, 15), Vector2(CURSOR - 4, 9)]), GOLD)
	var scroll := float(current)
	if current < count and lesson.count_left == 0 and lesson.remaining.is_empty() and lesson.is_processing() and (not lesson.automatic or lesson.started):
		var duration: float = lesson.step_duration()
		scroll += clampf(1.0 - lesson.time_left / duration, 0.0, 1.0)
	for i in range(first, end):
		var x := CURSOR + (i - scroll) * SPACING
		if x < 184 or x > size.x - 23:
			continue
		var ink := GOLD if i == current else PAPER
		if i < current:
			ink.a = 0.36
		var notes: Array = lesson.steps[i]
		if notes.is_empty():
			if i != current:
				ink.a *= 0.48
			draw_rect(Rect2(x - 4.5, CENTER - 3, 9, 4), Color(SHADOW, ink.a * 0.65))
			draw_rect(Rect2(x - 4, CENTER - 3, 8, 3), ink)
			continue
		var pitches: Dictionary = step_pitches[i]
		if not missing_pitches[i].is_empty():
			_draw_notes(x, missing_pitches[i], Color("#9ed5ff", ink.a * 0.56), false, 0.0)
		if pitches.is_empty():
			continue
		_draw_notes(x, pitches, Color(SHADOW, ink.a * 0.72), percussion, 1.4)
		_draw_notes(x, pitches, ink, percussion, 0.0)

func _ensure_step_cache(first := 0, end := -1) -> void:
	var chromatic: bool = lesson._chromatic()
	var count: int = lesson.steps.size()
	# A live transposition on a long score should only recalculate the
	# visible notes. Cache subsequent cells as they enter the viewport.
	if bank != cache_bank or chromatic != cache_chromatic or cache_tuning != lesson.base_pitch \
			or not is_same(cache_steps, lesson.steps) or not is_same(cache_sections, lesson.sections) \
			or step_pitches.size() != count:
		cache_bank = bank
		cache_chromatic = chromatic
		cache_tuning = lesson.base_pitch
		cache_steps = lesson.steps
		cache_sections = lesson.sections
		step_pitches.clear()
		missing_pitches.clear()
		step_pitches.resize(count)
		missing_pitches.resize(count)
	var pads: Array = lesson.pads
	for i in range(first, count if end < 0 else mini(end, count)):
		if step_pitches[i] != null:
			continue
		var pitches := {}
		var missing := {}
		var section: Dictionary = lesson.sections[i] if i < lesson.sections.size() else {}
		for pad: int in lesson.steps[i]:
			Pitch.append(pitches if pad in pads else missing, bank, pad, chromatic, section, cache_tuning, live_pitch)
		pitches.sort()
		missing.sort()
		step_pitches[i] = pitches
		missing_pitches[i] = missing


# Keep a chord's intervals and mark the octave when the original ledger
# lines would cross the strip boundary. One row spans at most 26 degrees.
static func octave_shift(low: int, high: int) -> int:
	if high > 26:
		return ceili((high - 26) / 7.0)
	if low < 0:
		return floori(low / 7.0)
	return 0


func _draw_notes(x: float, pitches: Dictionary, ink: Color, percussion: bool, lift: float) -> void:
	# B4 is the middle line. Adjacent chord tones occupy opposite sides of the stem.
	var degrees := pitches.values()
	var octaves := octave_shift(degrees.front().x, degrees.back().x)
	var baseline := CENTER + lift
	var highest: float = baseline + (13 + octaves * 7 - degrees.back().x) * HALF_LINE
	var lowest: float = baseline + (13 + octaves * 7 - degrees.front().x) * HALF_LINE
	if octaves:
		var label := str(7 * absi(octaves) + 1) + ("va" if octaves > 0 else "vb")
		if absi(octaves) > 1:
			label = str(7 * absi(octaves) + 1) + ("ma" if octaves > 0 else "mb")
		var y := (13.0 if highest > 17.0 else 86.0) + lift
		draw_string(FONT, Vector2(x - 17, y), label, HORIZONTAL_ALIGNMENT_CENTER, 34, 10, ink)
	for direction in [-1, 1]:
		for n in range(6, 15, 2):
			var y: float = baseline + direction * n * HALF_LINE
			if (direction > 0 and y <= lowest + 0.1) or (direction < 0 and y >= highest - 0.1):
				draw_texture_rect_region(GLYPHS, Rect2(x - 7, y - 1, 14, 2), Rect2(52, 2, 8, 8), ink)
	var up := highest + lowest >= baseline * 2
	var stem := x + (3.6 if up else -3.6)
	var width := 2.6 + lift * 0.45
	var top := maxf(1, highest - (17 if up else 0))
	var bottom := minf(size.y - 1, lowest + (0 if up else 17))
	draw_texture_rect_region(GLYPHS, Rect2(stem - width/2, top, width, bottom - top), Rect2(52, 14, 8, 8), ink)
	var previous := -10
	var last_accidental := -10
	var shifted := false
	for degree: Vector2i in degrees:
		shifted = degree.x <= previous + 1 and not shifted
		previous = degree.x
		var pos := Vector2(x, baseline + (13 + octaves * 7 - degree.x) * HALF_LINE)
		if shifted:
			pos.x += 7 if up else -7
		if degree.y:
			# Stagger adjacent accidentals instead of overprinting the glyphs.
			var outer := degree.x - last_accidental < 4 or (shifted and not up)
			if not outer:
				last_accidental = degree.x
			var sign_pos := Vector2(x - (22 if outer else 13), pos.y + 3)
			draw_string(FONT, sign_pos, "♯" if degree.y > 0 else "♭", HORIZONTAL_ALIGNMENT_LEFT, -1, 11 if degrees.size() > 1 else 13, ink)
		if percussion:
			draw_texture_rect_region(GLYPHS, Rect2(pos - Vector2.ONE * 5, Vector2.ONE * 10), Rect2(0, 44, 40, 40), ink)
		else:
			var half := Vector2(5.0, 4.0) * (1.0 + lift * 0.105)
			draw_texture_rect_region(GLYPHS, Rect2(pos - half, half * 2), Rect2(0, 0, 50, 40), ink)
