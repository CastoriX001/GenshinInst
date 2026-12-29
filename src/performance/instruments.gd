extends RefCounted

const STARRY := "res://samples/Starry/%s/n%02d.res"

const CHORDS := ["C", "Dm", "Em", "F", "G", "Am", "G7"]
# Scale degrees step into the next octave after index 6.
const CHORD_DEGREES := [[0, 2, 4], [1, 3, 5], [2, 4, 6], [3, 5, 7], [4, 6, 8], [5, 7, 9], [4, 6, 8, 10]]

# Keep the same keyboard slots for each row as the three-octave layout.
const FULL_PADS := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
const DEGREES := [0, 2, 4, 5, 7, 9, 11]
const HORN_PADS := [7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]
const JUJU_PADS := [7, 8, 12, 13, 14, 15, 19, 20]
const ARATAKI_PADS := [7, 8, 12, 13]
const JUJU_LABELS := ["B", "T", "S", "R"]
const ARATAKI_LABELS := ["ka", "don", "don", "ka"]

# Frozen order of numeric saves before the standalone piano was removed.
const LEGACY_BANKS := ["lyre", "piano", "old_lyre", "jinghua", "ukulele", "horn", "juju", "arataki", "echo", "harmony", "rhythm", "vocal"]
const Texts = preload("res://src/app/local_text.gd")
static var BANKS := [
	{"name": "风物之诗琴", "id": "lyre", "gain_db": 6.0, "color": Color("#5ba8a8"),
		"description": Texts.description("lyre", "zh_CN", "三排音键，适合练习跨八度旋律。")},
	{"name": "老旧的诗琴", "id": "old_lyre", "gain_db": 5.0, "color": Color("#7fb363"),
		"flats": [1, 2, 5, 6, 9, 13, 16, 20],
		"description": Texts.description("old_lyre", "zh_CN", "包含降音的三排音键。")},
	{"name": "镜花之琴", "id": "jinghua", "gain_db": 14.0, "color": Color("#ab8761"),
		"description": Texts.description("jinghua", "zh_CN", "试着用相邻音键演奏分解和弦。")},
	{"name": "悠可琴", "id": "ukulele", "gain_db": 0.0, "color": Color("#4d79a5"), "chord_color": Color("#5984cb"), "layout": "chords",
		"description": Texts.description("ukulele", "zh_CN", "使用和弦键为旋律伴奏。")},
	{"name": "晚风圆号", "id": "horn", "gain_db": 0.0, "color": Color("#d5a540"), "layout": "horn", "sustain_ripple": true, "attack_seconds": 0.14, "pads": HORN_PADS,
		"description": Texts.description("horn", "zh_CN", "两排音键，起音较缓。")},
	{"name": "聚聚鼓", "id": "juju", "gain_db": 4.0, "color": Color("#4cb8b7"), "layout": "juju", "pads": JUJU_PADS, "hits": JUJU_LABELS,
		"description": Texts.description("juju", "zh_CN", "八个鼓键，左右手可交替练习。")},
	{"name": "荒泷·盛世豪鼓", "id": "arataki", "gain_db": 7.0, "color": Color("#e76c3b"), "layout": "arataki", "pads": ARATAKI_PADS, "hits": ARATAKI_LABELS,
		"description": Texts.description("arataki", "zh_CN", "两侧击鼓边，中间击鼓面。")},
	{"name": "「余音」", "id": "echo", "gain_db": -2.0, "color": Color("#918df4"), "chord_color": Color("#9d9dea"), "echo_ripple": true, "layout": "chords",
		"description": Texts.description("echo", "zh_CN", "尝试在和弦之间加入单音。")},
	{"name": "谐律键琴", "id": "harmony", "gain_db": 1.0, "color": Color("#498db1"), "description": Texts.description("harmony", "zh_CN", "三排音键，可同时按下多个音。")},
	{"name": "跃律琴", "id": "rhythm", "gain_db": -3.0, "color": Color("#c36e83"), "description": Texts.description("rhythm", "zh_CN", "试着用不同节奏重复短句。")},
	{"name": "沃雅妮莎", "id": "vocal", "gain_db": -3.0, "performance_title": "首席的献唱", "color": Color("#489dc3"), "sustain_ripple": true, "description": Texts.description("vocal", "zh_CN", "支持多个音同时演唱。"),
		"layout": "vocal", "pads": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]},
]

# Indices in the recorded sample order, not keyboard slot numbers.
const PREVIEWS := {
	"lyre": [9], "old_lyre": [9], "jinghua": [11], "ukulele": [14],
	"horn": [4], "juju": [0, 2, 5], "arataki": [1, 0, 2],
	"echo": [19], "harmony": [7], "rhythm": [11], "vocal": [0],
}

static func saved_index(value: Variant) -> int:
	if value is int and value >= 0 and value < LEGACY_BANKS.size():
		value = LEGACY_BANKS[value]
	if value is String:
		for index in BANKS.size():
			if BANKS[index].id == value:
				return index
	return 0


static func active_pads(index: int) -> Array:
	return BANKS[index].get("pads", FULL_PADS)


static func hit_label(index: int, pad_index: int) -> String:
	var hits: Array = BANKS[index].hits
	return hits[pad_index % hits.size()]

static func sample_path(index: int, pad_index: int) -> String:
	var spec: Dictionary = BANKS[index]
	var sample_id: int = [0, 1, 1, 0][pad_index] if spec.id == "arataki" else pad_index
	return STARRY % [spec.id, sample_id]

