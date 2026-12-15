extends RefCounted

# Values are stored in display units. Only the instrument path enters this rack.
const GROUPS := ["混响", "回声", "EQ", "压缩"]
# Godot's editor hint starts predelay at 20 ms, but the setter accepts lower
# values; the presets intentionally use 6/12 ms for small rooms.
const FIELDS := [
	[["湿声量",0,60,1,"%"],["衰减时间",0.3,5,0.1," s"],["预延迟",0,80,1," ms"],["高频阻尼",0,100,1,"%"]],
	[["湿声量",0,50,1,"%"],["回声间隔",30,1000,5," ms"],["反馈量",0,75,1,"%"],["高频截止",1,16,0.5," kHz"]],
	[["32",-9,9,0.5,""],["100",-9,9,0.5,""],["320",-9,9,0.5,""],["1k",-9,9,0.5,""],["3.2k",-9,9,0.5,""],["10k",-9,9,0.5,""]],
	[["阈值",-42,-6,1," dB"],["压缩比",1,6,0.1,":1"],["起动时间",1,40,1," ms"],["释放时间",40,500,5," ms"]]
]
const PRESETS := [
	{"小房间":[9,0.6,6,60], "录音室":[14,1.1,12,48], "音乐厅":[22,2.4,23,40], "大教堂":[32,4.3,36,32], "温暖人声":[18,1.8,40,55]},
	{"短促回声":[12,90,8,7], "八分音符":[16,250,24,6], "附点八分":[21,375,35,5], "四分音符":[18,500,28,6], "山谷回声":[27,650,48,3.5]},
	{"平直":[0,0,0,0,0,0], "清亮拨弦":[-3,-1,-2,0,2,2], "温暖柔和":[-2,2,1,0,-1,-2], "人声靠前":[-6,-2,-2,1,2,1], "鼓点突出":[-1,3,-2,0,2,0]},
	{"轻柔均衡":[-20,1.6,18,160], "和弦控制":[-23,2.4,10,130], "柔和人声":[-25,2.1,12,225], "鼓点瞬态":[-18,2.8,28,95]}
]
# Room, delay, EQ, compressor. Keep scene order stable for saved profiles.
const SCENES := {
	"原声直通":[-1,-1,-1,-1],
	"贴耳练习":[0,-1,-1,0],
	"清澈琴房":[1,-1,1,1],
	"空灵音乐厅":[2,2,2,0],
	"教堂独唱":[4,-1,3,2],
	"山谷回响":[3,4,2,-1],
	"节奏鼓组":[0,0,4,3]
}
const BEATS := [0.0,0.5,0.75,1.0,0.25]
const SYNC := ["自由时间","1/8","1/8 ·","1/4","1/16"]
const SEND := &"InstrumentEcho"
var compressor := AudioEffectCompressor.new()
var compression_index := -1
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
var reverberating := false

func setup(settings: ConfigFile) -> void:
	config = settings
	bus = AudioServer.get_bus_index("Instruments")
	if bus < 0:
		push_error("缺少 Instruments 音频总线，效果器不启用。")
		return
	var existing_send := AudioServer.get_bus_index(SEND)
	if existing_send >= 0:
		AudioServer.remove_bus(existing_send)
	# A previous scene may have left its EQ/Reverb on this bus.
	for i in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
		var effect := AudioServer.get_bus_effect(bus, i)
		if effect is AudioEffectEQ6 or effect is AudioEffectReverb or effect is AudioEffectCompressor:
			AudioServer.remove_bus_effect(bus, i)
	AudioServer.add_bus()
	send_bus = AudioServer.bus_count - 1
	AudioServer.set_bus_name(send_bus, SEND)
	AudioServer.set_bus_send(send_bus, &"Instruments")
	AudioServer.add_bus_effect(send_bus,delay)
	delay_index = AudioServer.get_bus_effect_count(send_bus) - 1
	AudioServer.add_bus_effect(bus,eq)
	eq_index = AudioServer.get_bus_effect_count(bus) - 1
	AudioServer.add_bus_effect(bus,compressor)
	compression_index = AudioServer.get_bus_effect_count(bus) - 1
	AudioServer.set_bus_effect_enabled(bus,compression_index,false)
	AudioServer.add_bus_effect(bus,room)
	room_index = AudioServer.get_bus_effect_count(bus) - 1
	AudioServer.set_bus_effect_enabled(bus,eq_index,false)
	AudioServer.set_bus_effect_enabled(bus,room_index,false)

