extends Control

const SCENE := "res://lyre.tscn"
const Banks = preload("res://src/performance/instruments.gd")

func _ready() -> void:
	# Only load the intro up front. Load scene dependencies and the initial bank
	# concurrently, but instantiate controls and audio players on the main thread.
	var intro := preload("res://src/app/startup_progress.gd").new()
	add_child(intro)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
	var prefs := preload("res://src/app/preferences.gd").new()
	var index := Banks.saved_index(prefs.config.get_value("player", "bank", "lyre"))
	var pending := PackedStringArray([SCENE])
	for path in Banks.bank_paths(index):
		if not pending.has(path):
			pending.append(path)
	var requested := PackedStringArray()
	for path in pending:
		if ResourceLoader.load_threaded_request(path) == OK:
			requested.append(path)
	await get_tree().process_frame
	var resources := {}
	var pending_count := float(maxi(pending.size(), 1))
	while not requested.is_empty():
		var completed := float(pending.size() - requested.size())
		var loaded_share := completed
		for i in range(requested.size() - 1, -1, -1):
			var path := requested[i]
			var load_progress := []
			var status := ResourceLoader.load_threaded_get_status(path, load_progress)
			if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if not load_progress.is_empty():
					loaded_share += load_progress[0]
				continue
			# Keep references until Lyre has acquired the streams from the cache.
			resources[path] = ResourceLoader.load_threaded_get(path)
			loaded_share += 1.0
			requested.remove_at(i)
		intro.set_progress(0.05 + 0.55 * minf(loaded_share / pending_count, 1.0))
		if not requested.is_empty():
			await get_tree().process_frame
	intro.set_progress(0.62)
	var scene: PackedScene = resources.get(SCENE)
	if scene == null:
		scene = load(SCENE)
	if scene == null:
		push_error("Could not load " + SCENE)
		get_tree().quit(1)
		return
	var player := scene.instantiate()
	var staged := DisplayServer.get_name() != "headless"
	player.set("staged_start", staged)
	intro.set_progress(0.66)
	player.startup_progress.connect(func(value: float):
		intro.set_progress(0.68 + 0.31 * clampf(value, 0.0, 1.0)))
	add_child(player)
	move_child(intro, -1)
	if staged:
		await player.initialized
	intro.set_progress(1.0)
	intro.finish_loading()
