class_name RingWalk
extends RefCounted
## 環從一個位置被拖到另一個位置：切成小步，一步一步沿著鐵絲走，每一步都判定。
##
## 一口氣走完的話，手甩快時環會跳到旁邊那一段鐵絲、或整個穿過去。
## 純計算：Game 和自動測試跑的是同一段，所以測試測到的就是玩的時候的規則。
## 環的方向（長軸）也在這裡決定，畫出來的環用的就是判定的這一個方向。

## 找最近點時只看環目前位置前後這麼多公尺，環不能隔空跳到別段
const SEARCH_WINDOW_METERS := 0.6
## 一小步最多走多遠。環的一端加鐵絲共 0.18 公尺寬，一步連走帶轉都要比它小，
## 鐵絲才不會在兩步之間整條跳過環的一端。
const STEP_METERS := 0.04
## 離鐵絲尾端不到這麼遠就算走到終點
const END_WITHIN_METERS := 0.02
## 環的方向取套著那一點前後各這麼遠的平均走向。越大轉得越平順，但直線接轉角的地方環會越早開始歪。
const HEADING_HALF_SPAN_METERS := 0.15
## 環的一端離鐵絲的中心線不到這麼遠就是碰到了
const END_REACH := RingController.THICKNESS + WirePath.RADIUS
## 找「鐵絲從環的哪裡穿過去」時只看最近點前後這麼遠，不會找到旁邊別段
const THREAD_WINDOW_METERS := 0.3


class Spot:
	extends RefCounted
	## 環套在鐵絲的第幾公尺。碰到的那一步不算，停在碰到前的位置。
	var meters: float = 0.0
	var center: Vector3 = Vector3.ZERO
	## 環的長軸方向（長度是 1），垂直於鐵絲的走向
	var axis: Vector3 = Vector3.UP
	var is_touching: bool = false
	var is_at_end: bool = false
	## 鐵絲從離環心多遠的地方穿過去（沿長軸，有正負）
	var offset: float = 0.0
	## 碰到的時候，是環的哪裡碰到的
	var contact: Vector3 = Vector3.ZERO


## 環套在第 meters 公尺時長軸朝哪裡：那附近鐵絲的平均走向轉 90 度。
static func axis_at(path: WirePath, meters: float) -> Vector3:
	var heading := path.heading_at(meters, HEADING_HALF_SPAN_METERS)
	return Vector3(-heading.y, heading.x, 0.0)


## 碰到或走到終點就停在那一步，後面沒走的不算。inner_radius 是環的洞現在多大。
static func sweep(
	path: WirePath,
	from_meters: float,
	from_center: Vector3,
	to_center: Vector3,
	inner_radius: float
) -> Spot:
	var spot := Spot.new()
	spot.meters = from_meters
	spot.center = from_center
	spot.axis = axis_at(path, from_meters)
	var steps := maxi(ceili(from_center.distance_to(to_center) / STEP_METERS), 1)
	for index: int in range(1, steps + 1):
		spot.center = from_center.lerp(to_center, float(index) / float(steps))
		var nearest := path.nearest(spot.center, spot.meters, SEARCH_WINDOW_METERS)
		spot.axis = axis_at(path, nearest.meters)
		_judge(path, nearest, spot, inner_radius)
		if spot.is_touching:
			return spot
		spot.meters = nearest.meters
		if spot.meters >= path.end_meters() - END_WITHIN_METERS:
			spot.is_at_end = true
			return spot
	return spot


## 環在 spot 的位置和方向有沒有碰到，結果寫回 spot。
static func _judge(
	path: WirePath, nearest: WirePath.Nearest, spot: Spot, inner_radius: float
) -> void:
	var offset := path.thread_offset(spot.center, spot.axis, nearest.meters, THREAD_WINDOW_METERS)
	# 鐵絲沒有穿過環（環心超出鐵絲的頭或尾，或整個離開鐵絲）：改看鐵絲離環心多遠
	if is_inf(offset):
		var is_on_plus_side := (nearest.point - spot.center).dot(spot.axis) >= 0.0
		offset = nearest.distance if is_on_plus_side else -nearest.distance
	spot.offset = offset
	if WireCollision.ring_touches_wire(offset, inner_radius, WirePath.RADIUS):
		spot.is_touching = true
		spot.contact = spot.center + spot.axis * signf(offset) * inner_radius
		return
	var ring_ends := WireCollision.ring_ends(
		spot.center, spot.axis, inner_radius, RingController.THICKNESS
	)
	for ring_end: Vector3 in ring_ends:
		if WireCollision.ring_end_touches_segments(
			path.points(), path.segments_near(ring_end, END_REACH), ring_end, END_REACH
		):
			spot.is_touching = true
			spot.contact = ring_end
			return
