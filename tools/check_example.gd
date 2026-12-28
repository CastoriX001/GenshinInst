extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var p=load("res://src/score/practice.gd").new()
	root.add_child(p)
	var base="res://examples/Moonlit-Current"
	p.present(range(21),9)
	p._load_file(base+".mid")
	var parser = load("res://src/score/text_score.gd").new()
	var steps = parser.parse(p.editor.text, false)
	assert(p.midi.approximated == 0 and steps.size() == 285)
	var instruments = load("res://src/performance/instruments.gd")
	var ticks = p.midi._groups.keys()
	ticks.sort()
	for i in steps.size():
		var pitches = []
		for pad in steps[i]:
			pitches.append(instruments.midi(instruments.BANKS[9],pad,pad) + parser.sections[i].get("transpose",0))
		for note in p.midi._groups[ticks[i]]:
			assert(pitches.any(func(pitch): return (pitch-note)%12==0))
	print("MIDI sample PASS, octave folds ", p.midi.folded)
	var times=p.imported_times.duplicate()
	p.library_dir = "user://midi_test_" + str(Time.get_ticks_usec())
	var archive = p.library_dir.path_join("midi.score")
	var original = p.editor.text
	assert(p._archive("保存", "MIDI", archive))
	p.editor.text = ""
	assert(p._archive("读取", "MIDI", archive))
	assert(p.midi != null and p.editor.text == original and p.imported_times == times)
	var original_bytes: PackedByteArray = p.midi_bytes
	p._action(&"example")
	assert(p.midi == null and p.midi_bytes.is_empty() and p.undo_replace.visible)
	p.undo_replace.pressed.emit()
	assert(p.midi != null and p.midi_bytes == original_bytes and p.imported_times == times)
	assert(p.progress.path == archive and p.progress.matches(p))
	print("Undo example restores original MIDI and archive PASS")
	assert(p._archive("删除", "MIDI", archive))
	assert(DirAccess.remove_absolute(p.library_dir) == OK)
	print("MIDI archive round trip PASS")
	var expected=load("res://src/score/text_score.gd").new().parse(FileAccess.get_file_as_string(base+".txt"),false)
	p._load_file(base+"-timed.txt")
	assert(p.confirm.visible and p.editor.text == original)
	p.accept_action.pressed.emit()
	await create_timer(0.2).timeout
	p._start(true)
	var elapsed=0.0
	var n=0
	var diff=0.0
	for i in p.steps.size():
		p.position_in_score=i
		if not p.steps[i].is_empty():
			assert(p.steps[i]==expected[n])
			diff=maxf(diff,absf(elapsed-times[n]))
			n+=1
		elapsed+=p.step_duration()*1000
	assert(n==285 and diff<1.0)
	print("Timed TXT PASS ",n," steps, max error ms ",diff)
	p.stop()
	p.present(instruments.playable(9,true),9)
	p._load_file(base+".mid")
	assert(p.confirm.visible and p.midi == null)
	p.accept_action.pressed.emit()
	await create_timer(0.2).timeout
	var chromatic=p.editor.text
	p._start(false)
	assert(p.steps.size()==285 and p.timestamps==times and p.editor.text==chromatic)
	var previous:=0
	var changes:=0
	var presses:=0
	var expected_pitches:=[]
	for i in p.steps.size():
		var shift:=int(p.sections[i].get("transpose",0))
		changes+=int(shift!=previous)
		presses+=p.Fingering._presses(previous,shift)
		previous=shift
		var pitches: Array=[]
		for pad in p.steps[i]:
			pitches.append(instruments.target_midi(instruments.BANKS[9],pad)+shift)
		expected_pitches.append(pitches)
		for note in p.midi._groups[ticks[i]]:
			assert(pitches.any(func(pitch): return (pitch-note)%12==0))
	assert(changes<=28 and presses<=48 and p.midi.folded<=20 and p.midi.approximated==0)
	print("12-key MIDI PASS, changes ",changes,", taps ",presses)
	p.stop()
	p.present(instruments.playable(9,true),9)
	p._start(true)
	assert(p.timestamps==times and p.editor.text==chromatic and p.steps.size()==285)
	var moves:=0
	previous=0
	for i in p.steps.size():
		var section:Dictionary=p.sections[i]
		var shift:=int(section.get("transpose",0))
		assert(shift%12==0)
		moves+=int(shift!=previous)
		previous=shift
		var actual: Array=[]
		for pad in p.steps[i]:
			actual.append(instruments.target_midi(instruments.BANKS[9],pad)+shift+section.get("voice_offsets",{}).get(pad,0))
		assert(actual==expected_pitches[i])
	print("Octave-only MIDI PASS, changes ",moves)
	p.stop()
	p.queue_free()
	await process_frame
	quit()
