class_name TiltLesson
extends Control
## 開場教學：一支會動的手機，示範按住、往前斜、往右斜、放開。沒有字。
## 樣子照 .vibe/設計稿/教學/T-1.dc.html，動作的時間在 LessonMoves。
##
## 手機是平面的圖，每一個點自己算斜了之後落在畫面上的哪裡，所以會有近大遠小。
## 座標都是「手機座標」：手機本身 130×236，外面留給手。

const SKIN := Color("ffddb5")
const NAIL := Color("fff3e2")
const OUTLINE := Color("3a2206")
const WALL := Color("3c6a6f")
const PEG := Color("244a51")
const WIRE_EDGE := Color("4a2410")
const WIRE_LIGHT := Color("ffdcc6")
const BRASS := Color("f5b52e")
const BRASS_LIGHT := Color("fff0b8")
const DIM_ALPHA := 0.62
## 手機座標的 1 是幾個遊戲像素
const PHONE_SCALE := 2.769
## 手機繞著自己的正中間斜。正中間放在畫面的左右中間偏左一點，右邊留給手。
const PIVOT := Vector2(105.0, 138.0)
const CENTER_SHIFT := -15.0
const CENTER_HEIGHT := 0.482
## 眼睛離手機多遠（手機座標），越小近大遠小越明顯
const EYE_DISTANCE := 620.0
const LEAN_DEGREES := 34.0
## 往右斜的時候順便轉一點，比較看得出是往右
const ROLL_DEGREES := 9.0
const BODY := Rect2(40.0, 20.0, 130.0, 236.0)
const SCREEN := Rect2(47.0, 27.0, 116.0, 222.0)
const BODY_RADIUS := 20.0
const SCREEN_RADIUS := 13.0
const PEG_GAP := 30.0
const PEG_COLUMNS := 4
const PEG_ROWS := 7
const TOUCH_SPOT := Vector2(126.0, 206.0)
const THUMB_TIP := Vector2(130.0, 210.0)
const THUMB_ROOT := Vector2(184.0, 238.0)
const THUMB_LIFT := Vector2(18.0, 14.0)
const FINGER_TOPS: Array[float] = [123.5, 149.5, 175.5, 201.5]
const RING_HALF := Vector2(9.03, 16.7)
const RING_LIGHT_HALF := Vector2(7.83, 15.5)
const CURVE_STEPS := 10
## 前半圈的顏色兩頭各多畫這麼多（弧度）
const SEAM := 0.15
## 箭頭離手機正中間多遠：右邊和上面
const ARROW_REACH := Vector2(236.0, 395.0)
const ARROW_SIZE := 2.12
## 斜到這麼多才亮箭頭，轉彎的時候才不會兩個都半亮
const ARROW_FROM := 0.3
const ARROW_FULL := 0.7

var _seconds := 0.0
var _wire := LessonMoves.new_wire(LessonMoves.WIRE_BOTTOM, LessonMoves.WIRE_TOP)
var _walk := LessonMoves.new_wire(LessonMoves.WALK_FROM, LessonMoves.WALK_TO)
var _palm := _new_palm()
var _turn := Basis.IDENTITY


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visibility_changed.connect(_on_visibility_changed)


func _process(delta: float) -> void:
	_seconds = fmod(_seconds + delta, LessonMoves.LOOP_SECONDS)
	queue_redraw()


## 停在一輪裡的某個時刻不動，拍截圖用。
func show_moment(share: float) -> void:
	_seconds = share * LessonMoves.LOOP_SECONDS
	set_process(false)
	queue_redraw()


## 每次出現都從頭播，沒出現就不要每一格重畫。
func _on_visibility_changed() -> void:
	_seconds = 0.0
	set_process(is_visible_in_tree())


func _draw() -> void:
	var share := _seconds / LessonMoves.LOOP_SECONDS
	var toward := LessonMoves.heading(_walk, share) * LessonMoves.lean(share)
	_turn = _turn_for(toward)
	draw_rect(Rect2(Vector2.ZERO, size), Color(HudStyle.NIGHT, DIM_ALPHA))
	for finger_y: float in FINGER_TOPS:
		_draw_stick(Vector2(35.5, finger_y), Vector2(56.5, finger_y), 26.5, OUTLINE)
		_draw_stick(Vector2(35.5, finger_y), Vector2(56.5, finger_y), 19.5, SKIN)
	_draw_phone()
	_draw_ring(share, false)
	_draw_wire()
	_draw_ring(share, true)
	_draw_touch(share)
	_draw_thumb(THUMB_LIFT * LessonMoves.thumb_lift(share))
	_draw_arrow(Vector2.UP, -toward.y)
	_draw_arrow(Vector2.RIGHT, toward.x)


