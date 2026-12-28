extends AudioStreamPlayer

# The free clock runs independently of the player's animation loop. During
# score playback the score clock supplies pulses instead, including count-in.
signal pulse
signal running_changed

const MIN_BPM := 30
const MAX_BPM := 300
var bpm := 80:
	set(value):
		bpm = clampi(value, MIN_BPM, MAX_BPM)
var running := false
var remaining := 0.0


func _ready() -> void:
	stream = _click_sound()
	bus = &"Effects"
	volume_db = -11
	set_process(false)


func start_free() -> void:
	if running:
		return
	running = true
	remaining = 1.0
	set_process(true)
	running_changed.emit()
	tick()


func stop_free() -> void:
	if not running:
		return
	running = false
	set_process(false)
	stop()
	running_changed.emit()


func tick(accent := false) -> void:
	pitch_scale = 1.25 if accent else 1.0
	play()
	pulse.emit()


func _process(delta: float) -> void:
	if not running:
		return
	# Retain fractional beats across tempo changes. A stalled frame can
	# skip beats but must never play a burst of overdue clicks.
	remaining -= delta * bpm / 60.0
	if remaining <= 0.000001:
		remaining += 1.0 + floorf(-remaining + 0.000001)
		tick()


# A short damped wooden click, generated once and routed through Effects.
static func _click_sound() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.mix_rate = 44100
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(2205 * 2)
	for i in 2205:
		var t := i / 44100.0
		var wave := sin(TAU * 1180 * t) + 0.36 * sin(TAU * 2240 * t)
		pcm.encode_s16(i * 2, int(22000 * wave * exp(-145 * t)))
	sound.data = pcm
	return sound
