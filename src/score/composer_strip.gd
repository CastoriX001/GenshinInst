extends Control

signal step_pressed(index: int)
signal marker_pressed(index: int)
signal insert_at_start

const Styles := preload("res://src/ui/drawer_theme.gd")
const Instruments := preload("res://src/performance/instruments.gd")
const Pitch := preload("res://src/score/sounding_pitch.gd")
const FONT := preload("res://zh-cn.ttf")
const SIDE := 42.0
const SLOT := 60.0
const HEADER := 32.0
const EDGE := 6.0
const SCROLL_THRESHOLD := 8.0
const MOUSE := -1
const IDLE := -2

var _glass := ColorRect.new()
var _window := Control.new()
var _track := Control.new()
var _score
var _revision := -1
var _edges := PackedFloat32Array()
var _beats := PackedFloat64Array()
var _cursor := 0
var _selected := false
var _playing := -1
var _scroll := 0.0
var _pointer := IDLE
var _start := Vector2.ZERO
var _origin := 0.0
var _dragging := false
var _scrubbing := false
var _grab := 0.0
var _hover := -1
var _bank := 0
var _chromatic := false
var _tuning := 0
var _live_pitch := 0

var _cell := Styles.box(Color("#fffdf1ce"), 9, Color("#ffffff8a"))
var _lit := Styles.box(Styles.PAPER, 9, Styles.PRESS)
var _chosen := Styles.box(Styles.TEAL, 9, Color("#e1fdef"))
var _preview := Styles.box(Styles.GOLD, 9, Color("#c69337"))
var _append := Styles.box(Color("#deeee8bf"), 9, Styles.PAPER)
var _badge := Styles.box(Color("#d0e9e6"), 6, Color("#28787252"))
var _badge_active := Styles.box(Styles.TEAL, 6)


func _init() -> void:
	add_child(_glass)
	add_child(_window)
	_window.add_child(_track)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	for child in [_glass, _window, _track]:
		child.mouse_filter = MOUSE_FILTER_IGNORE
	_glass.show_behind_parent = true
	Styles.glass_panel(_glass)
	# Only the notes are clipped. The glass and page arrows stay fixed.
	_window.clip_contents = true
	_track.draw.connect(_draw_track)
	resized.connect(_layout)
	visibility_changed.connect(_cancel_pointer)
	mouse_exited.connect(_clear_hover)
	_layout()


func _layout() -> void:
	_glass.size = size
	_window.position = Vector2(SIDE, 0)
	_window.size = Vector2(maxf(0, size.x - 2 * SIDE), size.y)
	_track.size = _window.size
	_follow()


func set_instrument(bank: int, chromatic: bool, tuning: int, live_pitch: int) -> void:
	if _bank == bank and _chromatic == chromatic and _tuning == tuning and _live_pitch == live_pitch:
		return
	_bank = bank
	_chromatic = chromatic
	_tuning = tuning
	_live_pitch = live_pitch
	_track.queue_redraw()


func refresh(document, cursor: int, selected: bool, playback_index := -1) -> void:
	var changed: bool = document != _score or document.revision != _revision
	if changed:
		var consecutive: bool = document == _score and document.revision == _revision + 1
		_score = document
		_revision = document.revision
		_measure(document.changed_from if consecutive else 0)
	# Repeated Home/End must reveal the caret even after a manual scroll.
	_cursor = clampi(cursor, 0, document.steps.size())
	_selected = selected and _cursor < document.steps.size()
	_playing = playback_index
	_cancel_pointer()
	_follow()


# A prefix index lets playback and dragging draw just the visible steps.
# Very long holds keep an explicit multiplier instead of pushing the onset offscreen.
func _measure(first := 0) -> void:
	var count: int = _score.steps.size()
	_edges.resize(count + 2)
	_beats.resize(count + 1)
	_edges[0] = EDGE
	_beats[0] = 0
	for i in range(first, count):
		var section: Dictionary = _score.sections[i]
		var length := 1 + int(section.get("hold", 0))
		_edges[i + 1] = _edges[i] + SLOT * mini(length, 4)
		_beats[i + 1] = _beats[i] + length / float(section.get("grid", _score.grid))
	_edges[count + 1] = _edges[count] + SLOT


