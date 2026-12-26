# Godot --headless --path . --script res://tools/check_midi.gd
extends SceneTree
const Midi = preload("res://src/score/midi_score.gd")

func _track(events: String) -> String:
	var data := events.replace(" ", "") + "00ff2f00"
	return "4d54726b%08x" % (data.length() / 2) + data

func _initialize() -> void:
	var banks = preload("res://src/performance/instruments.gd")
	for bank in banks.BANKS.size():
		var spec: Dictionary = banks.BANKS[bank]
		var pads: Array = banks.active_pads(bank)
		for shift in range(-24,25):
			if not spec.has("hits"):
				var full = banks.chromatic_map(bank, shift)
				for pad in banks.playable(bank, true):
					var pair: Vector2i = full[pad]
					assert(pair.x in pads)
					if spec.get("layout") == "chords" and pad < 7:
						assert(pair == Vector2i(pad, shift))
					else:
						assert(banks.midi(spec, pair.x, 0) + pair.y == banks.target_midi(spec, pad) + shift)
			var mapping = banks.pitch_map(bank,shift)
			var notes := {}
			var uses := {}
			for pad in pads:
				if not spec.has("hits") and not (spec.get("layout") == "chords" and pad < 7):
					notes[banks.midi(spec,pad,0)] = pad
			for pad in pads:
				var sample: Vector2i = mapping[pad]
				if pad not in notes.values():
					assert(sample == Vector2i(pad,shift))
					continue
				var target: int = banks.midi(spec,pad,0) + shift
				assert(sample.x in notes.values() and banks.midi(spec,sample.x,0) + sample.y == target)
				if notes.has(target):
					assert(sample.y == 0)
				elif target > notes.keys().max() or target < notes.keys().min():
					uses[sample.x] = uses.get(sample.x,0) + 1
					assert(uses[sample.x] <= 3)
			if bank == 0 and shift in [12,24]:
				print("Lyre +",shift," overflow sample use ",uses)
	_check_octave_voices()
	var parser := preload("res://src/score/text_score.gd").new()
	assert(parser.parse("A# S♭ 1# [AA#]", false) == [[26], [26], [26], [7,26]])
	assert(parser.parse("D#", false).is_empty())
	var midi := Midi.new()
	var header := "4d546864000000060001000201e0"
	var tempo := _track("00ff510307a120 8360ff51030f4240")
	var notes := _track("00901860 003c60 004060 83604350 83606060 00992040")
	var adjacent := _track("00903c60 003d60")
	assert(midi.parse((header + tempo + adjacent).hex_decode(), 3))
	assert(parser.parse(midi.arrange(0, 50000, true), false) == [[7,26]])
	print("Chromatic samples, enharmonic input and MIDI PASS")
	var data := (header + tempo + notes).hex_decode()
	assert(midi.parse(data, 3))
	assert(midi.times == [0.0, 500.0, 1500.0])
	assert(midi.arrange(0, 50000) == "(^-12)[ZQE] T (+13)U")
	assert(midi.folded == 1)
	assert(midi.approximated == 0)
	assert(midi.arrange(0, 2).is_empty())
	assert(midi.arrange(5, 50000).is_empty())
	for bank in [0, 1, 2, 3, 4, 7, 8, 9, 10]:
		var score := midi.arrange(bank, 50000)
		var steps := preload("res://src/score/text_score.gd").new().parse(score, false)
		assert(steps.size() == midi.times.size())
		if bank == 10:
			assert(steps[0].size() > 1)
		for step in steps:
			for pad in step:
				assert(pad in preload("res://src/performance/instruments.gd").active_pads(bank))
				assert(bank not in [3, 7] or pad >= 7)
	assert(not midi.parse(data, 2))
	for i in data.size():
		assert(not midi.parse(data.slice(0, i), 100))
	header = "4d546864000000060000000101e0"
	for invalid in ["00992460", "00903c00", "003c60", "00ff5103000000", "8181818100", "00f0050012"]:
		assert(not midi.parse((header + _track(invalid)).hex_decode(), 100))
	var scale := _track("00c001 00903d50 603f50 604150 604250 604450 604650 604850")
	assert(midi.parse((header + scale).hex_decode(), 100))
	assert(midi.arrange(0, 50000) == "(^+1)A S D F G H J")
	assert(midi.approximated == 0)
	assert(midi.arrange(0, 50000, true) == "A# S# F F# G# H# Q")
	# D6 needs three semitone taps from B5, but only one octave tap from D5.
	assert(midi.parse((header + _track("00905650")).hex_decode(), 100))
	assert(midi.arrange(0, 50000, true) == "(^+12)W")
	assert(midi.folded == 0 and midi.approximated == 0)
	print("MIDI PASS")
	quit()

# Stress the full range at once so a wrapped note cannot hide a collision.
func _check_octave_voices() -> void:
	const Banks := preload("res://src/performance/instruments.gd")
	const Fingering := preload("res://src/score/chromatic_fingering.gd")
	var checked := 0
	for bank in Banks.BANKS.size():
		var spec: Dictionary = Banks.BANKS[bank]
		if spec.has("hits"):
			continue
		var pads := Banks.playable(bank, true)
		var samples := Banks.load_bank(bank)
		assert(not samples.is_empty())
		var maps := {}
		for base in [-24, -13, 0, 4, 23, 24]:
			var steps := []
			var sections: Array[Dictionary] = []
			for shift in range(-24, 25):
				steps.append(pads.duplicate())
				sections.append({"transpose": shift})
			Fingering.adapt(bank, steps, sections, base, true)
			for i in steps.size():
				var shift: int = base + sections[i].transpose
				assert((shift - base) % 12 == 0 and absi(shift) <= 24)
				assert(steps[i].size() == pads.size())
				var original := clampi(base + i - 24, -24, 24)
				var seen := {}
				var offsets: Dictionary = sections[i].get("voice_offsets", {})
				for j in pads.size():
					var key: int = steps[i][j]
					assert(key in pads and not seen.has(key))
					seen[key] = true
					var tuning := shift + int(offsets.get(key, 0))
					if not maps.has(tuning):
						maps[tuning] = Banks.chromatic_map(bank, tuning)
					var pair: Vector2i = maps[tuning][key]
					assert(samples[pair.x] != null)
					if spec.get("layout") == "chords" and pads[j] < 7:
						assert(pair == Vector2i(pads[j], original))
					else:
						assert(Banks.midi(spec, pair.x, 0) + pair.y == Banks.target_midi(spec, pads[j]) + original)
					checked += 1
	print("Octave-only wide chords PASS, voices checked ", checked)
