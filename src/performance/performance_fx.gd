extends RefCounted

signal sends_changed

# Values are stored in display units. Only the instrument path enters this rack.
const GROUPS := ["混响", "回声", "EQ", "合唱", "微光", "立体声"]
# Godot's editor hint starts predelay at 20 ms, but the setter accepts lower
# values; the small room uses 14 ms.
const FIELDS := [
	[["湿声量",0,60,1,"%"],["衰减时间",0.3,5,0.1," s"],["预延迟",0,80,1," ms"],["高频阻尼",0,100,1,"%"]],
	[["湿声量",0,50,1,"%"],["回声间隔",30,1000,5," ms"],["反馈量",0,75,1,"%"],["高频截止",1,16,0.5," kHz"]],
	[["32",-9,9,0.5,""],["100",-9,9,0.5,""],["320",-9,9,0.5,""],["1k",-9,9,0.5,""],["3.2k",-9,9,0.5,""],["10k",-9,9,0.5,""]],
	[["湿声量",0,32,1,"%"],["调制速率",0.1,2,0.1," Hz"],["调制深度",0,4,0.1," ms"],["声部间距",8,32,1," ms"]],
	[["湿声量",0,24,1,"%"],["衰减时间",0.8,5,0.1," s"],["预延迟",20,80,1," ms"],["高频阻尼",20,95,1,"%"]],
	[["声场宽度",50,150,1,"%"],["声道延迟",0,12,0.5," ms"]]
]
const PRESETS := [
	{"小房间":[8,0.7,14,65], "录音室":[10,1.1,20,58], "音乐厅":[12,2.4,34,54], "大教堂":[32,4.3,36,32], "温暖人声":[18,1.8,40,55]},
	{"短促回声":[12,90,8,7], "八分音符":[16,250,24,6], "附点八分":[19,375,26,4.5], "四分音符":[18,500,28,6], "山谷回声":[27,650,48,3.5]},
	{"平直":[0,0,0,0,0,0], "清亮拨弦":[-2,0,-1,0,1.5,0.5], "温暖柔和":[-4,-1.5,-1,-2,-2.5,-3.5], "人声靠前":[-6,-2,-2,1,2,1], "鼓点突出":[-1,3,-2,0,2,0]},
	{"轻柔双奏":[10,0.3,0.8,16], "弦乐重奏":[23,0.4,1.4,18], "流动水波":[14,0.8,1.8,24]},
	{"星尘":[6,1.8,35,68], "月光":[10,3.2,48,58], "极光":[12,3.8,55,57]},
	{"自然舒展":[112,0], "宽阔舞台":[123,0], "近场聚焦":[82,0], "单声道展开":[100,7]}
]
# Storage order is independent of the module bar. Scenes are saved with their name.
const SCENES := {
	"原声直通":[-1,-1,-1,-1,-1,-1],
	"晨光琴房":[0,-1,1,-1,-1,-1],
	"月下双琴":[1,-1,-1,1,-1,0],
	"溪谷回声":[0,2,-1,-1,-1,-1],
	"暮色剧场":[2,-1,2,-1,-1,1],
	"星海微光":[-1,-1,-1,-1,2,0]
}
const BEATS := [0.0,0.5,0.75,1.0,0.25]
const SYNC := ["自由时间","1/8","1/8 ·","1/4","1/16"]
const SEND := &"InstrumentEcho"
const SHIMMER := &"InstrumentShimmer"
var shimmer_bus := -1
var shimmer := AudioEffectReverb.new()
var octave := AudioEffectPitchShift.new()
var chorus := AudioEffectChorus.new()
var stereo := AudioEffectStereoEnhance.new()
var chorus_index := -1
var stereo_index := -1
var shimmering := false
var bus := -1
var send_bus := -1
var eq_index := -1
var room_index := -1
var delay_index := -1
var eq := AudioEffectEQ6.new()
var room := AudioEffectReverb.new()
var delay := AudioEffectDelay.new()
var config: ConfigFile
var bank_id := ""
var state: Dictionary
var bpm := 90.0
var echoing := false

func setup(settings: ConfigFile) -> void:
	config = settings
	bus = AudioServer.get_bus_index("Instruments")
	if bus < 0:
		push_error("缺少 Instruments 音频总线，效果器不启用。")
		return
	for name in [SHIMMER, SEND]:
		var previous := AudioServer.get_bus_index(name)
		if previous >= 0:
			AudioServer.remove_bus(previous)
	send_bus = _send_bus(SEND)
	delay_index = _insert(send_bus, delay)
	shimmer_bus = _send_bus(SHIMMER)
	# One shared octave processor, never one FFT per voice.
	octave.pitch_scale = 2.0
	octave.fft_size = AudioEffectPitchShift.FFT_SIZE_1024
	octave.oversampling = 4
	shimmer.dry = 0.0
	_insert(shimmer_bus, octave)
	_insert(shimmer_bus, shimmer)
	eq_index = _insert(bus, eq)
	chorus_index = _insert(bus, chorus)
	room_index = _insert(bus, room)
	stereo_index = _insert(bus, stereo)


