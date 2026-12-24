class_name RingLook
extends Node3D
## 環的樣子：套在鐵絲上、從側面看的厚黃銅圈。前半圈在鐵絲前面，後半圈被鐵絲擋住。
##
## 長軸方向的洞就是判定用的那個洞（resize 給的）。圈比判定用的厚，多出來的全部加在外面，
## 只是樣子：外緣稍微蓋到旁邊的鐵絲不算碰到，判定還是用 RingController.THICKNESS。
## 怎麼畫寫在 ring.gdshader，照 .vibe/設計稿/洞洞板/Ring-2.dc.html。

const SHADER := preload("res://features/ring/ring.gdshader")
## 圈那一條畫多寬（公尺），設計稿的 8 像素
const BAND := 8.0 * StageLook.DESIGN_PIXEL
## 短軸是長軸的幾成：圈其實是正圓，稍微轉向鏡頭才看起來是橢圓
const SQUASH := 9.03 / 16.7
## 畫圈的板子一半寬，要蓋得住整圈光暈
const BOARD_HALF := 0.62
## 影子那條橢圓切成幾段
const SHADOW_STEPS := 40
## 光暈每秒往目標亮度靠近的快慢
const GLOW_FADE_SPEED := 8.0
const GLOW_HELD := 0.65
const GLOW_HURT := 0.8
## 碰到的時候環抖一下：抖多遠（公尺）、多久、每秒來回的快慢（弧度）
const SHAKE_REACH := 0.05
const SHAKE_SECONDS := 0.35
const SHAKE_SPEED := 70.0
const NORMAL_COLORS: Dictionary[StringName, Color] = {
	&"line_color": Color("3a2206"),
	&"body_color": Color("f5b52e"),
	&"light_color": Color("fff0b8"),
	&"glow_color": Color("ffb530"),
}
const HURT_COLORS: Dictionary[StringName, Color] = {
	&"line_color": Color("6e0d10"),
	&"body_color": Color("ff4348"),
	&"light_color": Color("ffd0cc"),
	&"glow_color": Color("ff4348"),
}

var _inner_radius := RingController.INNER_RADIUS
var _hoop: Node3D
var _back_paint: ShaderMaterial
var _front_paint: ShaderMaterial
var _shadow: MeshInstance3D
var _glow := 0.0
var _glow_wanted := 0.0
var _is_hurt := false
var _shake_left := 0.0


func _ready() -> void:
	_hoop = Node3D.new()
	add_child(_hoop)
	_back_paint = StageLook.new_paint(SHADER, StageLook.LAYER_RING_BACK)
	_front_paint = StageLook.new_paint(SHADER, StageLook.LAYER_RING_FRONT)
	_front_paint.set_shader_parameter("is_front", true)
	var area := Rect2(-BOARD_HALF, -BOARD_HALF, BOARD_HALF * 2.0, BOARD_HALF * 2.0)
	for paint: ShaderMaterial in [_back_paint, _front_paint]:
		paint.set_shader_parameter("band", BAND)
		paint.set_shader_parameter("squash", SQUASH)
		_hoop.add_child(StageLook.new_board(area, paint))
	_shadow = StageLook.new_shadow(PackedVector3Array())
	add_child(_shadow)
	_fit_hoop()
	_paint_hoop(NORMAL_COLORS)


func _process(delta: float) -> void:
	_glow = move_toward(_glow, _glow_wanted, GLOW_FADE_SPEED * delta)
	_back_paint.set_shader_parameter("glow_strength", _glow)
	_shake_left = maxf(_shake_left - delta, 0.0)
	var shake := SHAKE_REACH * sin(_shake_left * SHAKE_SPEED) * _shake_left / SHAKE_SECONDS
	_hoop.position = _hoop.basis.y * shake


## 把環轉到長軸朝 axis（判定用的那一個方向）。
func aim(axis: Vector3) -> void:
	_hoop.rotation.z = atan2(axis.y, axis.x) - PI * 0.5
	# 影子跟著環轉，但永遠落在畫面的右下方，所以只轉自己、不轉位置
	_shadow.rotation.z = _hoop.rotation.z


## 洞的半徑變了才重做。沒變就什麼都不做，所以每一格都可以叫。
func resize(inner_radius: float) -> void:
	if is_equal_approx(inner_radius, _inner_radius):
		return
	_inner_radius = inner_radius
	_fit_hoop()


## 平常沒有光暈，按住有一圈金光，碰到變紅抖一下。
func show_state(is_held: bool, is_hurt: bool) -> void:
	_glow_wanted = GLOW_HELD if is_held else 0.0
	if is_hurt:
		_glow_wanted = GLOW_HURT
	if is_hurt == _is_hurt:
		return
	_is_hurt = is_hurt
	_shake_left = SHAKE_SECONDS if is_hurt else 0.0
	_paint_hoop(HURT_COLORS if is_hurt else NORMAL_COLORS)


func _paint_hoop(colors: Dictionary[StringName, Color]) -> void:
	for part: StringName in colors:
		_back_paint.set_shader_parameter(part, colors[part])
		_front_paint.set_shader_parameter(part, colors[part])


## 圈和影子照現在的洞重做。
func _fit_hoop() -> void:
	_back_paint.set_shader_parameter("inner_radius", _inner_radius)
	_front_paint.set_shader_parameter("inner_radius", _inner_radius)
	var long_half := _inner_radius + BAND * 0.5
	var points := PackedVector3Array()
	for index: int in range(SHADOW_STEPS + 1):
		var angle := TAU * float(index) / float(SHADOW_STEPS)
		points.append(Vector3(cos(angle) * long_half * SQUASH, sin(angle) * long_half, 0.0))
	_shadow.mesh = WireMesh.build_shadow(
		points, StageLook.SHADOW_HALF_WIDTH, StageLook.SHADOW_RIDGE
	)
