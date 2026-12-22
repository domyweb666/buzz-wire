extends SceneTree
## 關卡造型的自動測試：圓角算得對不對，還有三關的鐵絲環過不過得去。
## 跑法：godot --headless --path . --script res://features/levels/level_shape_test.gd

## 環套在一段鐵絲的正中間時，環的兩端到旁邊別段鐵絲至少還要空這麼多，手才有地方抖。
## 環垂直於鐵絲，所以平行的兩段中心線要相距 環的一端最外緣 + 鐵絲的一半 + 這個餘裕（0.495）以上。
const SPARE_ROOM := 0.12
## 鐵絲走出環心這麼遠再繞回來的才算別段
const OTHER_STRETCH_REACH := RingController.OUTER_RADIUS + WirePath.RADIUS
## 轉角和尖角：環沿鐵絲的方向很薄，只有兩端會卡到。環套在正中間一路走，
## 兩端離鐵絲的任何一段（包含同一個尖角的另一臂）至少還要空這麼多。
const CORNER_ROOM := 0.08
## 手抖：環心往鐵絲的左邊或右邊偏這麼遠，整條也要走得完
const HAND_SHAKE := 0.1
## 沿著鐵絲每隔這麼遠檢查一次
const SAMPLE_METERS := 0.03
## 起點要在遊玩區左下這麼大的角落裡，終點要在右邊這麼寬的一條裡（佔遊玩區的比例）
const START_CORNER := Vector2(0.15, 0.3)
const END_STRIP := 0.15

## 兩段線段近到這樣就是真的交叉了（相鄰的圓角小段本來就靠很近，不能用鐵絲粗細來比）
const CROSSING_GAP := 0.0001

var _failures := 0
## 最近一次量到「不同段之間最近」是在哪裡，印出來方便改造型
var _tightest_place := Vector3.ZERO


func _init() -> void:
	_test_rounded_corner()
	_test_half_circle_from_two_corners()
	_test_bad_corners_are_refused()
	for level_number: int in range(1, LevelCatalog.count() + 1):
		_test_level(level_number)
	print("level_shape_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


func _length_of(points: PackedVector3Array) -> float:
	var path := WirePath.new()
	path.append_points(points)
	return path.end_meters()


func _test_rounded_corner() -> void:
	var points := LevelShape.build(
		PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.5), Vector3(2.0, 2.0, 0.0)])
	)
	_check(points[0].is_equal_approx(Vector3.ZERO), "第一個點是起點")
	_check(points[points.size() - 1].is_equal_approx(Vector3(2.0, 2.0, 0.0)), "最後一個點是終點")
	var arc_center := Vector3(1.5, 0.5, 0.0)
	for point: Vector3 in points.slice(1, points.size() - 1):
		_check(absf(point.distance_to(arc_center) - 0.5) < 0.0001, "圓角上每一點離圓心都是半徑")
		_check(is_zero_approx(point.z), "每個點都在同一個平面上")
	_check(absf(_length_of(points) - (3.0 + PI * 0.25)) < 0.01, "兩段直線各少 0.5，多一段四分之一圓")


func _test_half_circle_from_two_corners() -> void:
	# 兩個圓角剛好把中間那段直線用完，拼成一個半圓
	var points := LevelShape.build(
		PackedVector3Array(
			[
				Vector3(0.0, 0.0, 0.0),
				Vector3(0.0, 1.0, 1.0),
				Vector3(2.0, 1.0, 1.0),
				Vector3(2.0, 0.0, 0.0)
			]
		)
	)
	_check(not points.is_empty(), "剛好用完直線的兩個圓角是合法的")
	for point: Vector3 in points:
		_check(absf(point.distance_to(Vector3(1.0, 0.0, 0.0)) - 1.0) < 0.0001, "半圓上每一點離圓心都是半徑")


func _test_bad_corners_are_refused() -> void:
	print("（下面兩行 ERROR 是故意餵壞資料測出來的，不是測試失敗）")
	var too_round := LevelShape.build(
		PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(1.0, 0.0, 3.0), Vector3(1.0, 1.0, 0.0)])
	)
	_check(too_round.is_empty(), "圓角比直線還長就不做")
	_check(LevelShape.build(PackedVector3Array([Vector3.ZERO])).is_empty(), "只有一個點就不做")


func _test_level(level_number: int) -> void:
	var points := LevelCatalog.wire_points(level_number)
	var name := "第 %d 關" % level_number
	_check(points.size() >= 2, "%s 做得出鐵絲" % name)
	if points.size() < 2:
		return
	var path := WirePath.new()
	path.append_points(points)
	_check_inside_play_area(points, name)
	_check_starts_left_ends_right(points, name)
	_check_never_crosses_itself(path.points(), name)
	var smallest_gap := _smallest_room_to_other_stretches(path)
	_check(
		smallest_gap >= SPARE_ROOM,
		"%s 環的兩端離別段鐵絲最近只空 %.3f，至少要 %.3f" % [name, smallest_gap, SPARE_ROOM]
	)
	var gap_place := _tightest_place
	var smallest_room := _smallest_room_at_ring_ends(path)
	_check(
		smallest_room >= CORNER_ROOM,
		"%s 環的兩端離鐵絲最近只空 %.3f，至少要 %.3f" % [name, smallest_room, CORNER_ROOM]
	)
	for sideways: float in [0.0, HAND_SHAKE, -HAND_SHAKE]:
		_check_ring_can_walk_through(path, name, sideways)
	print(
		(
			(
				"%s：長度 %.1f 公尺、%d 個點、環的兩端離別段鐵絲最少空 %.3f 公尺（至少要 %.3f）在 %s、"
				% [
					name,
					path.end_meters(),
					path.points().size(),
					smallest_gap,
					SPARE_ROOM,
					gap_place
				]
			)
			+ ("轉角處離同一段最少空 %.3f 公尺（至少要 %.3f）在 %s" % [smallest_room, CORNER_ROOM, _tightest_place])
		)
	)


