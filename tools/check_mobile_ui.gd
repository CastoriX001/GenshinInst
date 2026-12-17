extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var player = load("res://lyre.tscn").instantiate()
	root.add_child(player)
	player.ready_to_save = false
	for i in 6:
		await process_frame
	assert(not player.practice.visible)
	var shortcut := InputEventKey.new()
	shortcut.keycode = KEY_ESCAPE
	shortcut.pressed = true
	player._input(shortcut)
	assert(player.panel_open)
	player._input(shortcut)
	assert(not player.panel_open)
	await create_timer(0.24).timeout
	player._show_instrument_selector()
	shortcut.keycode = KEY_SPACE
	player._input(shortcut)
	assert(player.instrument_selector.closing and not player.pedal_held)
	await create_timer(0.22).timeout
	player.drawer.show()
	player._position_drawer(1.0)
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
		for tab in player.fx_page.modules:
			assert(tab.position.y == 0 and tab.position.x + tab.size.x <= player.SETTINGS_WIDTH + 1)
			tab.pressed.emit()
			assert(player.fx_page.sections[player.fx_page.TAB_ORDER[tab.get_index()]].visible)
	player.pages.current_tab = 0
	await process_frame
	player.language_picker.open()
	assert(player.language_picker.layer != null)
	player.language_picker.close()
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
	assert(player.voices[18].playing or player.voices[19].playing)
	player._assign("held", 9)
	player._select_bank(0, true)
	assert(not player.releases.is_empty())
	assert(player.owners.is_empty() and player.sustained_slots.is_empty() and player.fades.is_empty())
	assert(player.held.count(0) == 21 and not player.voices.any(func(v): return v.playing))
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
	player.score_track._ensure_step_cache()
	assert(player.score_track.missing_pitches[1].size() == 1)
	assert(player.score_track.step_pitches[1].size() == 1)
	player._play_step(lesson.steps[1], 0.1, {})
	player._select_bank(0, true)
	player.score_track._ensure_step_cache()
	assert(player.score_track.missing_pitches[1].is_empty())
	assert(player.score_track.step_pitches[1].size() == 2)
	lesson.stop()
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
	player.practice._layout_editor(player.size.y * 2)
	await process_frame
	await process_frame
	assert(player.practice.editor.get_global_rect().size.y > 24)
	assert(player.practice.card.get_global_rect().end.y <= player.size.y * 0.27)
	assert(player.practice.score_done.visible)
	assert(player.practice.score_done.global_position.x >= player.practice.editor.get_global_rect().end.x)
	player.practice.score_done.pressed.emit()
	player.practice.tempo.get_line_edit().grab_focus()
	player.practice._layout_editor(player.size.y * 0.56)
	await process_frame
	await process_frame
	assert(player.practice.tempo_done.visible and not player.practice.score_row.visible)
	assert(absf(player.practice.card.get_global_rect().end.y - player.size.y * 0.44) < 2)
	player.practice.tempo_done.pressed.emit()
	assert(player.practice.score_row.visible and not player.practice.score_done.visible)
	player.practice.dismiss()
	await create_timer(0.25).timeout
	for locale in ["en", "zh_CN"]:
		TranslationServer.set_locale(locale)
		player.about.present()
		await create_timer(0.25).timeout
		assert(player.about.body.get_child_count() > 15)
		assert(player.about.body.size.x <= player.about.scroll.size.x)
		for row in player.about.body.get_children():
			assert(row.size.x <= player.about.scroll.size.x)
		player.about.dismiss()
		await create_timer(0.2).timeout
	player._animate_confirmation(true)
	await create_timer(0.24).timeout
	assert(player.confirmation.visible and player.exit_card.scale == Vector2.ONE)
	shortcut.keycode = KEY_ESCAPE
	player._input(shortcut)
	await create_timer(0.2).timeout
	assert(not player.confirmation.visible)
	print("Keyboard, About, exit animation PASS")
	print("Switch, missing notes, bindings and safe edges PASS")
	player._stop_voices()
	player.queue_free()
	await create_timer(0.25).timeout
	quit()
