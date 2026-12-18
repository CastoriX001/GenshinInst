extends Control

signal leaving

var welcome_logo: TextureRect
var transfer := 0.0

const TITLE := preload("res://art/boot/title_layers.svg")
const GLYPHS := [[0, 484, 78], [484, 234, 529], [718, 278, 743], [996, 282, 981], [1278, 286, 1183], [1564, 134, 1459], [1698, 375, 1553]]
const FONT := preload("res://zh-cn.ttf")
const NOTICE := [
	"GenshinInst 是基于《原神》乐器演奏玩法创作的玩家二次创作项目，属于非官方、非盈利性质的开源项目，",
	"与米哈游及其关联方无任何官方关系。项目仅用于学习、交流与分享，相关游戏名称、音频、美术及素材版权均归原权利人所有。"
]
const NOTICE_EN := [
	"GenshinInst is a free, open-source fan project inspired by the instruments in Genshin Impact.",
	"It is for learning and sharing and has no official connection to miHoYo or its affiliates.",
	"All game names, audio, artwork and other assets belong to their respective owners."
]
var english := false
var elapsed := 0.0
var loaded := false
var closing := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 100
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func finish_loading() -> void:
	loaded = true
	if DisplayServer.get_name() == "headless":
		queue_free()

func _process(delta: float) -> void:
	elapsed += minf(delta, 0.05) * 1.58
	if elapsed < 2.65:
		queue_redraw()
	if loaded and not closing and elapsed >= 2.86:
		closing = true
		leaving.emit()
		var exit := create_tween()
		if welcome_logo:
			exit.tween_method(_transfer_logo, 0.0, 1.0, 0.62)
			exit.tween_callback(func(): welcome_logo.self_modulate.a = 1.0)
		else:
			exit.tween_property(self, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_SINE)
		exit.tween_callback(queue_free)
		set_process(false)

func link_logo(logo: TextureRect) -> void:
	welcome_logo = logo
	welcome_logo.self_modulate.a = 0.0


func _transfer_logo(t: float) -> void:
	transfer = t
	queue_redraw()


func _piece(region: Rect2, point: Vector2, opacity: float, zoom := 1.0, angle := 0.0) -> void:
	if opacity <= 0:
		return
	var s := minf(size.x/1920.0, size.y/1080.0) * 0.435
	draw_set_transform(size/2 + (point - Vector2(1044,388)) * s, angle, Vector2.ONE * s * zoom)
	draw_texture_rect_region(TITLE, Rect2(-region.size/2, region.size), region, Color(1,1,1,opacity * (1.0 - smoothstep(0.0, 0.58, transfer))))

func _draw() -> void:
	var fade := smoothstep(0.0, 0.58, transfer)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 1.0 - fade))
	if transfer > 0.0:
		# Crossfade the finished atlas into the white mark before lifting it.
		var logo_size := welcome_logo.texture.get_size()
		var home := welcome_logo.get_global_rect()
		var zoom := minf(size.x / 1920.0, size.y / 1080.0) * 0.435
		var fit := minf(home.size.x / logo_size.x, home.size.y / logo_size.y)
		var lift := smoothstep(0.56, 1.0, transfer)
		var extent := logo_size * lerpf(zoom, fit, lift)
		var center := (size * 0.5).lerp(get_global_transform().affine_inverse() * home.get_center(), lift)
		draw_texture_rect(welcome_logo.texture, Rect2(center - extent * 0.5, extent), false, Color(1,1,1,fade))
		if fade >= 1.0:
			return
	# Write the orbit from left to right. The note leads the stroke, then settles.
	var u := smoothstep(0.03, 1.12, elapsed)
	var x := lerpf(685, 1346, u)
	var edge := lerpf(x, 1460, smoothstep(1.05,1.31,elapsed))
	var orbit := Rect2(680, 780, edge-680, 160)
	_piece(orbit, orbit.get_center()-Vector2(0,670), smoothstep(0.05,0.3,elapsed))
	var note := Vector2(x, 147 + 0.00078 * (x - 1050) * (x - 1050) - 68 * u)
	_piece(Rect2(1299,1016,99,123), note, smoothstep(0,0.19,elapsed), 1.0, -0.36 * sin(u*PI))
	var star := smoothstep(0.44, 0.86, elapsed)
	_piece(Rect2(996,976,142,159), Vector2(1067,125), star, star + 0.22*sin(star*PI), (star-1)*0.58)
	# Separate atlas cells let overlapping serifs settle independently.
	for i in GLYPHS.size():
		var cell: Array = GLYPHS[i]
		var region := Rect2(cell[0], 80, cell[1], 516)
		var t := clampf((elapsed - 0.21 - 0.111*i) / 0.72, 0, 1)
		var lift := 86.0 * pow(1.0 - t, 3) - 9.0 * sin(t*PI)
		var center := Vector2(cell[2] + cell[1]*0.5, 338 + lift)
		_piece(region, center, smoothstep(0,0.64,t), 1.0-0.09*(1-t)*(1-t), (i-3)*0.025*(1-t)*(1-t))
	var unit_scale := minf(size.x/1920.0, size.y/1080.0) * 0.435
	draw_set_transform(size/2 - Vector2(1044,388)*unit_scale, 0, Vector2.ONE*unit_scale)
	for i in 5:
		var t := clampf((elapsed - 1.21 - 0.055*i)/0.68,0,1)
		var sx := 1054.0 + i * 16.5
		var top: float = [360,370,380,395,406][i]
		var bottom: float = [515,525,525,519,516][i]
		var line := PackedVector2Array()
		for j in 13:
			var fraction := j/12.0
			var sway := 9*sin(t*TAU*3)*pow(1-t,2)*sin(fraction*PI)
			line.append(Vector2(sx+sway,lerpf(top,bottom,fraction*smoothstep(0,0.32,t))))
		if t > 0:
			draw_polyline(line,Color(0.34,0.37,0.39,smoothstep(0,0.18,t) * (1.0 - fade)),maxf(2.6,0.60/unit_scale),true)
	# A short burst around the star follows the passing note.
	var bloom := clampf((elapsed-0.53)/0.66,0,1)
	if bloom > 0 and bloom < 1:
		for i in 8:
			var dir := Vector2.from_angle(i*PI/4+0.15)
			var start := Vector2(1067,125)+dir*(42+76*bloom)
			draw_line(start,start+dir*32*sin(PI*bloom),Color(0.76,0.57,0.29,sin(PI*bloom)),4,true)
	for side in [-1,1]:
		var sub := smoothstep(1.55, 2.02, elapsed)
		var width := 820*sub
		if width > 0:
			var half := Rect2(1062-width if side < 0 else 1062,600,width,76)
			_piece(half,half.get_center()-Vector2(0,30-14*(1-sub)),sub)
	draw_set_transform(Vector2.ZERO)
	var alpha := smoothstep(2.03, 2.53, elapsed) * (1.0 - fade)
	if alpha > 0:
		var unit := minf(size.x/1920.0, size.y/1080.0)
		var points := maxi(10, roundi(unit*24))
		var lines := NOTICE_EN if english else NOTICE
		var widest := 0.0
		for line in lines:
			widest = maxf(widest, FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x)
		points = maxi(1, floori(points * minf(1.0, size.x * 0.92 / maxf(1, widest))))
		for i in lines.size():
			var y := size.y - (47 + 40 * (lines.size() - i - 1)) * unit
			draw_string(FONT, Vector2(0,y), lines[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, points, Color(0.4,0.4,0.4,alpha))
