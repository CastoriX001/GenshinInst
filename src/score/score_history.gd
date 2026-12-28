extends RefCounted

# TextEdit owns the text and its undo/redo stack. Only keep the context of each
# document, keyed by the version where the whole score was replaced. Two scores
# with identical notes can have different timing, names and practice progress.
var documents: Array[Dictionary] = [{"start": 0}]
var current := 0
var newest := 0

func _remember(lesson) -> void:
	var progress = lesson.progress
	documents[current].state = {
		"bpm": lesson.tempo.value, "space": lesson.space_pause.button_pressed,
		"title": lesson.current_title, "path": progress.path,
		"saved_text": progress.snapshot, "saved_space": progress.space, "saved_bpm": progress.saved_bpm,
		"source": lesson.imported_text, "times": lesson.imported_times,
		"midi": lesson.midi, "bytes": lesson.midi_bytes,
		"bank": lesson.midi_bank, "chromatic": lesson.midi_chromatic,
	}

func replace(lesson, text: String) -> void:
	sync(lesson)
	var editor: TextEdit = lesson.editor
	documents.resize(current + 1)
	_remember(lesson)
	var view := {"version": editor.get_version(), "line": editor.get_caret_line(),
		"column": editor.get_caret_column(), "scroll": editor.scroll_vertical}
	if editor.has_selection():
		view.selection = [editor.get_selection_from_line(), editor.get_selection_from_column(),
			editor.get_selection_to_line(), editor.get_selection_to_column()]
	documents[current].view = view
	editor.text = text
	editor.scroll_vertical = 0
	newest = editor.get_version()
	documents.append({"start": newest})
	current += 1

func sync(lesson) -> void:
	var editor: TextEdit = lesson.editor
	var version := editor.get_version()
	# Editing after undo creates a new branch, even when the notes happen to match.
	if version > newest:
		newest = version
		documents.resize(current + 1)
		return
	var target := current
	while target > 0 and version < documents[target].start:
		target -= 1
	while target + 1 < documents.size() and version >= documents[target + 1].start:
		target += 1
	if target == current:
		return
	_remember(lesson)
	current = target
	var state: Dictionary = documents[current].state
	var progress = lesson.progress
	progress.path = state.path
	progress.snapshot = state.saved_text
	progress.space = state.saved_space
	progress.saved_bpm = state.saved_bpm
	lesson.current_title = state.title
	lesson.imported_text = state.source
	lesson.imported_times = state.times
	lesson.midi = state.midi
	lesson.midi_bytes = state.bytes
	lesson.midi_bank = state.bank
	lesson.midi_chromatic = state.chromatic
	lesson.space_pause.set_pressed_no_signal(state.space)
	lesson.tempo.value = state.bpm
	var view: Dictionary = documents[current].get("view", {})
	if view.get("version", -1) == version:
		editor.set_caret_line(view.line, false)
		editor.set_caret_column(view.column, false)
		if view.has("selection"):
			editor.select.callv(view.selection)
		editor.scroll_vertical = view.scroll

func update_path(old: String, path := "", title := "") -> void:
	# A deleted or overwritten file no longer belongs to the previous draft.
	for document in documents:
		if document.has("state") and document.state.path == old:
			document.state.path = path
			document.state.title = title
