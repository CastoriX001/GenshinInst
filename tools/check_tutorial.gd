extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event, true)


func _key(code: int) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		root.push_input(event, true)


func _run() -> void:
	var p = load("res://lyre.tscn").instantiate()
	root.add_child(p)
	p.ready_to_save = false
	p.piano_button.button_pressed = true
	await create_timer(0.3).timeout
	p.prefs.config.set_value("player", "tutorial_seen", false)
	var bank: int = p.bank
	var transpose: int = p.transpose
	var sound: Dictionary = p.rack.state.duplicate(true)
	var saved = p.prefs.config.get_value("fx","global",{}).duplicate(true)
	p.finish_intro()
	await create_timer(0.28).timeout
	var guide = p.tutorial
	assert(guide != null and guide.step == 0)
	guide.mobile = true
	guide.keyboard = false
	var english: bool = guide.english
	_click(guide.action.get_global_rect().get_center())
	assert(guide.english != english)
	await process_frame
	_click(guide.action.get_global_rect().get_center())
	assert(guide.english == english)
	_click(guide.forward.get_global_rect().get_center())
	await create_timer(0.3).timeout
	assert(guide.step == 1)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = p.centers[p.active_pads.back()]
	root.push_input(touch, true)
	touch.pressed = false
	root.push_input(touch, true)
	assert(guide.taps == 1)
	_key(p.prefs.keys[p.active_pads[0]])
	assert(guide.keyboard and guide.taps >= 2)
	_key(p.prefs.keys[p.active_pads[1]])
	assert(guide.taps == 3 and p.owners.is_empty())
	_key(KEY_ENTER)
	# Hit the new target while the focus ring is still moving.
	touch.position = p.instrument_name.get_global_rect().get_center()
	touch.pressed = true
	root.push_input(touch, true)
	touch.pressed = false
	root.push_input(touch, true)
	assert(p.instrument_selector.visible and not guide.visible)
	await create_timer(0.25).timeout
	var wheel = p.instrument_selector
	assert(wheel.confirm_button.disabled and wheel.rings[0].visible)
	wheel._confirm()
	assert(not wheel.closing)
	var center: Vector2 = wheel.stage.position + Vector2(480,160) * wheel.stage.scale
	wheel._pointer_button(1, center, true)
	wheel._pointer_drag(1, center + Vector2(96,0))
	assert(wheel.dragged)
	p._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not wheel.dragged and wheel.pointer == -2)
	_key(KEY_RIGHT)
	await create_timer(0.45).timeout
	assert(not wheel.confirm_button.disabled and wheel.rings[2].visible)
	_key(KEY_SPACE)
	await create_timer(0.25).timeout
	assert(p.bank == bank and guide.visible and guide.auditioned and p.bank_preview.stream != null and wheel.rings.is_empty())
	guide.keyboard = false
	guide._try_action()
	await create_timer(0.25).timeout
	assert(not wheel.guide_keyboard and wheel.rings.size() == 3)
	var end: Vector2 = center - Vector2(220, 0) * wheel.stage.scale.x
	wheel._pointer_button(2, center, true)
	wheel._pointer_drag(2, end)
	wheel._pointer_button(2, end, false)
	await create_timer(0.45).timeout
	assert(wheel.target != bank and wheel.rings[2].visible)
	_click(wheel.confirm_button.get_global_rect().get_center())
	await create_timer(0.25).timeout
	assert(guide.visible and wheel.rings.is_empty() and p.bank == bank)
	guide.keyboard = true
	guide._next()
	await create_timer(0.3).timeout
	_key(p.prefs.keys[24])
	assert(p.transpose == transpose and guide.pitch == mini(24, transpose + 1))
	_key(p.prefs.keys[26])
	assert(guide.pedal_slot == -1)
	guide._previous()
	guide._next()
	assert(guide.pitch == transpose)
	guide._next()
	_click(p.practice_button.get_global_rect().get_center())
	await create_timer(0.3).timeout
	assert(guide.playing.is_running())
	guide._next()
	await create_timer(0.4).timeout
	assert(p.panel_open and p.pages.current_tab == 4)
	guide._try_action()
	assert(p.rack.shimmering)
	guide._try_action()
	assert(not p.rack.state.master)
	guide._next()
	assert(p.rack.state == sound and p.prefs.config.get_value("fx","global",{}) == saved)
	await create_timer(0.4).timeout
	assert(p.pages.current_tab == 0 and p.general_scroll.scroll_vertical == 0)
	guide._try_action()
	assert(guide.demo_focus and not p.toolbar.visible)
	touch.position = p.centers[p.active_pads.back()]
	touch.pressed = true
	root.push_input(touch, true)
	assert(guide.fingers.has(touch.index))
	touch.canceled = true
	root.push_input(touch, true)
	assert(guide.fingers.is_empty())
	_click(guide.focus_a.get_center())
	assert(guide.restore_shown and p.mode_layer.visible)
	_click(guide.focus_a.get_center())
	assert(not guide.demo_focus and p.toolbar.visible)
	guide._try_action()
	_key(KEY_ESCAPE)
	assert(not guide.demo_focus and p.toolbar.visible)
	guide._next()
	await create_timer(0.32).timeout
	assert(guide.step == 7 and not p.panel_open)
	guide._next()
	await create_timer(0.35).timeout
	assert(p.tutorial == null and p.prefs.config.get_value("player","tutorial_seen"))
	p.finish_intro()
	assert(p.tutorial == null)
	p.practice.editor.text = "A S D F"
	p.practice.pads = p.active_pads
	p.practice._start(true)
	var running: bool = p.practice.is_processing()
	p._toggle_settings()
	await create_timer(0.3).timeout
	var button = p.drawer.get_node("HeaderActions").get_child(0)
	var step_before: int = p.practice.position_in_score
	_click(button.get_global_rect().get_center())
	await create_timer(0.25).timeout
	assert(p.tutorial != null and p.tutorial.step == 1 and not p.panel_open)
	assert(not p.practice.is_processing() and p.practice.position_in_score == step_before)
	p.tutorial._page(5)
	p.tutorial._try_action()
	_key(KEY_ESCAPE)
	await create_timer(0.35).timeout
	assert(p.tutorial == null and not p.panel_open and p.rack.state == sound)
	assert(p.pages.current_tab == 0 and p.transpose == transpose)
	assert(running and p.practice.is_processing())
	p.practice.stop()
	p.queue_free()
	await create_timer(0.2).timeout
	print("Tutorial: first launch, language, touch, keyboard, wheel, FX, restore, replay and skip PASS")
	quit()
