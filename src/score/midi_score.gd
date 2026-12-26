extends RefCounted

# Standard MIDI files with a PPQN clock. Keep note onsets in ticks until all
# tracks (including the conductor track) have supplied their tempo events.
const Instruments = preload("res://src/performance/instruments.gd")
const Fingering := preload("res://src/score/chromatic_fingering.gd")
const KEYS = preload("res://src/app/preferences.gd").DEFAULT_KEYS
const INVALID := "MIDI 文件损坏或不完整。"
const TOO_LONG := "谱面过长，请分段练习。"
var error := ""
var times := []
var folded := 0
var approximated := 0
var _bytes: PackedByteArray
var _pos := 0
var _end := 0
var _groups := {}
var _tempos := {}
var _notes := 0

func _read(count: int) -> int:
	if _pos + count > _end:
		error = INVALID
		return 0
	var value := 0
	for i in count:
		value = (value << 8) | _bytes[_pos]
		_pos += 1
	return value

func _variable() -> int:
	var value := 0
	for i in 4:
		var b := _read(1)
		value = (value << 7) | (b & 127)
		if b < 128:
			return value
	error = INVALID
	return 0

func _track(limit: int) -> void:
	var tick := 0
	var running := 0
	while _pos < _end and error.is_empty():
		tick += _variable()
		var status := _read(1)
		if status < 128:
			if running == 0:
				error = INVALID
				return
			status = running
			_pos -= 1
		running = status if status < 0xf0 else 0
		if status in [0xff, 0xf0, 0xf7]:
			var kind := _read(1) if status == 0xff else -1
			var length := _variable()
			if _pos + length > _end:
				error = INVALID
				return
			if kind == 0x2f:
				if length != 0 or _pos != _end:
					error = INVALID
				return
			if kind == 0x51:
				var tempo := _read(3)
				if length != 3 or tempo == 0:
					error = INVALID
					return
				_tempos[tick] = tempo
			else:
				_pos += length
			continue
		var op := status >> 4
		var note := _read(1)
		var velocity := 0 if op in [12, 13] else _read(1)
		if op == 15 or note > 127 or velocity > 127 or not error.is_empty():
			error = INVALID
			return
		if op == 9 and velocity > 0 and (status & 15) != 9:
			_notes += 1
			if not _groups.has(tick):
				_groups[tick] = {}
			_groups[tick][note] = true
			if _groups.size() > limit or _notes > limit * 21:
				error = TOO_LONG
				return
	error = INVALID

func parse(data: PackedByteArray, limit: int) -> bool:
	_bytes = data
	_pos = 0
	_end = data.size()
	error = ""
	_groups.clear()
	_tempos.clear()
	_notes = 0
	times.clear()
	if _read(4) != 0x4d546864 or _read(4) != 6:
		error = INVALID
		return false
	var format := _read(2)
	var tracks := _read(2)
	var division := _read(2)
	if format > 1 or division >= 32768:
		error = "仅支持按拍计时的 MIDI 0 或 1 型文件。"
		return false
	if division == 0 or tracks == 0 or (format == 0 and tracks != 1):
		error = INVALID
		return false
	for i in tracks:
		_end = data.size()
		if _read(4) != 0x4d54726b:
			error = INVALID
			return false
		var length := _read(4)
		_end = _pos + length
		if _end > data.size() or not error.is_empty():
			error = INVALID
			return false
		_track(limit)
		if not error.is_empty():
			return false
	if _groups.is_empty():
		error = "MIDI 中没有可演奏的旋律音符。"
		return false
	var changes := _tempos.keys()
	changes.sort()
	var tempo := 500000
	var last := 0
	var elapsed := 0.0
	var index := 0
	var ticks := _groups.keys()
	ticks.sort()
	for tick in ticks:
		while index < changes.size() and changes[index] <= tick:
			var change: int = changes[index]
			elapsed += (change - last) * float(tempo) / division
			last = change
			tempo = _tempos[change]
			index += 1
		var ms: float = (elapsed + (tick - last) * float(tempo) / division) / 1000.0
		if ms > 3600000:
			error = TOO_LONG
			return false
		times.append(ms)
	_bytes = PackedByteArray()
	return true

