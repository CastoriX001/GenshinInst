# Run with Godot 4.4 --headless --script res://tools/check_effects.gd
extends SceneTree

const Rack = preload("res://src/performance/performance_fx.gd")
var rack := Rack.new()
var capture := AudioEffectCapture.new()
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
	for bus_name in [&"Instruments", Rack.SEND]:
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
	rack.choose_local(3,1)
	ok = ok and AudioServer.is_bus_effect_enabled(rack.bus,rack.compression_index)
	ok = ok and is_equal_approx(rack.compressor.ratio,2.4) and rack.compressor.threshold == -23
	rack.enable(3,false)
	ok = ok and not AudioServer.is_bus_effect_enabled(rack.bus,rack.compression_index)
	for group in Rack.GROUPS.size():
		for index in Rack.PRESETS[group].size():
			rack.choose_local(group,index)
			ok = ok and rack.valid(rack.state)
	for index in Rack.SCENES.size():
		rack.choose_scene(index)
		ok = ok and rack.valid(rack.state)
		ok = ok and AudioServer.is_bus_effect_enabled(rack.bus,rack.compression_index) == (index in [1,2,3,4,6])
	var stored := ConfigFile.new()
	ok = ok and stored.parse(rack.config.encode_to_text()) == OK
	rack.config = stored
	var global_state := rack.state.duplicate(true)
	rack.select_bank("vocal")
	ok = ok and rack.state == global_state and rack.bank_id == "global"
	rack.select_bank("lyre")
	ok = ok and rack.eq.get_band_gain_db(1) == 3.0
	AudioServer.remove_bus_effect(rack.bus,3)
	rack.dispose()
	print("Dry ",dry," / Echo ",echoes," / Bypass ",bypass," / Reverb windows ",tail.size())
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
