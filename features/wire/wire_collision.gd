class_name WireCollision
extends RefCounted
## 碰撞的純幾何計算。
##
## 環套在鐵絲上、從側面看：是一條垂直於鐵絲走向、穿過環心的線段（長軸），兩端各有一個圓的斷面。
## 鐵絲要從兩端中間穿過去，而且不能貼到任一端的內緣；整條鐵絲的任何一段也都不能碰到任一端。
## 沿著鐵絲前後移動不會改變鐵絲離兩端多遠，所以那只是前進後退。
## 鐵絲整條在 z = 0 的平面上。


static func closest_point_on_segment(
	point: Vector3, segment_start: Vector3, segment_end: Vector3
) -> Vector3:
	var span := segment_end - segment_start
	var span_length_squared := span.length_squared()
	if span_length_squared <= 0.0:
		return segment_start
	var ratio := clampf((point - segment_start).dot(span) / span_length_squared, 0.0, 1.0)
	return segment_start + span * ratio


static func distance_to_segment(
	point: Vector3, segment_start: Vector3, segment_end: Vector3
) -> float:
	return point.distance_to(closest_point_on_segment(point, segment_start, segment_end))


## 兩條線段上彼此最近的兩個點：[第一條上的點, 第二條上的點]。
static func closest_points_between_segments(
	first_start: Vector3, first_end: Vector3, second_start: Vector3, second_end: Vector3
) -> PackedVector3Array:
	var first_span := first_end - first_start
	var second_span := second_end - second_start
	var first_length_squared := first_span.length_squared()
	var second_length_squared := second_span.length_squared()
	if first_length_squared <= 0.0:
		var on_second := closest_point_on_segment(first_start, second_start, second_end)
		return PackedVector3Array([first_start, on_second])
	if second_length_squared <= 0.0:
		var on_first := closest_point_on_segment(second_start, first_start, first_end)
		return PackedVector3Array([on_first, second_start])
	var between_starts := first_start - second_start
	var spans_dot := first_span.dot(second_span)
	var second_dot_between := second_span.dot(between_starts)
	var denominator := first_length_squared * second_length_squared - spans_dot * spans_dot
	var first_ratio := 0.0
	# 兩條線平行時分母是零，這時第一條上任何一點都一樣近，取起點
	if denominator > 0.0:
		first_ratio = clampf(
			(
				(
					spans_dot * second_dot_between
					- first_span.dot(between_starts) * second_length_squared
				)
				/ denominator
			),
			0.0,
			1.0
		)
	var first_point := first_start + first_span * first_ratio
	var second_point := closest_point_on_segment(first_point, second_start, second_end)
	# 第二條被截到端點時，第一條上的最近點要跟著重算一次
	first_point = closest_point_on_segment(second_point, first_start, first_end)
	return PackedVector3Array([first_point, second_point])


static func distance_between_segments(
	first_start: Vector3, first_end: Vector3, second_start: Vector3, second_end: Vector3
) -> float:
	var pair := closest_points_between_segments(first_start, first_end, second_start, second_end)
	return pair[0].distance_to(pair[1])


## 一小段鐵絲穿過「通過 center、沿 axis 方向」那條線的地方，沿 axis 離 center 多遠（有正負）。
## 這一小段沒有穿過那條線就回傳 INF。
static func crossing_offset(
	segment_start: Vector3, segment_end: Vector3, center: Vector3, axis: Vector3
) -> float:
	var across := axis.cross(Vector3.BACK)
	var start_side := (segment_start - center).dot(across)
	var end_side := (segment_end - center).dot(across)
	if start_side * end_side > 0.0:
		return INF
	# 整段剛好躺在那條線上：取離 center 近的那一頭
	if is_equal_approx(start_side, end_side):
		var start_offset := (segment_start - center).dot(axis)
		var end_offset := (segment_end - center).dot(axis)
		return start_offset if absf(start_offset) < absf(end_offset) else end_offset
	var ratio := start_side / (start_side - end_side)
	return (segment_start.lerp(segment_end, ratio) - center).dot(axis)


