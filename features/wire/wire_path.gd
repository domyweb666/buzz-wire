class_name WirePath
extends RefCounted
## 整條鐵絲的中心線，存成一串點，每個點記著從起點算起是第幾公尺。
##
## 畫面、判定、距離都讀這同一串點。

## 鐵絲的粗細（半徑）。畫出來的管子和判定都用這一個數字。
## 直徑 0.13 公尺，在畫面上是 13 像素：夠粗才看得出是鍍鉻的金屬管。
const RADIUS := 0.065

var _points: PackedVector3Array = PackedVector3Array()
var _meters: PackedFloat32Array = PackedFloat32Array()


class Nearest:
	extends RefCounted
	var meters: float = 0.0
	var point: Vector3 = Vector3.ZERO
	var distance: float = INF
	## 最近點落在第幾段，判定「別段鐵絲」時從這一段往兩邊走
	var segment: int = 0


func append_points(new_points: PackedVector3Array) -> void:
	for new_point: Vector3 in new_points:
		if _points.is_empty():
			_points.append(new_point)
			_meters.append(0.0)
			continue
		var last_point := _points[_points.size() - 1]
		# 轉角的頭尾會跟直線的端點重複，重複的點會變成長度是零的一段
		if new_point.is_equal_approx(last_point):
			continue
		_meters.append(_meters[_meters.size() - 1] + last_point.distance_to(new_point))
		_points.append(new_point)


## 把第 meters 公尺以前的點收掉。剩下的點公尺數不變。
func drop_before(meters: float) -> void:
	if not is_usable():
		return
	var first_index := _segment_index_at(meters)
	_points = _points.slice(first_index)
	_meters = _meters.slice(first_index)


func is_usable() -> bool:
	return _points.size() >= 2


func start_meters() -> float:
	return _meters[0] if is_usable() else 0.0


func end_meters() -> float:
	return _meters[_meters.size() - 1] if is_usable() else 0.0


## 整串點。畫鐵絲和判定「別段鐵絲」都拿這一串。
func points() -> PackedVector3Array:
	return _points


## 只在 around_meters 前後 window_meters 的範圍裡找最近點。
## 限定範圍是為了不讓環隔空跳到另一段鐵絲上。
func nearest(target: Vector3, around_meters: float, window_meters: float) -> Nearest:
	var best := Nearest.new()
	if not is_usable():
		push_error("WirePath.nearest：鐵絲還沒有點")
		return best
	var first_index := _segment_index_at(around_meters - window_meters)
	var last_index := _segment_index_at(around_meters + window_meters)
	for index: int in range(first_index, last_index + 1):
		var segment_start := _points[index]
		var segment_end := _points[index + 1]
		var closest := WireCollision.closest_point_on_segment(target, segment_start, segment_end)
		var distance := target.distance_to(closest)
		if distance < best.distance:
			best.distance = distance
			best.point = closest
			best.segment = index
			best.meters = _meters[index] + segment_start.distance_to(closest)
	return best


func point_at(meters: float) -> Vector3:
	if not is_usable():
		push_error("WirePath.point_at：鐵絲還沒有點")
		return Vector3.ZERO
	var index := _segment_index_at(meters)
	var segment_length := _meters[index + 1] - _meters[index]
	var ratio := clampf((meters - _meters[index]) / segment_length, 0.0, 1.0)
	return _points[index].lerp(_points[index + 1], ratio)


## 第 meters 公尺前後各 half_span 公尺這一小段的平均走向（長度是 1）。
## 取一小段的平均、不取那一點的切線：轉角再尖，走向也是一路慢慢轉過去，不會一步就翻面。
func heading_at(meters: float, half_span: float) -> Vector3:
	if not is_usable():
		push_error("WirePath.heading_at：鐵絲還沒有點")
		return Vector3.RIGHT
	var span := point_at(meters + half_span) - point_at(meters - half_span)
	# 髮夾彎的兩臂疊在一起時前後兩點會重合，這時退回那一點自己的走向
	if span.is_zero_approx():
		var index := _segment_index_at(meters)
		span = _points[index + 1] - _points[index]
	return span.normalized()


## 鐵絲在 around_meters 前後 window_meters 的範圍裡，穿過「通過 center、沿 axis 方向」那條線的地方
## 沿 axis 離 center 多遠（有正負）。穿過好幾次就取最靠近 center 的，一次都沒有就回傳 INF。
func thread_offset(
	center: Vector3, axis: Vector3, around_meters: float, window_meters: float
) -> float:
	var best := INF
	if not is_usable():
		push_error("WirePath.thread_offset：鐵絲還沒有點")
		return best
	var first_index := _segment_index_at(around_meters - window_meters)
	var last_index := _segment_index_at(around_meters + window_meters)
	for index: int in range(first_index, last_index + 1):
		var offset := WireCollision.crossing_offset(
			_points[index], _points[index + 1], center, axis
		)
		if absf(offset) < absf(best):
			best = offset
	return best


## 回傳「這個公尺數落在第幾段」，一定是合法的段（0 到 點數-2）。
func _segment_index_at(meters: float) -> int:
	var index := _meters.bsearch(meters)
	if index >= _meters.size() or _meters[index] > meters:
		index -= 1
	return clampi(index, 0, _points.size() - 2)
