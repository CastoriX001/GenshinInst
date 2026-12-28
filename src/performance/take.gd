extends Node

const Banks = preload("res://src/performance/instruments.gd")
const Keys = preload("res://src/app/preferences.gd")
const Parser = preload("res://src/score/text_score.gd")
const MAX_EVENTS := 100000
const MAX_TIME := 3600000
signal finished(title: String, success: bool)
signal clock_changed(seconds: int)

var folder := "user://takes"
var pending_title := ""
var recording := false
var replaying := false
var events := []
var notes := 0
var started := 0
var second := -1
var cursor := 0
var previous := {}
var loaded := {}
var player

func _ready() -> void:
	player = get_parent()
	set_process(false)

func _snapshot() -> Dictionary:
	return {"bank":player.bank, "pitch":player.transpose, "piano":player.piano_button.button_pressed, "pedal":player.pedal_latched}

func begin() -> void:
	if recording or replaying or not pending_title.is_empty():
		return
	player._release_inputs()
	player._stop_voices()
	events = [[0, "bank", Banks.BANKS[player.bank].id], [0, "piano", player.piano_button.button_pressed],
		[0, "pitch", player.transpose], [0, "pedal", player.pedal.button_pressed]]
	notes = 0
	recording = true
	second = -1
	started = Time.get_ticks_msec()
	set_process(true)

func log_event(kind: String, value: Variant) -> void:
	if not recording or events.size() >= MAX_EVENTS:
		return
	var ms := mini(MAX_TIME, Time.get_ticks_msec() - started)
	if kind == "down":
		notes += 1
	events.append([ms, kind, value])

func finish() -> void:
	if not recording:
		return
	var end_ms := mini(MAX_TIME, Time.get_ticks_msec() - started)
	for pad in player.held.size():
		if player.held[pad] > 0:
			events.append([end_ms, "up", pad])
	events.append([end_ms, "end", 0])
	recording = false
	set_process(false)
	if not notes:
		finished.emit("", false)
		return
	# Finalize exactly once. Retrying must not change timestamps or append releases.
	pending_title = Time.get_datetime_string_from_system(false, true).replace(":", "-")
	if not retry_save():
		finished.emit(pending_title, false)

func retry_save() -> bool:
	return _save_pending(folder)

func save_elsewhere(path := "") -> bool:
	# Mobile platforms do not expose a writable native Save As picker.
	if path.is_empty():
		return _save_pending(folder + "_recovered")
	if pending_title.is_empty() or not path.to_lower().ends_with(".take") or not _write(path):
		return false
	pending_title = ""
	finished.emit("", true)
	return true

func discard_pending() -> void:
	if not pending_title.is_empty():
		pending_title = ""
		events.clear()
		notes = 0

func _save_pending(directory: String) -> bool:
	if pending_title.is_empty():
		return false
	if not DirAccess.dir_exists_absolute(directory):
		if FileAccess.file_exists(directory) or DirAccess.make_dir_recursive_absolute(directory) != OK:
			return false
	var title := pending_title
	var index := 1
	while FileAccess.file_exists(path_for(title)):
		index += 1
		title = pending_title + " (" + str(index) + ")"
	if not _write(directory.path_join(title + ".take")):
		return false
	pending_title = ""
	finished.emit(title, true)
	return true

func _write(path: String) -> bool:
	if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
		return false
	var temp := path + ".part"
	if FileAccess.file_exists(temp):
		temp += "." + str(Time.get_ticks_usec())
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	var data := JSON.stringify({"version":1,"events":events}).to_utf8_buffer()
	file.store_buffer(data)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	# A buffered write can fail late on full storage. Check the staged file
	# before publishing it and letting the next performance replace our events.
	if ok and FileAccess.get_file_as_bytes(temp) == data and not FileAccess.file_exists(path):
		if DirAccess.rename_absolute(temp, path) == OK:
			return true
	DirAccess.remove_absolute(temp)
	return false

func path_for(title: String) -> String:
	var path := folder.path_join(title + ".take")
	var backup := (folder + "_recovered").path_join(title + ".take")
	return backup if not FileAccess.file_exists(path) and FileAccess.file_exists(backup) else path

func titles() -> PackedStringArray:
	var names := PackedStringArray()
	for directory in [folder, folder + "_recovered"]:
		if not DirAccess.dir_exists_absolute(directory):
			continue
		for file in DirAccess.get_files_at(directory):
			if file.ends_with(".take"):
				names.append(file.trim_suffix(".take"))
	names.sort()
	names.reverse()
	return names