static func bank_paths(index: int) -> PackedStringArray:
	var paths := PackedStringArray()
	for pad_index in active_pads(index).size():
		paths.append(sample_path(index, pad_index))
	return paths


static func load_bank(index: int) -> Array[AudioStream]:
	var pads := active_pads(index)
	var streams: Array[AudioStream] = []
	streams.resize(21)
	for pad_index in pads.size():
		var pad: int = pads[pad_index]
		# Starry samples follow the visible rows, left to right, top to bottom.
		var path := sample_path(index, pad_index)
		var stream := load(path) as AudioStream
		if stream == null:
			return []
		streams[pad] = stream
	return streams


static func _natural_midi(spec: Dictionary, pad: int) -> int:
	return 72 - (pad / 7) * 12 + DEGREES[pad % 7] + (12 if spec.id == "ukulele" else 0)


static func midi(spec: Dictionary, pad: int, i: int) -> int:
	match spec.id:
		"juju": return [72,74,76,77,60,62,64,65][i]
		"arataki": return [60,62,62,60][i]
	return _natural_midi(spec, pad) - int(spec.has("flats") and pad in spec.flats)

# Each entry holds a sample pad and the remaining semitones. Physical key
# ownership stays with the played pad, even when several notes share a sample.
static func pitch_map(index: int, shift: int) -> Array[Vector2i]:
	var spec: Dictionary = BANKS[index]
	var pads := active_pads(index)
	var result: Array[Vector2i] = []
	result.resize(21)
	var notes: Array[int] = []
	for pad in pads:
		result[pad] = Vector2i(pad, shift)
		if spec.has("hits") or (spec.get("layout", "") == "chords" and pad < 7):
			continue
		notes.append(pad)
	if shift == 0 or notes.is_empty():
		return result
	# Resolve each sample once, outside the sort and nearest-note searches.
	var pitches := _sample_pitches(spec, notes)
	notes.sort_custom(func(a,b): return pitches[a] < pitches[b])
	var low := pitches[notes.front()]
	var high := pitches[notes.back()]
	var overflow: Array[int] = []
	for pad in notes:
		var target := pitches[pad] + shift
		if target < low or target > high:
			overflow.append(pad)
			continue
		var best := Vector2i(pad, shift)
		for source in notes:
			var delta := target - pitches[source]
			if absi(delta) < absi(best.y):
				best = Vector2i(source,delta)
			if delta <= 0:
				break
		result[pad] = best
	# Stretch the outer register in ascending order. Use pairs for short
	# overflows and up to three notes per sample for two-octave extremes.
	var count := overflow.size()
	var span := mini(count, maxi(2, ceili(count * 0.5))) if count <= 8 else 4 + floori((count - 8) / 3.0)
	for i in count:
		var rank := i if shift > 0 else count - 1 - i
		var distance := floori((count - 1 - rank) * span / float(count))
		var source := notes[notes.size() - 1 - distance if shift > 0 else distance]
		var pad := overflow[i]
		result[pad] = Vector2i(source, pitches[pad] + shift - pitches[source])
	return result


static func _sample_pitches(spec: Dictionary, pads: Array) -> PackedInt32Array:
	var pitches := PackedInt32Array()
	pitches.resize(21)
	for pad in pads:
		pitches[pad] = midi(spec, pad, 0)
	return pitches

# Keep the original sample and binding indices stable across layouts.
const PAD_COUNT := 36
const SHARP_AFTER := [0, 1, 3, 4, 5]

static func sharp_for(pad: int) -> int:
	var offset := SHARP_AFTER.find(pad % 7)
	return -1 if offset < 0 else 21 + floori(pad / 7.0) * 5 + offset

static func natural(pad: int) -> int:
	return pad if pad < 21 else floori((pad - 21) / 5.0) * 7 + SHARP_AFTER[(pad - 21) % 5]

static func playable(index: int, piano: bool) -> Array:
	var spec: Dictionary = BANKS[index]
	var pads := active_pads(index).duplicate()
	if piano and not spec.has("hits"):
		for pad in active_pads(index):
			if pad < 7 and spec.get("layout", "") == "chords":
				continue
			var sharp := sharp_for(pad)
			if sharp >= 0:
				pads.append(sharp)
	return pads

static func target_midi(spec: Dictionary, pad: int) -> int:
	# In chromatic mode the key is natural even if its sample is flat.
	return _natural_midi(spec, natural(pad)) + int(pad >= 21)

static func chromatic_map(index: int, shift: int) -> Array[Vector2i]:
	var spec: Dictionary = BANKS[index]
	var result: Array[Vector2i] = []
	result.resize(PAD_COUNT)
	var sources := active_pads(index).filter(func(p): return p >= 7 or spec.get("layout", "") != "chords")
	var pitches := _sample_pitches(spec, sources)
	for pad in playable(index, true):
		if pad < 7 and spec.get("layout", "") == "chords":
			result[pad] = Vector2i(pad, shift)
			continue
		var target := target_midi(spec, pad) + shift
		var base := natural(pad)
		var best := Vector2i(base, target - pitches[base])
		for source in sources:
			if best.y == 0:
				break
			var delta := target - pitches[source]
			if absi(delta) < absi(best.y):
				best = Vector2i(source, delta)
		result[pad] = best
	return result