func _limit() -> float:
	return maxf(0, _edges[-1] + EDGE - _window.size.x) if not _edges.is_empty() else 0.0


func _follow() -> void:
	if _edges.is_empty():
		return
	var i := _playing if _playing >= 0 else _cursor
	i = mini(i, _edges.size() - 2)
	var end := _edges[i + 1] + EDGE
	_scroll_to(minf(_edges[i] - EDGE, maxf(_scroll, end - _window.size.x)))


func _scroll_to(value: float) -> void:
	_scroll = clampf(value, 0, _limit())
	_hover = -1
	queue_redraw()
	_track.queue_redraw()


func _index_at(x: float) -> int:
	return _edges.bsearch(x + _scroll, false) - 1


func _draw() -> void:
	if not _score or _score.steps.is_empty():
		return
	for direction in [-1, 1]:
		if direction > 0 and _limit() <= 0:
			continue
		var center := Vector2(SIDE / 2 if direction < 0 else size.x - SIDE / 2, size.y / 2)
		var at_start: bool = direction < 0 and _scroll == 0
		var left_enabled := _scroll > 0 or _cursor > 0 or _selected
		var enabled: bool = _playing < 0 and (left_enabled if direction < 0 else _scroll < _limit())
		var color := Styles.TEAL if enabled else Color(Styles.PAPER, 0.45)
		if enabled:
			draw_circle(center, 16, Color(Styles.PAPER, 0.8), true, -1, true)
		if at_start:
			draw_line(center + Vector2(-8, -9), center + Vector2(-8, 9), color, 2.5, true)
			center.x += 2
		draw_polyline(PackedVector2Array([
			center + Vector2(-4 * direction, -8), center + Vector2(4 * direction, 0),
			center + Vector2(-4 * direction, 8)]), color, 3.5, true)


