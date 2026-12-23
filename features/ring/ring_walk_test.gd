extends SceneTree
## 環沿鐵絲走的自動測試：進度只能沿著鐵絲連續前進，不能跳到旁邊那一段，也不能甩很快穿過去。
## 跑法：godot --headless --path . --script res://features/ring/ring_walk_test.gd

## 拿幾條隨機鐵絲來試，每條往上接多高（公尺）
const TRACK_COUNT := 4
const TRACK_Y := 40.0
## U 形測試鐵絲的兩臂相距多遠。比最密的造型還密，環的一端會比內緣先碰到旁邊那一臂。
const ARM_GAP := 0.29
const REACH := RingController.OUTER_RADIUS + WirePath.RADIUS
## 檢查「中間那段鐵絲是不是都在環裡」時，每隔這麼遠看一個點
const BETWEEN_SAMPLE_METERS := 0.02
## 每條鐵絲沿著鐵絲每隔這麼遠試一次往外拖
const TRY_EVERY_METERS := 0.37
## 每個位置往這麼多個方向各拖一次
const DIRECTIONS := 12
## 慢慢拖：每一格拖這麼遠，總共拖這麼多格
const SLOW_STEP_METERS := 0.05
const SLOW_STEPS := 40
## 甩很快：一格就拖這麼遠，會橫跨好幾段鐵絲
const FLING_METERS := 3.0
## 檢查環的方向連不連續時，沿著鐵絲每一步走這麼遠（畫面上半個像素）
const TURN_STEP_METERS := 0.005
## 這麼小的一步，環最多只准轉這麼多（弧度，大約 6 度）
const LARGEST_TURN_PER_STEP := 0.105

var _failures := 0


func _init() -> void:
	_test_walks_along_and_reaches_end()
	_test_leaving_the_wire_touches()
	_test_cannot_hop_to_the_other_arm()
	_test_fling_does_not_pass_through()
	_test_upright_ring_on_level_wire()
	_test_ring_end_hits_the_next_arm()
	_test_axis_turns_smoothly_at_sharp_corners()
	for track_number: int in range(1, TRACK_COUNT + 1):
		_test_track_has_no_shortcut(track_number)
	print("ring_walk_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


## 用開局大小的環走。
func _sweep(
	path: WirePath, from_meters: float, from_center: Vector3, to_center: Vector3
) -> RingWalk.Spot:
	return RingWalk.sweep(path, from_meters, from_center, to_center, RingController.INNER_RADIUS)


## 第 number 條隨機鐵絲，接到 TRACK_Y 這麼高。
func _track_path(number: int) -> WirePath:
	var track := Track.new(number)
	track.extend_to(TRACK_Y)
	return track.path


## 一條 U 形鐵絲：往上 4 公尺、往右 ARM_GAP、再往下 4 公尺。
func _u_shape() -> WirePath:
	var path := WirePath.new()
	path.append_points(
		PackedVector3Array(
			[
				Vector3(0.0, 0.0, 0.0),
				Vector3(0.0, 4.0, 0.0),
				Vector3(ARM_GAP, 4.0, 0.0),
				Vector3(ARM_GAP, 0.0, 0.0)
			]
		)
	)
	return path


func _test_walks_along_and_reaches_end() -> void:
	var path := _u_shape()
	var up_the_arm := _sweep(path, 0.0, Vector3.ZERO, Vector3(0.04, 3.0, 0.0))
	_check(not up_the_arm.is_touching, "貼著鐵絲往上拖不算碰到")
	_check(is_equal_approx(up_the_arm.meters, 3.0), "往上拖 3 公尺，進度就是第 3 公尺")
	_check(not up_the_arm.is_at_end, "還沒到尾端")
	var to_end := _sweep(
		path, 7.5 + ARM_GAP, Vector3(ARM_GAP, 0.5, 0.0), Vector3(ARM_GAP, -0.6, 0.0)
	)
	_check(to_end.is_at_end and not to_end.is_touching, "拖過尾端算走到終點，不算碰到")
	_check(to_end.meters >= path.end_meters() - RingWalk.END_WITHIN_METERS, "進度停在尾端")


func _test_leaving_the_wire_touches() -> void:
	var path := _u_shape()
	var slack := RingController.INNER_RADIUS - WirePath.RADIUS
	var inside := _sweep(path, 2.0, Vector3(0.0, 2.0, 0.0), Vector3(-slack + 0.01, 2.0, 0.0))
	_check(not inside.is_touching, "鐵絲還在洞裡不算碰到")
	var outside := _sweep(path, 2.0, Vector3(0.0, 2.0, 0.0), Vector3(-slack - 0.01, 2.0, 0.0))
	_check(outside.is_touching, "鐵絲貼到洞的內緣算碰到")
	var below_start := _sweep(path, 0.0, Vector3.ZERO, Vector3(0.0, -1.0, 0.0))
	_check(below_start.is_touching, "從起點往回拖出鐵絲算碰到")


## 環套在左臂，直接往右臂拖：一定先碰到，進度不會變成右臂的公尺數。
func _test_cannot_hop_to_the_other_arm() -> void:
	var path := _u_shape()
	var hop := _sweep(path, 2.0, Vector3(0.0, 2.0, 0.0), Vector3(ARM_GAP, 2.0, 0.0))
	_check(hop.is_touching, "拖到旁邊那一段會先碰到")
	_check(hop.meters < 2.5, "進度留在原本那一段（右臂同高的地方超過第 6 公尺）")
	# 就算一小步一小步慢慢挪也一樣
	var spot := RingWalk.Spot.new()
	spot.meters = 2.0
	spot.center = Vector3(0.0, 2.0, 0.0)
	while not spot.is_touching and spot.center.x < ARM_GAP:
		spot = _sweep(path, spot.meters, spot.center, spot.center + Vector3(0.01, 0.0, 0.0))
	_check(spot.is_touching, "慢慢挪過去也會先碰到")
	_check(spot.meters < 2.5, "慢慢挪，進度也留在原本那一段")


func _test_fling_does_not_pass_through() -> void:
	var path := _u_shape()
	var fling := _sweep(path, 2.0, Vector3(0.0, 2.0, 0.0), Vector3(FLING_METERS, 2.0, 0.0))
	_check(fling.is_touching, "一格甩過兩段鐵絲會碰到")
	_check(fling.center.x < ARM_GAP, "環停在碰到的地方，沒有穿過旁邊那一段")
	_check(fling.meters < 2.5, "甩過去進度不會跳")


## 一條橫的鐵絲，從 (0, 0) 往右 6 公尺。環套在上面是直立的。
func _level_wire() -> WirePath:
	var path := WirePath.new()
	path.append_points(PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(6.0, 0.0, 0.0)]))
	return path


