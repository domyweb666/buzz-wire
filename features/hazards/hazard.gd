class_name Hazard
extends RefCounted
## 一個會動的機關：第幾秒在哪裡、離某一點還有多遠。純計算，畫面和判定都問這裡。
##
## 機關是疊在鐵絲上面的另一層，只會碰到環，不會碰到鐵絲。只有紅色的部分會碰到：
## 滾輪的輪子、推桿的頭、撥片的兩片弧。吊臂、桿子、底座只是樣子。
## 同樣的秒數一定得到同樣的位置，所以事先就能算出過不過得去。

## 搖擺滾輪：吊在 spot，左右盪
const WHEEL := &"wheel"
## 伸縮推桿：從牆邊橫著伸出來，spot.y 是高度
const PUSHER := &"pusher"
## 轉動撥片：兩片弧繞著 spot 轉，缺口對到環才能進出
const GATE := &"gate"

## 畫面左右兩邊的牆離正中間多遠。推桿從這裡伸出來。
const WALL_X := 5.4
const WHEEL_RADIUS := 0.52
## 推桿的頭多厚、一半多高
const HEAD_DEPTH := 0.55
const HEAD_HALF_HEIGHT := 0.62
## 推桿收起來時，頭的前緣離牆多遠
const HEAD_HOME := 1.1
## 撥片那一條弧的一半粗
const GATE_HALF_BAND := 0.22
## 推桿一輪裡：收著、抖一下預告、伸出去、停住、收回來，各在第幾成開始
const PUSH_WARN := 0.46
const PUSH_OUT := 0.56
const PUSH_HOLD := 0.62
const PUSH_BACK := 0.84
## 預告的時候頭探出來幾成、抖多大、抖幾下
const WARN_PEEK := 0.05
const WARN_SHAKE := 0.02
const WARN_TIMES := 6.0

var kind: StringName = WHEEL
var spot := Vector2.ZERO
## 滾輪是吊臂多長，推桿是頭伸到離牆多遠，撥片是半徑
var reach := 0.0
## 滾輪是往一邊盪幾弧度，撥片是一個缺口開幾弧度，推桿不用
var spread := 0.0
## 推桿從哪一邊的牆出來：-1 是左邊，1 是右邊。撥片往哪個方向轉。
var side := 1.0
## 一輪幾秒，和一開始走到這一輪的第幾成
var period := 1.0
var phase := 0.0


## 現在走到這一輪的第幾成（0 到 1）。
func turn_part(seconds: float) -> float:
	return fposmod(seconds / period + phase, 1.0)


## 滾輪：吊臂往右盪了幾弧度。撥片：轉了幾弧度。
func angle_at(seconds: float) -> float:
	var turned := turn_part(seconds) * TAU
	return spread * sin(turned) if kind == WHEEL else turned * side


## 滾輪的正中間現在在哪裡。
func wheel_center(seconds: float) -> Vector2:
	var angle := angle_at(seconds)
	return spot + Vector2(sin(angle), -cos(angle)) * reach


## 推桿的頭伸出去幾成。
func push_part(seconds: float) -> float:
	var part := turn_part(seconds)
	if part < PUSH_WARN:
		return 0.0
	if part < PUSH_OUT:
		var warned := inverse_lerp(PUSH_WARN, PUSH_OUT, part)
		return WARN_PEEK + WARN_SHAKE * sin(warned * TAU * WARN_TIMES)
	if part < PUSH_HOLD:
		return lerpf(WARN_PEEK, 1.0, smoothstep(PUSH_OUT, PUSH_HOLD, part))
	if part < PUSH_BACK:
		return 1.0
	return 1.0 - smoothstep(PUSH_BACK, 1.0, part)


## 推桿的頭的前緣現在在哪個 x。
func head_x(seconds: float) -> float:
	return side * (WALL_X - lerpf(HEAD_HOME, reach, push_part(seconds)))


## point 離紅色的部分還有多遠，負的就是碰到了。
func gap(point: Vector2, seconds: float) -> float:
	match kind:
		WHEEL:
			return point.distance_to(wheel_center(seconds)) - WHEEL_RADIUS
		PUSHER:
			var front := head_x(seconds)
			var middle := Vector2(front + side * HEAD_DEPTH * 0.5, spot.y)
			var beyond := (point - middle).abs() - Vector2(HEAD_DEPTH * 0.5, HEAD_HALF_HEIGHT)
			return beyond.max(Vector2.ZERO).length() + minf(maxf(beyond.x, beyond.y), 0.0)
		_:
			return _gate_gap(point, seconds)


## 這個機關動一輪會掃到的範圍，環離這裡很遠就不用算。
func area() -> Rect2:
	match kind:
		WHEEL:
			var across := sin(minf(spread, PI * 0.5)) * reach + WHEEL_RADIUS
			var lowest := spot.y - reach - WHEEL_RADIUS
			var highest := spot.y - cos(spread) * reach + WHEEL_RADIUS
			return Rect2(spot.x - across, lowest, across * 2.0, highest - lowest)
		PUSHER:
			var left := -WALL_X if side < 0.0 else WALL_X - reach
			return Rect2(left, spot.y - HEAD_HALF_HEIGHT, reach, HEAD_HALF_HEIGHT * 2.0)
		_:
			var half := Vector2.ONE * (reach + GATE_HALF_BAND)
			return Rect2(spot - half, half * 2.0)


## 兩片弧的兩頭是圓的。先找 point 離最近那片弧的中心線多遠。
func _gate_gap(point: Vector2, seconds: float) -> float:
	var away := point - spot
	# 兩片弧對稱，轉到同一片上算就好。0 是這片弧的正中間。
	var off := absf(wrapf(away.angle() - angle_at(seconds), -PI * 0.5, PI * 0.5))
	var half_arc := (PI - spread) * 0.5
	if off <= half_arc:
		return absf(away.length() - reach) - GATE_HALF_BAND
	var arc_end := Vector2.from_angle(half_arc) * reach
	return arc_end.distance_to(Vector2.from_angle(off) * away.length()) - GATE_HALF_BAND
