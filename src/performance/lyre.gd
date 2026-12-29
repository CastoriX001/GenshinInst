extends Control

const Styles = preload("res://src/ui/drawer_theme.gd")

signal initialized
var staged_start := false
var tutorial: Control

var prefs := preload("res://src/app/preferences.gd").new()
const EXTRA_BINDING := 27
const BANK_BINDING := EXTRA_BINDING + 15
var bank_buttons: Array[Button] = []
var strict_toggle := CheckButton.new()
var direct_toggle := CheckButton.new()
var reset_sharps := Button.new()
var sharp_grid := GridContainer.new()
var sharp_buttons: Array[Button] = []
var key_sources := {}
var key_buttons: Array[Button] = []
const PITCH_LABELS := ["降八度", "降半音", "原调", "升半音", "升八度", "延音"]
const PITCH_STEPS := [-12, -1, 0, 1, 12]
var waiting_key := -1
var hint := Label.new()
var bank_notice := Label.new()
var notice_motion: Tween
var sliders := {}
var volume := 100
var delay_ms := 0
var practice := preload("res://src/score/practice.gd").new()
var composer := preload("res://src/score/composer.gd").new()
var metronome := preload("res://src/ui/metronome_control.gd").new()
var practice_status := Label.new()
var score_track := preload("res://src/score/score_track.gd").new()
var header_controls := {}
var header_shift := 0.0
var practice_button := Button.new()
var take := preload("res://src/performance/take.gd").new()
var collection := preload("res://src/ui/collection_panel.gd").new()
var record_button := Button.new()
var replay_cover := Control.new()
var replay_stop := Button.new()
var practice_restart := score_track.action
var preview_fade: Tween
var preview_hits: Array[AudioStreamPlayer] = []
var preview_requested := false
var bank_preview := AudioStreamPlayer.new()
var instrument_selector := preload("res://src/ui/instrument_selector.gd").new()
var about := preload("res://src/ui/about_panel.gd").new()
var effects := AudioStreamPlayer.new()
var ui_sounds := {}
var rack := preload("res://src/performance/performance_fx.gd").new()
var limiter: AudioEffectHardLimiter
var capture: BackBufferCopy
var fx_page := preload("res://src/ui/fx_panel.gd").new()
var sends: Array[AudioStreamPlayer] = []
var shimmer_sends: Array[AudioStreamPlayer] = []
var ready_to_save := false
var quitting := false
var original_auto_quit := true
var save_timer := Timer.new()
var pages := TabContainer.new()
const ButtonMotion = preload("res://src/ui/button_motion.gd")
const Instruments = preload("res://src/performance/instruments.gd")
const Pitch := preload("res://src/score/sounding_pitch.gd")
var bank := 0
var transpose := 0
var samples: Array[AudioStream] = []
var pitch_maps := {}
var piano := preload("res://src/ui/piano_keys.gd").new()
var piano_button := CheckButton.new()
var slide_button := CheckButton.new()
var general_scroll := ScrollContainer.new()
var scroll_start := 0.0
var scroll_origin := 0

var instrument_name := Button.new()
var pitch_buttons := {}
var pitch_flashes := {}
var pitch_label := Button.new()
var shadows := {}
var name_glow := ShaderMaterial.new()
const STAFF := preload("res://art/staff.svg")
const CLEFS := preload("res://art/clefs.svg")
var backdrop := preload("res://src/ui/backdrop.gd").new()
var count_label := Label.new()
var toolbar := Control.new()
var restore_visible := false
var performance_lock := Button.new()
var unlock_timer := Timer.new()
var unlock_hint := Label.new()
var mode_layer := Control.new()
var mode_motion: Tween
var prompt_motion: Tween
var interface_alpha := 1.0
var drawer := Panel.new()
var glass := ShaderMaterial.new()
var title_icon := TextureRect.new()
var layout_drag: HSlider
var layout_press_x := 0.0
var language_caption := Label.new()
var slide: Tween
var panel_open := false
var settings_anchor := Control.new()
var settings_toggle: TextureButton
var back_button: TextureButton
const SETTINGS_WIDTH := 440.0
const SETTINGS_INSET := 30.0
const SETTINGS_HEIGHT := 600.0
var panel_scale := 1.0
var panel_progress := 0.0
var drawer_sized := false
var drawer_dirty := false
var pointers := preload("res://src/performance/pointer_router.gd").new()
const PAD_CHORD := preload("res://art/pad_chord.svg")
const PAD_FLAT_TINT := preload("res://art/pad_flat_tint.svg")
const PAD_SHARP := preload("res://art/pad_sharp.svg")
const PAD_HALO := preload("res://art/pad_accidental_halo.svg")
const PAD_ACCENT := preload("res://art/pad_accidental.svg")
const PAD_FLAT := preload("res://art/pad_flat.svg")
const PAD_BASE := preload("res://art/pad_base.svg")
const PAD_DRUM := preload("res://art/pad_drum.svg")
enum LabelMode { KEYS, SOLFEGE, NUMBERS }
var label_mode := LabelMode.SOLFEGE
var keycap := Styles.box(Color("#fffefb"), 3)
const SOLFEGE := ["do", "re", "mi", "fa", "sol", "la", "ti"]
var note_images: Array[Texture2D] = []
var active_pads: Array = []
const Choice = preload("res://src/ui/glass_choice.gd")
var instrument_picker := Choice.new()
var instrument_description := Label.new()
const FONT := preload("res://zh-cn.ttf")
const ECHO_RING := preload("res://art/echo_ring.svg")
const RING := preload("res://art/around.svg")
const LEVEL := -7.0
var input_generation := 0
var press_serial := PackedInt64Array()
var sounded_serial := PackedInt64Array()
var owners := {} # Input source -> screen pad, ordered from high to low.
var held := PackedInt32Array()
var pulses := PackedFloat32Array()
var key_feedback := PackedFloat32Array()
var pad_scales := PackedFloat32Array()
var safe_margin := 0.0
var hovered_pad := -1
var mouse_point := Vector2.INF
var centers := PackedVector2Array()
var radius := 0.0
var voices: Array[AudioStreamPlayer] = []
var alternate := PackedInt32Array()
var fades := {}
var sustained_slots := {}
var pedal := Button.new()
var pedal_slots := {}
var pedal_held := false
var pedal_latched := false
var exit_card := PanelContainer.new()
var exit_motion: Tween
var confirmation := ColorRect.new()
var releases := {}
var drawer_margin := 0.0
var live_pitch := 0
var previous_low_usage := OS.low_processor_usage_mode
var loading_index := -1
var pending_banks := {} # Bank -> outstanding resource paths, including canceled switches.

var language_picker := Choice.new()
var settings_heading := Label.new()
var label_buttons: Array[Button] = []
var background_buttons: Array[Button] = []
var slider_labels: Array[Label] = []

func _ready() -> void:
	if staged_start:
		hide()
		set_process_input(false)
		set_process(false)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	preload("res://src/app/language.gd").install()
	TranslationServer.set_locale("en" if prefs.config.get_value("player", "language", "zh_CN") == "en" else "zh_CN")
	# The imported font has fixed 2x sampling, independent of window resizes.
	get_window().set_use_font_oversampling(false)
	Input.use_accumulated_input = false
	OS.low_processor_usage_mode = true
	add_child(backdrop)
	backdrop.show_behind_parent = true
	held.resize(Instruments.PAD_COUNT)
	press_serial.resize(Instruments.PAD_COUNT)
	sounded_serial.resize(Instruments.PAD_COUNT)
	pulses.resize(Instruments.PAD_COUNT)
	key_feedback.resize(Instruments.PAD_COUNT)
	pad_scales.resize(Instruments.PAD_COUNT)
	pad_scales.fill(1.0)
	alternate.resize(2 * Instruments.PAD_COUNT)
	centers.resize(Instruments.PAD_COUNT)
	if staged_start:
		await get_tree().process_frame
	rack.setup(prefs.config)
	_ensure_voices(21)
	_save_timer_setup()
	effects.bus = &"Effects"
	add_child(effects)
	effects.volume_db = -12
	for file in ["open", "close"]:
		ui_sounds[file] = load("res://samples/ui/%s.wav" % file)
	if staged_start:
		await get_tree().process_frame
	_build_toolbar()
	capture = BackBufferCopy.new()
	capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	capture.hide()
	add_child(capture)
	if staged_start:
		await get_tree().process_frame
	add_child(about)
	about.hide()
	if staged_start:
		await get_tree().process_frame
	bank_preview.bus = &"Instruments"
	add_child(bank_preview)
	preview_hits.append(bank_preview)
	for i in 2:
		var hit := AudioStreamPlayer.new()
		hit.bus = bank_preview.bus
		add_child(hit)
		preview_hits.append(hit)
	add_child(instrument_selector)
	instrument_selector.confirmed.connect(func(index: int):
		if tutorial != null:
			_preview_bank(index)
			tutorial.auditioned = index != bank
		else:
			_choose_bank(index))
	for button in find_children("*", "BaseButton", true, false):
		if button is Choice or button.get_script() == ButtonMotion:
			continue
		button.set_script(ButtonMotion)
		button.connect_motion()
	if staged_start:
		await get_tree().process_frame
	add_child(take)
	add_child(collection)
	add_child(replay_cover)
	replay_cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	replay_cover.mouse_filter = MOUSE_FILTER_STOP
	replay_cover.hide()
	replay_stop.reparent(replay_cover, false)
	replay_stop.pressed.connect(take.stop_replay)
	take.finished.connect(_take_finished)
	take.clock_changed.connect(_take_clock)
	add_child(practice)
	composer.player = self
	toolbar.add_child(composer)
	practice.compose_requested.connect(composer.present)
	practice.metronome_enabled = prefs.config.get_value("player", "metronome", false) == true
	practice.count_in.set_pressed_no_signal(prefs.config.get_value("player", "count_in", false) == true)
	practice.count_in.toggled.connect(func(enabled):
		prefs.config.set_value("player", "count_in", enabled)
		_save())
	practice.click.bpm = prefs.number("metronome_bpm", 30, 300, 80)
	metronome.lesson = practice
	settings_anchor.add_child(metronome)
	metronome.tempo_changed.connect(func(bpm):
		prefs.config.set_value("player", "metronome_bpm", bpm)
		save_timer.start())
	metronome.follow_changed.connect(func(enabled):
		prefs.config.set_value("player", "metronome", enabled)
		_save())
	practice.visibility_changed.connect(metronome.close)
	for overlay in [instrument_selector, about, practice, collection]:
		overlay.visibility_changed.connect(_sync_overlay_capture)
	rack.bpm = practice.tempo.value
	practice.tempo.value_changed.connect(func(value):
		rack.bpm = value
		if not rack.bank_id.is_empty():
			rack.apply()
			fx_page.refresh())
	practice.visibility_changed.connect(_refresh_pad_hover)
	practice.changed.connect(_update_practice)
	practice.jumped.connect(func():
		_stop_voices()
		rack.apply(true))
	practice.preview_step.connect(_preview_step)
	practice.pitch_changed.connect(_flash_pitch)
	practice.play_step.connect(_play_step)
	get_window().mouse_exited.connect(_clear_pad_hover)
	for overlay in [instrument_selector, about, collection, backdrop.picker, backdrop.warning]:
		overlay.visibility_changed.connect(_refresh_pad_hover)
	backdrop.warning.visibility_changed.connect(func():
		if backdrop.warning.visible:
			_release_inputs()
			if tutorial != null:
				tutorial.cancel_input()
			if instrument_selector.visible:
				instrument_selector.cancel_drag())
	_select_bank(Instruments.saved_index(prefs.config.get_value("player", "bank", "lyre")), true)
	_set_pitch(prefs.number("pitch", -24, 24, 0))
	if staged_start:
		await get_tree().process_frame
	_apply_language()
	ready_to_save = true
	original_auto_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	limiter = AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, limiter)
	resized.connect(_layout)
	_layout()
	set_process(false)
	if staged_start:
		show()
		# Render the pads, drawer and carousel in separate frames under the intro.
		await get_tree().process_frame
		await _warm_settings_ui()
		await instrument_selector.warm_up(bank)
		await practice.warm_up()
		initialized.emit()
	else:
		_warm_settings_ui.call_deferred()
		instrument_selector.warm_up.call_deferred(bank)

func _sync_overlay_capture() -> void:
	capture.visible = collection.visible or confirmation.visible or instrument_selector.visible or about.visible or practice.visible

func _warm_settings_ui() -> void:
	# First opening the drawer initializes its font atlas and glass shader.
	# Draw it once at near-zero alpha so the opening animation stays smooth.
	if panel_open or not is_inside_tree():
		return
	drawer.show()
	_position_drawer(1.0)
	drawer.modulate.a = 0.001
	await get_tree().process_frame
	await get_tree().process_frame
	if panel_open:
		return
	drawer.hide()
	drawer.modulate.a = 1.0
	_position_drawer(0.0)
	drawer.modulate.a = 1.0

func _exit_tree() -> void:
	loading_index = -1
	# No more process_frame callbacks after teardown. Balance every outstanding
	# threaded request even when exiting in the middle of a bank change.
	for paths in pending_banks.values():
		for path in paths:
			ResourceLoader.load_threaded_get(path)
	pending_banks.clear()
	get_tree().auto_accept_quit = original_auto_quit
	_stop_voices()
	OS.low_processor_usage_mode = previous_low_usage
	if limiter:
		for index in AudioServer.get_bus_effect_count(0):
			if AudioServer.get_bus_effect(0, index) == limiter:
				AudioServer.remove_bus_effect(0, index)
				break
	rack.dispose()

func _icon(parent: Control, texture: String, center: Vector2, diameter: float, action: Callable) -> TextureButton:
	var icon := TextureButton.new()
	icon.texture_normal = load("res://art/%s.svg" % texture)
	icon.ignore_texture_size = true
	icon.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = Vector2.ONE * diameter
	icon.position = center - icon.size / 2
	icon.focus_mode = Control.FOCUS_NONE
	icon.button_down.connect(func(): icon.modulate = Color("#96ffef"))
	icon.button_up.connect(func(): icon.modulate = Color.WHITE)
	icon.pressed.connect(action)
	parent.add_child(icon)
	return icon

