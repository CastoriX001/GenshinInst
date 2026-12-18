extends Control

const SCENE := "res://lyre.tscn"
const Banks = preload("res://src/performance/instruments.gd")

func _ready() -> void:
	# Only load the intro up front. Load scene dependencies and the initial bank
	# concurrently, but instantiate controls and audio players on the main thread.
	var prefs := preload("res://src/app/preferences.gd").new()
	var intro: Control = load("res://src/app/startup_progress.gd").new()
	intro.set("english", prefs.config.get_value("player", "language", "zh_CN") == "en")
	add_child(intro)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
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
	while not requested.is_empty():
		for i in range(requested.size() - 1, -1, -1):
			var path := requested[i]
			var status := ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			# Keep references until Lyre has acquired the streams from the cache.
			resources[path] = ResourceLoader.load_threaded_get(path)
			requested.remove_at(i)
		if not requested.is_empty():
			await get_tree().process_frame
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
	add_child(player)
	move_child(intro, -1)
	if staged:
		await player.initialized
		if not player.prefs.config.get_value("player", "tutorial_seen", false):
			intro.connect("leaving", func():
				player._show_tutorial(true)
				intro.link_logo(player.tutorial.brand))
		intro.tree_exited.connect(player.finish_intro, CONNECT_DEFERRED)
	intro.finish_loading()
