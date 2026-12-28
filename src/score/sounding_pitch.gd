extends RefCounted

const Instruments := preload("res://src/performance/instruments.gd")
const Piano := preload("res://src/ui/piano_keys.gd")
const NOTES := ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]


static func name_for(value: int) -> String:
	return "%s%+d" % [NOTES[posmod(value, 12)], floori(value / 12.0)]


static func shift(section: Dictionary, tuning: int, live: int) -> int:
	var origin := 0 if section.get("concert", false) else tuning
	return clampi(origin + live + int(section.get("transpose", 0)), -24, 24)


# Position relative to C3 and accidental. Both staves and numbered notation
# follow the key faces' spelling, including the old lyre's native flats.
static func spell(midi: int, flats: bool) -> Vector2i:
	var pitch := posmod(midi, 12)
	var degree: int = floori((midi - 48) / 12.0) * 7 + Piano.DEGREES[pitch]
	if pitch in Piano.DARK:
		return Vector2i(degree + 1, -1) if flats else Vector2i(degree, 1)
	return Vector2i(degree, 0)


# pitch_map and chromatic_map may pick a different sample, but its pitch
# plus the residual shift always equals this target. Per-voice corrections
# are applied after the tuning limit, just as in Lyre._play().
static func append(pitches: Dictionary, bank: int, pad: int, chromatic: bool, section: Dictionary, tuning: int, live: int) -> void:
	var spec: Dictionary = Instruments.BANKS[bank]
	if spec.has("hits"):
		var drum: int = spec.pads.find(pad)
		if drum >= 0:
			pitches[drum] = Vector2i(8 + drum, 0)
			return
		# Show unavailable notes in their original register.
		spec = Instruments.BANKS[0]
	var semitones := shift(section, tuning, live)
	if section.has("voice_offsets"):
		semitones += int(section.voice_offsets.get(pad, 0))
	var flats := semitones < 0 or (semitones == 0 and not chromatic)
	if pad < 7 and spec.get("layout", "") == "chords":
		var root := Instruments.midi(spec, 7, 0) + semitones
		for degree: int in Instruments.CHORD_DEGREES[pad]:
			var tone: int = root + Piano.COLUMNS[degree % 7] + 12 * floori(degree / 7.0)
			pitches[tone] = spell(tone, flats)
		return
	var note := Instruments.target_midi(spec, pad) if chromatic or pad >= 21 else Instruments.midi(spec, pad, 0)
	note += semitones
	pitches[note] = spell(note, flats)
