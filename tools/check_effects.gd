# Run with Godot 4.4 --headless --script res://tools/check_effects.gd
extends SceneTree

const Rack = preload("res://src/performance/performance_fx.gd")
var rack := Rack.new()
var capture := AudioEffectCapture.new()
var samples: Array[PackedVector2Array] = []
var peaks: Array[float] = []
var players: Array[AudioStreamPlayer] = []

func _initialize() -> void:
	_run.call_deferred()

func _pulse() -> Array[int]:
	capture.clear_buffer()
	players[0].play()
	if rack.echoing:
		players[1].play()
	await create_timer(0.9).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	var peak := 0.0
	for frame in frames:
		peak = maxf(peak, absf(frame.x))
	peaks.append(peak)
	var signal_frames := PackedVector2Array()
	for frame in frames:
		if frame != Vector2.ZERO:
			signal_frames.append(frame)
	samples.append(signal_frames)
	var times: Array[int] = []
	var start := -1
	var rate := AudioServer.get_mix_rate()
	for i in frames.size():
		if absf(frames[i].x) < 0.00001:
			continue
		if start < 0:
			start = i
		var ms := roundi((i - start) * 1000.0 / rate)
		if times.is_empty() or ms - times.back() > 30:
			times.append(ms)
	return times

func _run() -> void:
	rack.setup(ConfigFile.new())
	rack.select_bank("lyre")
	capture.buffer_length = 2.0
	AudioServer.add_bus_effect(rack.bus,capture)
	var pulse := AudioStreamWAV.new()
	pulse.mix_rate = int(AudioServer.get_mix_rate())
	pulse.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(4096)
	bytes.encode_s16(0,4000)
	pulse.data = bytes
	for bus_name in [&"Instruments", Rack.SEND, Rack.SHIMMER]:
		var player := AudioStreamPlayer.new()
		player.bus = bus_name
		player.stream = pulse
		root.add_child(player)
		players.append(player)

	var dry := await _pulse()
	rack.bpm = 120
	rack.choose_local(1,1)
	var echoes := await _pulse()
	rack.state.master = false
	rack.commit()
	var bypass := await _pulse()
	rack.choose_scene(1)
	var tail := await _pulse()
	var ok := dry == [0] and bypass == [0] and tail.size() > 1 and echoes.size() == 4
	for i in echoes.size():
		ok = ok and absi(echoes[i] - 250 * i) <= 2
	ok = ok and peaks[0] > 0 and is_equal_approx(peaks[0], peaks[2])
	rack.choose_scene(0)
	rack.choose_local(4,1)
	var light_ok := await _octave_tail()
	ok = ok and light_ok
	rack.choose_scene(0)
	var clean := await _pulse()
	ok = ok and clean == [0] and is_equal_approx(peaks[0], peaks.back())
	ok = ok and samples[0] == samples[2] and samples[0] == samples.back()
	rack.choose_local(3,1)
	await _pulse()
	var chorus_frames: int = samples.back().size()
	ok = ok and chorus_frames > samples[0].size()
	rack.choose_scene(0)
	rack.choose_local(5,3)
	await _pulse()
	var spread := 0.0
	for frame in samples.back():
		spread = maxf(spread, absf(frame.x - frame.y))
	print("Dry/chorus frames ",samples[0].size(),"/",chorus_frames," stereo difference ",spread)
	ok = ok and spread > 0.001
	rack.choose_scene(0)
	for i in AudioServer.get_bus_effect_count(rack.bus) - 1:
		ok = ok and not AudioServer.is_bus_effect_enabled(rack.bus, i)
	for index in [rack.shimmer_bus, rack.send_bus]:
		ok = ok and AudioServer.is_bus_mute(index)
		for i in AudioServer.get_bus_effect_count(index):
			ok = ok and not AudioServer.is_bus_effect_enabled(index, i)
	for group in Rack.GROUPS.size():
		for index in Rack.PRESETS[group].size():
			rack.choose_local(group,index)
			ok = ok and rack.valid(rack.state)
	for index in Rack.SCENES.size():
		rack.choose_scene(index)
		ok = ok and rack.valid(rack.state)
		ok = ok and AudioServer.is_bus_effect_enabled(rack.bus,rack.chorus_index) == rack.state.on[3]
		ok = ok and rack.shimmering == rack.state.on[4]
		ok = ok and AudioServer.is_bus_effect_enabled(rack.bus,rack.stereo_index) == rack.state.on[5]
		ok = ok and not (rack.shimmering and rack.echoing)
	var stored := ConfigFile.new()
	ok = ok and stored.parse(rack.config.encode_to_text()) == OK
	rack.config = stored
	var global_state := rack.state.duplicate(true)
	rack.select_bank("vocal")
	ok = ok and rack.state == global_state and rack.bank_id == "global"
	rack.select_bank("lyre")
	ok = ok and stored.get_value("fx", "global") == global_state
	AudioServer.remove_bus_effect(rack.bus,AudioServer.get_bus_effect_count(rack.bus)-1)
	rack.dispose()
	# Simulate a scene moving to another menu position without changing its identity.
	var reordered := global_state.duplicate(true)
	reordered.scene = 1
	stored.set_value("fx", "global", reordered)
	var restored := Rack.new()
	restored.setup(stored)
	restored.select_bank("lyre")
	ok = ok and restored.state == global_state
	restored.dispose()
	for count in [3,4,6]:
		var legacy := rack._scene(2)
		for key in ["on","local","values"]:
			legacy[key].resize(count)
		legacy.erase("scene_name")
		if count == 6:
			legacy.scene = 9
			legacy.on[3] = false
			legacy.on[5] = false
		if count == 4:
			legacy.on[3] = true
			legacy.values[3] = [-23,2.4,10,130]
		legacy.values[0][0] = 17
		var settings := ConfigFile.new()
		settings.set_value("fx", "global", legacy)
		settings.set_value("fx_user", "global", legacy)
		var migrated := Rack.new()
		migrated.setup(settings)
		migrated.select_bank("lyre")
		ok = ok and migrated.state.values[0][0] == 17 and migrated.state.on.slice(3) == [false,false,false]
		ok = ok and migrated.state.scene == -1 and migrated.state.local[0] == -1
		ok = ok and migrated.state == settings.get_value("fx_user","global")
		migrated.dispose()
	print("Dry ",dry," / Echo ",echoes," / Bypass ",bypass," / Reverb windows ",tail.size())
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)

func _octave_tail() -> bool:
	var tone := AudioStreamWAV.new()
	tone.mix_rate = int(AudioServer.get_mix_rate())
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(tone.mix_rate)
	for i in data.size() / 2:
		data.encode_s16(2*i,roundi(8000*sin(TAU*440*i/tone.mix_rate)))
	tone.data = data
	players[2].stream = tone
	capture.clear_buffer()
	players[2].play()
	await create_timer(0.85).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	var base := Vector2.ZERO
	var octave := Vector2.ZERO
	for i in range(int(tone.mix_rate * 0.6), frames.size()):
		var phase := TAU * 440 * i / tone.mix_rate
		base += Vector2.from_angle(phase) * frames[i].x
		octave += Vector2.from_angle(2 * phase) * frames[i].x
	print("Shimmer tail 440/880 Hz ",base.length()," / ",octave.length())
	return octave.length() > maxf(0.001, 2 * base.length())
