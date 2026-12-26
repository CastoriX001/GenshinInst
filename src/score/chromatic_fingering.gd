extends RefCounted

const Instruments := preload("res://src/performance/instruments.gd")
const LIMIT := 24
const UNREACHABLE := 1 << 60

# A melodic row covers a continuous octave. For each onset, intersect the
# shifts that can play every note without changing its sounding pitch.
static func playable_range(notes: Array, low: int, high: int) -> Vector2i:
	var allowed := Vector2i(-LIMIT, LIMIT)
	for note in notes:
		allowed.x = maxi(allowed.x, note - high)
		allowed.y = mini(allowed.y, note - low)
	return allowed


# Unit-cost shortest paths over the actual controls, including reset and clamping.
static var distances: Array[PackedInt32Array] = []
static var first_buttons: Array[PackedInt32Array] = []

static func _build_routes() -> void:
	for origin in range(-LIMIT, LIMIT + 1):
		var costs := PackedInt32Array()
		costs.resize(2 * LIMIT + 1)
		costs.fill(-1)
		var buttons := PackedInt32Array()
		buttons.resize(costs.size())
		var queue := [origin]
		costs[origin + LIMIT] = 0
		while not queue.is_empty():
			var at: int = queue.pop_front()
			for step in [-12, 12, -1, 1, 0]:
				var dest := 0 if step == 0 else clampi(at + step, -LIMIT, LIMIT)
				if costs[dest + LIMIT] >= 0:
					continue
				costs[dest + LIMIT] = costs[at + LIMIT] + 1
				buttons[dest + LIMIT] = step if at == origin else buttons[at + LIMIT]
				queue.append(dest)
		distances.append(costs)
		first_buttons.append(buttons)

static func _presses(previous: int, target: int) -> int:
	if distances.is_empty():
		_build_routes()
	return distances[previous + LIMIT][target + LIMIT]

static func next_button(previous: int, target: int) -> int:
	if first_buttons.is_empty():
		_build_routes()
	return first_buttons[previous + LIMIT][target + LIMIT]


static func plan(ranges: Array[Vector2i], start: int, octaves := false) -> PackedInt32Array:
	var result := PackedInt32Array()
	result.resize(ranges.size())
	result.fill(start)
	if ranges.all(func(r): return r.x <= start and start <= r.y):
		return result
	# Prefer fewer interruptions, then fewer taps, then proximity to start.
	# Bounds use MAX_STEPS (10,000) and fit in a signed 64-bit integer.
	var limit := 4 if octaves else LIMIT
	var states := 2 * limit + 1
	var press_weight := (ranges.size() + 1) * states
	# Moving between any two legal shifts needs at most 10 taps.
	var change_weight := (10 * ranges.size() + 1) * press_weight
	var moves: Array[PackedInt64Array] = []
	for target in range(-limit, limit + 1):
		var row := PackedInt64Array()
		for prior in range(-limit, limit + 1):
			var taps := absi(target - prior) if octaves else _presses(prior, target)
			row.append(taps * press_weight)
		moves.append(row)
	var costs := PackedInt64Array()
	costs.resize(states)
	costs.fill(UNREACHABLE)
	costs[start + limit] = 0
	var history := PackedByteArray()
	var boundaries := PackedInt32Array()
	var previous := Vector2i(start, start)
	var best := start + limit
	for i in ranges.size():
		var allowed := ranges[i]
		if allowed == previous:
			continue
		boundaries.append(i)
		var offset := history.size()
		history.resize(offset + states)
		var next := PackedInt64Array()
		next.resize(states)
		next.fill(UNREACHABLE)
		var winner := allowed.x + limit
		for index in range(allowed.x + limit, allowed.y + limit + 1):
			var source := index
			var price := costs[index]
			var penalty := change_weight + absi(index - limit - start)
			var minimum := costs[best] + press_weight + penalty
			if price > minimum:
				var move := moves[index]
				price = mini(price, costs[best] + move[best] + penalty)
				if price < costs[index]:
					source = best
				if price > minimum:
					for prior in range(previous.x + limit, previous.y + limit + 1):
						var cost := costs[prior] + move[prior] + penalty
						if cost < price:
							price = cost
							source = prior
			next[index] = price
			history[offset + index] = source
			if price < next[winner]:
				winner = index
		best = winner
		previous = allowed
		costs = next
	var end := ranges.size()
	for block in range(boundaries.size() - 1, -1, -1):
		for i in range(boundaries[block], end):
			result[i] = best - limit
		end = boundaries[block]
		best = history[block * states + best]
	return result


# Only rewrite the parsed playback copy. The editor and shared section
# dictionaries must retain the original score, including holds and timing.
static func adapt(bank: int, steps: Array, sections: Array[Dictionary], base: int, automatic := false) -> void:
	var spec: Dictionary = Instruments.BANKS[bank]
	if spec.has("hits"):
		return
	var by_pitch := {}
	var by_pad := {}
	for pad in Instruments.playable(bank, true):
		if pad < 7 and spec.get("layout", "") == "chords":
			continue
		var pitch := Instruments.target_midi(spec, pad)
		by_pitch[pitch] = pad
		by_pad[pad] = pitch
	var low: int = by_pitch.keys().min()
	var high: int = by_pitch.keys().max()
	var ranges: Array[Vector2i] = []
	for i in steps.size():
		var shift := clampi(base + int(sections[i].get("transpose", 0)), -LIMIT, LIMIT)
		var pitches := []
		for pad in steps[i]:
			if by_pad.has(pad):
				pitches.append(by_pad[pad] + shift)
		var allowed := playable_range(pitches, low, high)
		if automatic:
			# Plan in whole octaves relative to the player's starting key.
			var first := ceili((allowed.x - base) / 12.0)
			var last := floori((allowed.y - base) / 12.0)
			if first > last:
				# A chord straddles two registers. Either adjacent octave
				# works with per-note correction, within the +/-24 controls.
				var below := last
				last = mini(first, floori((LIMIT - base) / 12.0))
				first = maxi(below, ceili((-LIMIT - base) / 12.0))
			allowed = Vector2i(first, last)
		elif pitches.size() != steps[i].size():
			# Dedicated chord buttons cannot be replaced by a melody pad.
			allowed = Vector2i(shift, shift)
		ranges.append(allowed)
	var shifts := plan(ranges, 0 if automatic else base, automatic)
	for i in steps.size():
		var original := clampi(base + int(sections[i].get("transpose", 0)), -LIMIT, LIMIT)
		var selected := base + shifts[i] * 12 if automatic else shifts[i]
		var delta := original - selected
		if delta == 0 and not automatic:
			continue
		var notes: Array = steps[i]
		var section := sections[i].duplicate()
		section["transpose"] = selected - base
		section.erase("pitch_button")
		sections[i] = section
		if delta == 0:
			continue
		var offsets := {}
		for j in notes.size():
			var pad: int = notes[j]
			if not by_pad.has(pad):
				offsets[pad] = delta
				continue
			var target: int = by_pad[pad] + delta
			# Wrapping by the full keyboard span keeps simultaneous notes
			# distinct. Only the visual pad wraps; the voice keeps its pitch.
			var key := low + posmod(target - low, high - low + 1)
			notes[j] = by_pitch[key]
			if key != target:
				offsets[notes[j]] = target - key
		if not offsets.is_empty():
			section["voice_offsets"] = offsets