## (c) 整條鐵絲在遊玩區內，而且離邊界夠遠，環套在上面不管轉到哪個方向都不會超出去。
func _check_inside_play_area(points: PackedVector3Array, name: String) -> void:
	var room := LevelShape.PLAY_AREA.grow(-RingController.OUTER_RADIUS)
	for point: Vector3 in points:
		if not room.has_point(Vector2(point.x, point.y)) or not is_zero_approx(point.z):
			_check(false, "%s 的鐵絲跑到遊玩區外：%s" % [name, point])
			return


func _check_starts_left_ends_right(points: PackedVector3Array, name: String) -> void:
	var area := LevelShape.PLAY_AREA
	var start := (Vector2(points[0].x, points[0].y) - area.position) / area.size
	var end_x := (points[points.size() - 1].x - area.position.x) / area.size.x
	_check(start.x <= START_CORNER.x and start.y <= START_CORNER.y, "%s 起點在左下" % name)
	_check(end_x >= 1.0 - END_STRIP, "%s 終點在右邊" % name)


## (a) 鐵絲不自我相交：任兩段不相連的線段都沒有碰在一起。
func _check_never_crosses_itself(points: PackedVector3Array, name: String) -> void:
	for first: int in range(points.size() - 1):
		for second: int in range(first + 2, points.size() - 1):
			var gap := WireCollision.distance_between_segments(
				points[first], points[first + 1], points[second], points[second + 1]
			)
			if gap < CROSSING_GAP:
				_check(false, "%s 的鐵絲在 %s 附近自己碰到自己" % [name, points[first]])
				return


## 環套在第 meters 公尺的正中間時，兩端斷面的圓心。
func _ring_ends_at(path: WirePath, meters: float) -> PackedVector3Array:
	return WireCollision.ring_ends(
		path.point_at(meters),
		RingWalk.axis_at(path, meters),
		RingController.INNER_RADIUS,
		RingController.THICKNESS
	)


## (b) 環套在鐵絲正中間沿著走一遍，回傳環的兩端離「環沒套著的那些段」最少還空多少
## （已經扣掉環和鐵絲的粗細）。
func _smallest_room_to_other_stretches(path: WirePath) -> float:
	var smallest := INF
	var meters := 0.0
	while meters <= path.end_meters():
		var center := path.point_at(meters)
		var here := path.nearest(center, meters, SAMPLE_METERS)
		for ring_end: Vector3 in _ring_ends_at(path, meters):
			var gap := WireCollision.other_stretch_gap(
				path.points(), here.segment, center, OTHER_STRETCH_REACH, ring_end
			)
			var room := gap - RingController.THICKNESS - WirePath.RADIUS
			if room < smallest:
				smallest = room
				_tightest_place = center
		meters += SAMPLE_METERS
	return smallest


## (d) 環套在鐵絲正中間沿著走一遍，回傳環的兩端離鐵絲的任何一段（包含環正套著的這一段）
## 最少還空多少。已經扣掉環和鐵絲的粗細，負的就是卡住。
func _smallest_room_at_ring_ends(path: WirePath) -> float:
	var smallest := INF
	var meters := 0.0
	while meters <= path.end_meters():
		for ring_end: Vector3 in _ring_ends_at(path, meters):
			var room := (
				WireCollision.distance_to_wire(path.points(), ring_end)
				- RingController.THICKNESS
				- WirePath.RADIUS
			)
			if room < smallest:
				smallest = room
				_tightest_place = path.point_at(meters)
		meters += SAMPLE_METERS
	return smallest


## (e) 用玩的時候同一套規則，把環從頭拖到尾：每個轉角都過得去，一路到終點。
## sideways 是環心一路往鐵絲的旁邊偏多遠（正負是左右），0 就是貼著鐵絲。
func _check_ring_can_walk_through(path: WirePath, name: String, sideways: float) -> void:
	var spot := RingWalk.Spot.new()
	spot.center = path.point_at(0.0)
	var meters := 0.0
	while meters < path.end_meters() and not spot.is_at_end:
		meters = minf(meters + SAMPLE_METERS, path.end_meters())
		var target := path.point_at(meters) + RingWalk.axis_at(path, meters) * sideways
		spot = RingWalk.sweep(path, spot.meters, spot.center, target)
		if spot.is_touching:
			_check(false, "%s 環偏 %.2f 走到第 %.2f 公尺 %s 過不去" % [name, sideways, meters, spot.center])
			return
	_check(spot.is_at_end, "%s 環偏 %.2f 走得到終點" % [name, sideways])
