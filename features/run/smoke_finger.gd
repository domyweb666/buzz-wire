class_name SmokeFinger
extends RefCounted
## 自動試玩用的假手指：記著現在按在哪裡，送出按下、放開、拖動。

var spot := Vector2.ZERO
var _window: Window


func _init(window: Window) -> void:
	_window = window


func touch(is_pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = spot
	event.pressed = is_pressed
	_send(event)


func drag(move: Vector2) -> void:
	spot += move
	var event := InputEventScreenDrag.new()
	event.position = spot
	_send(event)


## 馬上送到，不等下一格：不然模擬玩家看到的環永遠慢一格，會越拖越歪。
## 視窗可能比 720 寬小，手指的位置要換算成視窗上的像素。
func _send(event: InputEvent) -> void:
	Input.parse_input_event(event.xformed_by(_window.get_final_transform()))
	Input.flush_buffered_events()