## 鐵絲穿過洞的地方有沒有貼到洞的內緣。thread_offset 是它沿長軸離環心多遠。
static func ring_touches_wire(
	thread_offset: float, ring_inner_radius: float, wire_radius: float
) -> bool:
	return absf(thread_offset) > ring_inner_radius - wire_radius


## 環兩端斷面的圓心：[長軸負的那一端, 正的那一端]。
static func ring_ends(
	center: Vector3, axis: Vector3, ring_inner_radius: float, ring_thickness: float
) -> PackedVector3Array:
	var to_end := axis * (ring_inner_radius + ring_thickness)
	return PackedVector3Array([center - to_end, center + to_end])


## 整條鐵絲（中心線）離 probe 這一點最近多遠。
static func distance_to_wire(points: PackedVector3Array, probe: Vector3) -> float:
	var nearest_squared := INF
	for index: int in range(points.size() - 1):
		var closest := closest_point_on_segment(probe, points[index], points[index + 1])
		nearest_squared = minf(nearest_squared, probe.distance_squared_to(closest))
	return sqrt(nearest_squared)


## 同上，但只比 segments 列出來的那幾段（WirePath.segments_near 給的），整片都是鐵絲時才夠快。
static func ring_end_touches_segments(
	points: PackedVector3Array,
	segments: PackedInt32Array,
	ring_end: Vector3,
	touching_distance: float
) -> bool:
	for index: int in segments:
		if distance_to_segment(ring_end, points[index], points[index + 1]) < touching_distance:
			return true
	return false


## 環的一端（圓心在 ring_end、粗細 ring_thickness）有沒有碰到鐵絲的任何一段。
static func ring_end_touches_wire(
	points: PackedVector3Array, ring_end: Vector3, ring_thickness: float, wire_radius: float
) -> bool:
	return distance_to_wire(points, ring_end) < ring_thickness + wire_radius


## 檢查關卡造型用：環心套在第 threaded_segment 段上。從那裡沿著鐵絲往前、往後走，走出 reach 這個距離、
## 而且開始掉頭靠回來以後，剩下的鐵絲都算「別段」。回傳別段離 probe（通常是環的一端）最近多遠，
## 沒有別段就回傳 INF。
##
## 用「沿著鐵絲走出去」來分，不用公尺數來分：急彎的兩臂公尺數很近，
## 但只要中間那段鐵絲整個還在環的附近，它們就是環正套著的同一段。
static func other_stretch_gap(
	points: PackedVector3Array, threaded_segment: int, center: Vector3, reach: float, probe: Vector3
) -> float:
	if threaded_segment < 0 or threaded_segment > points.size() - 2:
		push_error("WireCollision.other_stretch_gap：沒有第 %d 段，當成貼在一起" % threaded_segment)
		return 0.0
	var gap := INF
	var ahead := threaded_segment + 1
	while ahead < points.size() and points[ahead].distance_to(center) <= reach:
		ahead += 1
	while ahead < points.size() - 1 and _is_leaving(center, points[ahead], points[ahead + 1]):
		ahead += 1
	for index: int in range(ahead, points.size() - 1):
		gap = minf(gap, distance_to_segment(probe, points[index], points[index + 1]))
	var behind := threaded_segment
	while behind >= 0 and points[behind].distance_to(center) <= reach:
		behind -= 1
	while behind > 0 and _is_leaving(center, points[behind], points[behind - 1]):
		behind -= 1
	for index: int in range(behind, 0, -1):
		gap = minf(gap, distance_to_segment(probe, points[index - 1], points[index]))
	return gap


## 這一小段是不是一路離環心越來越遠。剛走出環的鐵絲還在往外走，不算「別段」；
## 要等它掉頭往回靠近才算，這樣量到的才是真的繞回來的那一段離多遠。
static func _is_leaving(center: Vector3, segment_start: Vector3, segment_end: Vector3) -> bool:
	return (center - segment_start).dot(segment_end - segment_start) <= 0.0