## 鐵絲是橫的，環就是直的：只有上下偏會碰到內緣，沿著鐵絲前後移不會。
func _test_upright_ring_on_level_wire() -> void:
	var path := _level_wire()
	var slack := RingController.INNER_RADIUS - WirePath.RADIUS
	var on_wire := Vector3(2.0, 0.0, 0.0)
	_check(RingWalk.axis_at(path, 2.0).is_equal_approx(Vector3.UP), "橫的鐵絲上，環的長軸是直的")
	for lift: float in [slack - 0.01, -(slack - 0.01)]:
		var near_edge := _sweep(path, 2.0, on_wire, on_wire + Vector3(0.0, lift, 0.0))
		_check(not near_edge.is_touching, "往上或往下偏到差一點，還沒碰到內緣")
		var slide := _sweep(path, 2.0, near_edge.center, near_edge.center + Vector3.RIGHT * 3.0)
		_check(not slide.is_touching, "偏著沿鐵絲往前拖 3 公尺，不算碰到")
		_check(is_equal_approx(slide.meters, 5.0), "往前拖 3 公尺，進度就多 3 公尺")
		var back := _sweep(path, 5.0, slide.center, near_edge.center)
		_check(not back.is_touching and is_equal_approx(back.meters, 2.0), "再沿鐵絲拖回來也不算碰到")
	for lift: float in [slack + 0.01, -(slack + 0.01)]:
		var past_edge := _sweep(path, 2.0, on_wire, on_wire + Vector3(0.0, lift, 0.0))
		_check(past_edge.is_touching, "往上或往下偏到貼到內緣算碰到")
		var toward_wire := Vector3(0.0, -signf(lift), 0.0)
		var edge := past_edge.center + toward_wire * RingController.INNER_RADIUS
		_check(past_edge.contact.is_equal_approx(edge), "碰到的地方是洞的內緣靠鐵絲的那一邊")
		_check(absf(past_edge.contact.y) < WirePath.RADIUS + 0.05, "那一點就在鐵絲的表面附近")


## 環套在 U 形的左臂（環是橫的），往右臂靠：環朝右的那一端會先掃到右臂，這時左臂還沒貼到內緣。
func _test_ring_end_hits_the_next_arm() -> void:
	var path := _u_shape()
	var on_left := Vector3(0.0, 2.0, 0.0)
	var slack := RingController.INNER_RADIUS - WirePath.RADIUS
	# 右臂在 ARM_GAP，環的右端最外緣在環心右邊 OUTER_RADIUS，再扣掉鐵絲的一半就是還能靠多近
	var room := ARM_GAP - RingController.OUTER_RADIUS - WirePath.RADIUS
	_check(room < slack, "這個測試要的是：環的一端比內緣先碰到")
	var close := _sweep(path, 2.0, on_left, on_left + Vector3(room - 0.01, 0.0, 0.0))
	_check(not close.is_touching, "右端差一點還沒掃到右臂")
	var swept := _sweep(path, 2.0, on_left, on_left + Vector3(room + 0.01, 0.0, 0.0))
	_check(swept.is_touching, "右端掃到旁邊平行的那一段算碰到")
	_check(swept.contact.x > swept.center.x + slack, "碰到的地方是環的右端，不是內緣")


