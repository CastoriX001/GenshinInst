extends Timer

const Library = preload("res://src/score/score_library.gd")
var path := ""
var snapshot := ""
var space := false
var saved_bpm := 0.0
var session := ""
var pending := {}
var last_saved := {}

func _ready() -> void:
	one_shot = true
	wait_time = 0.6
	timeout.connect(flush)
	get_parent().changed.connect(track)

func attach(file: String, lesson) -> void:
	finish()
	path = file
	snapshot = lesson.editor.text
	space = lesson.space_pause.button_pressed
	saved_bpm = lesson.tempo.value

func matches(lesson) -> bool:
	return not path.is_empty() and snapshot == lesson.editor.text and space == lesson.space_pause.button_pressed

func resume(lesson, fresh := false) -> bool:
	finish()
	if lesson.automatic or not matches(lesson) or not FileAccess.file_exists(path):
		return false
	session = path
	if fresh:
		return false
	var p: Dictionary = Library.state(path).get("progress", {})
	if p.is_empty() or p.total != lesson.steps.size() or p.step >= p.total:
		return false
	last_saved = p
	lesson.speed = p.speed
	lesson.loop_a = p.first
	lesson.loop_b = p.last
	lesson.looping = p.loop
	lesson.played_pitch = lesson.base_pitch
	lesson.paused = false
	lesson.seek(p.step)
	return true

func track() -> void:
	if session.is_empty():
		return
	var lesson = get_parent()
	if lesson.automatic or lesson.steps.is_empty():
		return
	pending = {"step": lesson.position_in_score, "total": lesson.steps.size(), "speed": lesson.speed,
		"first": lesson.loop_a, "last": lesson.loop_b, "loop": lesson.looping}
	if pending == last_saved:
		pending = {}
	elif lesson.position_in_score == lesson.steps.size():
		flush()
	elif is_stopped():
		start()

func flush() -> void:
	stop()
	if session.is_empty() or pending.is_empty():
		return
	var record := Library.state(session)
	record.progress = pending
	if Library.write_state(session, record):
		last_saved = pending
		pending = {}
	else:
		push_warning("Could not save practice progress")

func finish() -> void:
	flush()
	session = ""
	last_saved = {}
	pending = {}

func _notification(what: int) -> void:
	if is_inside_tree() and what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST]:
		flush()

func _exit_tree() -> void:
	flush()