func _send_bus(name: StringName) -> int:
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, name)
	AudioServer.set_bus_send(index, &"Instruments")
	AudioServer.set_bus_mute(index, true)
	return index


func _insert(index: int, effect: AudioEffect) -> int:
	var slot := AudioServer.get_bus_effect_count(index)
	AudioServer.add_bus_effect(index, effect)
	AudioServer.set_bus_effect_enabled(index, slot, false)
	return slot


func dispose() -> void:
	for name in [SHIMMER, SEND]:
		var index := AudioServer.get_bus_index(name)
		if index >= 0:
			AudioServer.remove_bus(index)
	if bus >= 0:
		for i in range(AudioServer.get_bus_effect_count(bus)-1,-1,-1):
			if AudioServer.get_bus_effect(bus,i) in [eq,room,chorus,stereo]:
				AudioServer.remove_bus_effect(bus,i)
	send_bus = -1
	shimmer_bus = -1
	bus = -1
	echoing = false
	shimmering = false

func _scene(index: int) -> Dictionary:
	var result := {"master":index != 0, "scene":index, "scene_name":SCENES.keys()[index], "sync":0, "on":[], "local":[], "values":[]}
	for group in GROUPS.size():
		var preset: int = SCENES.values()[index][group]
		result.on.append(preset >= 0)
		result.local.append(maxi(0,preset))
		result.values.append(PRESETS[group].values()[maxi(0,preset)].duplicate())
		if group == 1 and preset in [1,2,3]:
			result.sync = preset
	return result

func valid(s: Variant) -> bool:
	if not s is Dictionary or not s.get("master") is bool:
		return false
	if not s.get("scene") is int or s.scene < -1 or s.scene >= SCENES.size():
		return false
	if not s.get("sync") is int or s.sync < 0 or s.sync >= BEATS.size():
		return false
	for key in ["on","local","values"]:
		if not s.get(key) is Array or s[key].size() != GROUPS.size():
			return false
	for i in GROUPS.size():
		if not s.on[i] is bool or not s.local[i] is int or s.local[i] < -1 or s.local[i] >= PRESETS[i].size():
			return false
		if not s.values[i] is Array or s.values[i].size() != FIELDS[i].size():
			return false
		for j in FIELDS[i].size():
			var v = s.values[i][j]
			if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v) or v < FIELDS[i][j][1] or v > FIELDS[i][j][2]:
				return false
	return true

func select_bank(id: String) -> void:
	if not bank_id.is_empty():
		return
	bank_id = "global"
	for group in ["fx", "fx_user"]:
		var old = config.get_value(group, bank_id, config.get_value(group, id, {}))
		if old is Dictionary and old.get("on") is Array and old.on.size() in [3,4]:
			# Freeze legacy scenes as heard. Never reinterpret compressor values as chorus.
			var upgraded := _scene(0)
			upgraded.scene = -1
			upgraded.master = old.get("master")
			upgraded.sync = old.get("sync")
			for key in ["on","local","values"]:
				if not old.get(key) is Array or old[key].size() != old.on.size():
					upgraded.clear()
					break
				for i in 3:
					upgraded[key][i] = old[key][i]
			if valid(upgraded):
				old = _scene(0) if old.get("scene") == 0 and not upgraded.on.has(true) else upgraded
		if old is Dictionary and old.get("on") is Array and old.on.size() == GROUPS.size():
			old = old.duplicate(true)
			# Older numeric slots have different sounds. Preserve their actual settings.
			if old.get("scene") is int and old.scene >= 0:
				old.scene = SCENES.keys().find(old.get("scene_name", "原声直通" if old.scene == 0 else ""))
			if old.get("scene") == -1:
				old.erase("scene_name")
			if valid(old):
				for i in GROUPS.size():
					var preset: int = old.local[i]
					if preset >= 0 and old.values[i] != PRESETS[i].values()[preset]:
						old.local[i] = -1
				config.set_value(group, bank_id, old)
	var saved = config.get_value("fx",bank_id,{})
	state = saved.duplicate(true) if valid(saved) else _scene(0)
	if state.scene >= 0 and state != config.get_value("fx_user",bank_id,{}):
		var enabled: bool = state.master
		state = _scene(state.scene)
		state.master = enabled
	apply(true)

