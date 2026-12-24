extends Control

const Instruments = preload("res://src/performance/instruments.gd")
const FONT := preload("res://zh-cn.ttf")
const CLEFS := preload("res://art/clefs.svg")
# Batch heads, stems and ledger lines through a single small texture.
const GLYPHS := preload("res://art/score_marks.svg")
const GOLD := Color("#ffda79")
const SHADOW := Color("#163651")
const PAPER := Color("#fff9eb")
const CURSOR := 228.0
const SPACING := 36.0
const CENTER := 41.0
const HALF_LINE := 3.2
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



func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(696, 90)
	set_process(false)
	hide()
	for line in range(-2, 3):
		var y := CENTER + line * HALF_LINE * 2
		staff_lines.append(PackedVector2Array([
			Vector2(147, y), Vector2(177, y), Vector2(640, y), Vector2(692, y)]))
		staff_shadows.append(PackedColorArray([
			Color.TRANSPARENT, Color(SHADOW, 0.23), Color(SHADOW, 0.23), Color.TRANSPARENT]))
		staff_papers.append(PackedColorArray([
			Color(PAPER, 0), Color(PAPER, 0.65), Color(PAPER, 0.65), Color(PAPER, 0)]))


func refresh(index: int) -> void:
	bank = index
	visible = not lesson.steps.is_empty()
	set_process(visible and lesson.is_processing() and not lesson.paused)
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
	_ensure_step_cache()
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
	if current < count and lesson.is_processing() and (not lesson.automatic or lesson.started):
		var duration: float = lesson.step_duration()
		scroll += clampf(1.0 - lesson.time_left / duration, 0.0, 1.0)
	for i in range(maxi(0, current - 2), mini(count, current + 15)):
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
	var progress := clampf(scroll / count, 0.0, 1.0)
	draw_line(Vector2(18, 71), Vector2(118, 71), Color("#ffffff40"), 2)
	draw_line(Vector2(18, 71), Vector2(18 + progress * 100, 71), GOLD, 2)

func _ensure_step_cache() -> void:
	var chromatic: bool = lesson._chromatic()
	if bank == cache_bank and chromatic == cache_chromatic and is_same(cache_steps, lesson.steps):
		return
	cache_bank = bank
	cache_chromatic = chromatic
	cache_steps = lesson.steps
	step_pitches.clear()
	missing_pitches.clear()
	var spec: Dictionary = Instruments.BANKS[bank]
	var percussion := spec.has("hits")
	var flats: Array = spec.get("flats", [])
	var pads: Array = lesson.pads
	for notes in lesson.steps:
		var pitches := {}
		var missing := {}
		for pad in notes:
			var base := Instruments.natural(pad)
			var index := (2 - floori(base / 7.0)) * 7 + base % 7
			if pad not in pads:
				missing[index] = false
			elif percussion:
				pitches[8 + pads.find(pad)] = false
			elif spec.get("layout", "") == "chords" and pad < 7:
				for degree in Instruments.CHORD_DEGREES[pad]:
					pitches[7 + degree] = false
			else:
				if pad >= 21:
					pitches[index + 0.25] = "#"
				else:
					pitches[index] = not chromatic and pad in flats
		pitches.sort()
		missing.sort()
		step_pitches.append(pitches)
		missing_pitches.append(missing)


func _draw_notes(x: float, pitches: Dictionary, ink: Color, percussion: bool, lift: float) -> void:
	# B4 is the middle line. Adjacent chord tones occupy opposite sides of the stem.
	var degrees := pitches.keys()
	var baseline := CENTER + lift
	var highest := baseline + (13 - int(degrees.back())) * HALF_LINE
	var lowest := baseline + (13 - int(degrees.front())) * HALF_LINE
	for direction in [-1, 1]:
		for n in range(6, 15, 2):
			var y: float = baseline + direction * n * HALF_LINE
			if (direction > 0 and y <= lowest + 0.1) or (direction < 0 and y >= highest - 0.1):
				draw_texture_rect_region(GLYPHS, Rect2(x - 7, y - 1, 14, 2), Rect2(52, 2, 8, 8), ink)
	var up := highest + lowest >= baseline * 2
	var stem := x + (3.6 if up else -3.6)
	var width := 2.6 + lift * 0.45
	draw_texture_rect_region(GLYPHS, Rect2(stem - width/2, highest - (17 if up else 0), width, lowest - highest + 17), Rect2(52, 14, 8, 8), ink)
	var previous := -10
	var shifted := false
	for degree in degrees:
		shifted = int(degree) <= previous + 1 and not shifted
		previous = int(degree)
		var pos := Vector2(x, baseline + (13 - int(degree)) * HALF_LINE)
		if shifted:
			pos.x += 7 if up else -7
		if pitches[degree]:
			draw_string(FONT, pos + Vector2(-13, 3), "#" if typeof(pitches[degree]) == TYPE_STRING else "♭", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
		if percussion:
			draw_texture_rect_region(GLYPHS, Rect2(pos - Vector2.ONE * 5, Vector2.ONE * 10), Rect2(0, 44, 40, 40), ink)
		else:
			var half := Vector2(5.0, 4.0) * (1.0 + lift * 0.105)
			draw_texture_rect_region(GLYPHS, Rect2(pos - half, half * 2), Rect2(0, 0, 50, 40), ink)
