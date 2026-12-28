extends SceneTree

var player
var lesson
var meter
var clock
var ticks := 0
var folder := "res://build/checks/tempo/"


func _initialize() -> void:
	run.call_deferred()


func snap(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await create_timer(0.30).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(folder + name + ".png") == OK)


func press(control: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = control.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)


func run() -> void:
	if root.size.x < 900:
		folder += "narrow/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder + "home"))
	player = load("res://lyre.tscn").instantiate()
	player.prefs.config.set_value("player", "delay_ms", 0)
	player.prefs.config.set_value("player", "metronome_bpm", 96)
	player.prefs.config.set_value("player", "metronome", false)
	player.prefs.config.set_value("player", "count_in", false)
	root.add_child(player)
	player.ready_to_save = false
	player._select_bank(0, true)
	player.piano_button.button_pressed = false
	player._set_pitch(0)
	player.label_mode = player.LabelMode.SOLFEGE
	for option in player.prefs.options:
		player.prefs.values[option] = player.prefs.options[option][3]
	TranslationServer.set_locale("zh_CN")
	player._apply_language()
	lesson = player.practice
	meter = player.metronome
	clock = lesson.click
	lesson.library_dir = folder + "home"
	lesson._install_score({"text":"// 音阶练习\n@grid 2\nA S (^+1)D F (~90)[AG]~", "tempo":80, "space":false})
	clock.pulse.connect(func(): ticks += 1)
	for frame in 5:
		await process_frame
	assert(not clock.running and not lesson.metronome_enabled and clock.bpm == 96)
	await snap("home")
	press(meter.icon)
	assert(clock.running and ticks == 1 and not lesson.is_processing())
	clock._process(0.3125)
	assert(ticks == 1 and is_equal_approx(clock.remaining, 0.5))
	meter.slider.value = 120
	assert(clock.bpm == 120 and player.prefs.config.get_value("player", "metronome_bpm") == 120)
	clock._process(0.25)
	assert(ticks == 2 and is_equal_approx(clock.remaining, 1.0))
	clock._process(2.01)
	assert(ticks == 3 and is_equal_approx(clock.remaining, 0.98))
	assert(lesson.steps.is_empty() and lesson.tempo.value == 80)
	press(meter.caption)
	assert(meter.panel.visible)
	await process_frame
	await process_frame
	await snap("running")
	press(meter.slower)
	assert(clock.bpm == 119)
	press(meter.faster)
	assert(clock.bpm == 120)
	press(meter.action)
	assert(not clock.running and not clock.is_processing())
	for margin in [0, 16]:
		player.prefs.values.safe_margin = margin
		player._layout()
		var bounds: Rect2 = meter.panel.get_global_rect()
		assert(bounds.position.x >= player.safe_margin - 1)
		assert(bounds.end.x < player.mode_layer.position.x + 253 * player.toolbar.scale.x)
		assert(player._over_control(bounds.get_center()))
	player.prefs.values.safe_margin = 0
	player._layout()
	press(meter.action)
	assert(clock.running)
	player._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	assert(not clock.running and not meter.panel.visible)
	# Exercise the actual scene clock with the score editor hidden and the
	# main player idle, in addition to the deterministic phase checks above.
	meter.slider.value = 300
	press(meter.icon)
	var start := ticks
	await create_timer(0.27).timeout
	assert(ticks > start and clock.running and not lesson.visible)
	press(meter.icon)
	meter.slider.value = 120
	print("Free clock, phase, frame stalls, focus, input and separate BPM PASS")
	press(meter.icon)
	press(player.practice_button)
	assert(lesson.visible and not clock.running)
	await snap("score")
	lesson.markers.open()
	await snap("dropdown")
	lesson.markers.close()
	lesson._start(false, true)
	await create_timer(0.25).timeout
	assert(meter.following and not lesson.metronome_enabled)
	press(meter.icon)
	assert(lesson.metronome_enabled and lesson.is_processing() and not clock.running)
	var before := ticks
	lesson._process(0.0)
	assert(ticks == before + 1 and lesson.position_in_score == 0)
	lesson.set_speed(1.5)
	assert(meter.caption.text == "120 BPM")
	lesson.seek(2)
	await snap("practice")
	press(meter.caption)
	assert(not lesson.metronome_enabled and not lesson.is_processing())
	lesson.stop()
	assert(not meter.following and clock.bpm == 120 and not clock.running)
	print("Score opt-in, playback rate and waiting for a note PASS")
	lesson._install_score({"text":"A (=120)S D", "tempo":60, "space":false})
	lesson.set_speed(1)
	lesson.present(player.active_pads, player.bank, player.transpose)
	lesson.hide()
	lesson._start(true, true)
	assert(lesson.automatic and meter.following and not lesson.metronome_enabled)
	lesson._process(0)
	lesson._process(0.5)
	before = ticks
	meter.toggle()
	lesson._process(0.01)
	assert(ticks == before)
	# Enter a 120 BPM section 250 ms into the new beat.
	lesson._process(0.74)
	assert(ticks == before + 1 and lesson.position_in_score == 1)
	assert(is_equal_approx(lesson.beats_until_tick, 0.5))
	assert(meter.caption.text == "120 BPM")
	lesson.toggle_pause()
	lesson._process(1)
	assert(ticks == before + 1)
	lesson.toggle_pause()
	lesson._process(0.25)
	assert(ticks == before + 2 and lesson.position_in_score == 2)
	lesson._process(0.51)
	assert(meter.icon.disabled and not clock.running)
	lesson.stop()
	assert(not meter.icon.disabled and not clock.running)
	print("Mid-beat enable, tempo boundary, pause and completion PASS")
	TranslationServer.set_locale("en")
	player._apply_language()
	press(meter.caption)
	await snap("english")
	meter.close()
	player._stop_voices()
	await create_timer(0.16).timeout
	player.queue_free()
	await process_frame
	quit()