## 環的方向跟著鐵絲轉。就算是沒有圓角的尖角，也是一小步一小步轉過去，不會一步就翻面。
func _test_axis_turns_smoothly_at_sharp_corners() -> void:
	var sharp := WirePath.new()
	# 一個直角，再一個往回折 135 度的尖角
	sharp.append_points(
		PackedVector3Array(
			[
				Vector3(0.0, 0.0, 0.0),
				Vector3(2.0, 0.0, 0.0),
				Vector3(2.0, 2.0, 0.0),
				Vector3(4.0, 0.0, 0.0),
				Vector3(6.0, 0.0, 0.0)
			]
		)
	)
	_check(_largest_turn(sharp) <= LARGEST_TURN_PER_STEP, "尖角上環的方向一步最多轉 6 度")
	_check(RingWalk.axis_at(sharp, 1.0).is_equal_approx(Vector3.UP), "橫的那段上環是直的")
	_check(RingWalk.axis_at(sharp, 3.0).is_equal_approx(Vector3.LEFT), "直的那段上環是橫的")
	for track_number: int in range(1, TRACK_COUNT + 1):
		var path := _track_path(track_number)
		var largest := _largest_turn(path)
		_check(largest <= LARGEST_TURN_PER_STEP, "第 %d 條環的方向一步最多轉 6 度" % track_number)
		print("第 %d 條：沿鐵絲每走 0.5 公分，環最多轉 %.1f 度" % [track_number, rad_to_deg(largest)])


## 沿著鐵絲一小步一小步走，回傳相鄰兩步之間環的長軸最多轉了多少（弧度）。
func _largest_turn(path: WirePath) -> float:
	var largest := 0.0
	var before := RingWalk.axis_at(path, 0.0)
	var meters := TURN_STEP_METERS
	while meters <= path.end_meters():
		var axis := RingWalk.axis_at(path, meters)
		largest = maxf(largest, before.angle_to(axis))
		before = axis
		meters += TURN_STEP_METERS
	return largest


## 每條鐵絲的每個位置、每個方向都拖拖看：沒碰到的每一步，進度走過的那段鐵絲都要整個在環裡面。
func _test_track_has_no_shortcut(track_number: int) -> void:
	var path := _track_path(track_number)
	var tries := 0
	var meters := 0.0
	while meters < path.end_meters():
		for count: int in range(DIRECTIONS):
			var heading := Vector3.RIGHT.rotated(
				Vector3.BACK, TAU * float(count) / float(DIRECTIONS)
			)
			_drag_slowly(path, meters, heading, track_number)
			_fling(path, meters, heading, track_number)
			tries += 2
		meters += TRY_EVERY_METERS
	print("第 %d 條：試了 %d 次往外拖，進度都沒有跳段" % [track_number, tries])


func _drag_slowly(path: WirePath, from_meters: float, heading: Vector3, track_number: int) -> void:
	var spot := RingWalk.Spot.new()
	spot.meters = from_meters
	spot.center = path.point_at(from_meters)
	for count: int in range(SLOW_STEPS):
		var before := spot.meters
		spot = _sweep(path, before, spot.center, spot.center + heading * SLOW_STEP_METERS)
		if spot.is_touching or spot.is_at_end:
			return
		if not _is_wire_between_inside_ring(path, before, spot.meters, spot.center):
			_check(
				false,
				(
					"第 %d 條：從第 %.2f 公尺往 %s 慢慢拖，進度從 %.2f 跳到 %.2f，中間的鐵絲不在環裡"
					% [track_number, from_meters, heading, before, spot.meters]
				)
			)
			return


## 一格拖 3 公尺。不管最後有沒有碰到，進度走過的那段鐵絲都要貼著手拖的那條直線：
## 每一點離直線不超過環的外緣（再加一小步）。離得更遠就代表進度是隔空跳過去的。
func _fling(path: WirePath, from_meters: float, heading: Vector3, track_number: int) -> void:
	var start := path.point_at(from_meters)
	var spot := _sweep(path, from_meters, start, start + heading * FLING_METERS)
	var meters := minf(from_meters, spot.meters)
	while meters <= maxf(from_meters, spot.meters):
		var off_line := WireCollision.distance_to_segment(path.point_at(meters), start, spot.center)
		if off_line > REACH + RingWalk.STEP_METERS:
			_check(
				false,
				(
					"第 %d 條：從第 %.2f 公尺往 %s 甩，進度跳到 %.2f，中間的鐵絲環根本沒經過"
					% [track_number, from_meters, heading, spot.meters]
				)
			)
			return
		meters += BETWEEN_SAMPLE_METERS


## 進度從 from_meters 變到 to_meters，中間那段鐵絲是不是整個在環的外緣以內。
## 是的話，環是真的套著那段鐵絲走過去的，不是隔空跳。
func _is_wire_between_inside_ring(
	path: WirePath, from_meters: float, to_meters: float, center: Vector3
) -> bool:
	var low := minf(from_meters, to_meters)
	var high := maxf(from_meters, to_meters)
	var meters := low
	while meters <= high:
		if path.point_at(meters).distance_to(center) > REACH:
			return false
		meters += BETWEEN_SAMPLE_METERS
	return path.point_at(high).distance_to(center) <= REACH
