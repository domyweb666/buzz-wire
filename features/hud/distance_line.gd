class_name DistanceLine
extends RefCounted
## 結束畫面的距離線：一條小鐵絲上有六個點，環停在這一局走到的地方。只畫樣子，不算成績。

const STOPS: Array[int] = [10, 25, 50, 100, 200, 400]
const TRACK_COLOR := Color("3f6469")
const DOT_EDGE := Color("5a3210")
const EMPTY_DOT := Color("1b3a41")
const RING_DARK := Color("3a2206")
const RING_GOLD := Color("f5b52e")
const RING_LIGHT := Color("fff0b8")
const LEFT := 41.0
const RIGHT := 679.0
const FIRST_STOP := 74.0
const STOP_GAP := 114.5
const TRACK_WIDTH := 9.0
const DOT_RADIUS := 15.0
const DOT_BORDER := 3.7
const LABEL_SIZE := 26
const LABEL_BELOW := 49.0
## 環的長短半徑，還有深色外框、金色、亮線各多粗
const RING_RADII := Vector2(16.7, 30.8)
const LIGHT_RADII := Vector2(14.5, 28.6)
const RING_WIDTHS := Vector3(14.8, 11.8, 3.3)
const HALF_STEPS := 24


## 第幾公尺畫在線上的哪裡。點跟點一樣寬，中間照比例。
static func spot_x(meters: float) -> float:
	var from_meters := 0.0
	var from_x := LEFT
	for index: int in range(STOPS.size()):
		var stop_x := FIRST_STOP + STOP_GAP * float(index)
		var stop_meters := float(STOPS[index])
		if meters < stop_meters:
			return remap(meters, from_meters, stop_meters, from_x, stop_x)
		from_meters = stop_meters
		from_x = stop_x
	return lerpf(from_x, RIGHT, minf(meters / from_meters - 1.0, 1.0))


static func draw(canvas: CanvasItem, font: Font, middle_y: float, meters: float) -> void:
	var ring := Vector2(spot_x(meters), middle_y)
	_draw_track(canvas, Vector2(LEFT, middle_y), Vector2(RIGHT, middle_y), TRACK_COLOR)
	_draw_track(canvas, Vector2(LEFT, middle_y), ring, HudStyle.COPPER)
	for index: int in range(STOPS.size()):
		var is_passed := meters >= float(STOPS[index])
		var stop := Vector2(FIRST_STOP + STOP_GAP * float(index), middle_y)
		var edge := DOT_EDGE if is_passed else HudStyle.BUTTON_EDGE
		canvas.draw_circle(stop, DOT_RADIUS + DOT_BORDER * 0.5, edge, true, -1.0, true)
		var fill := HudStyle.GOLD if is_passed else EMPTY_DOT
		canvas.draw_circle(stop, DOT_RADIUS - DOT_BORDER * 0.5, fill, true, -1.0, true)
		var color := HudStyle.GOLD if is_passed else HudStyle.MUTED
		var label_spot := stop + Vector2(0.0, LABEL_BELOW)
		var text := str(STOPS[index])
		HudStyle.write(
			canvas, font, text, label_spot, LABEL_SIZE, color, HORIZONTAL_ALIGNMENT_CENTER
		)
	# 後半圈、鐵絲、前半圈照這個順序疊，環才像真的套在上面
	_draw_half_ring(canvas, ring, -1.0)
	var wire_from := Vector2(maxf(ring.x - RING_RADII.x, LEFT), middle_y)
	_draw_track(canvas, wire_from, ring, HudStyle.COPPER)
	_draw_half_ring(canvas, ring, 1.0)


static func _draw_track(canvas: CanvasItem, from: Vector2, to: Vector2, color: Color) -> void:
	canvas.draw_line(from, to, color, TRACK_WIDTH, true)
	for end: Vector2 in [from, to]:
		canvas.draw_circle(end, TRACK_WIDTH * 0.5, color, true, -1.0, true)


## side 是 -1 左半圈、1 右半圈。
static func _draw_half_ring(canvas: CanvasItem, middle: Vector2, side: float) -> void:
	var body := _half_ellipse(middle, RING_RADII, side)
	canvas.draw_polyline(body, RING_DARK, RING_WIDTHS.x, true)
	canvas.draw_polyline(body, RING_GOLD, RING_WIDTHS.y, true)
	canvas.draw_polyline(_half_ellipse(middle, LIGHT_RADII, side), RING_LIGHT, RING_WIDTHS.z, true)


static func _half_ellipse(middle: Vector2, radii: Vector2, side: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step: int in range(HALF_STEPS + 1):
		var angle := PI * float(step) / float(HALF_STEPS)
		points.append(middle + Vector2(sin(angle) * side, -cos(angle)) * radii)
	return points
