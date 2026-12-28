extends RefCounted

# Ownership lasts until release, including when another finger is playing.
var active := {}
var controls := {}

func begin(source: String, control: bool) -> void:
	active[source] = true
	if control:
		capture_control(source)

func has_pointer(source: String) -> bool:
	return active.has(source)

func capture_control(source: String) -> void:
	controls[source] = true

func can_slide(source: String) -> bool:
	return active.has(source) and not controls.has(source)

func release(source: String) -> void:
	active.erase(source)
	controls.erase(source)

func clear() -> void:
	active.clear()
	controls.clear()
