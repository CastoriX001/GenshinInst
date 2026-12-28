# Run with Godot --headless --path . --script res://tools/check_sounding_pitch.gd
extends SceneTree

const Instruments := preload("res://src/performance/instruments.gd")
const Pitch := preload("res://src/score/sounding_pitch.gd")
const Track := preload("res://src/score/score_track.gd")
const OUT := "res://build/checks/sounding-pitch/"


func _initialize() -> void:
	run.call_deferred()


func _check_maps() -> void:
	var checked := 0
	for bank in Instruments.BANKS.size():
		var spec: Dictionary = Instruments.BANKS[bank]
		for chromatic in [false, true]:
			if chromatic and spec.has("hits"):
				continue
			var pads := Instruments.playable(bank, chromatic)
			for shift in [-24, -13, -1, 0, 1, 12, 24]:
				var mapping := Instruments.chromatic_map(bank, shift) if chromatic else Instruments.pitch_map(bank, shift)
				for pad in pads:
					var pitches := {}
					Pitch.append(pitches, bank, pad, chromatic, {"transpose": shift}, 0, 0)
					if spec.has("hits"):
						assert(pitches.values() == [Vector2i(8 + pads.find(pad), 0)])
						continue
					if spec.get("layout", "") == "chords" and pad < 7:
						assert(pitches.size() == Instruments.CHORD_DEGREES[pad].size())
						assert(pitches.has(Instruments.midi(spec, 7, 0) + shift + [0,2,4,5,7,9,7][pad]))
						continue
					var selection: Vector2i = mapping[pad]
					var expected := Instruments.midi(spec, selection.x, 0) + selection.y
					assert(pitches.keys() == [expected], str(spec.id, " pad ", pad, " shift ", shift))
					var note: Vector2i = pitches[expected]
					var octave := floori(note.x / 7.0)
					assert(expected == 48 + octave * 12 + [0,2,4,5,7,9,11][posmod(note.x, 7)] + note.y)
					checked += 1
	print("Sample map, accidentals, percussion and chord rows PASS ", checked, " melodic pitches")


func _shot(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await create_timer(0.32).timeout
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	assert(root.get_texture().get_image().save_png(OUT + label + ".png") == OK)


func run() -> void:
	_check_maps()
	assert(Pitch.spell(61, false) == Vector2i(7, 1))
	assert(Pitch.spell(61, true) == Vector2i(8, -1))
	assert(Track.octave_shift(-14, 6) == -2 and Track.octave_shift(14, 34) == 2)
	var pitches := {}
	Pitch.append(pitches, 0, 7, true, {"transpose":24, "voice_offsets":{7:3}}, 2, 1)
	assert(pitches.has(87))
	var player = preload("res://lyre.tscn").instantiate()
	root.add_child(player)
	player.ready_to_save = false
	player._select_bank(0, true)
	player.piano_button.button_pressed = false
	player._set_pitch(2)
	TranslationServer.set_locale("zh_CN")
	player._apply_language()
	var lesson = player.practice
	var stage = player.composer
	var track = player.score_track
	lesson.library_dir = OUT
	lesson.count_in.set_pressed_no_signal(false)
	lesson.metronome_enabled = false
	var source := "A (^+1)A (^+12)A (^0)A\n@concert\nA (-1)A (!)A"
	lesson._install_score({"text":source, "tempo":80, "space":false})
	player._toggle_practice()
	lesson._request_composer()
	var expected := [62,63,75,62,60,59,62]
	for index in expected.size():
		assert(stage.strip._pitches(index).keys() == [expected[index]])
	assert(stage.strip._marker_text({"key":"key", "value":0}, 3) == "D+0")
	assert(stage.strip._marker_text({"key":"key", "value":0}, 4) == "C+0")
	stage.select_step(2)
	await _shot("composer")
	stage.back()
	assert(lesson.editor.text == source)
	for automatic in [false, true]:
		lesson.present(player.active_pads, player.bank, player.transpose)
		lesson._start(automatic, true)
		lesson.set_process(false)
		track._ensure_step_cache()
		for index in expected.size():
			assert(track.step_pitches[index].keys() == [expected[index]])
		if automatic:
			player._set_pitch(3, 1)
			track._ensure_step_cache()
			assert(track.step_pitches[0].has(63) and track.step_pitches[4].has(61))
			await _shot("automatic")
		else:
			assert(lesson.remaining == [7])
			await _shot("practice")
		lesson.stop()
		assert(track.live_pitch == 0)
	print("Composer, score controls, concert, reset and live tuning PASS")
	player._set_pitch(0)
	player.piano_button.button_pressed = true
	lesson.present(player.active_pads, player.bank, player.transpose)
	lesson._install_score({"text":"(^+1)A [ZU] (+24)U (-24)Z", "space":false})
	lesson._start(true, true)
	lesson.set_process(false)
	track._ensure_step_cache()
	assert(lesson.steps[0] == [26] and track.step_pitches[0].has(61))
	assert(lesson.sections[1].has("voice_offsets"))
	assert(track.step_pitches[1].keys() == [49,84])
	assert(track.step_pitches[2].has(107) and track.step_pitches[3].has(24))
	await _shot("wide")
	lesson.stop()
	print("Chromatic fingering, octave limits and per-voice compensation PASS")
	lesson.present(player.active_pads, player.bank, 0)
	lesson._install_score({"text":"Q U (^+1)U [QA] (-2)U", "space":false})
	lesson._request_composer()
	player._select_bank(Instruments.saved_index("ukulele"), true)
	assert(stage.strip._pitches(0).keys() == [72,76,79])
	assert(stage.strip._pitches(1).keys() == [79,83,86,89])
	assert(stage.strip._pitches(2).keys() == [80,84,87,90])
	assert(stage.strip._pitches(3).keys() == [73,77,80])
	stage.select_step(2)
	await _shot("chords")
	player._select_bank(Instruments.saved_index("echo"), true)
	assert(stage.strip._pitches(2).keys() == [68,72,75,78])
	stage.back()
	lesson._start(true, true)
	lesson.set_process(false)
	track._ensure_step_cache()
	assert(track.step_pitches[2].keys() == [68,72,75,78])
	await _shot("chord-staff")
	lesson.stop()
	print("Transposed chord buttons, coinciding melody tones and bank switching PASS")
	player._stop_voices()
	await create_timer(0.15).timeout
	player.queue_free()
	await process_frame
	quit()
