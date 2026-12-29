extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _touch(player, index: int, position: Vector2, down: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = down
	event.canceled = canceled
	player._input(event)


func _click_at(point: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		root.push_input(event, true)


func _check_voice(player, pad: int, sample: int, semitones: int) -> void:
	pad += player.Instruments.PAD_COUNT
	var slot: int = 2 * pad + 1 - player.alternate[pad]
	var voice: AudioStreamPlayer = player.voices[slot]
	assert(voice.playing and voice.stream == player.samples[sample])
	assert(is_equal_approx(voice.pitch_scale, pow(2.0, semitones / 12.0)))


func _check_chromatic_playback(player) -> void:
	const Banks = preload("res://src/performance/instruments.gd")
	var lesson = player.practice
	var original_text: String = lesson.editor.text
	var original_delay: float = lesson.audio_delay
	var original_base: int = lesson.base_pitch
	var initial_pitch: int = player.transpose
	player._set_pitch(0)
	lesson.base_pitch = player.transpose
	lesson.audio_delay = 0.0
	lesson.editor.text = "A(^+1)A(^0)A"
	lesson._start(true)
	assert(lesson.steps == [[7], [26], [7]])
	for i in 3:
		lesson._process(0.0 if i == 0 else lesson.step_duration())
		assert(lesson.position_in_score == i and player.pitch_flashes.is_empty())
		_check_voice(player, lesson.steps[i][0], 7, 1 if i == 1 else 0)
	lesson.stop()
	player._stop_voices()

	# Exercise both register crossings through the score clock and real voice slots.
	lesson.editor.text = "(+1)[ZU]~~(-1)[ZU]"
	lesson._start(true)
	assert(lesson.steps == [[31, 14], [6, 25]] and lesson.sections[0].hold == 2)
	lesson._process(0.0)
	_check_voice(player, 31, 14, 1)
	_check_voice(player, 14, 6, 1)
	lesson._process(lesson.step_duration())
	_check_voice(player, 6, 14, -1)
	_check_voice(player, 25, 5, 1)
	assert(player.pitch_flashes.is_empty())
	lesson.stop()
	player._stop_voices()
	print("Chromatic key changes and wide chord playback PASS")

	# Start one semitone up, pause before the delayed attack, then transpose
	# manually and switch banks before the score returns to its starting octave.
	player._set_pitch(1)
	lesson.base_pitch = player.transpose
	lesson.audio_delay = 0.1
	lesson.editor.text = "(+3)U(^0)Z"
	lesson._start(true)
	lesson._process(0.0)
	assert(player._manual_pitch() == 13 and player.pitch_flashes.keys() == [12])
	player.practice_restart.pressed.emit()
	lesson._process(2.0)
	assert(lesson.paused and lesson.position_in_score == 0 and lesson.pending_audio.size() == 1)
	assert(is_equal_approx(lesson.pending_audio[0].wait, 0.1))
	player.practice_restart.pressed.emit()
	lesson._process(0.1)
	assert(lesson.pending_audio.is_empty() and not lesson.paused)
	_check_voice(player, 1, 6, 4)
	player.pitch_buttons[1].pressed.emit()
	assert(player._manual_pitch() == 14 and player.live_pitch == 1)
	player._select_bank(Banks.saved_index("jinghua"), true)
	assert(lesson.automatic and lesson.position_in_score == 0 and player._manual_pitch() == 14)
	lesson._process(lesson.time_left)
	assert(player._manual_pitch() == 2 and player.pitch_flashes.keys() == [-12])
	assert(lesson.pending_audio.size() == 1)
	player._select_bank(0, true)
	lesson._process(0.1)
	_check_voice(player, 14, 15, 0)
	lesson.stop()
	assert(player.live_pitch == 0 and player._manual_pitch() == 1)
	player._select_bank(0, true)
	player._stop_voices()
	player._set_pitch(initial_pitch)
	lesson.base_pitch = original_base
	lesson.audio_delay = original_delay
	lesson.editor.text = original_text
	print("Chromatic pause, manual tuning and live bank switch PASS")


func _note_key(player, code: int, down: bool, shifted := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	event.shift_pressed = shifted
	player._input(event)


func _check_bindings(player) -> void:
	var prefs = player.prefs
	var legacy: PackedInt32Array = prefs.keys.duplicate()
	var original_mode: int = player.label_mode
	var original_pitch: int = player.transpose
	player._set_pitch(0)
	for mode in [1, 2, 0]:
		player.label_buttons[mode].pressed.emit()
		assert(player.key_buttons[11].get_node("Note").text == ["G", "sol", "5"][mode])
		assert(player.key_buttons[12].get_node("Note").text == ["A", "la", "6"][mode])
		assert(player.sharp_buttons[8].get_node("Note").text == ["G♯", "sol♯", "5♯"][mode])
		assert(player.key_buttons[11].text == prefs.key_label(legacy[11]))
	player._set_pitch(original_pitch)
	player.label_buttons[original_mode].pressed.emit()
	print("Matching keycap, solfege and degree labels PASS")
	player.direct_toggle.button_pressed = true
	player.reset_sharps.pressed.emit()
	for i in 15:
		var code: int = prefs.sharp_keys[i]
		_note_key(player, code, true)
		assert(player.held[21+i] == 1)
		_note_key(player, code, false)
	for code in [KEY_A, KEY_5, KEY_G]:
		_note_key(player, code, true)
	assert(player.held[7] == 1 and player.held[27] == 1 and player.held[11] == 1)
	_note_key(player, KEY_S, true, true)
	_note_key(player, KEY_5, false)
	assert(player.held[27] == 1)
	_note_key(player, KEY_S, false)
	assert(player.held[27] == 0)
	player._play_step([7], 0.2, {})
	assert(player.sustained_slots.has(7) and not player.fades.has(player.sustained_slots[7]))
	player._release_inputs()
	player.sharp_buttons[6].pressed.emit()
	player._rebind(KEY_A)
	assert(prefs.direct_code(6) == KEY_5)
	player._rebind(KEY_3)
	assert(player._keyboard_notes(KEY_3, false) == [27] and prefs.keys == legacy)
	var lesson = player.practice
	var old_text: String = lesson.editor.text
	var old_strict: bool = player.strict_toggle.button_pressed
	for strict in [false, true]:
		player.strict_toggle.button_pressed = strict
		lesson.editor.text = "[AS#G]"
		lesson._start(false)
		assert("3" in player.practice_status.text and player._binding_label(27) == "3")
		_note_key(player, KEY_A, true)
		_note_key(player, KEY_A, false)
		_note_key(player, KEY_3, true)
		_note_key(player, KEY_G, true)
		assert(lesson.guiding() == strict)
		if strict:
			assert(lesson.remaining == [7])
			_note_key(player, KEY_A, true)
			assert(not lesson.guiding())
		lesson.stop()
		player._release_inputs()
	player.strict_toggle.button_pressed = old_strict
	lesson.editor.text = old_text
	print("Loose and strict chord practice with custom binding PASS")
	assert(prefs.bind_key(7, KEY_3))
	assert(player._keyboard_notes(KEY_3, false) == [7] and prefs.direct_code(6) == 0)
	# Round-trip a conflicting legacy key and a custom semitone without writing user://.
	var restored = preload("res://src/app/preferences.gd").new()
	restored.config.clear()
	restored.keys = prefs.keys.duplicate()
	restored.sharp_keys = prefs.sharp_keys.duplicate()
	restored.direct_enabled = false
	restored._store_bindings()
	var snapshot: String = restored.config.encode_to_text()
	restored.config.clear()
	assert(restored.config.parse(snapshot) == OK)
	restored.sharp_keys.fill(0)
	restored.keys = legacy.duplicate()
	restored.direct_enabled = true
	restored._load_bindings()
	assert(restored.keys == prefs.keys and restored.sharp_keys == prefs.sharp_keys and not restored.direct_enabled)
	prefs.keys = legacy
	player.direct_toggle.button_pressed = false
	assert(player._keyboard_notes(KEY_3, false).is_empty() and player._keyboard_notes(KEY_S, true) == [27])
	player.direct_toggle.button_pressed = true
	player.reset_sharps.pressed.emit()
	player._stop_voices()
	print("Direct semitones, legacy conflicts, Shift and independent voices PASS")


func _check_live_input(player) -> void:
	var original_slide: bool = player.slide_button.button_pressed
	player.slide_button.button_pressed = true
	_touch(player, 1, player.centers[7], true)
	_touch(player, 2, player.centers[8], true)
	var slot: int = player.sustained_slots[8]
	# Simulate a long press after the key animation has gone idle.
	player.set_process(false)
	player._pointer("touch1", player.centers[8], true, true)
	assert(player.is_processing() and player.held[7] == 0 and player.held[8] == 2)
	assert(player.sustained_slots[8] == slot and "1 / 21" in player.count_label.text)
	_touch(player, 1, player.centers[8], false)
	assert(player.sustained_slots[8] == slot)
	_touch(player, 2, player.centers[8], false)
	player.slide_button.button_pressed = original_slide

	# A pending attack must not replace a later, already audible attack.
	player.delay_ms = 60
	player._assign("old", 7)
	player._assign("old", -1)
	player._assign("independent", 9)
	player.delay_ms = 0
	player._assign("new", 7)
	slot = player.sustained_slots[7]
	await create_timer(0.12).timeout
	assert(player.sustained_slots[7] == slot and player.sustained_slots.has(9))
	player._release_inputs()
	player._stop_voices()
	print("Merged finger slides and out-of-order manual attacks PASS")


func _check_bank_requests(player) -> void:
	const Banks = preload("res://src/performance/instruments.gd")
	var drum := Banks.saved_index("arataki")
	var other := Banks.saved_index("harmony")
	for index in [drum, other, drum, other, drum]:
		player._select_bank(index)
	for frame in 300:
		if player.pending_banks.is_empty():
			break
		await process_frame
	assert(player.pending_banks.is_empty() and player.bank == drum)
	assert(player.samples[7] == player.samples[13] and player.samples[8] == player.samples[12])
	player._select_bank(other)
	player._select_bank(0, true)
	for frame in 300:
		if player.pending_banks.is_empty():
			break
		await process_frame
	assert(player.pending_banks.is_empty() and player.bank == 0 and player.loading_index == -1)
	for index in [drum, other]:
		for path in Banks.bank_paths(index):
			assert(ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)
	print("Canceled bank requests, duplicate drum samples and final selection PASS")


func _run() -> void:
	var player = load("res://lyre.tscn").instantiate()
	# Timing assertions start on the first note. Only reset the in-memory fixture.
	# check_score_tags.gd exercises the enabled metronome and four-beat count-in.
	for option in ["metronome", "count_in", "strict_chords"]:
		player.prefs.config.set_value("player", option, false)
	player.prefs.config.set_value("player", "delay_ms", 0)
	if player.prefs.config.has_section_key("player", "slide"):
		player.prefs.config.erase_section_key("player", "slide")
	root.add_child(player)
	assert(player.slide_button.button_pressed)
	player.ready_to_save = false
	player.piano_button.button_pressed = false
	player.slide_button.button_pressed = false
	for i in 6:
		await process_frame
	assert(not player.practice.visible)
	var shortcut := InputEventKey.new()
	shortcut.keycode = KEY_ESCAPE
	shortcut.pressed = true
	player._input(shortcut)
	assert(player.panel_open and not OS.low_processor_usage_mode)
	player._input(shortcut)
	assert(not player.panel_open)
	await create_timer(0.24).timeout
	assert(OS.low_processor_usage_mode)
	var button: Vector2 = player.performance_lock.get_global_rect().get_center()
	_click_at(button)
	assert(player.performance_lock.button_pressed)
	_click_at(button)
	assert(player.restore_visible and player.performance_lock.button_pressed)
	await create_timer(0.35).timeout
	_click_at(Vector2(player.size.x - 2, 2))
	assert(player.performance_lock.button_pressed)
	_click_at(button)
	assert(not player.performance_lock.button_pressed)
	await create_timer(0.32).timeout
	_click_at(button)
	await create_timer(0.35).timeout
	for down in [true, false]:
		_touch(player, 0, button, down)
	assert(player.restore_visible and player.performance_lock.button_pressed)
	for down in [true, false]:
		_touch(player, 0, button, down)
	assert(not player.performance_lock.button_pressed)
	await create_timer(0.32).timeout
	assert(player.bank_preview.stream == null)
	# A real click exercises the press animation on the title's custom material.
	_click_at(player.instrument_name.get_global_rect().get_center())
	await create_timer(0.26).timeout
	assert(player.instrument_selector.visible)
	assert(player.instrument_name.material == player.name_glow)
	assert(player.instrument_name.scale.is_equal_approx(Vector2.ONE))
	assert(player.instrument_name.press_tint == null)
	print("Instrument name click and shader isolation PASS")
	var rotation := InputEventMouseButton.new()
	rotation.button_index = MOUSE_BUTTON_WHEEL_DOWN
	rotation.pressed = true
	rotation.position = player.instrument_name.get_global_rect().get_center()
	var carousel = player.instrument_selector
	for tick in 3:
		root.push_input(rotation, true)
		assert(carousel.target == player.bank + tick + 1)
	var pan := InputEventPanGesture.new()
	pan.position = rotation.position
	for delta in [Vector2(-0.02, 0), Vector2(-2.2, 2), Vector2(0.1, 2)]:
		pan.delta = delta
		for tick in 110:
			root.push_input(pan, true)
	assert(carousel.target == player.bank + 3)
	pan.delta = Vector2(-0.375, 0)
	for tick in 5:
		root.push_input(pan, true)
	assert(carousel.target == player.bank + 3)
	root.push_input(pan, true)
	assert(carousel.target == player.bank + 2)
	# Feed the full momentum tail on a virtual clock, independent of frame rate.
	var now := Time.get_ticks_msec()
	for tick in 60:
		now += 16
		pan.delta = Vector2(-8.0 if tick < 14 else -0.12, 0)
		carousel.scroll_input(pan, now)
	assert(carousel.target == player.bank + 2)
	pan.delta = Vector2(-0.8, 0)
	for tick in 8:
		now += 16
		carousel.scroll_input(pan, now)
	assert(carousel.target == player.bank + 1)
	pan.delta = Vector2(2, 0)
	carousel.scroll_input(pan, now + 16)
	assert(carousel.target == player.bank + 2)
	pan.delta = Vector2(-1, 0)
	carousel.scroll_input(pan, now + 32)
	carousel.scroll_input(pan, now + 240)
	assert(carousel.target == player.bank + 2)
	carousel.scroll_input(pan, now + 256)
	assert(carousel.target == player.bank + 1)
	rotation.button_index = MOUSE_BUTTON_WHEEL_LEFT
	rotation.factor = 0.25
	for tick in 3:
		carousel.scroll_input(rotation, now + 500)
	assert(carousel.target == player.bank + 1)
	carousel.scroll_input(rotation, now + 516)
	assert(carousel.target == player.bank)
	rotation.factor = 3.5
	carousel.scroll_input(rotation, now + 532)
	rotation.factor = 1.0
	carousel.scroll_input(rotation, now + 548)
	assert(carousel.target == player.bank)
	carousel.scroll_input(rotation, now + 800)
	assert(carousel.target == player.bank - 1)
	rotation.button_index = MOUSE_BUTTON_WHEEL_RIGHT
	carousel.scroll_input(rotation, now + 816)
	assert(carousel.target == player.bank)
	print("Discrete wheel, precision scrolling, trackpad momentum and reversal PASS")
	shortcut.keycode = KEY_SPACE
	player._input(shortcut)
	assert(player.instrument_selector.closing and not player.pedal_held)
	await create_timer(0.22).timeout
	const Banks = preload("res://src/performance/instruments.gd")
	var previous: int = player.bank
	var first: int = Banks.PREVIEWS[Banks.BANKS[previous].id][0]
	assert(player.bank_preview.stream == player.samples[player.active_pads[first]])
	var original_switches: PackedInt32Array = player.prefs.bank_keys.duplicate()
	player.prefs.bank_keys = PackedInt32Array([KEY_LEFT,KEY_RIGHT])
	player.bank_buttons[1].pressed.emit()
	player._rebind(player.prefs.keys[0])
	assert(player.waiting_key == player.BANK_BINDING+1)
	player._rebind(KEY_F8)
	assert(player.prefs.bank_code(1) == KEY_F8)
	_note_key(player, KEY_F8, true)
	while player.loading_index >= 0:
		await process_frame
	assert(player.bank == (previous+1)%Banks.BANKS.size())
	assert(player.name_glow.get_shader_parameter("accent") == Banks.BANKS[player.bank].color)
	player._select_bank(previous,true)
	player.prefs.bank_keys = original_switches
	player._toggle_settings()
	await create_timer(0.26).timeout
	player.prefs.bank_keys = PackedInt32Array([KEY_LEFT, KEY_RIGHT])
	var focused_slider: HSlider = player.sliders.diameter
	player.pages.current_tab = 1
	await process_frame
	focused_slider.grab_focus()
	_note_key(player, KEY_RIGHT, true)
	assert(player.loading_index < 0 and player.bank == previous)
	focused_slider.release_focus()
	_note_key(player, KEY_RIGHT, true)
	while player.loading_index >= 0:
		await process_frame
	assert(player.bank == (previous + 1) % Banks.BANKS.size())
	player.pages.current_tab = 2
	player.bank_buttons[1].pressed.emit()
	player._rebind(player.prefs.keys[0])
	assert(player.hint.text.contains(player.prefs.key_label(player.prefs.keys[0])))
	player._listen(-1)
	player.pages.current_tab = 0
	player._toggle_settings()
	player._select_bank(previous, true)
	player.prefs.bank_keys = original_switches
	await create_timer(0.23).timeout
	print("Instrument shortcuts and focused layout slider PASS")
	var next_button := player.toolbar.get_children().filter(func(child): return child is TextureButton and child.texture_normal.resource_path.ends_with("/Add.svg"))[0] as TextureButton
	next_button.pressed.emit()
	while player.loading_index >= 0:
		await process_frame
	assert(player.bank == (previous + 1) % Banks.BANKS.size() and player.bank_preview.stream == null)
	var prev_button := player.toolbar.get_children().filter(func(child): return child is TextureButton and child.texture_normal.resource_path.ends_with("/miner.svg"))[0] as TextureButton
	player.effects.stop()
	prev_button.pressed.emit()
	while player.loading_index >= 0:
		await process_frame
	assert(player.bank == previous and not player.effects.playing and player.bank_preview.stream == null)
	player.instrument_picker.item_selected.emit(Banks.saved_index("vocal"))
	while player.loading_index >= 0:
		await process_frame
	assert(player.bank == Banks.saved_index("vocal") and player.bank_preview.stream == player.samples[0])
	for drum in ["juju", "arataki"]:
		player._preview_bank(Banks.saved_index(drum))
		var heard := []
		var window := create_timer(0.35)
		while window.time_left > 0:
			for i in player.preview_hits.size():
				if player.preview_hits[i].playing and not heard.has(i):
					heard.append(i)
			await process_frame
		assert(heard == [0, 1, 2])
	player._preview_bank(Banks.saved_index("juju"))
	next_button.pressed.emit()
	await create_timer(0.3).timeout
	for hit in player.preview_hits:
		assert(not hit.playing and hit.stream == null)
	player._select_bank(previous, true)
	var horn := Banks.saved_index("horn")
	player._preview_bank(horn)
	await create_timer(0.30).timeout
	assert(player.bank_preview.playing)
	player._preview_bank(horn)
	await create_timer(0.32).timeout
	assert(player.bank_preview.playing)
	await create_timer(0.36).timeout
	assert(not player.bank_preview.playing)
	print("Two-step restore and short horn previews PASS")
	player.drawer.show()
	player._position_drawer(1.0)
	player.pages.current_tab = 0
	await process_frame
	await process_frame
	var general: ScrollContainer = player.general_scroll
	assert(general.is_ancestor_of(player.piano_button) and general.is_ancestor_of(player.slide_button))
	var volume_slider: HSlider = general.find_children("*", "HSlider", true, false)[1]
	player.panel_open = true
	var first_note: int = player.active_pads[0]
	var physical: int = player.prefs.keys[first_note]
	_note_key(player, physical, true)
	player.language_picker.open()
	assert(has_group("choice_overlay"))
	_note_key(player, physical, false)
	player.language_picker.close()
	assert(player.owners.is_empty())
	player.panel_open = false
	general.ensure_control_visible(volume_slider)
	await process_frame
	var before_scroll := general.scroll_vertical
	var saved_volume := volume_slider.value
	var wheel := InputEventMouseButton.new()
	wheel.position = volume_slider.get_global_rect().get_center()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel, true)
	await process_frame
	assert(general.scroll_vertical > before_scroll and volume_slider.value == saved_volume)
	general.scroll_vertical = 0
	print("General scroll, volume protection and slide default PASS")
	player.pages.current_tab = player.pages.get_tab_count() - 2
	for choice in [player.instrument_picker, player.fx_page.scenes, player.fx_page.local, player.fx_page.sync]:
		if choice != player.instrument_picker:
			player.pages.current_tab = 4
			player.fx_page.group = 1
			player.fx_page.refresh()
		await process_frame
		await process_frame
		choice.open()
		await process_frame
		assert(choice.layer != null and get_nodes_in_group("choice_overlay").size() == 1)
		if choice == player.instrument_picker:
			var scroll := get_first_node_in_group("choice_overlay").find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
			await process_frame
			assert(scroll.size.y > 6 * 42 + 2 and scroll.size.y <= 10 * 42 + 2)
			assert(root.get_visible_rect().encloses(scroll.get_global_rect()))
			scroll.scroll_vertical = 0
			var point := scroll.get_global_rect().position + Vector2(30, 32)
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = point
			click.pressed = true
			root.push_input(click, true)
			var drag := InputEventMouseMotion.new()
			drag.button_mask = MOUSE_BUTTON_MASK_LEFT
			drag.position = point - Vector2(0, 16)
			drag.relative = Vector2(0, -16)
			root.push_input(drag, true)
			click.position = drag.position
			click.pressed = false
			root.push_input(click, true)
			assert(choice.layer != null and scroll.scroll_vertical > 0)
		choice.close()
		await process_frame
		assert(get_nodes_in_group("choice_overlay").is_empty())
	var actions = player.drawer.get_node("HeaderActions")
	assert(actions.get_child(0).get_global_rect().size.y == actions.get_child(1).get_global_rect().size.y)
	for lang in ["en","zh_CN"]:
		TranslationServer.set_locale(lang)
		player._apply_language()
		await process_frame
		await process_frame
		assert(player.fx_page.modules.size() == 6)
		assert(player.fx_page.TAB_ORDER == [0,1,3,4,2,5])
		for tab in player.fx_page.modules:
			assert(tab.position.y == 0 and tab.position.x + tab.size.x <= player.SETTINGS_WIDTH + 1)
			tab.pressed.emit()
			assert(player.fx_page.sections[player.fx_page.TAB_ORDER[tab.get_index()]].visible)
	player.pages.current_tab = 0
	await process_frame
	player.panel_open = true
	var touch_pad: int = player.active_pads.back()
	var touch_point: Vector2 = player.centers[touch_pad]
	assert(not player._over_control(touch_point))
	_touch(player, 2, touch_point, true)
	_touch(player, 3, touch_point, true)
	assert(player.held[touch_pad] == 2)
	player.language_picker.open()
	assert(player.language_picker.layer != null)
	_touch(player, 2, touch_point, false)
	assert(player.held[touch_pad] == 1)
	_touch(player, 3, touch_point, true, true)
	assert(player.held[touch_pad] == 0)
	player.language_picker.close()
	_touch(player, 2, touch_point, true)
	assert(player.held[touch_pad] == 1)
	_touch(player, 2, Vector2(12,12), true)
	assert(player.held[touch_pad] == 0)
	_touch(player, 2, touch_point, true)
	assert(player.held[touch_pad] == 1)
	player._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(player.owners.is_empty() and player.pointers.controls.is_empty())
	var glide := InputEventScreenDrag.new()
	glide.index = 2
	glide.position = touch_point
	player._input(glide)
	assert(player.held[touch_pad] == 0)
	_touch(player, 2, touch_point, true)
	glide.position = player.centers[player.active_pads[-2]]
	player._input(glide)
	assert(player.held[touch_pad] == 1 and player.held[player.active_pads[-2]] == 0)
	_touch(player, 2, glide.position, false)
	player.slide_button.button_pressed = true
	_touch(player, 2, touch_point, true)
	player._input(glide)
	assert(player.held[touch_pad] == 0 and player.held[player.active_pads[-2]] == 1)
	_touch(player, 2, glide.position, false)
	assert(player.owners.is_empty())
	player.panel_open = false
	print("Multi-touch, overlay release, cancellation, pointer reuse and resume PASS")
	player.pages.current_tab = 1
	await process_frame
	var slider_x = player.sliders.safe_margin.get_global_rect().position.x
	player.sliders.safe_margin.value = 13
	assert(is_equal_approx(player.drawer.position.x, player.safe_margin))
	assert(is_equal_approx(slider_x, player.sliders.safe_margin.get_global_rect().position.x))
	player.pages.get_tab_control(1).get_child(-1).pressed.emit()
	assert(player.sliders.safe_margin.value == 13)
	player.sliders.safe_margin.value = 0
	player.drawer.hide()
	player._listen(2)
	assert(player.waiting_key == 2)
	player._listen(2)
	assert(player.waiting_key == -1)
	player._select_bank(0, true)
	player.prefs.keys = player.prefs.letter_codes(player.prefs.DEFAULT_KEYS + player.prefs.PITCH_DEFAULTS)
	player.delay_ms = 0
	player.piano_button.button_pressed = true
	assert(player.active_pads.size() == 36)
	for row in 3:
		var prev_x := -INF
		for col in 12:
			var pad: int = [0,21,1,22,2,3,23,4,24,5,25,6][col]
			pad += row * (5 if pad >= 21 else 7)
			var center: Vector2 = player.centers[pad]
			assert(is_equal_approx(center.y, player.centers[row*7].y))
			assert(center.x - prev_x >= player.radius * 2 and player._pad_at(center) == pad)
			prev_x = center.x
	_check_bindings(player)
	_check_chromatic_playback(player)
	var shifted := InputEventKey.new()
	shifted.keycode = KEY_A
	shifted.shift_pressed = true
	shifted.pressed = true
	player._input(shifted)
	_touch(player, 4, player.centers[7], true)
	assert(player.held[26] == 1 and player.held[7] == 1)
	shifted.shift_pressed = false
	shifted.pressed = false
	player._input(shifted)
	assert(player.held[26] == 0 and player.held[7] == 1)
	var saved_layout: Dictionary = player.prefs.values.duplicate()
	for extreme in [1, 2]:
		for setting in player.prefs.options:
			player.prefs.values[setting] = player.prefs.options[setting][extreme]
		player._layout()
		for pad in player.active_pads:
			var point: Vector2 = player.centers[pad]
			assert(point.x >= player.safe_margin + player.radius - 0.1)
			assert(point.x <= player.size.x - player.safe_margin - player.radius + 0.1)
			assert(point.y >= player.radius and point.y + player.radius <= player.size.y)
			assert(player._pad_at(point) == pad)
	player.prefs.values.merge(saved_layout, true)
	player._layout()
	player.piano_button.button_pressed = false
	assert(player.owners.is_empty() and player.active_pads.size() == 21)
	assert(player._keyboard_notes(KEY_5, false).is_empty())
	player._stop_voices()
	print("12 pads per row, Shift and multi-touch PASS")
	await _check_live_input(player)
	await _check_bank_requests(player)
	player.fx_page.scenes.item_selected.emit(player.rack.SCENES.keys().find("星海微光"))
	var light_slot: int = player._strike(0, player.samples[0], 1.0, -18.0)
	assert(player.shimmer_sends[light_slot].playing)
	player._voice_gain(-26.0, light_slot)
	assert(player.shimmer_sends[light_slot].volume_db == -26.0)
	player.fx_page.scenes.item_selected.emit(0)
	assert(not player.shimmer_sends[light_slot].playing and player.voices[light_slot].playing)
	player._stop_slot(light_slot)
	var saved_pitch = player.transpose
	player._set_pitch(12)
	player._assign("octave", 7)
	var octave_voice = player.voices[player.sustained_slots[7]]
	assert(octave_voice.stream == player.samples[0] and octave_voice.pitch_scale == 1.0)
	player._assign("octave", -1)
	player._set_pitch(saved_pitch)
	player._stop_voices()
	assert(player.prefs.bind_key(8, KEY_A))
	assert(not player.prefs.bind_key(8, KEY_MINUS))
	assert(player.prefs.pads_for(KEY_A) == [7,8])
	var key := InputEventKey.new()
	key.keycode = KEY_A
	key.pressed = true
	player._input(key)
	assert(player.held[7] == 1 and player.held[8] == 1)
	player._set_interface_alpha(0)
	key.keycode = KEY_SPACE
	player._input(key)
	assert(player.pedal.button_pressed and not player.pedal.is_visible_in_tree())
	key.keycode = KEY_A
	key.pressed = false
	player._input(key)
	assert(player.held[7] == 0 and player.held[8] == 0)
	await create_timer(0.20).timeout
	assert(not player.pedal_slots.is_empty())
	key.keycode = KEY_SPACE
	player._input(key)
	assert(player.pedal_slots.is_empty() and not player.pedal.button_pressed)
	player._set_interface_alpha(1)
	assert(player.prefs.bind_key(8, KEY_S))
	assert(player.prefs.pads_for(KEY_A) == [7])
	player._select_bank(10, true)
	player._assign("left", 7)
	player._assign("right", 8)
	assert(player.sustained_slots.size() == 2 and player.voices[player.sustained_slots[7]].playing)
	player._release_inputs()
	player._play_step([7,8,9], 0.4, {})
	_check_voice(player, 9, player._selection(9, player.transpose).x, player._selection(9, player.transpose).y)
	player._assign("held", 9)
	player._select_bank(0, true)
	assert(not player.releases.is_empty())
	assert(player.owners.is_empty() and player.sustained_slots.is_empty() and player.fades.is_empty())
	assert(player.held.count(0) == player.held.size() and not player.voices.any(func(v): return v.playing))
	player.rack.choose_scene(1)
	var state = player.rack.state.duplicate(true)
	var lesson = player.practice
	if lesson.example_bpm == 80:
		lesson.base_pitch = 4
		lesson._start(true)
		assert(lesson.steps.size() == 36 * 12)
		assert(lesson.base_pitch == 0 and is_equal_approx(lesson.step_duration(), 0.1875))
		assert(player._score_pitch(lesson.sections[0]) == -10)
		assert(player._score_pitch(lesson.sections[44]) == 2 and lesson.steps[44] == [0])
		assert(player._score_pitch(lesson.sections[144]) == 14)
		player._set_pitch(-9)
		assert(player._score_pitch(lesson.sections[44]) == 3)
		player._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		assert(not lesson.paused and lesson.automatic)
		lesson.stop()
		assert(player.live_pitch == 0)
	var events := []
	lesson.pitch_changed.connect(func(a,b): events.append([a,b]))
	lesson.editor.text = "(^+1)A S D F (^0)G"
	lesson._start(true)
	lesson._process(0)
	for i in 4:
		lesson._process(lesson.step_duration())
	assert(events == [[0,1],[1,0]])
	assert(player.pitch_flashes.has(1) and player.pitch_flashes.has(0))
	lesson.stop()
	lesson.editor.text = "(^-1)A (^+1)S"
	lesson._start(true)
	lesson._process(0)
	lesson._process(lesson.step_duration())
	assert(player.pitch_flashes.has(-1) and player.pitch_flashes.has(1))
	lesson.stop()
	lesson.editor.text = "A [QZ] Q A"
	lesson._start(true)
	lesson._process(0)
	lesson._process(lesson.step_duration())
	assert(lesson.position_in_score == 1)
	player._select_bank(4, true)
	assert(lesson.automatic and lesson.position_in_score == 1 and not lesson.paused)
	assert(player.rack.state == state and player.score_track.bank == 4)
	var controls = player.score_track
	assert(controls.rate.visible and not controls.point_a.visible and controls.repeat.text.begins_with("整曲循环"))
	controls.range_button.pressed.emit()
	assert(not controls.rate.visible and controls.point_a.visible and controls.point_b.visible)
	controls.point_a.pressed.emit()
	assert(lesson.loop_a == 1 and controls.repeat.text.begins_with("区间循环"))
	assert(controls.slider.size.x == 130 and player.practice_restart.get_parent() == controls.transport)
	lesson.toggle_loop()
	controls.slider.drag_started.emit()
	controls.slider.value = 0
	assert(lesson.position_in_score == 1 and controls.preview.visible)
	controls.slider.drag_ended.emit(true)
	assert(lesson.position_in_score == 0 and controls.restore_loop.visible)
	controls.restore_loop.pressed.emit()
	assert(lesson.looping and lesson.position_in_score == 1)
	lesson.toggle_loop()
	controls.full_score.pressed.emit()
	controls.range_button.pressed.emit()
	assert(controls.rate.visible and controls.repeat.text.begins_with("整曲循环") and lesson.position_in_score == 1)
	print("Compact loop controls and full score reset PASS")
	assert(controls.transport.get_global_rect().end.x < controls.global_position.x + 145 * player.toolbar.scale.x)
	assert(controls.slider.get_global_rect().end.x <= controls.transport.get_global_rect().end.x)
	player.score_track._ensure_step_cache()
	assert(player.score_track.missing_pitches[1].size() == 1)
	assert(player.score_track.step_pitches[1].size() == 1)
	player._play_step(lesson.steps[1], 0.1, {})
	player._select_bank(0, true)
	player.score_track._ensure_step_cache()
	assert(player.score_track.missing_pitches[1].is_empty())
	assert(player.score_track.step_pitches[1].size() == 2)
	lesson.stop()
	lesson.editor.text = "A [QZ] S"
	lesson._start(false)
	player.slide_button.button_pressed = true
	_touch(player, 11, controls.slider.get_global_rect().get_center(), true)
	var drag := InputEventScreenDrag.new()
	drag.index = 11
	drag.position = player.centers[7]
	player._input(drag)
	assert(player.held[7] == 0 and lesson.position_in_score == 0)
	_touch(player, 12, player.centers[7], true)
	assert(player.held[7] == 1 and lesson.position_in_score == 1)
	_touch(player, 12, player.centers[7], false)
	_touch(player, 11, drag.position, false)
	lesson.set_boundary(true)
	lesson.toggle_loop()
	player._select_bank(1, true)
	assert(not lesson.incompatible and lesson.position_in_score == 1 and lesson.looping)
	player._select_bank(4, true)
	assert(lesson.incompatible and lesson.position_in_score == 1)
	lesson.seek(1)
	lesson.strike(0)
	lesson._process(2.0)
	assert(lesson.position_in_score == 1 and lesson.remaining.size() == 2)
	player._select_bank(0, true)
	assert(not lesson.incompatible and lesson.loop_a == 1)
	lesson.strike(0)
	lesson.strike(14)
	assert(lesson.position_in_score == 2)
	lesson.stop()
	lesson._start(true)
	controls.slider.drag_started.emit()
	player._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	lesson._process(0)
	assert(not lesson.dragging and lesson.started)
	lesson.stop()
	print("Transport capture, focus recovery and practice bank continuity PASS")
	player.sliders.safe_margin.value = 8
	assert(is_equal_approx(player.safe_margin, player.size.x * 0.08))
	player.sliders.safe_margin.value = 0
	assert(player.safe_margin == 0.0)
	for option in player.prefs.options:
		player.prefs.values[option] = player.prefs.options[option][2]
	player._layout()
	for pad in player.active_pads:
		var point: Vector2 = player.centers[pad]
		assert(point.x >= player.safe_margin + player.radius and point.x <= player.size.x - player.safe_margin - player.radius)
		assert(point.y + player.radius < player.size.y)
	player.practice.present(player.active_pads)
	var panel = player.practice
	panel.editor.text = "A S D"+ "\n[QZ] F"
	panel.imported_text = panel.editor.text
	panel.imported_times = [0.0, 0.2, 0.5, 0.8, 1.0]
	var bpm: float = panel.tempo.value
	panel.editor.select(0, 0, 0, 1)
	panel.clear_score.pressed.emit()
	await process_frame
	assert(panel.editor.text.is_empty() and panel.clear_score.text == "清空" and panel.clear_score.disabled and panel.message.text.is_empty())
	panel.editor.undo()
	await process_frame
	assert(not panel.clear_score.disabled and panel.editor.text == panel.imported_text and panel.imported_times.size() == 5 and panel.tempo.value == bpm)
	panel.library_dir = "user://ui_scores_" + str(Time.get_ticks_usec())
	await create_timer(0.22).timeout
	var original_caret: int = panel.editor.get_caret_column()
	var parent_rect: Rect2 = panel.card.get_global_rect()
	panel._open_library()
	await create_timer(0.21).timeout
	assert(panel.card.process_mode == Node.PROCESS_MODE_DISABLED)
	assert(panel.library.scale.is_equal_approx(Vector2.ONE))
	assert(panel.library.visible and panel.card.visible and panel.library_empty.visible)
	panel._layout_editor(player.size.y * 0.55)
	await process_frame
	await process_frame
	assert(panel.name_done.visible and panel.entry.get_global_rect().end.y < player.size.y * 0.45 + 2)
	assert(panel.editor.get_caret_column() == original_caret)
	assert(panel.card.get_global_rect().is_equal_approx(parent_rect))
	panel._finish_name()
	panel.entry.text = "Test"
	panel._request_action("保存")
	await create_timer(0.2).timeout
	assert(panel.card.visible and not panel.library.visible)
	panel._open_library()
	assert(panel.titles.item_count == 1)
	panel.titles.item_selected.emit(0)
	assert(panel.archive_actions[1].text == "打开")
	panel.more.pressed.emit()
	panel.search.grab_focus()
	panel._layout_library(player.size.y * 0.55)
	await process_frame
	await process_frame
	assert(panel.search_done.visible and panel.search.get_global_rect().end.y < player.size.y * 0.45 + 2)
	panel._finish_name()
	panel._begin_rename()
	panel._layout_library(player.size.y * 0.55)
	await process_frame
	await process_frame
	assert(panel.name_done.visible and panel.entry.get_global_rect().end.y < player.size.y * 0.45 + 2)
	panel._finish_name()
	assert(panel.confirm.visible and panel.accept_action.disabled)
	panel.back()
	assert(panel.entry.text == "Test" and panel.library_body.visible)
	print("Mobile library search and rename keyboard PASS")
	await create_timer(0.22).timeout
	var archive_button: Button = panel.archive_actions[0]
	archive_button.button_down.emit()
	await create_timer(0.08).timeout
	assert(archive_button.scale.x < 1)
	archive_button.button_up.emit()
	await create_timer(0.15).timeout
	assert(archive_button.scale.is_equal_approx(Vector2.ONE))
	panel._request_action("删除")
	assert(panel.confirm.visible)
	panel.library.find_child("ModalClose", true, false).pressed.emit()
	assert(panel.library_body.visible and not panel.confirm.visible)
	shortcut.keycode = KEY_ESCAPE
	shortcut.pressed = true
	player._input(shortcut)
	await create_timer(0.2).timeout
	assert(panel.card.visible and not panel.library.visible and panel.visible)
	panel._open_library()
	panel.titles.item_selected.emit(0)
	panel._request_action("删除")
	panel.accept_action.pressed.emit()
	assert(DirAccess.remove_absolute(panel.library_dir) == OK)
	await create_timer(0.2).timeout
	assert(panel.card.visible and not panel.library.visible)
	print("Library keyboard, confirmation and cancel PASS")
	panel._layout_editor(player.size.y * 0.55)
	await process_frame
	await process_frame
	assert(panel.editor.size.x > 450 and panel.editor.size.y >= 94)
	assert(panel.editor.get_theme_font_size("font_size") == 21)
	assert(panel.card.get_global_rect().end.y <= player.size.y * 0.45 + 2)
	player.practice._layout_editor(player.size.y * 2)
	await process_frame
	await process_frame
	assert(player.practice.editor.get_global_rect().size.y > 24)
	assert(player.practice.card.get_global_rect().end.y <= player.size.y * 0.27)
	assert(player.practice.score_done.visible)
	assert(player.practice.score_done.global_position.x >= player.practice.editor.get_global_rect().end.x)
	assert(panel.clear_score.get_parent() == panel.score_row)
	assert(panel.clear_score.get_global_rect().end.x <= panel.score_done.global_position.x)
	panel.clear_score.pressed.emit()
	assert(panel.editor.text.is_empty())
	panel.editor.insert_text_at_caret("Q")
	await process_frame
	assert(panel.clear_score.text == "清空" and not panel.clear_score.disabled and panel.editor.text == "Q")
	player.practice.score_done.pressed.emit()
	assert(panel.clear_score.get_parent() == panel.status_row)
	print("Silent live switching, fixed Clear button PASS")
	player.practice.tempo.get_line_edit().grab_focus()
	player.practice._layout_editor(player.size.y * 0.56)
	await process_frame
	await process_frame
	assert(player.practice.tempo_done.visible and not player.practice.score_row.visible)
	assert(panel.tempo.size.y >= 60 and panel.tempo.get_line_edit().get_theme_font_size("font_size") == 21)
	assert(absf(player.practice.card.get_global_rect().end.y - player.size.y * 0.44) < 2)
	player.practice.tempo_done.pressed.emit()
	assert(player.practice.score_row.visible and not player.practice.score_done.visible)
	assert(panel.card.custom_minimum_size == Vector2(676,442) and panel.editor.get_theme_font_size("font_size") == 18)
	print("Expanded score and BPM keyboard layouts PASS")
	panel.card.find_child("ModalClose", true, false).pressed.emit()
	await create_timer(0.25).timeout
	assert(not panel.visible)
	for locale in ["en", "zh_CN"]:
		TranslationServer.set_locale(locale)
		player.about.present()
		await create_timer(0.25).timeout
		assert(player.about.body.get_child_count() > 15)
		assert(player.about.body.size.x <= player.about.scroll.size.x)
		for row in player.about.body.get_children():
			assert(row.size.x <= player.about.scroll.size.x)
		player.about.card.find_child("ModalClose", true, false).pressed.emit()
		await create_timer(0.2).timeout
		assert(not player.about.visible)
	player._animate_confirmation(true)
	await create_timer(0.24).timeout
	assert(player.confirmation.visible and player.exit_card.scale == Vector2.ONE)
	shortcut.keycode = KEY_ESCAPE
	player._input(shortcut)
	await create_timer(0.2).timeout
	assert(not player.confirmation.visible)
	player._animate_confirmation(true)
	await create_timer(0.24).timeout
	player.exit_card.find_child("ModalClose", true, false).pressed.emit()
	await create_timer(0.2).timeout
	assert(not player.confirmation.visible)
	print("Keyboard, shared modal close, About, exit animation PASS")
	print("Switch, missing notes, bindings and safe edges PASS")
	player._stop_voices()
	player.queue_free()
	await create_timer(0.25).timeout
	quit()