## 往前斜是上緣離眼睛遠，往右斜是右緣離眼睛遠。
static func _turn_for(toward: Vector2) -> Basis:
	var lean := deg_to_rad(LEAN_DEGREES)
	var forward := Basis(Vector3.RIGHT, -toward.y * lean)
	var sideways := Basis(Vector3.UP, toward.x * lean)
	return forward * sideways * Basis(Vector3.BACK, toward.x * deg_to_rad(ROLL_DEGREES))


func _center() -> Vector2:
	return Vector2(size.x * 0.5 + CENTER_SHIFT, size.y * CENTER_HEIGHT)


## 手機座標的一點，斜了之後在畫面上的哪裡。
func _on_screen(point: Vector2) -> Vector2:
	var flat := point - PIVOT
	var turned := _turn * Vector3(flat.x, flat.y, 0.0)
	var nearness := EYE_DISTANCE / (EYE_DISTANCE - turned.z)
	return _center() + Vector2(turned.x, turned.y) * nearness * PHONE_SCALE


func _all_on_screen(points: PackedVector2Array) -> PackedVector2Array:
	var placed := PackedVector2Array()
	for point: Vector2 in points:
		placed.append(_on_screen(point))
	return placed


func _draw_line_along(points: PackedVector2Array, width: float, color: Color) -> void:
	draw_polyline(_all_on_screen(points), color, width * PHONE_SCALE, true)


## 實心的形狀，邊上描一圈，斜的邊才不會有鋸齒。
func _draw_shape(points: PackedVector2Array, fill: Color, edge: Color, edge_width: float) -> void:
	var placed := _all_on_screen(points)
	draw_colored_polygon(placed, fill)
	placed.append(placed[0])
	draw_polyline(placed, edge, edge_width * PHONE_SCALE, true)