func commit(flush := false) -> void:
	if state.scene == -1:
		state.erase("scene_name")
	config.set_value("fx",bank_id,state.duplicate(true))
	apply(flush)

func choose_scene(index: int) -> void:
	if index == SCENES.size():
		var saved = config.get_value("fx_user",bank_id,{})
		if not valid(saved):
			return
		state = saved.duplicate(true)
	else:
		state = _scene(index)
	commit(true)

func choose_local(group: int, index: int) -> void:
	state.local[group] = index
	state.values[group] = PRESETS[group].values()[index].duplicate()
	if group == 1:
		state.sync = index if index in [1,2,3] else 0
	enable(group,true)

func enable(group: int, active: bool) -> void:
	state.on[group] = active
	if active:
		state.master = true
	state.scene = -1
	commit()

func interval() -> float:
	if state.sync == 0:
		return state.values[1][1]
	return roundf(60000.0 * BEATS[state.sync] / bpm)

func _switch(index: int, slot: int, active: bool, flush: bool) -> void:
	var was_active := AudioServer.is_bus_effect_enabled(index, slot)
	if was_active == active and not (active and flush):
		return
	if was_active and (flush or not active):
		# Recreate only on transitions, never on a slider or tempo update.
		var effect := AudioServer.get_bus_effect(index, slot)
		AudioServer.remove_bus_effect(index, slot)
		AudioServer.add_bus_effect(index, effect, slot)
	AudioServer.set_bus_effect_enabled(index, slot, active)


func _space(effect: AudioEffectReverb, values: Array) -> void:
	effect.wet = values[0] * 0.01
	effect.predelay_feedback = 0.0
	effect.predelay_msec = values[2]
	effect.damping = values[3] * 0.01
	# Room size approximates decay time.
	effect.room_size = clampf(1.0 - 0.52 / (values[1]+0.22),0.0,0.96)


func apply(flush := false) -> void:
	if bus < 0 or send_bus < 0:
		return
	var c: Array = state.values[3]
	var light: Array = state.values[4]
	var width: Array = state.values[5]
	var v: Array = state.values[0]
	var d: Array = state.values[1]
	var use_room: bool = state.master and state.on[0] and v[0] > 0
	var use_echo: bool = state.master and state.on[1] and d[0] > 0
	var previous_echo := echoing
	var previous_shimmer := shimmering
	shimmering = state.master and state.on[4] and light[0] > 0
	if not shimmering or flush:
		AudioServer.set_bus_mute(shimmer_bus, true)
	if not use_echo or flush:
		AudioServer.set_bus_mute(send_bus, true)
	echoing = use_echo
	# Wet-only send keeps feedback independent of the original note level.
	delay.dry = 0
	delay.tap1_active = true
	delay.tap2_active = false
	delay.tap1_pan = 0
	delay.tap1_delay_ms = minf(interval(),1500)
	delay.tap1_level_db = linear_to_db(maxf(d[0]*0.01,0.001))
	delay.feedback_active = d[2] > 0
	delay.feedback_delay_ms = delay.tap1_delay_ms
	delay.feedback_level_db = linear_to_db(maxf(d[2]*0.01,0.001))
	delay.feedback_lowpass = d[3]*1000
	_switch(send_bus, delay_index, use_echo, flush)
	AudioServer.set_bus_mute(send_bus,not use_echo)
	for i in 6:
		eq.set_band_gain_db(i,state.values[2][i])
	AudioServer.set_bus_effect_enabled(bus,eq_index,state.master and state.on[2])
	room.dry = 1.0
	_space(room, v)
	_switch(bus, room_index, use_room, flush)
	chorus.dry = 1.0
	chorus.wet = c[0] * 0.01
	for i in 2:
		chorus.set_voice_delay_ms(i, c[3] + 5.0 * i)
		chorus.set_voice_rate_hz(i, c[1] * (1.0 + 0.23 * i))
		chorus.set_voice_depth_ms(i, c[2])
		chorus.set_voice_level_db(i, -6.0)
		chorus.set_voice_pan(i, -0.65 if i == 0 else 0.65)
	_switch(bus, chorus_index, state.master and state.on[3] and c[0] > 0, flush)
	_space(shimmer, light)
	_switch(shimmer_bus, 0, shimmering, flush)
	_switch(shimmer_bus, 1, shimmering, flush)
	AudioServer.set_bus_mute(shimmer_bus, not shimmering)
	stereo.pan_pullout = width[0] * 0.01
	stereo.time_pullout_ms = width[1]
	_switch(bus, stereo_index, state.master and state.on[5] and (width[0] != 100 or width[1] != 0), flush)
	if previous_echo != echoing or previous_shimmer != shimmering:
		sends_changed.emit()
