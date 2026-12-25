class_name HazardLook
extends Node3D
## 一個會動的機關的樣子。大小和位置全部問 Hazard，這裡只管畫，不判定任何事。
##
## 整個疊在鐵絲和環上面。每個零件是一片板子，做好就不再動網格，每一格只換位置和角度。
## 紅色的部分（連深色的邊）就是會碰到的範圍。怎麼畫寫在三個 hazard_*.gdshader。

## 每個 shader 裡的零件，順序要跟 shader 開頭那幾個數字一樣
enum WheelPart { SHADE, TRACK, ARM, PIVOT, TYRE }
enum PusherPart { SHADE, TRACK, HEAD, SOCKET }
enum GatePart { SHADE, GROOVE, ARCS }

const WHEEL_SHADER := preload("res://features/hazards/hazard_wheel.gdshader")
const PUSHER_SHADER := preload("res://features/hazards/hazard_pusher.gdshader")
const GATE_SHADER := preload("res://features/hazards/hazard_gate.gdshader")
## 機關比鐵絲離牆更遠，影子偏得比鐵絲的影子多
const SHADOW_SHIFT := Vector2(7.0, -11.0) * StageLook.SCREEN_PIXEL
## 吊臂盪 1 度，輪子自己再多轉幾度
const WHEEL_SPIN := 3.2
## 板子比畫的東西多留這麼寬，平滑的邊和暈開的影子才不會被切掉
const EDGE_SPARE := 2.0 * StageLook.SCREEN_PIXEL
const BLUR_SPARE := 10.0 * StageLook.SCREEN_PIXEL
## 吊臂的頂端、黃銅軸、黃銅座畫到離原點多遠，要蓋得住 shader 裡的大小
const ARM_TOP := 21.0 * StageLook.SCREEN_PIXEL
const PIVOT_HALF := 10.0 * StageLook.SCREEN_PIXEL
const SOCKET_HALF := 24.0 * StageLook.SCREEN_PIXEL
const DOT_HALF := 2.0 * StageLook.SCREEN_PIXEL

var _hazard: Hazard
var _shader: Shader
## 每一種 shader 要的大小，單位是設計稿的像素（角度是弧度）
var _sizes: Dictionary[StringName, float] = {}
## 會動的零件和它的影子。輪子只有滾輪有。
var _mover: MeshInstance3D
var _shade: MeshInstance3D
var _tyre: MeshInstance3D


func _init(hazard: Hazard) -> void:
	_hazard = hazard
	match hazard.kind:
		Hazard.WHEEL:
			_build_wheel()
		Hazard.PUSHER:
			_build_pusher()
		_:
			_build_gate()
	show_at(0.0)


## 每一格叫：擺到第 seconds 秒的樣子。
func show_at(seconds: float) -> void:
	if _hazard.kind == Hazard.PUSHER:
		var front := _hazard.head_x(seconds)
		_mover.position.x = front
		_shade.position.x = front + SHADOW_SHIFT.x
		return
	var angle := _hazard.angle_at(seconds)
	_mover.rotation.z = angle
	_shade.rotation.z = angle
	if _hazard.kind == Hazard.WHEEL:
		_put(_tyre, _hazard.wheel_center(seconds))
		_tyre.rotation.z = angle * (1.0 + WHEEL_SPIN)


func _build_wheel() -> void:
	var reach := _hazard.reach
	var radius := Hazard.WHEEL_RADIUS
	_shader = WHEEL_SHADER
	_sizes = {
		&"reach": reach / StageLook.SCREEN_PIXEL,
		&"spread": _hazard.spread,
		&"radius": radius / StageLook.SCREEN_PIXEL,
	}
	var hanging := Rect2(-radius, -reach - radius, radius * 2.0, reach + radius + ARM_TOP)
	var swing := _square(reach + DOT_HALF)
	_shade = _add_part(WheelPart.SHADE, StageLook.LAYER_HAZARD_SHADOW, hanging.grow(BLUR_SPARE))
	_add_part(WheelPart.TRACK, StageLook.LAYER_HAZARD_BACK, swing)
	_mover = _add_part(WheelPart.ARM, StageLook.LAYER_HAZARD, hanging)
	_add_part(WheelPart.PIVOT, StageLook.LAYER_HAZARD_FRONT, _square(PIVOT_HALF))
	_tyre = _add_part(WheelPart.TYRE, StageLook.LAYER_HAZARD_FRONT, _square(radius))
	_put(_shade, _hazard.spot + SHADOW_SHIFT)