func _add_text_shadow(button: Button) -> void:
	var shadow := Button.new()
	shadow.flat = true
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.focus_mode = Control.FOCUS_NONE
	for state in ["normal","hover","pressed","focus","hover_pressed"]:
		shadow.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var ink: String = "font_color" if state == "normal" else "font_" + state + "_color"
		shadow.add_theme_color_override(ink, Color("#182c405c"))
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.add_theme_color_override(ink, Color("#80e7d5") if "pressed" in state else Color.WHITE)
	shadow.add_theme_color_override("font_outline_color", Color("#182c4022"))
	shadow.add_theme_constant_override("outline_size", 1)
	toolbar.add_child(shadow)
	shadows[button] = shadow
	button.item_rect_changed.connect(_sync_shadow.bind(button))
	_sync_shadow(button)


func _sync_shadow(button: Button) -> void:
	var shadow: Button = shadows[button]
	shadow.text = button.text
	shadow.add_theme_font_size_override("font_size", button.get_theme_font_size("font_size"))
	shadow.size = button.size
	shadow.pivot_offset = button.pivot_offset
	shadow.scale = button.scale
	shadow.position = button.position + Vector2(0, 1.5)


func _build_toolbar() -> void:
	for index in 7:
		note_images.append(load("res://art/pad_note_%d.svg" % index))
	theme = Theme.new()
	theme.default_font = FONT
	add_child(toolbar)
	toolbar.size = Vector2(960, 540)
	toolbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	const NAME_CENTER := Vector2(480, 69)
	_icon(toolbar, "miner", NAME_CENTER - Vector2(205, 0), 44, _switch_live.bind(-1))
	_icon(toolbar, "Add", NAME_CENTER + Vector2(205, 0), 44, _switch_live.bind(1))
	pitch_buttons[-12] = _icon(toolbar, "lower", Vector2(317, 151), 44, func(): _set_pitch(_manual_pitch() - 12, -12))
	pitch_buttons[-1] = _icon(toolbar, "miner", Vector2(377, 151), 44, func(): _set_pitch(_manual_pitch() - 1, -1))
	pitch_buttons[1] = _icon(toolbar, "Add", Vector2(583, 151), 44, func(): _set_pitch(_manual_pitch() + 1, 1))
	pitch_buttons[12] = _icon(toolbar, "higher", Vector2(643, 151), 44, func(): _set_pitch(_manual_pitch() + 12, 12))
	title_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_icon.size = Vector2(96, 96)
	title_icon.position = NAME_CENTER - title_icon.size / 2
	title_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var silhouette := ShaderMaterial.new()
	silhouette.shader = preload("res://shaders/title_silhouette.gdshader")
	title_icon.material = silhouette
	toolbar.add_child(title_icon)
	instrument_name.size = Vector2(350, 54)
	instrument_name.resized.connect(func(): instrument_name.position = NAME_CENTER - instrument_name.size / 2)
	instrument_name.position = NAME_CENTER - instrument_name.size / 2
	instrument_name.flat = true
	instrument_name.focus_mode = Control.FOCUS_NONE
	instrument_name.tooltip_text = "选择音源"
	instrument_name.add_theme_font_size_override("font_size", 42)
	name_glow.shader = preload("res://shaders/name_glow.gdshader")
	instrument_name.material = name_glow
	instrument_name.pressed.connect(_show_instrument_selector)
	_add_text_shadow(instrument_name)
	toolbar.add_child(instrument_name)
	pitch_label.flat = true
	pitch_label.position = Vector2(405, 121)
	pitch_label.size = Vector2(150, 60)
	pitch_label.add_theme_font_size_override("font_size", 32)
	pitch_label.add_theme_color_override("font_color", Color.WHITE)
	pitch_label.focus_mode = Control.FOCUS_NONE
	pitch_label.pressed.connect(func(): _set_pitch(0))
	pitch_label.tooltip_text = "点击恢复原调"
	_add_text_shadow(pitch_label)
	toolbar.add_child(pitch_label)
	pitch_buttons[0] = pitch_label
	for control in toolbar.get_children():
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE or control == title_icon:
			header_controls[control] = control.position.y
	toolbar.draw.connect(_draw_header)
	for button in [practice_button, record_button, replay_stop, pedal]:
		button.focus_mode = Control.FOCUS_NONE
		button.size = Vector2(122, 42)
		button.add_theme_stylebox_override("normal", Styles.box(Color("#123d5470"), 21, Color("#fffaf099")))
		button.add_theme_stylebox_override("hover", Styles.box(Color("#225464cc"), 21))
		var pressed_style := Styles.box(Color("#163e50ee"), 21, Color("#f6d795"))
		button.add_theme_stylebox_override("pressed", pressed_style)
		button.add_theme_stylebox_override("hover_pressed", pressed_style)
		toolbar.add_child(button)
	pedal.position = Vector2(818, 72)
	pedal.draw.connect(_draw_pedal_keycap)
	pedal.text = "延音"
	pedal.tooltip_text = "延音踏板"
	pedal.toggle_mode = true
	pedal.add_theme_color_override("font_pressed_color", Color("#ffe4a1"))
	pedal.pressed.connect(func():
		pedal_latched = pedal.button_pressed
		pedal.button_pressed = pedal_latched or pedal_held)
	pedal.toggled.connect(func(enabled):
		take.log_event("pedal",enabled)
		pedal.text = ("●  " + tr("延音")) if enabled else "延音"
		if not enabled:
			for slot in pedal_slots.keys():
				_finish_note(slot)
			pedal_slots.clear())
	practice_button.add_theme_stylebox_override("disabled", Styles.box(Color("#123d5438"),21,Color("#fffaf04d")))
	record_button.position = Vector2(818, 180)
	record_button.text = "演奏录制"
	record_button.pressed.connect(_record_action)
	practice_button.position = Vector2(818, 126)
	practice_button.text = "乐谱演奏"
	practice_button.pressed.connect(_toggle_practice)
	score_track.lesson = practice
	toolbar.add_child(score_track)
	practice_status.position = Vector2(6, 5)
	practice_status.size = Vector2(128, 46)
	practice_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	practice_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	practice_status.clip_text = true
	practice_status.add_theme_font_size_override("font_size", 16)
	practice_status.add_theme_color_override("font_shadow_color", Color("#18304aaa"))
	practice_status.add_theme_constant_override("shadow_outline_size", 2)
	practice_status.add_theme_constant_override("shadow_offset_x", 0)
	practice_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_track.transport.add_child(practice_status)
	score_track.transport.move_child(practice_status, 0)
	mode_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mode_layer)
	unlock_hint.text = "轻点右上方空白处显示「恢复界面」，或按 Esc 退出"
	unlock_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	unlock_hint.position = Vector2(180, 38)
	unlock_hint.size = Vector2(600, 36)
	unlock_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unlock_hint.add_theme_color_override("font_shadow_color", Color("#17354c"))
	unlock_hint.hide()
	mode_layer.add_child(unlock_hint)
	unlock_timer.one_shot = true
	unlock_timer.timeout.connect(_fade_prompt)
	add_child(unlock_timer)
	performance_lock.toggle_mode = true
	performance_lock.focus_mode = Control.FOCUS_NONE
	performance_lock.position = Vector2(818, 18)
	performance_lock.size = Vector2(122, 42)
	performance_lock.text = "纯净演奏"
	performance_lock.tooltip_text = "隐藏界面，轻点右上方空白处显示「恢复界面」，或按 Esc 退出"
	performance_lock.add_theme_stylebox_override("normal", Styles.box(Color("#123d5470"), 21, Color("#fffaf099")))
	performance_lock.add_theme_stylebox_override("hover", Styles.box(Color("#225464cc"), 21))
	performance_lock.add_theme_stylebox_override("pressed", Styles.box(Styles.PAPER, 21))
	performance_lock.add_theme_color_override("font_pressed_color", Styles.TEAL)
	performance_lock.add_theme_color_override("font_hover_pressed_color", Styles.TEAL)
	performance_lock.toggled.connect(_lock_performance)
	mode_layer.add_child(performance_lock)
	settings_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(settings_anchor)
	settings_toggle = _icon(settings_anchor, "setting", Vector2(25, 25), 50, _toggle_settings)
	add_child(drawer)
	Styles.apply(drawer)
	drawer.hide()
	var surface := ColorRect.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.shader = preload("res://shaders/glass.gdshader")
	surface.material = glass
	drawer.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pages.get_tab_bar().focus_mode = Control.FOCUS_NONE
	pages.position = Vector2(SETTINGS_INSET, 86)
	pages.size = Vector2(SETTINGS_WIDTH, SETTINGS_HEIGHT - 110)
	drawer.add_child(pages)
	general_scroll.name = "常规"
	pages.add_child(general_scroll)
	var content := _scroll_content(general_scroll)
	_build_layout_page()
	_build_keys_page()
	_build_instrument_page()
	fx_page.name = "效果器"
	pages.add_child(fx_page)
	fx_page.build(rack)
	rack.sends_changed.connect(func():
		_sync_sends(sends, rack.SEND, rack.echoing)
		_sync_sends(shimmer_sends, rack.SHIMMER, rack.shimmering))
	fx_page.edited.connect(func():
		if ready_to_save:
			save_timer.start())
	pages.tab_changed.connect(func(_index):
		_preview_layout(null)
		_listen(-1))
	content.add_theme_constant_override("separation", 20)

	back_button = _icon(drawer, "return", Vector2(49, 40), 50, _toggle_settings)
	settings_heading.text = "演奏设置"
	settings_heading.position = Vector2(87, 20)
	settings_heading.size = Vector2(125, 40)
	settings_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	drawer.add_child(settings_heading)
	bank_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bank_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bank_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bank_notice.add_theme_stylebox_override("normal", Styles.box(Color("#102f40fa"), 12, Styles.GOLD))
	bank_notice.position = Vector2(SETTINGS_INSET, 84)
	bank_notice.size = Vector2(SETTINGS_WIDTH, 52)
	bank_notice.hide()
	drawer.add_child(bank_notice)
	_build_language(content)
	_build_label_modes(content)
	_build_play_modes(content)
	_settings_divider(content)
	_build_general(content)
	_volume_row(content, "总音量", "volume", &"Master")
	_volume_row(content, "音效音量", "effects_volume", &"Effects")
	_volume_row(content, "音源音量", "instrument_volume", &"Instruments")
	_settings_divider(content)
	var preview := TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.custom_minimum_size = Vector2(90, 54)
	preview.texture = backdrop.current_texture()
	backdrop.picture_changed.connect(func(): preview.texture = backdrop.current_texture())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	content.add_child(actions)
	actions.add_child(preview)
	for caption in ["选择背景图片", "重置背景"]:
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size.y = 46
		button.pressed.connect(_choose_background if caption == "选择背景图片" else backdrop.reset)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		background_buttons.append(button)
		actions.add_child(button)
	for slider in content.find_children("*", "HSlider", true, false):
		slider.scrollable = false
		slider.focus_mode = Control.FOCUS_NONE
	for slider in drawer.find_children("*", "HSlider", true, false):
		slider.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	toolbar.add_child(count_label)
	count_label.position = Vector2(818, 226)
	_update_count()

func _lock_performance(locked: bool) -> void:
	metronome.set_locked(locked)
	restore_visible = false
	if locked and panel_open:
		_toggle_settings()
	unlock_timer.stop()
	if prompt_motion:
		prompt_motion.kill()
	if mode_motion:
		mode_motion.kill()
	unlock_hint.hide()
	if not locked:
		performance_lock.text = "纯净演奏"
	performance_lock.tooltip_text = "" if locked else "隐藏界面，轻点右上方空白处显示「恢复界面」，或按 Esc 退出"
	performance_lock.show()
	performance_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
	for control in toolbar.get_children():
		if control is BaseButton:
			control.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
	settings_toggle.mouse_filter = Control.MOUSE_FILTER_IGNORE if locked else Control.MOUSE_FILTER_STOP
	_update_count()
	mode_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var target := 0.0 if locked else 1.0
	mode_motion.tween_method(_set_interface_alpha, interface_alpha, target, 0.28)
	mode_motion.tween_property(performance_lock, "modulate:a", target, 0.2)
	if locked:
		mode_motion.chain().tween_callback(_show_mode_hint)


func _set_interface_alpha(value: float) -> void:
	interface_alpha = value
	for control in [toolbar, settings_anchor]:
		control.visible = value > 0.0
		control.modulate.a = value
	# Pad positions use the stationary layout origin, independent of the slide.
	toolbar.position = mode_layer.position - Vector2(0, 16 * (1.0 - value)) * toolbar.scale
	settings_anchor.position = Vector2(safe_margin, 0) + Vector2(24, 15 - 12 * (1.0 - value)) * panel_scale


func _show_mode_hint() -> void:
	performance_lock.hide()
	performance_lock.text = "恢复界面"
	unlock_hint.show()
	unlock_hint.modulate.a = 0.0
	prompt_motion = create_tween()
	prompt_motion.tween_property(unlock_hint, "modulate:a", 1.0, 0.18)
	unlock_timer.start(2.5)


func _fade_prompt() -> void:
	restore_visible = false
	var prompt: Control = unlock_hint if unlock_hint.visible else performance_lock
	prompt_motion = create_tween()
	prompt_motion.tween_property(prompt, "modulate:a", 0.0, 0.2)
	prompt_motion.tween_callback(prompt.hide)


func _show_restore() -> void:
	if prompt_motion:
		prompt_motion.kill()
	unlock_hint.hide()
	# Keep the button out of GUI dispatch so the revealing press cannot toggle it.
	restore_visible = true
	if interface_alpha > 0.0:
		mode_motion.kill()
		_set_interface_alpha(0.0)
		performance_lock.modulate.a = 0.0
	performance_lock.text = "恢复界面"
	performance_lock.show()
	prompt_motion = create_tween()
	prompt_motion.tween_property(performance_lock, "modulate:a", 1.0, 0.16)
	unlock_timer.start(3.0)


func _settings_divider(content: VBoxContainer) -> void:
	var rule := ColorRect.new()
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.color = Color("#fff5d945")
	rule.custom_minimum_size.y = 1
	content.add_child(rule)

