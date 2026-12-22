class_name PowerMeter
extends Control
## 上方中間的電量條：閃電圖示加一條會縮短的長條，快沒電時整塊變紅閃爍。

const METER_SIZE := Vector2(380.0, 52.0)
## 長條在面板裡的位置，左邊留給閃電
const BAR_RECT := Rect2(56.0, 16.0, 304.0, 20.0)
const BAR_RADIUS := 7
## 低於這個電量就開始警告
const LOW_POWER := 0.25
const FULL_COLOR := Color(1.0, 0.8, 0.3)
const LOW_COLOR := Color(1.0, 0.2, 0.22)
const LOW_BRIGHT_COLOR := Color(1.0, 0.72, 0.66)
const EMPTY_COLOR := Color(0.16, 0.18, 0.28)
## 快沒電時面板底色往紅色靠多少
const LOW_PANEL_TINT := 0.3
## 警告剛開始和電量見底時，一秒閃幾下
const SLOW_BLINKS := 2.0
const FAST_BLINKS := 4.5
const BOLT_OFFSET := Vector2(22.0, 11.0)
const BOLT_POINTS: Array[Vector2] = [
	Vector2(13.0, 0.0),
	Vector2(1.0, 17.0),
	Vector2(9.0, 17.0),
	Vector2(5.0, 30.0),
	Vector2(19.0, 11.0),
	Vector2(11.0, 11.0),
]

var _power := 1.0
## 閃到第幾下，小數是這一下閃到哪裡
var _blink := 0.0
var _panel_box: StyleBoxFlat
var _empty_box: StyleBoxFlat
var _fill_box: StyleBoxFlat
var _bolt: PackedVector2Array


func _init() -> void:
	custom_minimum_size = METER_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_box = HudStyle.panel_box(HudStyle.BORDER_COLOR)
	_empty_box = _bar_box(EMPTY_COLOR)
	_fill_box = _bar_box(FULL_COLOR)
	for point: Vector2 in BOLT_POINTS:
		_bolt.append(point + BOLT_OFFSET)


func _process(delta: float) -> void:
	if _power >= LOW_POWER:
		return
	# 累加次數，不用時間直接乘速度，速度變的時候才不會跳一下
	_blink += lerpf(FAST_BLINKS, SLOW_BLINKS, _power / LOW_POWER) * delta
	queue_redraw()


func show_power(power: float) -> void:
	var clamped := clampf(power, 0.0, 1.0)
	if is_equal_approx(clamped, _power):
		return
	if clamped >= LOW_POWER:
		_blink = 0.0
	_power = clamped
	queue_redraw()


func _draw() -> void:
	var accent := FULL_COLOR
	_panel_box.border_color = HudStyle.BORDER_COLOR
	_panel_box.bg_color = HudStyle.PANEL_COLOR
	if _power < LOW_POWER:
		var brightness := 0.5 - 0.5 * cos(_blink * TAU)
		accent = LOW_COLOR.lerp(LOW_BRIGHT_COLOR, brightness)
		_panel_box.border_color = accent
		_panel_box.bg_color = HudStyle.PANEL_COLOR.lerp(LOW_COLOR, LOW_PANEL_TINT * brightness)
	draw_style_box(_panel_box, Rect2(Vector2.ZERO, METER_SIZE))
	draw_colored_polygon(_bolt, accent)
	draw_style_box(_empty_box, BAR_RECT)
	if _power <= 0.0:
		return
	_fill_box.bg_color = accent
	var filled := BAR_RECT
	filled.size.x *= _power
	draw_style_box(_fill_box, filled)


func _bar_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(BAR_RADIUS)
	return box
