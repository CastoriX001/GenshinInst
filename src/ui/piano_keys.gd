extends RefCounted

const Instruments := preload("res://src/performance/instruments.gd")
const DEGREES := [0,0,1,1,2,3,3,4,4,5,5,6]
const DARK := [1,3,6,8,10]
var bounds := Rect2()

# A chromatic row shares one baseline and spans eleven intervals.
const COLUMNS := [0, 2, 4, 5, 7, 9, 11]

func layout(player, factor: float, half_width: float, bottom: float, top := 204.0) -> void:
	var options: Dictionary = player.prefs.values
	var first := floori(player.active_pads.front() / 7.0)
	var rows := 2 if first > 0 or 14 not in player.active_pads else 3
	var chords: bool = Instruments.BANKS[player.bank].get("layout", "") == "chords"
	var badge := 13.0 if player.label_mode == player.LabelMode.KEYS else 0.0
	var room := bottom - top
	var r := minf(options.diameter * 0.5, (2 * half_width - 16 - 11 * 4) / 24)
	if top > 204.0:
		r = minf(r, (room - rows * badge - (rows - 1) * 4) / (2 * rows))
	var dx := clampf(2 * r + (options.horizontal - 42) * 0.32, 2 * r + 4, (half_width - r - 8) / 5.5)
	var dy := clampf(options.vertical, 2 * r + 4 + badge, (room - 2 * r - badge) / (rows - 1))
	var limit := half_width - dx * 5.5 - r - 7
	var middle := Vector2(480 + clampf(options.x, -limit, limit),
		clampf(405 + options.y, top + r + 0.5 * (rows - 1) * dy, bottom - badge - r - 0.5 * (rows - 1) * dy))
	player.radius = r * factor
	for pad in player.active_pads:
		var base := Instruments.natural(pad)
		var column: float = COLUMNS[base % 7] + int(pad >= 21) - 5.5
		if chords and pad < 7:
			column = (pad - 3) * 11.0 / 6.0
		var row := floori(base / 7.0) - first - 0.5 * (rows - 1)
		var point: Vector2 = player.mode_layer.position + (middle + Vector2(column * dx, row * dy)) * factor
		player.centers[pad] = point
		var rect := Rect2(point - Vector2.ONE * player.radius, Vector2.ONE * player.radius * 2)
		bounds = rect if pad == player.active_pads.front() else bounds.merge(rect)
	bounds.size.y += badge * factor

static func chord_name(pad: int, shift: int) -> String:
	var root: int = [0,2,4,5,7,9,7][pad]
	return ["C","C#","D","D#","E","F","F#","G","G#","A","A#","B"][posmod(root + shift, 12)] + Instruments.CHORDS[pad].substr(1)