func _build_language(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	language_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(language_caption)
	language_picker.add_item("简体中文")
	language_picker.add_item("English")
	language_picker.custom_minimum_size = Vector2(222, 42)
	language_picker.focus_mode = Control.FOCUS_NONE
	language_picker.item_selected.connect(func(index):
		var locale := "en" if index == 1 else "zh_CN"
		TranslationServer.set_locale(locale)
		prefs.config.set_value("player", "language", locale)
		_apply_language()
		_save())
	row.add_child(language_picker)
	content.add_child(row)

func _fit_title() -> void:
	var spec: Dictionary = Instruments.BANKS[bank]
	var caption := tr(spec.get("performance_title", spec.name))
	var english := TranslationServer.get_locale() == "en"
	var points := 30 if english else 42
	if english and spec.id == "arataki":
		caption = caption.replace(" and ", "\nand ")
		points = 24
	for line in caption.split("\n"):
		while points > 16 and FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > 342:
			points -= 1
	instrument_name.add_theme_font_size_override("font_size", points)
	instrument_name.text = caption
	_sync_shadow(instrument_name)
	instrument_name.size = Vector2(350, 54)
	header_controls[instrument_name] = 69.0 - instrument_name.size.y * 0.5

func _apply_language() -> void:
	metronome.refresh()
	if pedal.button_pressed:
		pedal.text = "●  " + tr("延音")
	var english := TranslationServer.get_locale() == "en"
	get_window().title = "GenshinInst"
	language_caption.text = "Language / 语言" if english else "语言 / Language"
	language_picker.select(1 if english else 0)
	drawer.theme.default_font_size = 15 if english else 17
	settings_heading.add_theme_font_size_override("font_size", 25 if english else 26)
	for label in slider_labels:
		label.add_theme_font_size_override("font_size", 14 if english else 17)
		label.custom_minimum_size.x = 150 if english else 108
	drawer.theme.set_font_size("font_size", "TabContainer", 14 if english else 17)
	drawer.theme.set_constant("h_separation", "TabContainer", 6)
	for state in ["tab_selected", "tab_unselected", "tab_hovered"]:
		var style := drawer.theme.get_stylebox(state, "TabContainer")
		style.content_margin_left = 12 if english else 15
		style.content_margin_right = style.content_margin_left
	for i in pages.get_tab_count():
		var title := tr(pages.get_tab_control(i).name)
		if english and i in [1,2]:
			title = "Layout" if i == 1 else "Bindings"
		pages.set_tab_title(i,title)
	fx_page.refresh()
	for i in label_buttons.size():
		var button := label_buttons[i]
		button.text = tr(["键位", "唱名", "简谱"][i]).replace(" ", "\n")
		button.add_theme_font_size_override("font_size", 14 if english else 17)
	for option in sliders:
		var spec: Array = prefs.options[option]
		sliders[option].tooltip_text = tr("双击恢复默认值 %d") % spec[3]
	for i in Instruments.BANKS.size():
		instrument_picker.set_item_text(i, tr(Instruments.BANKS[i].name))
	instrument_picker.add_theme_font_size_override("font_size", 16 if english else 18)
	for button in [practice_button, record_button, replay_stop, performance_lock, pedal]:
		button.add_theme_font_size_override("font_size", 14 if english else 17)
		button.position.x = 776 if english else 818
		button.size.x = 164 if english else 122
	practice_status.add_theme_font_size_override("font_size", 13 if english else 16)
	for button in background_buttons:
		button.add_theme_font_size_override("font_size", 14 if english else 17)
		button.text = tr("选择背景图片") if button == background_buttons[0] else tr("重置背景")
	backdrop.picker.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; " + tr("图片")])
	practice.update_filters()
	practice.picker.title = tr("导入乐谱")
	backdrop.picker.title = tr("选择背景")
	_fit_title()
	_listen(-1)
	_update_count()
	_layout()

func _build_label_modes(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	content.add_child(row)
	var title := Label.new()
	title.text = "按键显示"
	title.custom_minimum_size.x = 108
	row.add_child(title)
	var group := ButtonGroup.new()
	label_mode = prefs.number("label_mode", 0, LabelMode.NUMBERS, LabelMode.SOLFEGE) as LabelMode
	var names := ["键位", "唱名", "简谱"]
	for i in names.size():
		var option := Button.new()
		label_buttons.append(option)
		option.text = names[i]
		option.focus_mode = Control.FOCUS_NONE
		option.toggle_mode = true
		option.button_group = group
		option.button_pressed = i == label_mode
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.custom_minimum_size.y = 46
		option.add_theme_color_override("font_hover_pressed_color", Styles.PAPER)
		option.pressed.connect(func():
			label_mode = i as LabelMode
			prefs.config.set_value("player", "label_mode", i)
			_listen(-1)
			_layout()
			_save())
		row.add_child(option)


func _build_general(content: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	content.add_child(row)
	var caption := Label.new()
	slider_labels.append(caption)
	caption.text = "播放延迟"
	caption.custom_minimum_size.x = 108
	row.add_child(caption)
	var decrease := TextureButton.new()
	var increase := TextureButton.new()
	decrease.tooltip_text = "减少 10 ms"
	increase.tooltip_text = "增加 10 ms"
	for button in [decrease, increase]:
		# Keep a larger hit area than the visible +/- icons.
		button.custom_minimum_size = Vector2(36, 32)
		var glyph := TextureRect.new()
		glyph.texture = preload("res://art/miner.svg") if button == decrease else preload("res://art/Add.svg")
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(glyph)
		glyph.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		glyph.grow_horizontal = Control.GROW_DIRECTION_BOTH
		glyph.grow_vertical = Control.GROW_DIRECTION_BOTH
		glyph.custom_minimum_size = Vector2(26, 26)
		button.focus_mode = Control.FOCUS_NONE
	var delay_label := Label.new()
	delay_label.custom_minimum_size.x = 76
	delay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(decrease)
	row.add_child(delay_label)
	row.add_child(increase)
	var delay := HSlider.new()
	delay.max_value = 1000
	delay.custom_minimum_size.y = 38
	delay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(delay)
	row.move_child(delay, 1)

	var update_delay := func(value: int):
		delay_ms = clampi(value, 0, int(delay.max_value))
		delay.set_value_no_signal(delay_ms)
		practice.audio_delay = delay_ms / 1000.0
		delay_label.text = "%d ms" % delay_ms
		decrease.disabled = delay_ms == 0
		increase.disabled = delay_ms == int(delay.max_value)
		decrease.modulate.a = 0.4 if decrease.disabled else 1.0
		increase.modulate.a = 0.4 if increase.disabled else 1.0
		prefs.config.set_value("player", "delay_ms", delay_ms)
		if ready_to_save:
			save_timer.start()
	# Snap only user input to preserve previously saved values.
	delay.value_changed.connect(func(value): update_delay.call(snappedi(roundi(value), 10)))
	decrease.pressed.connect(func(): update_delay.call(delay_ms - 10))
	increase.pressed.connect(func(): update_delay.call(delay_ms + 10))
	update_delay.call(prefs.number("delay_ms", 0, 1000, 0))

	var info := Button.new()
	info.text = "关于"
	info.icon = preload("res://art/about_mark.svg")
	info.expand_icon = true
	info.add_theme_constant_override("icon_max_width", 20)
	info.add_theme_constant_override("h_separation", 1)
	info.add_theme_color_override("icon_normal_color",Styles.INK)
	info.add_theme_color_override("icon_hover_color",Styles.TEAL)
	var actions := HBoxContainer.new()
	actions.name = "HeaderActions"
	actions.position = Vector2(SETTINGS_INSET + SETTINGS_WIDTH - 260, 20)
	actions.size = Vector2(260,40)
	actions.add_theme_constant_override("separation", 8)
	drawer.add_child(actions)
	var guide := Button.new()
	guide.text = "教程"
	guide.custom_minimum_size = Vector2(77,40)
	guide.focus_mode = Control.FOCUS_NONE
	guide.pressed.connect(_show_tutorial)
	actions.add_child(guide)
	info.custom_minimum_size = Vector2(91,40)
	info.focus_mode = Control.FOCUS_NONE
	for state in ["normal","hover","pressed","focus"]:
		var frame := drawer.theme.get_stylebox(state,"Button").duplicate()
		frame.content_margin_left = 10
		frame.content_margin_right = 10
		info.add_theme_stylebox_override(state,frame)
	info.pressed.connect(_show_about)
	actions.add_child(info)
	var exit := Button.new()
	exit.text = "退出"
	exit.custom_minimum_size = Vector2(76,40)
	exit.focus_mode = Control.FOCUS_NONE
	exit.add_theme_color_override("font_color", Color("#945046"))
	actions.add_child(exit)
	if OS.get_name() == "iOS":
		exit.hide()
		actions.alignment = BoxContainer.ALIGNMENT_END
	add_child(confirmation)
	confirmation.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	confirmation.hide()
	confirmation.z_index = 12
	var blur := ShaderMaterial.new()
	blur.shader = preload("res://shaders/about_blur.gdshader")
	confirmation.material = blur
	confirmation.visibility_changed.connect(_sync_overlay_capture)
	var center := CenterContainer.new()
	confirmation.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := exit_card
	card.resized.connect(func(): card.pivot_offset = card.size / 2)
	center.add_child(card)
	Styles.modal_card(card)
	var column := VBoxContainer.new()
	card.add_child(column)
	column.add_theme_constant_override("separation", 12)
	column.add_child(Styles.modal_header("退出游戏", _animate_confirmation.bind(false)))
	var prompt := Label.new()
	prompt.custom_minimum_size = Vector2(350, 64)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_color", Styles.PAPER)
	prompt.text = "确定结束演奏并退出游戏？"
	column.add_child(prompt)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(buttons)
	var cancel := Button.new()
	var confirm := Button.new()
	for button in [cancel,confirm]:
		button.custom_minimum_size = Vector2(150,42)
		buttons.add_child(button)
		Styles.modal_action(button,button == confirm)
	cancel.text = "取消"
	confirm.text = "退出"
	cancel.pressed.connect(_animate_confirmation.bind(false))
	exit.pressed.connect(func():
		_animate_confirmation(true)
		cancel.grab_focus())
	confirm.pressed.connect(_quit_game)

	about.outside_pressed.connect(func():
		if panel_open:
			_toggle_settings())

func _show_instrument_selector() -> void:
	metronome.close()
	if composer.visible:
		composer.stop_preview()
	_release_inputs()
	_effect("open")
	instrument_selector.present(bank)


func finish_intro() -> void:
	set_process_input(true)
	if not prefs.config.get_value("player", "tutorial_seen", false):
		_show_tutorial()


func _guide_glow(pad: int) -> void:
	if pad in active_pads and tutorial == null:
		pulses[pad] = 0.85
		set_process(true)


func _show_tutorial(linked := false) -> void:
	metronome.close()
	practice.click.stop_free()
	if take.recording:
		take.finish()
		return
	if tutorial != null or quitting:
		return
	_release_inputs()
	_clear_pad_hover()
	if panel_open:
		_toggle_settings()
	tutorial = preload("res://src/ui/tutorial.gd").new()
	tutorial.linked_intro = linked
	tutorial.replay = prefs.config.get_value("player", "tutorial_seen", false)
	add_child(tutorial)


func _show_about() -> void:
	_release_inputs()
	about.present()

func _release_inputs() -> void:
	if composer.visible:
		composer.end_chord()
	if take.recording:
		for i in held.size():
			if held[i] > 0:
				take.log_event("up", i)
	pedal_held = false
	pedal.button_pressed = pedal_latched
	input_generation += 1
	pointers.clear()
	for pad in sustained_slots.keys():
		_release_sustain(pad)
	key_sources.clear()
	owners.clear()
	held.fill(0)
	if practice.strict_chords:
		practice.reset_chord()
	_update_count()
	set_process(true)

func _effect(file: String) -> void:
	if ready_to_save:
		var sound = ui_sounds.get(file)
		if sound == null:
			sound = load("res://samples/ui/%s.wav" % file)
			ui_sounds[file] = sound
		effects.stream = sound
		effects.play()

func _piano_active() -> bool:
	return piano_button.button_pressed and not Instruments.BANKS[bank].has("hits")

func _keyboard_notes(code: int, shifted: bool) -> Array[int]:
	var result: Array[int] = []
	if _piano_active() and prefs.direct_enabled and code != 0:
		var index := prefs.sharp_keys.find(code)
		if index >= 0 and prefs.direct_code(index) == code and index + 21 in active_pads:
			result.append(index + 21)
			return result
	for note in prefs.pads_for(code):
		if note in active_pads:
			result.append(_key_pad(note, shifted))
	return result

func _binding_label(pad: int, compact := false) -> String:
	if pad < 21:
		return prefs.key_label(prefs.keys[pad])
	var code := prefs.direct_code(pad - 21)
	if code:
		return prefs.key_label(code)
	return ("↑" if compact else "Shift+") + prefs.key_label(prefs.keys[Instruments.natural(pad)])

func _key_pad(note: int, shifted: bool) -> int:
	var sharp := Instruments.sharp_for(note)
	return sharp if shifted and sharp in active_pads else note

func _sync_playable_pads() -> void:
	active_pads = Instruments.playable(bank, piano_button.button_pressed)
	if _piano_active():
		_ensure_voices(Instruments.PAD_COUNT)
	pitch_maps.clear()
	practice.change_instrument(bank, active_pads)
	if composer.visible:
		composer.refresh()

func _mode_changed(enabled: bool, option: String) -> void:
	_release_inputs()
	prefs.config.set_value("player", option, enabled)
	if option == "piano":
		take.log_event("piano", enabled)
		if not enabled and practice.steps.any(func(step): return step.any(func(note): return note >= 21)):
			practice.stop()
		_sync_playable_pads()
		pulses.fill(0)
		key_feedback.fill(0)
		_update_count()
		_listen(-1)
		_layout()
	_save()

func _scroll_content(scroll: ScrollContainer) -> VBoxContainer:
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	scroll.gui_input.connect(_scroll_settings.bind(scroll))
	Styles.modal_scroll(scroll.get_v_scroll_bar(), true)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(margin)
	var content := VBoxContainer.new()
	margin.add_child(content)
	return content

func _scroll_settings(event: InputEvent, scroll: ScrollContainer) -> void:
	# Native touch scrolling handles mobile gestures and inertia.
	if event.device == InputEvent.DEVICE_ID_EMULATION or DisplayServer.is_touchscreen_available():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		scroll_start = event.position.y
		scroll_origin = scroll.scroll_vertical
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		scroll.scroll_vertical = scroll_origin + roundi(scroll_start - event.position.y)


func _build_play_modes(page: VBoxContainer) -> void:
	var modes := VBoxContainer.new()
	modes.add_theme_constant_override("separation", 10)
	page.add_child(modes)
	Styles.setting_switch(piano_button, "12 键模式（实验性）", "每个音区增加五个半音键")
	Styles.setting_switch(slide_button, "滑动演奏", "按住并滑过琴键，连续弹奏多个音")
	for button in [piano_button, slide_button]:
		var option := "piano" if button == piano_button else "slide"
		button.set_pressed_no_signal(prefs.config.get_value("player", option, button == slide_button))
		button.toggled.connect(_mode_changed.bind(option))
		modes.add_child(button)
	Styles.setting_switch(strict_toggle, "严格跟练", "和弦中的目标键需同时按住")
	practice.strict_chords = prefs.config.get_value("player", "strict_chords", false) == true
	strict_toggle.set_pressed_no_signal(practice.strict_chords)
	strict_toggle.toggled.connect(func(enabled):
		_release_inputs()
		practice.strict_chords = enabled
		practice.reset_chord()
		prefs.config.set_value("player", "strict_chords", enabled)
		_save())
	modes.add_child(strict_toggle)


func _build_layout_page() -> void:
	var page := VBoxContainer.new()
	page.name = "界面布局"
	page.add_theme_constant_override("separation", 5)
	pages.add_child(page)
	for option in prefs.options:
		var spec: Array = prefs.options[option]
		var label := Label.new()
		var slider := HSlider.new()
		slider.min_value = spec[1]
		slider.max_value = spec[2]
		slider.value = prefs.values[option]
		slider.custom_minimum_size.y = 30
		label.text = spec[0]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var reading := Label.new()
		var suffix := "%" if option == "safe_margin" else ""
		reading.text = str(int(slider.value)) + suffix
		reading.add_theme_color_override("font_color", Styles.HINT)
		var row := HBoxContainer.new()
		row.add_child(label)
		row.add_child(reading)
		slider.value_changed.connect(func(value):
			prefs.values[option] = int(value)
			reading.text = str(int(value)) + suffix
			_layout())
		slider.value_changed.connect(func(_value): save_timer.start())
		slider.tooltip_text = tr("双击恢复默认值 %d") % spec[3]
		# HSlider emits drag_started on the first click, even without movement.
		slider.gui_input.connect(_layout_gesture.bind(slider))
		slider.drag_ended.connect(func(_changed): _preview_layout(null))
		sliders[option] = slider
		page.add_child(row)
		if option == "safe_margin":
			var holder := Control.new()
			holder.custom_minimum_size.y = slider.custom_minimum_size.y
			page.add_child(holder)
			holder.add_child(slider)
			slider.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			slider.drag_ended.connect(func(_changed):
				drawer_margin = safe_margin
				slider.position.x = 0)
		else:
			page.add_child(slider)
	var reset := Button.new()
	reset.custom_minimum_size.y = 44
	reset.text = "恢复默认布局"
	reset.pressed.connect(func():
		for option in sliders:
			if option != "safe_margin":
				sliders[option].value = prefs.options[option][3]
		_save())
	page.add_child(reset)

func _release_bank() -> void:
	# Leave the existing playback cursors intact. Only replace occupied slots.
	for slot in voices.size():
		for pool in [voices, sends, shimmer_sends]:
			if pool.is_empty():
				continue
			var old: AudioStreamPlayer = pool[slot]
			if not old.playing:
				continue
			var fresh := AudioStreamPlayer.new()
			fresh.bus = old.bus
			add_child(fresh)
			pool[slot] = fresh
			var release := clampf(float(old.stream.get_meta("release_seconds",0.35)), 0.05, 2.5)
			var fade := create_tween()
			releases[old] = fade
			fade.tween_property(old, "volume_db", old.volume_db - 100.0, release)
			fade.tween_callback(_end_release.bind(old))
	_stop_voices(false)

func _end_release(player: AudioStreamPlayer) -> void:
	releases.erase(player)
	player.stop()
	player.queue_free()

func _stop_voices(include_releases := true) -> void:
	if include_releases:
		for player in releases.keys():
			releases[player].kill()
			_end_release(player)
	for fade in fades.values():
		fade.kill()
	fades.clear()
	for voice in voices:
		voice.stop()
	for pool in [sends, shimmer_sends]:
		for send in pool:
			send.stop()
			send.stream = null
	sustained_slots.clear()
	pedal_slots.clear()


# Allocate extra polyphony only on the first use of chromatic pads.
func _ensure_voices(count: int) -> void:
	if voices.size() >= count * 2:
		return
	for slot in range(voices.size(), count * 2):
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Instruments"
		add_child(voice)
		voices.append(voice)
	for pool in [sends, shimmer_sends]:
		if not pool.is_empty():
			_ensure_sends(pool, pool[0].bus)


func _ensure_sends(pool: Array[AudioStreamPlayer], target: StringName) -> void:
	for slot in range(pool.size(), voices.size()):
		var send := AudioStreamPlayer.new()
		send.bus = target
		add_child(send)
		pool.append(send)


func _sync_sends(pool: Array[AudioStreamPlayer], target: StringName, active: bool) -> void:
	if not active:
		for send in pool:
			send.stop()
			send.stream = null
		for old in releases.keys():
			if old.bus == target:
				releases[old].kill()
				_end_release(old)
		return
	_ensure_sends(pool, target)
	for slot in voices.size():
		if voices[slot].playing and not pool[slot].playing:
			_play_send(pool[slot], voices[slot], voices[slot].get_playback_position())


func _play_send(send: AudioStreamPlayer, voice: AudioStreamPlayer, position := 0.0) -> void:
	send.stream = voice.stream
	send.pitch_scale = voice.pitch_scale
	send.volume_db = voice.volume_db
	send.play(position)


func _build_instrument_page() -> void:
	var page := VBoxContainer.new()
	page.name = "音源"
	page.add_theme_constant_override("separation", 14)
	pages.add_child(page)
	instrument_picker.focus_mode = Control.FOCUS_NONE
	instrument_picker.custom_minimum_size.y = 44
	for spec in Instruments.BANKS:
		instrument_picker.add_item(spec.name)
	instrument_picker.item_selected.connect(_choose_bank)
	page.add_child(instrument_picker)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	instrument_description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	instrument_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instrument_description.add_theme_constant_override("line_spacing", 6)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 18)
	scroll.add_child(details)
	details.add_child(instrument_description)


func _register_label(grid: GridContainer, row: int) -> void:
	var label := Label.new()
	label.text = ["高音", "中音", "低音"][row]
	label.custom_minimum_size.x = 38
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", Styles.MUTED)
	grid.add_child(label)

func _note_button(grid: Container, index: int) -> Button:
	var button := Button.new()
	Styles.binding_face(button)
	button.pressed.connect(_listen.bind(index))
	grid.add_child(button)
	return button

func _show_binding(button: Button, note: String, caption: String) -> void:
	var label := button.get_node("Note") as Label
	label.text = note
	label.modulate.a = 0.45 if button.disabled else 1.0
	button.text = caption
	button.tooltip_text = tr(note) + "  →  " + caption
	var pixels := 18
	while pixels > 10 and FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > 40:
		pixels -= 1
	button.add_theme_font_size_override("font_size", pixels)

func _binding_heading(page: VBoxContainer, caption: String) -> void:
	var heading := Label.new()
	heading.text = caption
	heading.add_theme_color_override("font_color", Styles.HINT)
	heading.add_theme_font_size_override("font_size", 16)
	page.add_child(heading)

func _build_keys_page() -> void:
	var panel := VBoxContainer.new()
	panel.name = "键盘映射"
	pages.add_child(panel)
	var shortcuts := HBoxContainer.new()
	panel.add_child(shortcuts)
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	shortcuts.add_child(hint)
	var presets := Button.new()
	presets.text = "键位预设"
	presets.custom_minimum_size = Vector2(100,42)
	presets.focus_mode = FOCUS_NONE
	presets.pressed.connect(func():
		_release_inputs()
		_listen(-1)
		collection.present(true))
	shortcuts.add_child(presets)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var page := _scroll_content(scroll)
	page.add_theme_constant_override("separation", 12)
	_binding_heading(page, "演奏键 · 上方音符，下方键位")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.y = 32
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 6)
	page.add_child(grid)
	for pad in 21:
		if pad % 7 == 0:
			_register_label(grid, pad / 7)
		key_buttons.append(_note_button(grid, pad))
	Styles.setting_switch(direct_toggle, "独立半音键", "单键弹奏半音，也可按住 Shift 切换")
	direct_toggle.set_pressed_no_signal(prefs.direct_enabled)
	direct_toggle.toggled.connect(func(enabled):
		_release_inputs()
		prefs.direct_enabled = enabled
		_listen(-1)
		_save())
	page.add_child(direct_toggle)
	sharp_grid.columns = 6
	sharp_grid.add_theme_constant_override("h_separation", 7)
	sharp_grid.add_theme_constant_override("v_separation", 6)
	page.add_child(sharp_grid)
	for row in 3:
		_register_label(sharp_grid, row)
		for col in 5:
			sharp_buttons.append(_note_button(sharp_grid, EXTRA_BINDING + sharp_buttons.size()))
	reset_sharps.custom_minimum_size.y = 42
	reset_sharps.text = "恢复默认半音键"
	reset_sharps.pressed.connect(func():
		_release_inputs()
		prefs.sharp_keys = prefs.letter_codes(prefs.SHARP_DEFAULTS)
		_listen(-1)
		_save())
	page.add_child(reset_sharps)
	_settings_divider(page)
	_binding_heading(page, "切换乐器")
	var switches := HBoxContainer.new()
	switches.add_theme_constant_override("separation", 10)
	page.add_child(switches)
	for i in 2:
		bank_buttons.append(_note_button(switches, BANK_BINDING + i))
	_binding_heading(page, "移调与延音")
	var pitch_grid := GridContainer.new()
	pitch_grid.columns = PITCH_LABELS.size()
	pitch_grid.add_theme_constant_override("h_separation", 6)
	page.add_child(pitch_grid)
	for i in PITCH_LABELS.size():
		key_buttons.append(_note_button(pitch_grid, 21 + i))
	var reset := Button.new()
	reset.custom_minimum_size.y = 44
	reset.text = "恢复默认键位"
	reset.pressed.connect(func():
		_release_inputs()
		prefs.bank_keys = PackedInt32Array([KEY_LEFT, KEY_RIGHT])
		prefs.keys = prefs.letter_codes(prefs.DEFAULT_KEYS + prefs.PITCH_DEFAULTS)
		_listen(-1)
		_save())
	page.add_child(reset)
	_listen(-1)

func _degree_label(degree: int, altered: bool, flat: bool, names := false) -> String:
	var title: String = SOLFEGE[degree]
	if names:
		title = ["C", "D", "E", "F", "G", "A", "B"][degree]
	elif label_mode == LabelMode.NUMBERS:
		title = str(degree + 1)
	return title + (("♭" if flat else "♯") if altered else "")

func _mapping_note(pad: int) -> String:
	var spec: Dictionary = Instruments.BANKS[bank]
	if spec.has("hits"):
		var index := active_pads.find(pad)
		return Instruments.hit_label(bank, index) if index >= 0 else "—"
	var shift := _manual_pitch()
	if pad < 7 and spec.get("layout", "") == "chords":
		return piano.chord_name(pad, shift)
	var chromatic := _piano_active()
	var midi := Instruments.target_midi(spec, pad) if chromatic else Instruments.midi(spec, Instruments.natural(pad), 0)
	var pitch := posmod(midi + shift, 12)
	var altered := pitch in piano.DARK
	var flat := altered and (shift < 0 or (shift == 0 and not chromatic))
	return _degree_label(piano.DEGREES[pitch] + int(flat), altered, flat, label_mode == LabelMode.KEYS)

func _listen(pad: int) -> void:
	if pad == waiting_key:
		pad = -1
	pedal.queue_redraw()
	toolbar.queue_redraw()
	queue_redraw()
	if not practice.steps.is_empty():
		_update_practice()
	waiting_key = pad
	_refresh_bindings(pad)

func _refresh_bindings(pad: int) -> void:
	hint.text = "同键可合奏，按住延音键踩下踏板。" if pad < 0 else "请按新键，再点一次或按 Esc 取消。"
	if pad < 0 and _piano_active():
		hint.text = "按住 Shift 加原键，弹右侧半音。"
	direct_toggle.visible = _piano_active()
	sharp_grid.visible = direct_toggle.visible and prefs.direct_enabled
	reset_sharps.visible = sharp_grid.visible
	for i in sharp_buttons.size():
		var button := sharp_buttons[i]
		var code := prefs.direct_code(i)
		var caption := prefs.key_label(code) if code else "—"
		if not code and sharp_grid.visible and pad < 0:
			hint.text = "— 表示未绑定或已占用，仍可使用 Shift。"
		button.disabled = not active_pads.is_empty() and i + 21 not in active_pads
		button.modulate = Color("#8be3d2") if pad == EXTRA_BINDING + i else Color.WHITE
		_show_binding(button, _mapping_note(21 + i), "…" if pad == EXTRA_BINDING + i else caption)
	for i in bank_buttons.size():
		var code := prefs.bank_code(i)
		var caption := prefs.key_label(code) if code else "—"
		bank_buttons[i].modulate = Color("#8be3d2") if pad == BANK_BINDING + i else Color.WHITE
		_show_binding(bank_buttons[i], ["上一件", "下一件"][i], "…" if pad == BANK_BINDING + i else caption)
		if not code and pad < 0:
			hint.text = "— 表示快捷键冲突，请重新分配。"
	for i in key_buttons.size():
		key_buttons[i].disabled = i < 21 and not active_pads.is_empty() and i not in active_pads
		key_buttons[i].modulate = Color("#8be3d2") if i == pad else Color.WHITE
		var label := prefs.key_label(prefs.keys[i])
		var caption := "…" if i == pad else label
		if i < 21:
			_show_binding(key_buttons[i], _mapping_note(i), caption)
			continue
		var index := i - 21
		var title: String = PITCH_LABELS[index]
		if TranslationServer.get_locale() == "en":
			title = ["−12", "−1", "Reset", "+1", "+12", "Sustain"][index]
		_show_binding(key_buttons[i], title, caption)
		key_buttons[i].tooltip_text = tr(PITCH_LABELS[index]) + "  →  " + caption

func _key_conflict(code: int) -> void:
	var owners_text := PackedStringArray()
	for i in prefs.keys.size():
		if prefs.keys[i] != code:
			continue
		if i >= 21:
			owners_text.append(tr(PITCH_LABELS[i - 21]))
		else:
			owners_text.append(_note_owner(i))
	for i in prefs.sharp_keys.size():
		if prefs.sharp_keys[i] == code:
			owners_text.append(_note_owner(21 + i))
	for i in 2:
		if prefs.bank_keys[i] == code:
			owners_text.append(tr(["上一件", "下一件"][i]))
	if owners_text.is_empty():
		hint.text = "此键已占用或为修饰键，请换一个键。"
	else:
		hint.text = tr("%s 已绑定至 %s，请换一个键。") % [prefs.key_label(code), " · ".join(owners_text)]

func _note_owner(note: int) -> String:
	var row := int(Instruments.natural(note) / 7)
	var name_text := _mapping_note(note)
	if name_text == "—":
		name_text = prefs.DEFAULT_KEYS[Instruments.natural(note)] + ("♯" if note >= 21 else "")
	return tr(["高音", "中音", "低音"][row]) + " " + name_text

func _rebind(code: int) -> void:
	if code == KEY_ESCAPE:
		_listen(-1)
		return
	if not prefs.valid_key(code):
		hint.text = "暂不支持此键，请换一个键或按 Esc 取消。"
		return
	if waiting_key >= BANK_BINDING:
		if not prefs.bind_bank(waiting_key - BANK_BINDING, code):
			_key_conflict(code)
			return
	elif code in prefs.bank_keys and code not in prefs.keys and code not in prefs.sharp_keys:
		_key_conflict(code)
		return
	elif waiting_key >= EXTRA_BINDING:
		if not prefs.bind_sharp(waiting_key - EXTRA_BINDING, code):
			_key_conflict(code)
			sharp_buttons[waiting_key - EXTRA_BINDING].text = "×"
			return
	elif not prefs.bind_key(waiting_key, code):
		_key_conflict(code)
		return
	_release_inputs()
	_listen(-1)
	_save()

func _save_timer_setup() -> void:
	save_timer.one_shot = true
	save_timer.wait_time = 0.3
	save_timer.timeout.connect(_save)
	add_child(save_timer)

func _save() -> void:
	if take.replaying:
		return
	save_timer.stop()
	if ready_to_save and prefs.save(Instruments.BANKS[bank].id, transpose, volume) != OK:
		backdrop.show_error("设置保存失败，请检查存储空间。")

func _layout_gesture(event: InputEvent, slider: HSlider) -> void:
	if slider == sliders.get("safe_margin"):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		layout_press_x = event.position.x
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if not layout_drag and absf(event.position.x - layout_press_x) >= 6.0:
			_preview_layout(slider)

func _preview_layout(active: HSlider) -> void:
	if layout_drag == active:
		return
	layout_drag = active
	# Keep the container geometry and the slider's pointer capture intact.
	var alpha := 0.0 if active else 1.0
	for child in drawer.get_children():
		if child != pages:
			child.modulate.a = alpha
	pages.get_tab_bar().modulate.a = alpha
	for child in sliders.diameter.get_parent().get_children():
		child.modulate.a = 1.0 if child == active else alpha

func _reset_slider(event: InputEvent) -> bool:
	if not panel_open:
		return false
	var double_click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click
	var double_tap: bool = event is InputEventScreenTouch and event.pressed and event.double_tap
	if not double_click and not double_tap:
		return false
	if fx_page.double_click(event.position):
		return true
	for option in sliders:
		var slider: HSlider = sliders[option]
		if slider.is_visible_in_tree() and slider.get_global_rect().has_point(event.position):
			_preview_layout(null)
			slider.value = prefs.options[option][3]
			if option == "safe_margin":
				drawer_margin = safe_margin
				slider.position.x = 0
			return true
	return false

func _position_drawer(progress: float) -> void:
	panel_progress = progress
	var width := drawer.size.x * panel_scale
	drawer.position.x = width * (progress - 1.0) + safe_margin * progress
	if sliders.has("safe_margin"):
		sliders.safe_margin.position.x = (drawer_margin - safe_margin) * progress / panel_scale
	var bounds := drawer.get_global_rect()
	for control in toolbar.get_children():
		if control is TextureButton:
			control.disabled = progress > 0.5 and bounds.intersects(control.get_global_rect())
	drawer.modulate.a = progress
	metronome.modulate.a = 1.0 - progress
	settings_toggle.modulate.a = 1.0 - progress
	settings_toggle.disabled = progress > 0.5
	back_button.disabled = progress <= 0.5
	_refresh_pad_hover()

func _toggle_settings() -> void:
	metronome.close()
	if waiting_key >= 0:
		_listen(-1)
	_preview_layout(null)
	bank_notice.hide()
	panel_open = not panel_open
	if panel_open:
		drawer_margin = safe_margin
		_refresh_bindings(waiting_key)
	_effect("open" if panel_open else "close")
	if not panel_open:
		_save()
	if slide:
		slide.kill()
	if panel_open and drawer_dirty:
		# The window may have been resized while the hidden drawer was not laid out.
		_layout()
	drawer.show()
	# Avoid the idle sleep between animation frames. A reversed slide owns the restore.
	OS.low_processor_usage_mode = false
	slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slide.tween_method(_position_drawer, panel_progress, 1.0 if panel_open else 0.0, 0.24 if panel_open else 0.19)
	if not panel_open:
		slide.tween_callback(drawer.hide)
	slide.tween_callback(func(): OS.low_processor_usage_mode = true)

func _choose_background() -> void:
	_release_inputs()
	backdrop.choose()

func _volume_row(content: VBoxContainer, caption: String, key: String, bus: StringName) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	content.add_child(row)
	var label := Label.new()
	slider_labels.append(label)
	label.text = caption
	label.custom_minimum_size.x = 86
	row.add_child(label)
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 38
	slider.value = prefs.number(key, 0, 100, 100)
	row.add_child(slider)
	var percentage := Label.new()
	percentage.custom_minimum_size.x = 56
	percentage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(percentage)
	var index := AudioServer.get_bus_index(bus)
	var apply := func(value: float):
		percentage.text = "%d%%" % value
		AudioServer.set_bus_mute(index, value == 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value / 100.0, 0.001)))
		if bus == &"Master":
			volume = int(value)
		else:
			prefs.config.set_value("player", key, int(value))
	apply.call(slider.value)
	slider.value_changed.connect(apply)
	slider.value_changed.connect(func(_value): save_timer.start())