func _build_pusher() -> void:
	var tall := Hazard.HEAD_HALF_HEIGHT
	_shader = PUSHER_SHADER
	_sizes = {
		&"home": Hazard.HEAD_HOME / StageLook.SCREEN_PIXEL,
		&"reach": _hazard.reach / StageLook.SCREEN_PIXEL,
		&"head_depth": Hazard.HEAD_DEPTH / StageLook.SCREEN_PIXEL,
		&"head_half": tall / StageLook.SCREEN_PIXEL,
	}
	# 桿子一路往牆外畫，寬螢幕才看不到斷頭
	var long := StageLook.WIDEST_VIEW
	var pushing := Rect2(-long, -tall, long, tall * 2.0)
	var travel := Rect2(0.0, -DOT_HALF, _hazard.reach, DOT_HALF * 2.0)
	_shade = _add_part(PusherPart.SHADE, StageLook.LAYER_HAZARD_SHADOW, pushing.grow(BLUR_SPARE))
	var track := _add_part(PusherPart.TRACK, StageLook.LAYER_HAZARD_BACK, travel)
	_mover = _add_part(PusherPart.HEAD, StageLook.LAYER_HAZARD, pushing)
	var socket := _add_part(PusherPart.SOCKET, StageLook.LAYER_HAZARD_FRONT, _square(SOCKET_HALF))
	for board: MeshInstance3D in [_shade, track, _mover, socket]:
		# shader 裡 +x 是往畫面裡伸，右邊牆上的要左右翻過來
		board.scale.x = -_hazard.side
		board.position.x = Hazard.WALL_X * _hazard.side
	_shade.position.y += SHADOW_SHIFT.y


func _build_gate() -> void:
	var outer := _hazard.reach + Hazard.GATE_HALF_BAND
	_shader = GATE_SHADER
	_sizes = {
		&"reach": _hazard.reach / StageLook.SCREEN_PIXEL,
		&"half_arc": (PI - _hazard.spread) * 0.5,
		&"half_band": Hazard.GATE_HALF_BAND / StageLook.SCREEN_PIXEL,
	}
	var area := _square(outer)
	_shade = _add_part(GatePart.SHADE, StageLook.LAYER_HAZARD_SHADOW, area.grow(BLUR_SPARE))
	_add_part(GatePart.GROOVE, StageLook.LAYER_HAZARD_BACK, area)
	_mover = _add_part(GatePart.ARCS, StageLook.LAYER_HAZARD, area)
	_put(_shade, _hazard.spot + SHADOW_SHIFT)


## 做一片只畫 part 的板子，擺在機關的 spot 上。area 是它畫的東西占多大（公尺）。
func _add_part(part: int, layer: int, area: Rect2) -> MeshInstance3D:
	var paint := StageLook.new_paint(_shader, layer)
	paint.set_shader_parameter("part", part)
	paint.set_shader_parameter("screen_pixel", StageLook.SCREEN_PIXEL)
	for size_name: StringName in _sizes:
		paint.set_shader_parameter(size_name, _sizes[size_name])
	var board := StageLook.new_board(area.grow(EDGE_SPARE), paint)
	_put(board, _hazard.spot)
	add_child(board)
	return board


static func _put(board: MeshInstance3D, spot: Vector2) -> void:
	board.position = Vector3(spot.x, spot.y, 0.0)


static func _square(half: float) -> Rect2:
	return Rect2(-half, -half, half * 2.0, half * 2.0)