## 兩頭圓的粗線，手指用的。
func _draw_stick(from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var ends := _all_on_screen(PackedVector2Array([from, to]))
	draw_line(ends[0], ends[1], color, width * PHONE_SCALE, true)
	for spot: Vector2 in ends:
		draw_circle(spot, width * 0.5 * PHONE_SCALE, color, true, -1.0, true)


func _draw_phone() -> void:
	_draw_shape(_rounded(BODY, BODY_RADIUS), HudStyle.INK, HudStyle.CREAM, 4.0)
	_draw_shape(_rounded(SCREEN, SCREEN_RADIUS), WALL, WALL, 0.7)
	for column: int in range(PEG_COLUMNS):
		for row: int in range(PEG_ROWS):
			var peg := Vector2(60.0, 44.0) + Vector2(column, row) * PEG_GAP
			draw_circle(_on_screen(peg), 2.6 * PHONE_SCALE, PEG, true, -1.0, true)


func _draw_wire() -> void:
	var points := PackedVector2Array()
	for point: Vector2 in _wire.get_baked_points():
		points.append(point + BODY.position)
	_draw_line_along(points, 8.6, WIRE_EDGE)
	_draw_line_along(points, 7.0, HudStyle.COPPER)
	_draw_line_along(points, 2.4, WIRE_LIGHT)


## 鐵絲後面先畫整圈，鐵絲畫完再把前半圈疊上去，看起來才是套著的。
## 後面只畫半圈的話，兩個半圈接起來的地方會有細縫。
func _draw_ring(share: float, is_front: bool) -> void:
	var alpha := LessonMoves.ring_alpha(share)
	var spot := LessonMoves.ring_spot(_walk, share) + BODY.position
	var place := Transform2D(LessonMoves.heading(_walk, share).angle(), spot)
	if LessonMoves.is_held(share) and not is_front:
		# 先跟牆的顏色混好再畫不透明的，半透明的粗線轉急彎會有重疊的細紋
		_draw_line_along(place * _ring_line(RING_HALF, false), 16.0, WALL.lerp(HudStyle.GOLD, 0.35))
	_draw_line_along(place * _ring_line(RING_HALF, is_front), 8.0, Color(OUTLINE, alpha))
	# 裡面的顏色比外框多畫一點點，前半圈兩頭才不會留下外框的切口
	_draw_line_along(place * _ring_line(RING_HALF, is_front, SEAM), 6.4, Color(BRASS, alpha))
	var light := place * _ring_line(RING_LIGHT_HALF, is_front, SEAM)
	_draw_line_along(light, 1.8, Color(BRASS_LIGHT, alpha))


## 按住的地方亮一塊，剛按下去有一圈漣漪。
func _draw_touch(share: float) -> void:
	var spot := _on_screen(TOUCH_SPOT)
	if LessonMoves.is_held(share):
		draw_circle(spot, 19.0 * PHONE_SCALE, Color(HudStyle.GOLD, 0.95), true, -1.0, true)
	var spread := LessonMoves.pulse(share)
	if spread < 0.0 or spread > 1.0:
		return
	var radius := lerpf(13.0, 34.0, spread) * PHONE_SCALE
	var color := Color(HudStyle.GOLD, 1.0 - spread)
	draw_circle(spot, radius, color, false, 5.0 * PHONE_SCALE, true)


## 拇指和手掌先一起描深色的邊，再一起填膚色，中間才不會有接縫。
func _draw_thumb(lift: Vector2) -> void:
	var palm := Transform2D(0.0, lift) * _palm
	_draw_stick(THUMB_TIP + lift, THUMB_ROOT + lift, 37.0, OUTLINE)
	_draw_shape(palm, OUTLINE, OUTLINE, 7.0)
	_draw_stick(THUMB_TIP + lift, THUMB_ROOT + lift, 30.0, SKIN)
	_draw_shape(palm, SKIN, SKIN, 0.7)
	var nail := Transform2D((THUMB_ROOT - THUMB_TIP).angle(), Vector2(127.0, 207.0) + lift)
	_draw_shape(nail * _oval(Vector2(8.0, 6.0)), NAIL, NAIL, 0.7)


## 手機外面的箭頭：現在往 toward 斜了 amount 這麼多。
func _draw_arrow(toward: Vector2, amount: float) -> void:
	var alpha := clampf(inverse_lerp(ARROW_FROM, ARROW_FULL, amount), 0.0, 1.0)
	if alpha <= 0.0:
		return
	draw_set_transform(_center() + toward * ARROW_REACH, toward.angle(), Vector2.ONE * ARROW_SIZE)
	for paint: Array in [[HudStyle.NIGHT, 14.0], [HudStyle.GOLD, 8.0]]:
		var color := Color(paint[0] as Color, alpha)
		var width: float = paint[1]
		for left: float in [0.0, 19.0]:
			var tips := PackedVector2Array(
				[Vector2(left, -15.0), Vector2(left + 15.0, 0.0), Vector2(left, 15.0)]
			)
			draw_polyline(tips, color, width, true)
			for tip: Vector2 in tips:
				draw_circle(tip, width * 0.5, color, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)


## 整圈從前半圈的正中間開始畫，頭尾相接的地方才會被前半圈蓋住。
static func _ring_line(half: Vector2, is_front: bool, extra: float = 0.0) -> PackedVector2Array:
	var reach := PI * 0.5 + extra if is_front else PI
	var middle := 0.0 if is_front else PI
	var points := PackedVector2Array()
	for step: int in range(-CURVE_STEPS * 2, CURVE_STEPS * 2 + 1):
		var angle := middle + reach * float(step) / float(CURVE_STEPS * 2)
		points.append(Vector2.from_angle(angle) * half)
	return points


static func _oval(half: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step: int in range(CURVE_STEPS * 2):
		points.append(Vector2.from_angle(TAU * float(step) / float(CURVE_STEPS * 2)) * half)
	return points


static func _rounded(area: Rect2, radius: float) -> PackedVector2Array:
	var inner := area.grow(-radius)
	var corners: Array[Vector2] = [
		inner.end,
		Vector2(inner.position.x, inner.end.y),
		inner.position,
		Vector2(inner.end.x, inner.position.y),
	]
	var points := PackedVector2Array()
	for index: int in range(corners.size()):
		for step: int in range(CURVE_STEPS + 1):
			var angle := PI * 0.5 * (float(index) + float(step) / float(CURVE_STEPS))
			points.append(corners[index] + Vector2.from_angle(angle) * radius)
	return points


## 手掌和手腕的輪廓，照設計稿的曲線。
static func _new_palm() -> PackedVector2Array:
	var outline := Curve2D.new()
	outline.bake_interval = 3.0
	outline.add_point(Vector2(178.0, 214.0), Vector2.ZERO, Vector2(18.0, -2.0))
	outline.add_point(Vector2(210.0, 246.0), Vector2(-2.0, -20.0))
	outline.add_point(Vector2(216.0, 286.0), Vector2.ZERO, Vector2(-12.0, 12.0))
	outline.add_point(Vector2(164.0, 284.0), Vector2(12.0, 14.0), Vector2(-4.0, -12.0))
	outline.add_point(Vector2(172.0, 252.0), Vector2(-8.0, 10.0))
	return outline.get_baked_points()