func _label(text: String, center: Vector2, px: int, color: Color) -> void:
	var width := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_track.draw_string(FONT, center + Vector2(-width / 2, px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _glass_label(text: String, center: Vector2, px: int) -> void:
	_label(text, center + Vector2.DOWN, px, Color(Styles.INK, 0.75))
	_label(text, center, px, Styles.PAPER)


func _marker_text(mark: Dictionary, index: int) -> String:
	var value := int(mark.value)
	match mark.key:
		"bpm": return "%d BPM" % value
		"grid": return tr("每拍 %d 格") % value
		"transpose": return "%+d" % value
		"key":
			if value:
				return "%+d" % value
			# A reset returns to the section's origin, which can be non-C.
			var origin := {"concert": _score.section_at(index).get("concert", false)}
			return Pitch.name_for(Pitch.shift(origin, _tuning, _live_pitch))
		"volume": return "%d%%" % value
		"gate": return tr("音长") + " %d%%" % value
		"concert": return tr("原调")
		"reset": return tr("重置")
	return tr("标记")


func _draw_header(index: int, rect: Rect2, active: bool) -> void:
	var count: int = _score.markers_count(index)
	var center := Vector2(rect.get_center().x, HEADER / 2 + 1)
	if count:
		var marks: Array = _score.markers_at(index, 0, 2)
		var caption := _marker_text(marks[0], index)
		if count > 1:
			caption += "  " + _marker_text(marks[1], index) if count == 2 else "  +%d" % (count - 1)
		var px := 13
		var width := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		while width > rect.size.x - 4 and px > 11:
			px -= 1
			width = FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if width > rect.size.x - 4:
			px = 13
			caption = tr("标记") + " %d" % count if count > 1 else tr("标记")
			width = FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			if width > rect.size.x - 4:
				caption = "+%d" % count
				width = FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var badge := Vector2(minf(width + 14, rect.size.x), 23)
		_track.draw_style_box(_badge_active if active else _badge, Rect2(center - badge / 2, badge))
		_label(caption, center, px, Styles.PAPER if active else Styles.TEAL)
	elif absf(_beats[index] - roundf(_beats[index])) < 0.0000001:
		_glass_label(str(roundi(_beats[index]) + 1), Vector2(rect.position.x + SLOT / 2 - 3, center.y), 13)
	else:
		_track.draw_circle(Vector2(rect.position.x + SLOT / 2 - 3, center.y), 2, Styles.PAPER, true, -1, true)


func _pitches(index: int) -> Dictionary:
	var result := {}
	for pad: int in _score.steps[index]:
		# Drum pads retain their physical row and column regardless of tuning.
		if Instruments.BANKS[_bank].has("hits"):
			var white := Instruments.natural(pad)
			var slot := (2 - floori(white / 7.0)) * 7 + white % 7
			result[slot] = Vector2i(slot, 0)
		else:
			Pitch.append(result, _bank, pad, _chromatic, _score.sections[index], _tuning, _live_pitch)
	result.sort()
	return result


func _draw_notes(index: int, rect: Rect2, ink: Color) -> void:
	var center := Vector2(rect.position.x + SLOT / 2 - 3, rect.get_center().y)
	if _score.steps[index].is_empty():
		_label("0", center, 23, Color(ink, 0.72))
		return
	# Display high notes first without changing the original chord or key order.
	var chord := _pitches(index).values()
	chord.reverse()
	# A second column keeps all four tones of a G7 visible. Reserve the
	# last position for a count only when a chord exceeds six tones.
	var columns := 2 if chord.size() > 3 else 1
	var rows := mini(ceili(float(chord.size()) / columns), 3)
	var gap := rect.size.y / rows
	var px := mini(15 if columns == 2 else 25, floori(gap - 8))
	for j in mini(chord.size(), 6):
		var x := center.x + (j % columns - (columns - 1) * 0.5) * 25
		var point := Vector2(x, rect.position.y + gap * (floori(float(j) / columns) + 0.5))
		if j == 5 and chord.size() > 6:
			_label("+%d" % (chord.size() - 5), point, 11, ink)
			continue
		var note: Vector2i = chord[j]
		var degree := str(posmod(note.x, 7) + 1)
		var accidental := "♯" if note.y > 0 else ("♭" if note.y < 0 else "")
		var octave := floori(note.x / 7.0) - 1
		point.y += signi(octave) * 2
		_label(accidental + degree, point, px, ink)
		if octave != 0:
			point.x += FONT.get_string_size(accidental, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2
			point.y -= (px * 0.51 + 3) * signi(octave)
			var radius := maxf(px * 0.07, 1.2)
			for dot in absi(octave):
				var dx := (dot - (absi(octave) - 1) * 0.5) * radius * 2.8
				_track.draw_circle(point + Vector2(dx, 0), radius, ink, true, -1, true)
	var length := 1 + int(_score.sections[index].get("hold", 0))
	if length > 1:
		var end := rect.end.x - (76 if length > 4 else 15)
		_track.draw_line(center + Vector2(24, 0), Vector2(end, center.y), Color(ink, 0.55), 2, true)
		if length > 4:
			_label("×%d" % length, Vector2(rect.end.x - 40, center.y), 15, ink)


func _draw_track() -> void:
	if not _score or _edges.is_empty():
		return
	var first := maxi(0, _index_at(0))
	var last := mini(_score.steps.size(), _index_at(_window.size.x))
	for i in range(first, last + 1):
		var x := _edges[i] - _scroll
		var rect := Rect2(x + 3, HEADER, _edges[i + 1] - _edges[i] - 6, size.y - HEADER - 10)
		var selected := _playing < 0 and i == _cursor and _selected
		var active := selected or i == _playing
		_draw_header(i, rect, active)
		if i == _score.steps.size():
			_track.draw_style_box(_lit if _hover == i else _append, rect)
			_label("+", rect.get_center(), 26, Styles.TEAL)
			if i == 0:
				_glass_label(tr("点琴键写谱"), _window.size / 2, 19)
		else:
			var style := _lit if i == _hover else _cell
			if active:
				style = _chosen if selected else _preview
			_track.draw_style_box(style, rect)
			_draw_notes(i, rect, Styles.PAPER if selected else Styles.INK)
		if _playing < 0 and i == _cursor and not _selected:
			var top := Vector2(x, rect.position.y)
			var bottom := Vector2(x, rect.end.y)
			_track.draw_line(top, bottom, Color("#ad7c2b"), 4, true)
			_track.draw_line(top, bottom, Styles.GOLD, 2, true)
			for point in [top, bottom]:
				_track.draw_colored_polygon(PackedVector2Array([point + Vector2.UP * 5,
					point + Vector2.RIGHT * 4, point + Vector2.DOWN * 5, point + Vector2.LEFT * 4]), Color("#e6ac43"))
	if _limit() > 0:
		var width := _window.size.x
		var thumb := _thumb_width()
		var left := (width - thumb) * _scroll / _limit()
		_track.draw_rect(Rect2(0, size.y - 6, width, 2), Color(Styles.PAPER, 0.38))
		_track.draw_rect(Rect2(left, size.y - 7, thumb, 4), Styles.GOLD)


func _thumb_width() -> float:
	var width := _window.size.x
	return maxf(32, width * width / (width + _limit()))


func _scrub(x: float) -> void:
	var travel := _window.size.x - _thumb_width()
	if travel > 0:
		_scroll_to((x - SIDE - _grab) / travel * _limit())


func _clear_hover() -> void:
	_hover = -1
	_track.queue_redraw()


func _cancel_pointer() -> void:
	_pointer = IDLE
	_dragging = false
	_scrubbing = false
	_clear_hover()


func _press(id: int, point: Vector2, down: bool, canceled: bool) -> void:
	if down:
		if _pointer == IDLE or _pointer == id:
			_cancel_pointer()
			_pointer = id
			_start = point
			_origin = _scroll
			if _limit() > 0 and point.y >= size.y - 14 and _window.get_rect().has_point(point):
				_scrubbing = true
				var thumb := _thumb_width()
				var offset := point.x - SIDE - (_window.size.x - thumb) * _scroll / _limit()
				_grab = offset if 0 <= offset and offset <= thumb else thumb / 2
				_scrub(point.x)
		return
	if id != _pointer:
		return
	var tap := not canceled and not _scrubbing and not _dragging and _start.distance_to(point) < SCROLL_THRESHOLD
	_cancel_pointer()
	if not tap or not Rect2(Vector2.ZERO, size).has_point(point):
		return
	if point.x < SIDE and _scroll == 0:
		if _cursor > 0 or _selected:
			insert_at_start.emit()
		return
	if point.x < SIDE or point.x >= size.x - SIDE:
		var direction := -1 if point.x < SIDE else 1
		_scroll_to(_scroll + direction * (_window.size.x - SLOT))
		return
	var index := _index_at(point.x - SIDE)
	if index < 0 or index > _score.steps.size():
		return
	if point.y < HEADER and _score.markers_count(index) > 0:
		marker_pressed.emit(index)
	else:
		step_pressed.emit(index)


func _drag(id: int, point: Vector2) -> void:
	if _pointer != id:
		return
	if _scrubbing:
		_scrub(point.x)
		return
	var distance := _start.x - point.x
	if _dragging or absf(distance) >= SCROLL_THRESHOLD:
		_dragging = true
		_scroll_to(_origin + distance)


func _gui_input(event: InputEvent) -> void:
	if _playing >= 0 or not _score or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		_press(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_press(MOUSE, event.position, event.pressed, event.canceled)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			var back: bool = event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]
			_scroll_to(_scroll + SLOT * event.factor * (-1 if back else 1))
	elif event is InputEventMouseMotion:
		_drag(MOUSE, event.position)
		if _pointer == IDLE:
			var index := _index_at(event.position.x - SIDE) if _window.get_rect().has_point(event.position) else -1
			if index != _hover:
				_hover = index
				_track.queue_redraw()
	elif event is InputEventPanGesture:
		_scroll_to(_scroll + SLOT * (event.delta.x if absf(event.delta.x) >= absf(event.delta.y) else event.delta.y))