func _stop_preview() -> void:
	if preview_fade:
		preview_fade.kill()
	for hit in preview_hits:
		hit.stop()
		hit.stream = null


func _preview_bank(index: int) -> void:
	_stop_preview()
	var spec: Dictionary = Instruments.BANKS[index]
	var phrase: Array = Instruments.PREVIEWS[spec.id]
	var pads := Instruments.active_pads(index)
	preview_fade = create_tween()
	for i in phrase.size():
		var sample: int = phrase[i]
		var pad: int = pads[sample]
		var hit := preview_hits[i]
		hit.stream = samples[pad] if index == bank else load(Instruments.sample_path(index, sample))
		hit.volume_db = LEVEL + spec.get("gain_db", 0.0)
		if i == 0:
			_preview_hit(hit, pad)
		else:
			preview_fade.tween_interval(0.12)
			preview_fade.tween_callback(_preview_hit.bind(hit, pad))
	preview_fade.tween_interval(0.36 if phrase.size() == 1 else 0.15)
	preview_fade.chain()
	for i in phrase.size():
		var hit := preview_hits[i]
		if i > 0:
			preview_fade.parallel()
		preview_fade.tween_property(hit, "volume_db", -60.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	preview_fade.chain().tween_callback(_finish_preview)


func _preview_hit(hit: AudioStreamPlayer, pad: int) -> void:
	hit.play()
	_guide_glow(pad)


func _finish_preview() -> void:
	for hit in preview_hits:
		hit.stop()


func _switch_live(direction: int) -> void:
	# Live controls never audition, including during a pending menu load.
	_select_bank((loading_index if loading_index >= 0 else bank) + direction)


func _choose_bank(index: int) -> void:
	_select_bank(index, false, true)


func _select_bank(index: int, sync := false, audition := false) -> void:
	if composer.visible:
		composer.stop_preview()
	_stop_preview()
	# The latest action wins even when the same bank is still loading.
	preview_requested = audition
	index = posmod(index, Instruments.BANKS.size())
	if index == bank and not samples.is_empty():
		# Re-selecting the current bank also cancels a pending switch.
		loading_index = -1
		if preview_requested:
			_preview_bank(index)
		return
	if sync:
		loading_index = -1
		_apply_bank(index, Instruments.load_bank(index))
		return
	loading_index = index
	if not pending_banks.has(index):
		_load_bank_async(index)

func _load_bank_async(index: int) -> void:
	var paths := Instruments.bank_paths(index)
	var pending := PackedStringArray()
	pending_banks[index] = pending
	for path in paths:
		# Some drum pads share a sample.
		if not pending.has(path) and ResourceLoader.load_threaded_request(path) == OK:
			pending.append(path)
	# Losing the selection cancels application, not collection. A quick
	# A -> B -> A reuses the same in-flight requests for A.
	var streams := {}
	while not pending.is_empty():
		var path := pending[pending.size() - 1]
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			if not is_inside_tree():
				return
			continue
		streams[path] = ResourceLoader.load_threaded_get(path) as AudioStream
		pending.remove_at(pending.size() - 1)
	pending_banks.erase(index)
	if loading_index != index:
		return
	loading_index = -1
	var pads := Instruments.active_pads(index)
	var loaded: Array[AudioStream] = []
	loaded.resize(21)
	for i in pads.size():
		var stream: AudioStream = streams.get(paths[i])
		if stream == null:
			instrument_picker.select(bank)
			push_error("缺少星宇音源 " + Instruments.BANKS[index].id)
			backdrop.show_error("乐器音源加载失败，请检查文件。")
			return
		loaded[pads[i]] = stream
	_apply_bank(index, loaded)
	if preview_requested:
		_preview_bank(index)

func _apply_bank(index: int, loaded: Array[AudioStream]) -> void:
	if loaded.is_empty():
		instrument_picker.select(bank)
		push_error("缺少星宇音源 " + Instruments.BANKS[index].id)
		return
	_release_inputs()
	# Pending score events use the new bank at their original deadlines.
	for flash in pitch_flashes.values():
		flash.kill()
	pitch_flashes.clear()
	for button in pitch_buttons.values():
		_pitch_ring(1.0, button)
	_release_bank()
	pulses.fill(0)
	key_feedback.fill(0)
	pad_scales.fill(1.0)
	samples = loaded
	bank = index
	take.log_event("bank", Instruments.BANKS[bank].id)
	var spec: Dictionary = Instruments.BANKS[bank]
	rack.select_bank(spec.id)
	fx_page.refresh()
	_sync_playable_pads()
	title_icon.texture = instrument_selector.icons[bank]
	_fit_title()
	if panel_open and pages.current_tab != 3:
		if notice_motion:
			notice_motion.kill()
		bank_notice.text = tr(spec.name)
		bank_notice.modulate.a = 1
		bank_notice.show()
		notice_motion = create_tween()
		notice_motion.tween_interval(0.7)
		notice_motion.tween_property(bank_notice, "modulate:a", 0.0, 0.18)
		notice_motion.tween_callback(bank_notice.hide)
	name_glow.set_shader_parameter("accent", spec.color)
	instrument_picker.select(bank)
	instrument_description.text = spec.description
	_listen(-1)
	_update_count()
	_layout()
	_save()
	for slot in voices.size():
		voices[slot].stream = samples[slot >> 1] if slot < samples.size() * 2 else null

func _manual_pitch() -> int:
	if composer.visible:
		return composer.pitch()
	if practice.automatic:
		return _score_pitch(practice.current_section())
	return practice.played_pitch if practice.guiding() else transpose

func _set_pitch(value: int, button_step := 0) -> void:
	if composer.visible:
		composer.shift_button(button_step)
		return
	var old := _manual_pitch()
	value = clampi(value, -24, 24)
	if ready_to_save:
		_flash_pitch(old, value, button_step)
	if practice.automatic:
		var section := practice.current_section()
		live_pitch = value - (0 if section.get("concert", false) else transpose) - int(section.get("transpose", 0))
		score_track.set_live_pitch(live_pitch)
		_refresh_pitch_label()
		return
	if practice.guiding():
		practice.played_pitch = clampi(value, -24, 24)
		if practice.strict_chords and value != old:
			practice.reset_chord()
		_update_practice()
		return
	transpose = clampi(value, -24, 24)
	if old != transpose:
		take.log_event("pitch", transpose)
	if ready_to_save and not take.replaying:
		save_timer.start()
	_refresh_pitch_label()
	queue_redraw()

func _score_pitch(section: Dictionary) -> int:
	return Pitch.shift(section, transpose, live_pitch)


func _refresh_pitch_label() -> void:
	var caption := _pitch_name(_manual_pitch())
	queue_redraw()
	if pitch_label.text == caption:
		return
	pitch_label.text = caption
	if panel_open and pages.current_tab == 2:
		_refresh_bindings(waiting_key)
	_sync_shadow(pitch_label)

func _pitch_name(value: int) -> String:
	return Pitch.name_for(value)

func _layout() -> void:
	safe_margin = size.x * prefs.values.safe_margin / 100.0
	var factor := minf((size.x - safe_margin * 2) / 960.0, size.y / 540.0)
	panel_scale = minf(size.y / SETTINGS_HEIGHT, size.x * 0.44 / (SETTINGS_WIDTH + SETTINGS_INSET))
	settings_anchor.scale = Vector2.ONE * panel_scale
	# Fit beside the gear even with the largest landscape safety inset.
	metronome.fit(246.0 * factor / panel_scale)
	drawer.scale = Vector2.ONE * panel_scale
	if not drawer_sized or drawer.visible or panel_open:
		drawer.size = Vector2(SETTINGS_WIDTH + SETTINGS_INSET + 68, size.y / panel_scale)
		drawer_sized = true
		drawer_dirty = false
		_position_drawer(panel_progress)
	else:
		drawer_dirty = true
	toolbar.scale = Vector2.ONE * factor
	pedal.queue_redraw()
	mode_layer.scale = toolbar.scale
	mode_layer.position = (size - toolbar.size * factor) / 2
	replay_stop.scale = toolbar.scale
	replay_stop.position = mode_layer.position + record_button.position * factor
	var layout := prefs.values
	var r := float(layout.diameter) / 2
	var dx := maxf(layout.horizontal, 2*r + 2)
	var badge_space := r * 0.42 if label_mode == LabelMode.KEYS else 0.0
	var dy := maxf(layout.vertical, 2*r + badge_space + 2)
	var instrument_layout: String = Instruments.BANKS[bank].get("layout", "")
	if instrument_layout in ["juju", "arataki"]:
		dx = minf(dx * (1.24 if instrument_layout == "juju" else 1.33), (474 - r) / 3)
	var half_width := (size.x * 0.5 - safe_margin) / factor
	dx = minf(dx, (half_width - r - 6) / 3)
	var bottom := 270 + size.y * 0.5 / factor - 6
	# Reserve the strip only while composing. Never rewrite the user's layout.
	var pad_top := 304.0 if composer.visible else 200.0
	if composer.visible:
		r = minf(r, (bottom - pad_top - 3.0 * badge_space - 4.0) / 6.0)
		dy = maxf(layout.vertical, 2*r + badge_space + 2)
	dy = minf(dy, (bottom - pad_top - 2*r - badge_space) / 2)
	var margin := 3*dx + r + 6 + 480 - half_width
	var middle := Vector2(clampf(480 + layout.x, margin, 960 - margin),
		clampf(405 + layout.y, pad_top + dy + r, bottom - dy - r - badge_space))
	radius = r * factor
	if _piano_active():
		piano.layout(self, factor, half_width, bottom, 304.0 if composer.visible else 204.0)
	else:
		for pad in active_pads:
			var column: int = pad % 7
			var row := floori(pad / 7.0)
			var offset := Vector2((column - 3) * dx, (row - 1) * dy)
			match instrument_layout:
				"vocal":
					offset.y += dy
				"juju":
					offset.x = [-3.0, -2.0, 2.0, 3.0][active_pads.find(pad) % 4] * dx
				"arataki":
					offset.x = [-3.0, -1.72, 1.72, 3.0][active_pads.find(pad)] * dx
					offset.y = dy * (0.32 if column in [0, 6] else 0.68)
			centers[pad] = mode_layer.position + (middle + offset) * factor
	_position_track()
	_set_interface_alpha(interface_alpha)
	_refresh_pad_hover()
	queue_redraw()

func _draw_staff(layout: String) -> void:
	if layout == "arataki":
		return
	var factor := toolbar.scale.x
	var first_row := 1 if layout in ["horn", "juju"] else 0
	var end_row := 2 if layout == "vocal" else 3
	for row in range(first_row, end_row):
		var first := centers[row * 7]
		var last := centers[row * 7 + 6]
		var height := minf(radius * 1.32, (centers[7 * (first_row + 1)].y - centers[7 * first_row].y) * 0.59)
		if layout != "juju":
			var bounds := Rect2(first - Vector2(radius, height / 2), Vector2(last.x - first.x + 2 * radius, height))
			draw_texture_rect(STAFF, bounds, false, Color(1, 0.98, 0.9, 0.23))
		var symbol := row
		if layout == "chords":
			symbol = [3, 0, 1][row]
		elif layout == "horn":
			symbol = row - 1
		elif layout == "juju":
			symbol = 4
		var space := first.x - radius
		var width := minf(radius * 1.25, space - 8 * factor)
		if width < 14 * factor:
			continue
		var inset := 78.0 if layout == "juju" else 45.0
		var point := first - Vector2(radius + minf(inset * factor, space * 0.5), 0)
		var box := Vector2(width, width * 1.5)
		var region := Rect2(symbol * 96 + 2, 0, 92, 144)
		var target := Rect2(point - box / 2, box)
		draw_texture_rect_region(CLEFS, Rect2(target.position + Vector2(0, factor), box), region, Color("#17385550"))
		draw_texture_rect_region(CLEFS, target, region, Color(1, 1, 1, 0.83))
		if layout == "juju":
			draw_string(FONT, point + Vector2(width * 0.14, width * 0.44), "I" if row == 1 else "II", HORIZONTAL_ALIGNMENT_LEFT, -1, _font_px(width * 0.42))


func _record_action() -> void:
	if take.recording:
		take.finish()
		return
	if panel_open:
		_toggle_settings()
	_release_inputs()
	collection.present(false)

func start_take() -> void:
	if not practice.steps.is_empty() or take.recording or take.replaying:
		return
	if not take.pending_title.is_empty():
		_record_action()
		return
	_stop_preview()
	take.begin()
	practice_button.disabled = true
	record_button.add_theme_stylebox_override("normal", Styles.box(Styles.RECORDING,21,Color("#ffe4cb")))
	record_button.add_theme_font_size_override("font_size",14)
	_take_clock(0)

func play_take(rows: Array) -> bool:
	if not take.replay(rows):
		return false
	practice.click.stop_free()
	metronome.close()
	replay_stop.add_theme_font_size_override("font_size",14)
	replay_cover.show()
	record_button.hide()
	_layout()
	_take_clock(0)
	return true

func _take_clock(seconds: int) -> void:
	var clock := "%02d:%02d" % [seconds / 60, seconds % 60]
	if take.recording:
		record_button.text = tr("停止录制") + " " + clock
	elif take.replaying:
		replay_stop.text = tr("停止回放") + " " + clock

func _take_finished(title: String, success: bool) -> void:
	var playing := replay_cover.visible
	replay_cover.hide()
	record_button.visible = practice.steps.is_empty()
	practice_button.disabled = false
	record_button.add_theme_stylebox_override("normal",practice_button.get_theme_stylebox("normal"))
	record_button.add_theme_font_size_override("font_size",14 if TranslationServer.get_locale() == "en" else 17)
	record_button.text = "演奏录制" if take.pending_title.is_empty() else "录制待保存"
	if playing or quitting:
		return
	_release_inputs()
	if not take.pending_title.is_empty():
		collection.present(false)
	else:
		collection.present(false, title, "录制已保存" if success else "未录到按键")

func discard_take() -> void:
	take.discard_pending()
	record_button.text = "演奏录制"
	collection.present(false)

func _toggle_practice() -> void:
	_release_inputs()
	if practice.steps.is_empty():
		_effect("open")
		practice.present(active_pads, bank, transpose)
	else:
		practice.stop()
		_stop_voices()
		rack.apply(true)


func _flash_pitch(previous: int, target: int, button_step: Variant = null) -> void:
	var delta := target - previous
	if delta == 0:
		return
	var controls := {}
	if pitch_buttons.has(button_step):
		controls[button_step] = 1
	elif target == 0 and not (practice.automatic and _piano_active()) and practice.current_section().get("pitch_button", 0) == 0:
		controls[0] = 1
	else:
		# Take the shortest legal route, e.g. -10 is an octave down and two semitones up.
		var octaves := roundi(delta / 12.0)
		if absi(previous + octaves * 12) > 24:
			octaves -= signi(octaves)
		var remainder := delta - octaves * 12
		if octaves:
			controls[signi(octaves) * 12] = absi(octaves)
		if remainder:
			controls[signi(remainder)] = absi(remainder)
	for change in controls:
		var button: BaseButton = pitch_buttons[change]
		if pitch_flashes.has(change):
			pitch_flashes[change].kill()
		var flash := create_tween()
		pitch_flashes[change] = flash
		for i in controls[change]:
			var duration := 0.45 if i == controls[change] - 1 else 0.09
			flash.tween_method(_pitch_ring.bind(button), 0.0, 1.0, duration)
		flash.tween_callback(func(): pitch_flashes.erase(change))


func _pitch_ring(progress: float, button: BaseButton) -> void:
	button.modulate = Color(Instruments.BANKS[bank].color).lightened(0.35).lerp(Color.WHITE, minf(1.0, progress * 2))
	button.set_meta("ring", 1.0 - progress)
	if not button.is_pressed():
		button.pivot_offset = button.size / 2
		button.scale = Vector2.ONE * (1.0 - 0.10 * maxf(0.0, 1.0 - 3.0 * progress))
	toolbar.queue_redraw()


func _preview_step(notes: Array) -> void:
	for pad in notes:
		if pad not in active_pads:
			continue
		pulses[pad] = 1.0
		key_feedback[pad] = maxf(key_feedback[pad], 0.4)
	set_process(true)


func _play_step(notes: Array, duration: float, section: Dictionary) -> void:
	for pad in notes:
		if pad in active_pads:
			_play(pad, duration, section)


func _position_track() -> void:
	var top := 278.0
	for pad in active_pads:
		top = minf(top, (centers[pad].y - radius - mode_layer.position.y) / toolbar.scale.y)
	if _piano_active():
		top = minf(278, (piano.bounds.position.y - mode_layer.position.y) / toolbar.scale.y)
	var shift := minf(0.0, top - 278.0) if score_track.visible else 0.0
	for control in header_controls:
		control.position.y = header_controls[control] + shift * (0.55 if header_controls[control] < 90 else 1.0)
	header_shift = shift
	score_track.position = Vector2(132, 180 + shift)
	score_track.fit_transport(top)
	toolbar.queue_redraw()


func _update_practice() -> void:
	if not practice.automatic:
		live_pitch = 0
	score_track.set_live_pitch(live_pitch)
	metronome.refresh()
	_refresh_pitch_label()
	var bpm: float = practice.current_section().get("bpm", practice.tempo.value)
	if not practice.steps.is_empty():
		bpm *= practice.speed
	if rack.bpm != bpm:
		rack.bpm = bpm
		rack.apply()
		fx_page.refresh()
	var total := practice.steps.size()
	var index := practice.position_in_score
	record_button.visible = total == 0 and not take.replaying
	practice_button.text = "退出跟练" if total else "乐谱演奏"
	practice_restart.visible = total > 0
	practice_restart.text = "重新练习" if TranslationServer.get_locale() != "en" else "Restart"
	var was_visible := score_track.visible
	score_track.refresh(bank)
	if was_visible != score_track.visible:
		_position_track()
	practice_status.text = ""
	if practice.automatic:
		practice_button.text = "停止演奏"
		practice_restart.text = "继续演奏" if practice.paused else "暂停演奏"
		if index == total:
			practice_restart.text = "重新演奏" if TranslationServer.get_locale() != "en" else "Replay"
			practice_status.text = tr("演奏完成\n%d / %d") % [total, total]
		else:
			var state := "自动演奏" if practice.started else "等待起奏"
			if practice.paused:
				state = "已暂停"
			practice_status.text = "%s\n%d / %d" % [tr(state), index + 1, total]
	elif total and index == total:
		practice_status.text = tr("练习完成\n%d / %d") % [total, total]
	elif practice.incompatible:
		practice_status.text = tr("请换回兼容乐器") + "\n%d / %d" % [mini(index + 1, total), total]
	elif total and not practice.remaining.is_empty() and practice.played_pitch != practice.target_pitch():
		var target := practice.target_pitch()
		var action := practice.Fingering.next_button(practice.played_pitch, target)
		var index_button := PITCH_STEPS.find(action)
		var key := prefs.key_label(prefs.keys[21 + index_button])
		var label := tr(PITCH_LABELS[index_button]) + " " + key
		if FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > 124:
			label = ("↺" if action == 0 else "%+d" % action) + " " + key
		practice_status.text = tr("调至 %s\n%s") % [_pitch_name(target), label]
	elif total and practice.remaining.is_empty():
		practice_status.text = tr("空拍\n%d / %d") % [index + 1, total]
	elif total:
		var keys := PackedStringArray()
		for pad in practice.remaining:
			var binding := _binding_label(pad)
			if binding not in keys:
				keys.append(binding)
		var prompt := " · ".join(keys)
		if practice.strict_chords:
			for note in practice.remaining:
				if note >= 21 and prefs.direct_code(note - 21) == 0:
					var base := prefs.keys[Instruments.natural(note)]
					if prefs.key_label(base) in keys:
						prompt = tr("请触控或改键")
						break
		if FONT.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > 124:
			prompt = " ".join(keys)
			if FONT.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > 124:
				prompt = tr("%d 键合奏") % keys.size()
		practice_status.text = tr("跟练  %d / %d\n%s") % [practice.position_in_score + 1, total, prompt]
	if practice.count_left > 0 and not practice.paused and not practice.incompatible:
		practice_status.text = tr("预备 · %d") % practice.count_left
	var points := 16
	for line in practice_status.text.split("\n"):
		while points > 10 and FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > 126:
			points -= 1
	practice_status.add_theme_font_size_override("font_size", points)
	toolbar.queue_redraw()
	queue_redraw()


func _draw_pedal_keycap() -> void:
	if label_mode == LabelMode.KEYS:
		var scale_px := toolbar.scale.x * get_viewport().get_stretch_transform().get_scale().y
		var anchor := Vector2(pedal.size.x * 0.5, pedal.size.y + 1)
		_draw_keycap(pedal, anchor, prefs.key_label(prefs.keys[26]), scale_px)


func _draw_header() -> void:
	for button in pitch_buttons.values():
		var strength: float = button.get_meta("ring", 0.0)
		if strength > 0.0:
			var center: Vector2 = button.position + button.size / 2
			_draw_pulse(toolbar, center, strength, 22.0, Instruments.BANKS[bank])
	toolbar.draw_set_transform(Vector2(0, header_shift * 0.78))
	var gold := Color("#ffeac1")
	toolbar.draw_line(Vector2(326, 111), Vector2(468, 111), gold, 1.3, true)
	toolbar.draw_line(Vector2(492, 111), Vector2(634, 111), gold, 1.3, true)
	toolbar.draw_colored_polygon(PackedVector2Array([Vector2(480, 105), Vector2(487, 111), Vector2(480, 117), Vector2(473, 111)]), gold)

	if label_mode == LabelMode.KEYS:
		var scale_px := toolbar.scale.x * get_viewport().get_stretch_transform().get_scale().y
		toolbar.draw_set_transform(Vector2.ZERO)
		var positions := [317, 377, 480, 583, 643]
		for i in PITCH_STEPS.size():
			var center := Vector2(positions[i], 182 + header_shift)
			_draw_keycap(toolbar, center, prefs.key_label(prefs.keys[21 + i]), scale_px)


func _draw() -> void:
	if note_images.is_empty():
		return
	var spec: Dictionary = Instruments.BANKS[bank]
	var instrument_layout: String = spec.get("layout", "")
	var accent: Color = spec.color
	var echo_ripple: bool = spec.get("echo_ripple", false)
	# The pressed face is flat, with a brief inverse glyph and a longer ring.
	var pressed_face := Color("#dcb970") if spec.id == "rhythm" else accent.lightened(0.12)
	if spec.id == "rhythm":
		accent = Color("#c5a05a")
	_draw_staff(instrument_layout)
	var shift := _manual_pitch() if tutorial == null or tutorial.step != 3 else int(tutorial.pitch)
	var chromatic := _piano_active()
	for pad in active_pads:
		var point := centers[pad]
		if pad in practice.remaining or (composer.visible and composer.highlighted(pad)):
			draw_circle(point, radius + 4, Color("#ffcf60"), true, -1, true)
			draw_arc(point, radius + 5, 0, TAU, 64, Color("#fff6d2"), 2, true)
		var r := radius * pad_scales[pad]
		var bounds := Rect2(point - Vector2.ONE * r, Vector2.ONE * 2 * r)
		var chord: bool = instrument_layout == "chords" and pad < 7
		var drum: bool = instrument_layout in ["juju", "arataki"]
		var strength := pulses[pad]
		var blend := smoothstep(0.0, 1.0, key_feedback[pad])
		var glyph_color := accent.lerp(Color.WHITE, blend)
		if echo_ripple and strength > 0:
			_draw_echo_pulse(self, point, strength, radius)
		if chord:
			var chord_name := piano.chord_name(pad, shift)
			var chord_color: Color = spec.chord_color
			_draw_chord_key(bounds, chord_name, chord_color.lightened(0.18) if "#" in chord_name else chord_color, blend)
		else:
			if drum:
				draw_texture_rect(PAD_BASE, bounds, false, Color.WHITE.lerp(pressed_face, blend))
				var hit := active_pads.find(pad)
				var glyph: int = hit % 4 if instrument_layout == "juju" else [4, 2, 2, 5][hit]
				draw_texture_rect_region(PAD_DRUM, bounds, Rect2(240 * glyph, 0, 240, 240), glyph_color)
				var caption := Instruments.hit_label(bank, hit)
				var ink := Color("#a28a72") if instrument_layout == "arataki" else accent.darkened(0.22)
				draw_string(FONT, point + Vector2(-radius, radius * 0.66), caption, HORIZONTAL_ALIGNMENT_CENTER,
					2 * radius, _font_px(radius * (0.36 if instrument_layout == "arataki" else 0.44)), ink.lerp(Color.WHITE, blend))
			else:
				var midi := Instruments.target_midi(spec, pad) if chromatic else Instruments.midi(spec, pad, 0)
				_draw_melodic(bounds, midi + shift, shift, accent, pressed_face, blend)
		if echo_ripple or strength <= 0:
			continue
		_draw_pulse(self, point, strength, radius, spec)

	if label_mode == LabelMode.KEYS or practice.guiding():
		var pixel_scale := get_viewport().get_stretch_transform().get_scale().y
		for pad in active_pads:
			if label_mode != LabelMode.KEYS and pad not in practice.remaining:
				continue
			var key := _binding_label(pad, true)
			_draw_keycap(self, centers[pad] + Vector2(0, radius * 1.06), key, pixel_scale)


func _draw_melodic(bounds: Rect2, midi: int, shift: int, accent: Color, pressed_face: Color, blend: float) -> void:
	var pitch := posmod(midi, 12)
	var degree: int = piano.DEGREES[pitch]
	var altered := pitch in piano.DARK
	# The key surface follows the sounding pitch, independent of the input slot.
	var flat := altered and (shift < 0 or (shift == 0 and not _piano_active()))
	var glyph := degree + int(flat)
	var face := Color.WHITE.lerp(accent, 0.095) if altered else Color.WHITE
	var tint := accent.darkened(0.13) if altered else accent
	var face_color := face.lerp(pressed_face, blend)
	draw_texture_rect(PAD_BASE, bounds, false, face_color)
	var point := bounds.get_center()
	var r := bounds.size.x * 0.5
	# A whole octave keeps the same pitch class. Mark register crossings on the rim.
	var octaves := floori(midi / 12.0) - floori((midi - shift) / 12.0)
	for i in absi(octaves):
		var dot := Vector2((i - (absi(octaves) - 1) * 0.5) * 0.24, -0.75 if octaves > 0 else 0.79)
		draw_circle(point + dot * r, maxf(1, r * 0.068), tint.lerp(Color.WHITE, blend), true, -1, true)
	var glyph_bounds := bounds
	if altered:
		glyph_bounds.position.x += r * 0.06
		draw_texture_rect(PAD_ACCENT, bounds, false, tint.lerp(Color.WHITE, blend))
		if flat and Instruments.BANKS[bank].id == "old_lyre":
			draw_texture_rect(PAD_FLAT, bounds, false)
		else:
			var badge := bounds.grow(-r * 0.08)
			badge.position -= Vector2(r * 0.045, r * 0.02)
			draw_texture_rect(PAD_HALO, badge, false, Color.WHITE if flat else face_color)
			draw_texture_rect(PAD_FLAT_TINT if flat else PAD_SHARP, badge, false, tint.darkened(0.12).lerp(Color.WHITE, 0.0 if flat else blend))
	draw_texture_rect(note_images[glyph], glyph_bounds, false, tint.lerp(Color.WHITE, blend))
	var caption := _degree_label(glyph, altered, flat)
	var ink := tint.darkened(0.22)
	if not altered and Instruments.BANKS[bank].id == "echo":
		ink = Color("#859ac9")
	var px := _font_px(r * 0.44)
	if altered:
		var width := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if width > r * 1.68:
			px = maxi(7, floori(px * r * 1.68 / width))
	draw_string(FONT, point + Vector2(-r, 0.62 * r), caption, HORIZONTAL_ALIGNMENT_CENTER, 2 * r, px, ink.lerp(Color.WHITE, blend))


func _draw_pulse(canvas: Control, point: Vector2, strength: float, extent_base: float, spec: Dictionary) -> void:
	var accent: Color = Color("#c5a05a") if spec.id == "rhythm" else spec.color
	var pulse_color := accent.lightened(0.35)
	if spec.get("echo_ripple", false):
		_draw_echo_pulse(canvas, point, strength, extent_base)
	elif spec.get("layout", "") == "vocal":
		_draw_vocal_wave(canvas, point, 1.0 - strength, extent_base)
	elif spec.get("sustain_ripple", false):
		var extent := extent_base * lerpf(1.08, 1.86, 1.0 - strength)
		var alpha := smoothstep(0.0, 0.65, strength) * smoothstep(0.0, 0.14, 1.0 - strength)
		canvas.draw_texture_rect(RING, Rect2(point - Vector2.ONE * extent, Vector2.ONE * 2 * extent), false, Color(pulse_color, alpha))
	else:
		var extent := extent_base * (1.5 - 0.5 * strength * strength)
		var effect_bounds := Rect2(point - Vector2.ONE * extent, Vector2.ONE * 2 * extent)
		canvas.draw_texture_rect(RING, effect_bounds, false, Color(pulse_color, strength))


func _draw_vocal_wave(canvas: Control, point: Vector2, phase: float, extent_base: float) -> void:
	# Stagger the crests so the first ring dissolves as the second spreads.
	for i in 2:
		var t := (phase - i * 0.17) / 0.83
		if t <= 0.0 or t >= 1.0:
			continue
		var alpha := smoothstep(0.0, 0.1, t) * pow(1.0 - t, 1.35)
		var extent := extent_base * (0.96 + 1.12 * t * (2.0 - t))
		canvas.draw_arc(point, extent, 0, TAU, 80, Color(0.16, 0.68, 1, 0.32 * alpha), extent_base * 0.23, true)
		canvas.draw_arc(point, extent, 0, TAU, 80, Color(0.78, 0.98, 1, alpha), extent_base * 0.055, true)
		canvas.draw_arc(point, extent - extent_base * 0.085, -2.6 + t, -0.6 + t, 32, Color(1, 1, 1, alpha), 1.0, true)
	var glow := sin(PI * phase)
	var pos := point + extent_base * Vector2(0.45 + 0.25 * glow, -0.94 - phase * 1.28)
	for i in 3:
		var spark := pos + Vector2.from_angle(i * 2.1 + phase) * extent_base * (0.38 + phase * 0.18)
		canvas.draw_circle(spark, extent_base * 0.085, Color(0.34, 0.78, 1, 0.45 * glow), true, -1, true)
		canvas.draw_circle(spark, extent_base * 0.036, Color(0.94, 1, 1, glow), true, -1, true)
	# Solid tilted notehead and an open, swept flag.
	var note := preload("res://art/vocal_note.svg")
	var extent := extent_base * (0.46 + glow * 0.16)
	canvas.draw_set_transform(pos, -0.12 + 0.24 * phase)
	for layer in [1.32, 1.14, 1.0]:
		var side: float = extent * layer
		var tint := Color(0.25, 0.73, 1.0, glow * 0.32) if layer > 1 else Color(0.94, 1, 1, glow)
		canvas.draw_texture_rect(note, Rect2(-Vector2.ONE * side * 0.5, Vector2.ONE * side), false, tint)
	canvas.draw_set_transform(Vector2.ZERO)


func _draw_keycap(target: Control, point: Vector2, caption: String, pixel_scale: float) -> void:
	# Size and snap in screen pixels, independent of the pad diameter.
	var px := 1.0 / pixel_scale
	var font_size := clampi(roundi(get_window().size.y / 76.0) * 2, 12, 44)
	var text_width := FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var height := ceilf(font_size * 1.25)
	var width := ceilf(maxf(height + 1, text_width + 4))
	var center := point * pixel_scale
	var origin := (center - Vector2(width, height) * 0.5).round()
	var baseline := roundf((height + FONT.get_ascent(font_size) - FONT.get_descent(font_size)) * 0.5)
	target.draw_set_transform(origin * px, 0, Vector2.ONE * px)
	target.draw_style_box(keycap, Rect2(0, 0, width, height))
	target.draw_string(FONT, Vector2(0, baseline), caption,
		HORIZONTAL_ALIGNMENT_CENTER, width, font_size, Color("#343847"))
	target.draw_set_transform(Vector2.ZERO)


func _font_px(value: float) -> int:
	# Quantizing keeps the dynamic font atlas from growing on every resize/press.
	return maxi(8, roundi(value / 2.0) * 2)


func _draw_chord_key(bounds: Rect2, caption: String, tint: Color, blend: float) -> void:
	var r := radius
	var origin := bounds.get_center() - Vector2(r, 0)
	draw_texture_rect(PAD_CHORD, bounds, false, tint.lerp(Color("#e4c17d"), blend))
	draw_string(FONT, origin + Vector2(0, r * 0.11), caption,
		HORIZONTAL_ALIGNMENT_CENTER, 2 * r, _font_px(r * 0.62), Color("#fffdf7").lerp(Color.WHITE, blend))
	draw_string(FONT, origin + Vector2(0, r * 0.66), caption,
		HORIZONTAL_ALIGNMENT_CENTER, 2 * r, _font_px(r * 0.38), Color("#eef4ff").lerp(Color.WHITE, blend))


func _draw_echo_pulse(canvas: Control, point: Vector2, strength: float, extent_base: float) -> void:
	# The luminous rim sits at 70/96 of the texture radius.
	var progress := 1.0 - strength
	var rim := extent_base * (0.94 + 0.56 * (1.0 - strength * strength))
	var extent := rim * 96.0 / 70.0
	var opacity := smoothstep(0.0, 0.66, strength) * smoothstep(0.0, 0.18, progress)
	canvas.draw_set_transform(point, progress * 0.28)
	canvas.draw_texture_rect(ECHO_RING, Rect2(-Vector2.ONE * extent, Vector2.ONE * extent * 2.0), false, Color(1, 1, 1, opacity))
	canvas.draw_set_transform(Vector2.ZERO)


func _selection(pad: int, semitones: int) -> Vector2i:
	if not pitch_maps.has(semitones):
		pitch_maps[semitones] = Instruments.chromatic_map(bank, semitones) if _piano_active() else Instruments.pitch_map(bank, semitones)
	return pitch_maps[semitones][pad]

func _play(pad: int, auto_duration := -1.0, section := {}) -> void:
	var automatic := auto_duration >= 0.0
	var spec: Dictionary = Instruments.BANKS[bank]
	var semitones := _score_pitch(section) if automatic else _manual_pitch()
	if automatic and section.has("voice_offsets"):
		semitones += int(section.voice_offsets.get(pad, 0))
	var selection := _selection(pad, semitones)
	var sample := samples[selection.x]
	var pitch := pow(2.0, selection.y / 12.0)
	var level: float = LEVEL + spec.get("gain_db", 0.0) + linear_to_db(section.get("volume", 100) / 100.0)
	if automatic:
		# The same pad may simultaneously be held by a person.
		var auto_pad := Instruments.PAD_COUNT + pad
		_ensure_voices(auto_pad + 1)
		_schedule_release(_strike(auto_pad, sample, pitch, level), auto_duration)
		return
	# A smaller delay on the next press can reverse the order of two
	# attacks. Never replace a newer voice or borrow its held state.
	press_serial[pad] += 1
	var serial := press_serial[pad]
	if delay_ms > 0 and not take.replaying:
		var generation := input_generation
		await get_tree().create_timer(delay_ms / 1000.0).timeout
		if generation != input_generation or serial < sounded_serial[pad]:
			return
	sounded_serial[pad] = serial
	sustained_slots[pad] = _strike(pad, sample, pitch, level)
	if held[pad] == 0 or serial != press_serial[pad]:
		_release_sustain(pad)


func _release_sustain(pad: int, wait := 0.0) -> void:
	if not sustained_slots.has(pad):
		return
	var slot: int = sustained_slots[pad]
	sustained_slots.erase(pad)
	_schedule_release(slot, wait)

func _schedule_release(slot: int, wait: float) -> void:
	var spec: Dictionary = Instruments.BANKS[bank]
	var attack: float = spec.get("attack_seconds", 0.035)
	var delay := maxf(wait, attack - voices[slot].get_playback_position())
	if delay <= 0.0:
		_finish_note(slot)
		return
	var gate := create_tween()
	fades[slot] = gate
	gate.tween_callback(_finish_note.bind(slot)).set_delay(delay)

func _finish_note(slot: int) -> void:
	fades.erase(slot)
	if pedal.button_pressed:
		pedal_slots[slot] = true
	elif voices[slot].playing:
		_fade_voice(slot, voices[slot].stream.get_meta("release_seconds"), 0.0, true)


func _fade_voice(slot: int, duration: float, wait := 0.0, sf_envelope := false) -> void:
	if fades.has(slot):
		fades[slot].kill()
	var fade := create_tween()
	fades[slot] = fade
	var voice := voices[slot]
	if sf_envelope:
		fade.tween_method(_voice_gain.bind(slot), voice.volume_db, voice.volume_db - 100.0, duration).set_delay(wait)
		fade.tween_callback(_stop_slot.bind(slot))
		return
	var start := db_to_linear(voice.volume_db)
	var apply_gain := func(gain: float): _voice_gain(linear_to_db(maxf(gain, 0.00001)),slot)
	fade.tween_method(apply_gain, start, 0.0, duration).set_delay(wait)
	fade.tween_callback(_stop_slot.bind(slot))

func _voice_gain(db: float, slot: int) -> void:
	voices[slot].volume_db = db
	if rack.echoing and not sends.is_empty():
		sends[slot].volume_db = db
	if rack.shimmering and not shimmer_sends.is_empty():
		shimmer_sends[slot].volume_db = db

func _stop_slot(slot: int) -> void:
	fades.erase(slot)
	voices[slot].stop()
	if not sends.is_empty():
		sends[slot].stop()
	if not shimmer_sends.is_empty():
		shimmer_sends[slot].stop()


func _strike(pad: int, sample: AudioStream, pitch: float, level: float) -> int:
	var slot := pad * 2 + alternate[pad]
	var other := pad * 2 + 1 - alternate[pad]
	alternate[pad] = 1 - alternate[pad]
	pedal_slots.erase(slot)
	pedal_slots.erase(other)
	if fades.has(slot):
		fades[slot].kill()
		fades.erase(slot)
	var voice := voices[slot]
	voice.stream = sample
	voice.pitch_scale = pitch
	voice.volume_db = level
	voice.play()
	if rack.echoing:
		_play_send(sends[slot], voice)
	if rack.shimmering:
		_play_send(shimmer_sends[slot], voice)
	if voices[other].playing or fades.has(other):
		_fade_voice(other, 0.018)
	return slot

func _assign(source: String, pad: int, allow_strike := true) -> void:
	var previous := int(owners.get(source, -1))
	if previous == pad:
		return
	var changed := false
	if previous >= 0:
		held[previous] -= 1
		if held[previous] == 0:
			changed = true
			take.log_event("up", previous)
			_release_sustain(previous)
			practice.release_note(previous)
		owners.erase(source)
	if pad >= 0:
		owners[source] = pad
		held[pad] += 1
		if held[pad] == 1:
			changed = true
			take.log_event("down", pad)
			pulses[pad] = 1.0
			key_feedback[pad] = maxf(key_feedback[pad], 0.4)
			_play(pad, -1.0, {} if practice.automatic else practice.current_section())
			if allow_strike:
				practice.strike(pad)
	# Sliding onto an already-held pad may still release the previous one.
	if changed:
		_update_count()
		set_process(true)

func _update_count() -> void:
	count_label.visible = not performance_lock.button_pressed and not owners.is_empty()
	count_label.text = tr("按下  %d / %d") % [held.size() - held.count(0), active_pads.size()]

func _pad_at(point: Vector2) -> int:
	for pad in active_pads:
		if point.distance_squared_to(centers[pad]) <= radius * radius:
			return pad
	return -1

func _clear_pad_hover() -> void:
	mouse_point = Vector2.INF
	_refresh_pad_hover()


func _refresh_pad_hover() -> void:
	var pad := -1
	if not OS.has_feature("mobile") and mouse_point.is_finite() and not collection.visible and not take.replaying and not practice.visible and not instrument_selector.visible and not about.visible and not backdrop.picker.visible and not backdrop.warning.visible:
		if not _over_control(mouse_point):
			pad = _pad_at(mouse_point)
	if pad != hovered_pad:
		hovered_pad = pad
		set_process(true)


func _over_control(point: Vector2) -> bool:
	# The whole drawer blocks the pads underneath, including its margins and
	# page background. Only the performance area to its right stays playable.
	if metronome.contains(point):
		return true
	if record_button.is_visible_in_tree() and record_button.get_global_rect().has_point(point):
		return true
	if score_track.transport.is_visible_in_tree() and score_track.transport.get_global_rect().has_point(point):
		return true
	return drawer.visible and drawer.get_global_rect().has_point(point)

func _pointer(source: String, point: Vector2, pressed: bool, dragging := false) -> void:
	if not pressed:
		pointers.release(source)
		_assign(source, -1)
		return
	if dragging and (not slide_button.button_pressed or not pointers.can_slide(source)):
		return
	if not dragging:
		# A touch index can be reused after the OS drops an earlier release.
		if pointers.has_pointer(source):
			_pointer(source, point, false)
		pointers.begin(source, _over_control(point))
	if performance_lock.button_pressed and not dragging:
		var on_button := performance_lock.get_global_rect().has_point(point)
		if restore_visible and on_button:
			pointers.capture_control(source)
			get_viewport().set_input_as_handled()
			performance_lock.button_pressed = false
			return
		var restore_bottom := minf(size.y * 0.16, mode_layer.position.y + 86 * toolbar.scale.y)
		if on_button or (point.x >= size.x * 0.75 and point.y < restore_bottom and _pad_at(point) == -1):
			pointers.capture_control(source)
			get_viewport().set_input_as_handled()
			_show_restore()
			return
	if pointers.can_slide(source):
		_assign(source, -1 if _over_control(point) else _pad_at(point))

func _input(event: InputEvent) -> void:
	if backdrop.warning.visible:
		if event is InputEventKey:
			if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept"):
				backdrop.dismiss_warning()
			get_viewport().set_input_as_handled()
		return
	if collection.visible or take.replaying:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			if take.replaying:
				take.stop_replay()
			else:
				collection.back()
			get_viewport().set_input_as_handled()
		return
	# Release the exact inputs captured at key-down, even behind menus.
	if event is InputEventKey and not event.pressed:
		var released: int = event.physical_keycode if event.physical_keycode else event.keycode
		if composer.visible:
			composer.release_input("key%d" % released)
		for source in key_sources.get(released, []):
			_assign(source, -1)
		key_sources.erase(released)
	# End existing notes before any overlay can consume the release. Leave GUI
	# delivery intact so sliders, piano controls and the wheel can also release.
	if event is InputEventScreenTouch and (event.canceled or not event.pressed):
		if composer.visible:
			composer.release_input("touch%d" % event.index)
		_pointer("touch%d" % event.index, event.position, false)
		if tutorial != null:
			tutorial.route(event)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			if composer.visible:
				composer.release_input("mouse")
			_pointer("mouse", event.position, false)
		return
	if metronome.panel.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			metronome.close()
			get_viewport().set_input_as_handled()
			return
		if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed and not metronome.contains(event.position):
			metronome.close()
	if tutorial != null and not instrument_selector.visible:
		tutorial.route(event)
		return
	if confirmation.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_animate_confirmation(false)
			get_viewport().set_input_as_handled()
		return
	if pedal_held and event is InputEventKey and not event.pressed:
		if (event.physical_keycode if event.physical_keycode else event.keycode) == prefs.keys[26]:
			pedal_held = false
			pedal.button_pressed = pedal_latched
	if (panel_open or practice.visible) and get_tree().has_group("choice_overlay"):
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			for choice in [practice.markers, language_picker, instrument_picker, fx_page.scenes, fx_page.local, fx_page.sync]:
				choice.close()
			get_viewport().set_input_as_handled()
		return
	if practice.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and not practice.picker.visible:
			practice.back()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		mouse_point = event.position
		_refresh_pad_hover()
	if performance_lock.button_pressed and event is InputEventKey and event.keycode == KEY_ESCAPE:
		if event.pressed:
			performance_lock.button_pressed = false
		get_viewport().set_input_as_handled()
		return
	if instrument_selector.visible:
		if instrument_selector.scroll_input(event):
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey:
			var wheel_code: int = event.physical_keycode if event.physical_keycode else event.keycode
			if wheel_code and wheel_code in [prefs.bank_code(0), prefs.bank_code(1)]:
				if event.pressed and not event.echo:
					instrument_selector.step(-1 if wheel_code == prefs.bank_code(0) else 1)
			else:
				instrument_selector.handle_key(event)
			get_viewport().set_input_as_handled()
		return
	if about.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			about.dismiss()
			get_viewport().set_input_as_handled()
		return
	if backdrop.picker.visible:
		return
	if composer.visible:
		composer.route(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if panel_open and waiting_key >= 0:
			_rebind(event.physical_keycode if event.physical_keycode else event.keycode)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			_toggle_settings()
			get_viewport().set_input_as_handled()
			return
	if panel_open and ((event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed)):
		var focused := get_viewport().gui_get_focus_owner()
		if focused is HSlider and not focused.get_global_rect().has_point(event.position):
			focused.release_focus()
	if _reset_slider(event):
		get_viewport().set_input_as_handled()
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION and event is InputEventMouse:
		return
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		var focus := get_viewport().gui_get_focus_owner()
		if panel_open and focus is HSlider and focus.is_visible_in_tree() and code in [KEY_LEFT, KEY_RIGHT]:
			return
		if code and code in [prefs.bank_code(0), prefs.bank_code(1)]:
			if event.pressed and not event.echo:
				_switch_live(-1 if code == prefs.bank_code(0) else 1)
			get_viewport().set_input_as_handled()
			return
		var pad := prefs.keys.find(code, 21)
		if pad == 26:
			get_viewport().set_input_as_handled()
			if not event.echo:
				pedal_held = event.pressed
				pedal.button_pressed = pedal_latched or pedal_held
		elif pad >= 21:
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo:
				var change: int = PITCH_STEPS[pad - 21]
				_set_pitch(0 if change == 0 else _manual_pitch() + change, change)
		elif event.pressed and not event.echo and not key_sources.has(code):
			var start_step := practice.position_in_score
			for note in _keyboard_notes(code, event.shift_pressed):
				get_viewport().set_input_as_handled()
				var source := "key%d:%d" % [code, note]
				if not key_sources.has(code):
					key_sources[code] = []
				key_sources[code].append(source)
				_assign(source, note, practice.position_in_score == start_step)
	elif event is InputEventScreenTouch:
		_pointer("touch%d" % event.index, event.position, true)
	elif event is InputEventScreenDrag:
		_pointer("touch%d" % event.index, event.position, true, true)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer("mouse", event.position, event.pressed)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_pointer("mouse", event.position, true, true)

func _animate_confirmation(opening: bool) -> void:
	if quitting:
		return
	if exit_motion:
		exit_motion.kill()
	if opening:
		_release_inputs()
		confirmation.modulate.a = 0.0
		exit_card.scale = Vector2.ONE * 0.94
		confirmation.show()
	var duration := 0.2 if opening else 0.16
	exit_motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC)
	exit_motion.set_ease(Tween.EASE_OUT if opening else Tween.EASE_IN)
	exit_motion.tween_property(confirmation, "modulate:a", 1.0 if opening else 0.0, duration)
	exit_motion.tween_property(exit_card, "scale", Vector2.ONE if opening else Vector2.ONE * 0.96, duration)
	if not opening:
		exit_motion.chain().tween_callback(confirmation.hide)


func _quit_game() -> void:
	if quitting:
		return
	if composer.visible:
		composer.back()
		return
	quitting = true
	practice.click.stop_free()
	take.finish()
	if exit_motion:
		exit_motion.kill()
	if not take.pending_title.is_empty():
		quitting = false
		confirmation.hide()
		_release_inputs()
		# A desktop window close can arrive while another editor is open.
		move_child(collection, -1)
		collection.present(false)
		return
	take.stop_replay()
	_save()
	set_process_input(false)
	practice.progress.flush()
	practice.set_process(false)
	loading_index = -1
	input_generation += 1
	effects.stop()
	_stop_preview()
	_stop_voices()
	# Allow the audio thread to release playback references without a screen transition.
	await get_tree().create_timer(0.15).timeout
	if OS.get_name() == "Android" and FileAccess.file_exists("user://.photo-ready"):
		var request := FileAccess.open("user://.exit-request", FileAccess.WRITE)
		if request:
			request.close()
			await get_tree().create_timer(0.2).timeout
	get_tree().quit()

func _notification(what: int) -> void:
	if staged_start and not ready_to_save:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if OS.get_name() != "iOS":
			_quit_game()
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		take.finish()
		if ready_to_save and not save_timer.is_stopped():
			_save()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		practice.click.stop_free()
		metronome.close()
		if composer.visible:
			composer.stop_preview()
		take.stop_replay()
		score_track.cancel_seek()
		_clear_pad_hover()
		_preview_layout(null)
		_release_inputs()
		if instrument_selector.visible:
			instrument_selector.cancel_drag()
		if tutorial != null:
			tutorial.cancel_input()

func _process(delta: float) -> void:
	var active := false
	var sustain: bool = Instruments.BANKS[bank].get("sustain_ripple", false)
	var speed := 1.18 if Instruments.BANKS[bank].id == "vocal" else (2.35 if sustain else 2.0)
	for pad in active_pads:
		var strength := pulses[pad] - delta * speed
		var sounding := sustained_slots.has(pad) and voices[sustained_slots[pad]].playing
		if sustain and held[pad] > 0 and sounding and strength <= 0.0:
			strength = 1.0 + fmod(strength, 1.0)
		pulses[pad] = maxf(0, strength)
		var pressed := held[pad] > 0 or pulses[pad] > 0.87
		var feedback_target := 1.0 if pressed else 0.0
		key_feedback[pad] = move_toward(key_feedback[pad], feedback_target, delta * (42.0 if pressed else 12.0))
		active = active or key_feedback[pad] != feedback_target
		var target := 0.97 if pressed else (1.045 if pad == hovered_pad else 1.0)
		pad_scales[pad] = move_toward(pad_scales[pad], target, delta * (2.4 if pressed else 1.15))
		active = active or pulses[pad] > 0 or not is_equal_approx(pad_scales[pad], target)
	queue_redraw()
	set_process(active)
