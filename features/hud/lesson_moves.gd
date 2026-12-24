class_name LessonMoves
extends RefCounted
## 開場教學的動作排程：一輪裡什麼時候按下、往哪邊斜、環走到哪裡、什麼時候放開。純計算，不畫東西。
##
## 時間都用「這一輪過了幾成」（0 到 1）。環往哪走，手機就往哪斜，兩個一定同步。

const LOOP_SECONDS := 7.0
## 依序是：拇指按住、開始斜、環開始走、環停、拇指放開
const PRESS_AT := 0.10
const TILT_AT := 0.15
const GO_AT := 0.20
const STOP_AT := 0.74
const LIFT_AT := 0.80
## 拇指按下或抬起花多久
const THUMB_SHARE := 0.04
const PULSE_SHARE := 0.10
## 環在一輪的頭尾淡入淡出，跳回起點才不會突兀
const FADE_IN := 0.04
const FADE_OUT := 0.05
## 環起步慢一點，跟真的斜手機一樣
const EASE_PART := 0.35
## 小鐵絲在手機螢幕上的座標：往上、往右、再往上
const WIRE_BOTTOM := Vector2(38.0, 229.0)
const WALK_FROM := Vector2(38.0, 176.0)
const WALK_TO := Vector2(92.0, 52.0)
const WIRE_TOP := Vector2(92.0, 7.0)
const CORNER_Y := 118.0
const CORNER := 20.0
## 轉彎的控制點拉多長，這個比例畫出來最接近圓弧
const CORNER_PULL := 11.0
## 量方向時前後各看這麼遠，轉彎才會慢慢轉
const HEADING_REACH := 7.0


## 小鐵絲從 bottom 到 top 的形狀。
static func new_wire(bottom: Vector2, top: Vector2) -> Curve2D:
	var up_pull := Vector2(0.0, -CORNER_PULL)
	var side_pull := Vector2(CORNER_PULL, 0.0)
	var wire := Curve2D.new()
	wire.bake_interval = 2.0
	wire.add_point(bottom)
	wire.add_point(Vector2(bottom.x, CORNER_Y + CORNER), Vector2.ZERO, up_pull)
	wire.add_point(Vector2(bottom.x + CORNER, CORNER_Y), -side_pull)
	wire.add_point(Vector2(top.x - CORNER, CORNER_Y), Vector2.ZERO, side_pull)
	wire.add_point(Vector2(top.x, CORNER_Y - CORNER), -up_pull)
	wire.add_point(top)
	return wire


static func is_held(share: float) -> bool:
	return share >= PRESS_AT and share < LIFT_AT


## 環走了幾成。
static func walked(share: float) -> float:
	var part := clampf(inverse_lerp(GO_AT, STOP_AT, share), 0.0, 1.0)
	return lerpf(part, smoothstep(0.0, 1.0, part), EASE_PART)


## 手機斜了幾成，0 是平的。
static func lean(share: float) -> float:
	return smoothstep(TILT_AT, GO_AT, share) - smoothstep(STOP_AT, LIFT_AT, share)


## 拇指抬起幾成，0 是按在螢幕上。
static func thumb_lift(share: float) -> float:
	var pressing := smoothstep(PRESS_AT - THUMB_SHARE, PRESS_AT, share)
	return 1.0 - pressing + smoothstep(LIFT_AT, LIFT_AT + THUMB_SHARE, share)


## 按下去那一圈漣漪擴散了幾成。小於 0 或大於 1 就是沒有漣漪。
static func pulse(share: float) -> float:
	return (share - PRESS_AT) / PULSE_SHARE


static func ring_alpha(share: float) -> float:
	return minf(share / FADE_IN, 1.0) * clampf((1.0 - share) / FADE_OUT, 0.0, 1.0)


## 環在 wire 上的哪裡。
static func ring_spot(wire: Curve2D, share: float) -> Vector2:
	return wire.sample_baked(walked(share) * wire.get_baked_length())


## 環正往哪個方向走，長度是 1。
static func heading(wire: Curve2D, share: float) -> Vector2:
	var length := wire.get_baked_length()
	var reached := walked(share) * length
	var behind := wire.sample_baked(maxf(reached - HEADING_REACH, 0.0))
	var ahead := wire.sample_baked(minf(reached + HEADING_REACH, length))
	return behind.direction_to(ahead)