func arrange(bank: int, max_chars: int, chromatic := false) -> String:
	error = ""
	folded = 0
	approximated = 0
	var spec: Dictionary = Instruments.BANKS[bank]
	if spec.has("hits"):
		error = "请切换到旋律乐器后再导入 MIDI。"
		return ""
	var pads := Instruments.playable(bank, chromatic)
	var pitches := {}
	for i in pads.size():
		var pad: int = pads[i]
		if spec.get("layout", "") == "chords" and pad < 7:
			continue
		var target := Instruments.target_midi(spec, pad) if chromatic else Instruments.midi(spec, pad, i)
		pitches[target] = KEYS[Instruments.natural(pad)] + ("#" if pad >= 21 else "")
	# Precompute nearest playable pitch for each possible transposed note.
	# Prefer the same pitch class in another octave to changing a note.
	var mapped := {}
	var costs := {}
	for n in range(-24, 152):
		var best := INF
		for pitch in pitches:
			var distance := absi(pitch - n)
			var interval := mini(distance % 12, 12 - distance % 12)
			var cost := interval * 12.0 + distance / 12.0
			if cost < best:
				best = cost
				mapped[n] = pitch
		costs[n] = best
	var ticks := _groups.keys()
	ticks.sort()
	# One button state per onset keeps a chord simultaneous. Prefer original
	# pitches, then fewer button changes, then a central keyboard position.
	# Backtrack the cheapest sequence so a scale can stay in one key.
	# Switching costs less than folding an octave. Keep only 49 running costs.
	var costs_so_far := PackedFloat64Array()
	costs_so_far.resize(49)
	var choices := PackedByteArray()
	var groups := []
	var winner := 24
	for tick in ticks:
		var notes: Array = _groups[tick].keys()
		notes.sort()
		groups.append(notes)
		var next := PackedFloat64Array()
		var best := INF
		var next_winner := 24
		for index in 49:
			var candidate := index - 24
			var stay := costs_so_far[index]
			var change := costs_so_far[winner] + 0.48 + absf(candidate) * 0.0001
			choices.append(index if stay <= change else winner)
			# Charge distance from center only at a phrase boundary. A long
			# stretch of common notes must not pull the melody back to zero.
			var cost := minf(stay, change)
			if groups.size() == 1:
				cost += absf(candidate) * 0.0001
			for n in notes:
				cost += costs[n - candidate]
			next.append(cost)
			if cost < best:
				best = cost
				next_winner = index
		winner = next_winner
		costs_so_far = next
	var shifts := PackedInt32Array()
	shifts.resize(groups.size())
	for i in range(groups.size() - 1, -1, -1):
		shifts[i] = winner - 24
		winner = choices[i * 49 + winner]
	# Keep the first pass's exact pitch and octave-fold decisions. The
	# second pass chooses playable fingerings by the number of button taps.
	var ranges: Array[Vector2i] = []
	var low: int = pitches.keys().min()
	var high: int = pitches.keys().max()
	for i in groups.size():
		var notes: Array = groups[i]
		for j in notes.size():
			var target: int = notes[j] - shifts[i]
			var pitch: int = mapped[target]
			if absi(pitch - target) >= 6:
				folded += 1
			if (pitch - target) % 12 != 0:
				approximated += 1
			notes[j] = pitch + shifts[i]
		if chromatic:
			ranges.append(Fingering.playable_range(notes, low, high))
	if chromatic:
		shifts = Fingering.plan(ranges, 0)
	var previous := 0
	var lines := PackedStringArray()
	var length := 0
	for i in groups.size():
		var notes: Array = groups[i]
		var selected := shifts[i]
		var prefix := ""
		if selected != previous:
			var delta := selected - previous
			if selected == 0:
				prefix = "(^0)"
			elif absi(delta) in [1, 12]:
				prefix = "(^%+d)" % delta
			else:
				prefix = "(%+d)" % selected
		previous = selected
		var keys := PackedStringArray()
		for note in notes:
			var key: String = pitches[note - selected]
			if key not in keys:
				keys.append(key)
		var token := keys[0] if keys.size() == 1 else "[" + "".join(keys) + "]"
		token = prefix + token
		length += token.length() + (0 if lines.is_empty() else 1)
		if length > max_chars:
			error = TOO_LONG
			return ""
		lines.append(token)
	# Keep long imports responsive in the wrapped TextEdit.
	var rows := PackedStringArray()
	for i in range(0, lines.size(), 16):
		rows.append(" ".join(lines.slice(i, i + 16)))
	return "\n".join(rows)
