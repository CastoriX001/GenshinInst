extends RefCounted

const PATH := "user://performance.cfg"
const DEFAULT_KEYS := "QWERTYUASDFGHJZXCVBNM"
const PITCH_DEFAULTS := "[-0=] "
var options := {
	"diameter": ["琴键大小", 30, 96, 55],
	"horizontal": ["横向间距", 42, 158, 84],
	"vertical": ["纵向间距", 42, 138, 67],
	"x": ["左右偏移", -280, 280, 0],
	"y": ["上下偏移", -160, 160, 0],
}
const SPECIAL_KEYS := {
	KEY_SPACE: "空格", KEY_ENTER: "回车", KEY_TAB: "Tab", KEY_BACKSPACE: "退格",
	KEY_LEFT: "左", KEY_UP: "上", KEY_RIGHT: "右", KEY_DOWN: "下",
	KEY_INSERT: "Ins", KEY_DELETE: "Del", KEY_HOME: "Home", KEY_END: "End",
	KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn",
	KEY_KP_ENTER: "N回", KEY_KP_ADD: "N+", KEY_KP_SUBTRACT: "N-",
	KEY_KP_MULTIPLY: "N*", KEY_KP_DIVIDE: "N/", KEY_KP_PERIOD: "N.",
	KEY_SHIFT: "Shift", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_META: "Cmd",
}
var keys := letter_codes(DEFAULT_KEYS + PITCH_DEFAULTS)
# Keep the legacy 21 notes + 6 controls and the score alphabet independent.
const SHARP_DEFAULTS := "12IOP45KL;78,./"
var sharp_keys := letter_codes(SHARP_DEFAULTS)
var bank_keys := PackedInt32Array([KEY_LEFT, KEY_RIGHT])
var direct_enabled := true
var values := {}
var config := ConfigFile.new()

func _init() -> void:
	_migrate_legacy_user_data()
	if config.load(PATH) != OK:
		config.clear()
	if config.has_section_key("player", "uid"):
		config.erase_section_key("player", "uid")
	var default_margin := 0
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var width := DisplayServer.screen_get_size().x
		var inset := maxi(safe.position.x, width - safe.end.x) if safe.size.x > 0 else 0
		default_margin = clampi(ceili(100.0 * inset / maxi(1, width)), 5, 16)
	options["safe_margin"] = ["安全边距", 0, 16, default_margin]
	for name in options:
		var limits: Array = options[name]
		values[name] = number(name, limits[1], limits[2], limits[3])
	if not config.has_section_key("player", "safe_margin") and config.has_section_key("player", "safe_edges"):
		values.safe_margin = maxi(5, default_margin) if config.get_value("player", "safe_edges") else 0
	_load_bindings()

func _load_bindings() -> void:
	var saved_banks = config.get_value("player", "bank_keys", bank_keys)
	if saved_banks is PackedInt32Array and saved_banks.size() == 2:
		bank_keys = saved_banks.duplicate()
	var extra = config.get_value("player", "sharp_keys", sharp_keys)
	if extra is PackedInt32Array and extra.size() == 15:
		for i in extra.size():
			if valid_key(extra[i]) and extra[i] != KEY_SHIFT and extra.count(extra[i]) == 1:
				sharp_keys[i] = extra[i]
			else:
				sharp_keys[i] = 0
	direct_enabled = config.get_value("player", "direct_enabled", true) != false
	var saved = config.get_value("player", "keys", DEFAULT_KEYS)
	if saved is String:
		saved = letter_codes(saved)
	if saved is PackedInt32Array and saved.size() in [21, 26, keys.size()]:
		for code in saved:
			if not valid_key(code) or (saved.size() >= 26 and code in saved.slice(21) and saved.count(code) != 1):
				return
		# Preserve old note bindings even if they already use a pitch shortcut.
		if saved.size() == 21:
			var pitch_codes := letter_codes(PITCH_DEFAULTS)
			var used := {}
			for code in saved:
				used[code] = true
			var available := letter_codes(PITCH_DEFAULTS + "123456789")
			for letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
				available.append(letter.unicode_at(0))
			for code in pitch_codes:
				var target := code
				if used.has(target):
					target = -1
					for fallback in available:
						if not used.has(fallback) and fallback not in pitch_codes:
							target = fallback
							break
					if target < 0:
						for fallback in range(KEY_F1, KEY_F24 + 1):
							if not used.has(fallback):
								target = fallback
								break
					if target < 0:
						return
				used[target] = true
				saved.append(target)
		if saved.size() == 26:
			for candidate in [KEY_SPACE, KEY_TAB, KEY_ENTER, KEY_SHIFT] + range(KEY_F1, KEY_F24 + 1):
				if candidate not in saved:
					saved.append(candidate)
					break
		keys = saved

