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
	var expected=load("res://src/score/text_score.gd").new().parse(FileAccess.get_file_as_string(base+".txt"),false)
	p._load_file(base+"-timed.txt")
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
	p.queue_free()
	await process_frame
	quit()