static func _integer(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and value >= low and value <= high and value == int(value)

func read(title: String) -> Array:
	var file := FileAccess.open(path_for(title), FileAccess.READ)
	if not file or file.get_length() > 8388608:
		return []
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return []
	var data = json.data
	if not data is Dictionary or data.get("version") != 1 or not data.get("events") is Array:
		return []
	var rows: Array = data.events
	if rows.size() < 6 or rows.size() > MAX_EVENTS + 128:
		return []
	var last := 0
	var bank := 0
	var piano := false
	var has_notes := false
	for i in rows.size():
		var row = rows[i]
		if not row is Array or row.size() != 3 or not _integer(row[0], last, MAX_TIME) or not row[1] is String:
			return []
		if i < 4 and (row[0] != 0 or row[1] != ["bank","piano","pitch","pedal"][i]):
			return []
		last = int(row[0])
		row[0] = last
		match row[1]:
			"bank":
				bank = Banks.saved_index(row[2])
				if not row[2] is String or Banks.BANKS[bank].id != row[2]:
					return []
			"piano", "pedal":
				if not row[2] is bool:
					return []
				if row[1] == "piano":
					piano = row[2]
			"down", "up":
				if not _integer(row[2], 0, Banks.PAD_COUNT - 1):
					return []
				row[2] = int(row[2])
				if row[1] == "down":
					if row[2] not in Banks.playable(bank, piano):
						return []
					has_notes = true
			"pitch":
				if not _integer(row[2], -24, 24):
					return []
				row[2] = int(row[2])
			"end":
				if i != rows.size()-1:
					return []
				row[2] = 0 # JSON decodes the unused end marker as a float.
			_:
				return []
	return rows if has_notes and rows.back()[1] == "end" else []

func replay(rows: Array) -> bool:
	if recording or replaying or not pending_title.is_empty() or rows.is_empty() or not player.practice.steps.is_empty():
		return false
	loaded.clear()
	loaded[player.bank] = player.samples
	for row in rows:
		if row[1] == "bank":
			var index := Banks.saved_index(row[2])
			if not loaded.has(index):
				loaded[index] = Banks.load_bank(index)
				if loaded[index].is_empty():
					loaded.clear()
					return false
	player.loading_serial += 1
	player.loading_index = -1
	player._stop_preview()
	player._save()
	player._release_inputs()
	player._stop_voices()
	previous = _snapshot()
	events = rows
	replaying = true
	cursor = 0
	second = -1
	started = Time.get_ticks_msec()
	set_process(true)
	return true

func _apply(kind: String, value: Variant) -> void:
	match kind:
		"bank":
			var index := Banks.saved_index(value)
			if index != player.bank:
				player._apply_bank(index, loaded[index])
		"piano":
			if player.piano_button.button_pressed != value:
				player._release_inputs()
				player.piano_button.set_pressed_no_signal(value)
				player._sync_playable_pads()
				player._layout()
		"pitch":
			player._set_pitch(value)
		"pedal":
			player.pedal_latched = value
			player.pedal.button_pressed = value
		"up", "down":
			player._assign("take%d" % value, value if kind == "down" else -1, false)

func stop_replay(natural := false) -> void:
	if not replaying:
		return
	set_process(false)
	player._release_inputs()
	if natural:
		player._release_bank()
	else:
		player._stop_voices()
	_apply("piano", previous.piano)
	_apply("bank", Banks.BANKS[previous.bank].id)
	_apply("pitch", previous.pitch)
	_apply("pedal", previous.pedal)
	player._listen(-1)
	loaded.clear()
	replaying = false
	finished.emit("", true)

func advance(ms: int) -> void:
	while replaying and cursor < events.size() and events[cursor][0] <= ms:
		var event: Array = events[cursor]
		cursor += 1
		if event[1] == "end":
			stop_replay(true)
			return
		_apply(event[1], event[2])

func _process(_delta: float) -> void:
	var ms := Time.get_ticks_msec() - started
	if second != ms / 1000:
		second = ms / 1000
		clock_changed.emit(second)
	if recording and (ms >= MAX_TIME or events.size() >= MAX_EVENTS):
		finish()
	elif replaying:
		advance(ms)

# Group overlapping attacks within 35 ms, without merging repeated notes,
# quick releases, transposition boundaries or changes of instrument.
static func to_score(rows: Array) -> Dictionary:
	var times := []
	var groups := []
	var pitch := 0
	var last_pitch := 0
	var split := true
	var first := -1
	for row in rows:
		match row[1]:
			"pitch":
				pitch = row[2]
				split = true
			"bank", "piano", "up":
				split = true
			"down":
				var pad: int = row[2]
				var key := Keys.DEFAULT_KEYS[Banks.natural(pad)] + ("#" if pad >= 21 else "")
				if first < 0:
					first = row[0]
				var at: int = row[0] - first
				if split or at - times.back() > 35 or key in groups.back().keys_list:
					times.append(maxi(at, int(times.back()) + 1) if not times.is_empty() else at)
					groups.append({"shift":pitch,"keys_list":PackedStringArray()})
				groups.back().keys_list.append(key)
				split = false
	if groups.is_empty() or groups.size() > 10000:
		return {}
	var parts := PackedStringArray()
	for i in groups.size():
		var group: Dictionary = groups[i]
		var token := ""
		if last_pitch != group.shift:
			token = "(%+d)" % group.shift
			last_pitch = group.shift
		var letters := "".join(group.keys_list)
		token += "[" + letters + "]" if group.keys_list.size() > 1 else letters
		parts.append(("\n" if i and i % 12 == 0 else "") + token)
	var text := "@concert\n" + " ".join(parts)
	if text.length() > 50000 or Parser.new().parse(text, false, 10000).size() != times.size():
		return {}
	return {"text":text, "times":times, "space":false, "tempo":90}