func bank_code(index: int) -> int:
	var code := bank_keys[index]
	if not valid_key(code) or code in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META] or code in keys or code in sharp_keys or bank_keys.count(code) > 1:
		return 0
	return code

func bind_bank(index: int, code: int) -> bool:
	var old := bank_keys[index]
	bank_keys[index] = code
	if not bank_code(index):
		bank_keys[index] = old
		return false
	return true

func direct_code(index: int) -> int:
	var code := sharp_keys[index]
	return code if direct_enabled and code not in keys else 0

func bind_sharp(index: int, code: int) -> bool:
	if code == KEY_SHIFT or code in keys or not valid_key(code):
		return false
	var other := sharp_keys.find(code)
	if other >= 0 and other != index:
		return false
	sharp_keys[index] = code
	return true

func pads_for(code: int) -> Array[int]:
	var result: Array[int] = []
	for pad in 21:
		if keys[pad] == code:
			result.append(pad)
	return result

func bind_key(pad: int, code: int) -> bool:
	if not valid_key(code):
		return false
	for i in keys.size():
		if i != pad and (i >= 21 or pad >= 21) and code == keys[i]:
			return false
	keys[pad] = code
	return true

func _migrate_legacy_user_data() -> void:
	# The app was renamed from 风物之诗琴 to GenshinInst. Keep desktop
	# settings and the imported background when the new user dir is empty.
	if FileAccess.file_exists(PATH):
		return
	var new_dir := OS.get_user_data_dir()
	var old_dir := new_dir.get_base_dir().path_join("风物之诗琴")
	if not DirAccess.dir_exists_absolute(old_dir):
		return
	DirAccess.make_dir_recursive_absolute(new_dir)
	var old_config := old_dir.path_join("performance.cfg")
	if FileAccess.file_exists(old_config):
		DirAccess.copy_absolute(old_config, ProjectSettings.globalize_path(PATH))
	var old_background := old_dir.path_join("background.png")
	if FileAccess.file_exists(old_background) and not FileAccess.file_exists("user://background.png"):
		DirAccess.copy_absolute(old_background, ProjectSettings.globalize_path("user://background.png"))

static func letter_codes(letters: String) -> PackedInt32Array:
	var codes := PackedInt32Array()
	for letter in letters:
		codes.append(letter.unicode_at(0))
	return codes

func valid_key(code: int) -> bool:
	return (code in SPECIAL_KEYS or (KEY_F1 <= code and code <= KEY_F24)
		or (KEY_KP_0 <= code and code <= KEY_KP_9)
		or (KEY_A <= code and code <= KEY_Z) or (KEY_0 <= code and code <= KEY_9)
		or code in [KEY_MINUS, KEY_EQUAL, KEY_BRACKETLEFT, KEY_BRACKETRIGHT,
			KEY_BACKSLASH, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_COMMA,
			KEY_PERIOD, KEY_SLASH, KEY_QUOTELEFT])

func key_label(code: int) -> String:
	if code in SPECIAL_KEYS:
		return tr(SPECIAL_KEYS[code])
	if KEY_KP_0 <= code and code <= KEY_KP_9:
		return "N%d" % (code - KEY_KP_0)
	if KEY_F1 <= code and code <= KEY_F24:
		return OS.get_keycode_string(code)
	return String.chr(code)

func number(name: String, low: int, high: int, fallback: int) -> int:
	var stored = config.get_value("player", name, fallback)
	return clampi(stored, low, high) if stored is int else fallback

func _store_bindings() -> void:
	config.set_value("player", "bank_keys", bank_keys)
	config.set_value("player", "keys", keys)
	config.set_value("player", "sharp_keys", sharp_keys)
	config.set_value("player", "direct_enabled", direct_enabled)

func save(bank: String, pitch: int, volume: int) -> Error:
	for name in values:
		config.set_value("player", name, values[name])
	_store_bindings()
	if config.has_section_key("player", "solo"):
		config.erase_section_key("player", "solo")
	if config.has_section_key("player", "extra_keys"):
		config.erase_section_key("player", "extra_keys")
	config.set_value("player", "bank", bank)
	config.set_value("player", "pitch", pitch)
	config.set_value("player", "volume", volume)
	var temp := PATH + ".tmp"
	var result := config.save(temp)
	if result != OK:
		return result
	return DirAccess.rename_absolute(temp, PATH)
