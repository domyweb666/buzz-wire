class_name RingController
extends Node3D
## 環。手指在畫面上拖多少，環就在畫面上跟著移多少。
##
## 這裡只記「手指這一格拖了幾個像素」，環實際放在哪裡、朝哪個方向由 Game 決定。
## 環套在鐵絲上、從側面看：長軸垂直於鐵絲，鐵絲從洞的中間穿過去。樣子在 RingLook。

signal pressed

## 開局時洞的半徑，之後越走越小，見 DifficultyCurve。
## 鐵絲在正中間時，離上下內緣各 0.195 公尺（畫面上 19.5 像素）。
const INNER_RADIUS := 0.26
## 環那一圈本身多粗（半徑）
const THICKNESS := 0.025
## 開局時環的兩端最外緣離環心多遠。全長 0.62 公尺，大約是畫面高度的 9%。
const OUTER_RADIUS := INNER_RADIUS + THICKNESS * 2.0

var _is_held := false
var _finger_on_screen := Vector2.ZERO
var _pending_drag := Vector2.ZERO
var _is_hurt := false
var _look: RingLook


func _ready() -> void:
	_look = RingLook.new()
	add_child(_look)


## 拖動和放開用 _input 收：手指滑過按鈕時，按鈕會把事件攔下來，_unhandled_input 收不到。
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.index == 0 and not touch.pressed:
			_set_held(false)
	elif event is InputEventScreenDrag and _is_held:
		var drag := event as InputEventScreenDrag
		if drag.index == 0:
			_pending_drag += drag.position - _finger_on_screen
			_finger_on_screen = drag.position


## 按下只收沒被按鈕攔下的：點到按鈕不算按住環。
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_on_touch(event as InputEventScreenTouch)


func release() -> void:
	_set_held(false)
	_pending_drag = Vector2.ZERO


func center() -> Vector3:
	return position


## 從上次問到現在，手指在畫面上拖了多少像素。問完就歸零。
func take_drag_pixels() -> Vector2:
	var drag_pixels := _pending_drag
	_pending_drag = Vector2.ZERO
	return drag_pixels


## axis 是環的長軸方向，要給判定用的那一個（RingWalk 算的），畫的才會跟判的一樣。
func place(new_center: Vector3, axis: Vector3) -> void:
	position = new_center
	_look.aim(axis)


func is_held() -> bool:
	return _is_held


## 洞的半徑要給判定用的那一個。
func resize(inner_radius: float) -> void:
	_look.resize(inner_radius)


func show_hurt(is_hurt: bool) -> void:
	_is_hurt = is_hurt
	_look.show_state(_is_held, _is_hurt)


func _set_held(is_now_held: bool) -> void:
	_is_held = is_now_held
	_look.show_state(_is_held, _is_hurt)


func _on_touch(touch: InputEventScreenTouch) -> void:
	if touch.index != 0:
		return
	_set_held(true)
	_finger_on_screen = touch.position
	_pending_drag = Vector2.ZERO
	pressed.emit()