func dispose() -> void:
	var send := AudioServer.get_bus_index(SEND)
	if send >= 0:
		AudioServer.remove_bus(send)
	if bus >= 0:
		for i in range(AudioServer.get_bus_effect_count(bus)-1,-1,-1):
			if AudioServer.get_bus_effect(bus,i) in [eq,room,compressor]:
				AudioServer.remove_bus_effect(bus,i)
	send_bus = -1
	bus = -1
	eq_index = -1
	room_index = -1
	delay_index = -1
	echoing = false
	reverberating = false

func _scene(index: int) -> Dictionary:
	var result := {"master":index != 0, "scene":index, "sync":0, "on":[], "local":[], "values":[]}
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
		if old is Dictionary and old.get("on") is Array and old.on.size() == 3:
			var upgraded := _scene(0)
			for key in ["on","local","values"]:
				if old.get(key) is Array and old[key].size() == 3:
					old[key].append(upgraded[key][3])
			if valid(old):
				config.set_value(group, bank_id, old)
		if not config.has_section_key(group, bank_id):
			var legacy = config.get_value(group, id, {})
			if valid(legacy):
				config.set_value(group, bank_id, legacy.duplicate(true))
	var saved = config.get_value("fx",bank_id,{})
	state = saved.duplicate(true) if valid(saved) else _scene(0)
	if state.scene >= 0 and state != config.get_value("fx_user",bank_id,{}):
		var enabled: bool = state.master
		state = _scene(state.scene)
		state.master = enabled
	apply(true)

func commit() -> void:
	config.set_value("fx",bank_id,state.duplicate(true))
	apply()

func choose_scene(index: int) -> void:
	if index == SCENES.size():
		var saved = config.get_value("fx_user",bank_id,{})
		if not valid(saved):
			return
		state = saved.duplicate(true)
	else:
		state = _scene(index)
	commit()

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

func _clear_tail(index: int, slot: int, effect: AudioEffect, send: bool) -> void:
	if index < 0 or slot < 0:
		return
	# Delay lives on its own wet-only bus, so muting it makes a rebuild silent.
	# Reverb shares the Instruments bus: zero its wet path before rebuilding.
	if send:
		AudioServer.set_bus_mute(index, true)
	else:
		room.wet = 0.0
	AudioServer.remove_bus_effect(index,slot)
	AudioServer.add_bus_effect(index,effect,slot)

func apply(flush := false) -> void:
	if bus < 0 or send_bus < 0:
		return
	var c: Array = state.values[3]
	compressor.threshold = c[0]
	compressor.ratio = c[1]
	compressor.attack_us = c[2] * 1000.0
	compressor.release_ms = c[3]
	compressor.gain = 0.0
	AudioServer.set_bus_effect_enabled(bus, compression_index, state.master and state.on[3])
	var v: Array = state.values[0]
	var d: Array = state.values[1]
	var use_room: bool = state.master and state.on[0] and v[0] > 0
	var use_echo: bool = state.master and state.on[1] and d[0] > 0
	if echoing and (not use_echo or flush):
		_clear_tail(send_bus,delay_index,delay,true)
	if reverberating and (not use_room or flush):
		_clear_tail(bus,room_index,room,false)
	echoing = use_echo
	reverberating = use_room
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
	AudioServer.set_bus_mute(send_bus,not use_echo)
	for i in 6:
		eq.set_band_gain_db(i,state.values[2][i])
	AudioServer.set_bus_effect_enabled(bus,eq_index,state.master and state.on[2])
	room.dry = 1.0
	room.wet = v[0]*0.01
	room.predelay_feedback = 0.0
	room.predelay_msec = v[2]
	room.damping = v[3]*0.01
	# Godot exposes room size rather than a calibrated RT60.
	room.room_size = clampf(1.0 - 0.52 / (v[1]+0.22),0.0,0.96)
	AudioServer.set_bus_effect_enabled(bus,room_index,use_room)
