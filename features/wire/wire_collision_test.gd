extends SceneTree
## 碰撞計算的自動測試。跑法：godot --headless --path . --script res://features/wire/wire_collision_test.gd

const RING_INNER := 0.55
## 環那一圈的粗細（半徑）
const RING_THICKNESS := 0.05
const RING_OUTER := RING_INNER + RING_THICKNESS * 2.0
const WIRE := 0.07
const REACH := RING_OUTER + WIRE

var _failures := 0


func _init() -> void:
	_test_point_to_segment()
	_test_ring_and_wire()
	_test_crossing_offset()
	_test_upright_ring_on_level_wire()
	_test_ring_end_and_neighbor_wire()
	_test_segment_to_segment()
	_test_other_stretch_of_u_shape()
	_test_tight_tip_is_one_stretch()
	_test_other_stretch_bad_segment()
	print("wire_collision_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


func _test_point_to_segment() -> void:
	var seg_start := Vector3(0.0, 0.0, 0.0)
	var seg_end := Vector3(0.0, 10.0, 0.0)
	_check(
		is_equal_approx(
			WireCollision.distance_to_segment(Vector3(3.0, 5.0, 0.0), seg_start, seg_end), 3.0
		),
		"線段旁邊的點，距離是垂直距離"
	)
	_check(
		is_equal_approx(
			WireCollision.distance_to_segment(Vector3(0.0, 14.0, 0.0), seg_start, seg_end), 4.0
		),
		"超出線段尾端的點，距離算到端點"
	)
	_check(
		is_equal_approx(
			WireCollision.distance_to_segment(Vector3(1.0, 1.0, 0.0), seg_start, seg_start),
			sqrt(2.0)
		),
		"長度是零的線段不會除以零"
	)


func _test_ring_and_wire() -> void:
	_check(not WireCollision.ring_touches_wire(0.0, RING_INNER, WIRE), "鐵絲在正中間不算碰到")
	_check(not WireCollision.ring_touches_wire(0.47, RING_INNER, WIRE), "差一點點還沒碰到")
	_check(WireCollision.ring_touches_wire(0.49, RING_INNER, WIRE), "鐵絲貼到環的內緣算碰到")
	_check(not WireCollision.ring_touches_wire(-0.47, RING_INNER, WIRE), "往另一邊差一點點也還沒碰到")
	_check(WireCollision.ring_touches_wire(-0.49, RING_INNER, WIRE), "貼到另一邊的內緣也算碰到")
	_check(WireCollision.ring_touches_wire(INF, RING_INNER, WIRE), "鐵絲沒有穿過環算碰到")


func _test_crossing_offset() -> void:
	var seg_start := Vector3(-1.0, 0.0, 0.0)
	var seg_end := Vector3(1.0, 0.0, 0.0)
	var above := WireCollision.crossing_offset(
		seg_start, seg_end, Vector3(0.3, 0.2, 0.0), Vector3.UP
	)
	_check(is_equal_approx(above, -0.2), "環心在橫線上面 0.2，鐵絲從長軸往下 0.2 的地方穿過")
	var beyond := WireCollision.crossing_offset(
		seg_start, seg_end, Vector3(1.5, 0.0, 0.0), Vector3.UP
	)
	_check(is_inf(beyond), "環心超出線段的尾端，這一段沒有穿過環")
	var slanted_axis := Vector3(1.0, 1.0, 0.0).normalized()
	var slanted := WireCollision.crossing_offset(
		seg_start, seg_end, Vector3(0.0, 0.1, 0.0), slanted_axis
	)
	_check(is_equal_approx(slanted, -0.1 * sqrt(2.0)), "長軸斜 45 度時，穿過的地方沿長軸量比較遠")
	var lying := WireCollision.crossing_offset(
		seg_start, seg_end, Vector3(-3.0, 0.0, 0.0), Vector3.RIGHT
	)
	_check(is_equal_approx(lying, 2.0), "整段躺在長軸上不會除以零，取近的那一頭")


## 橫的鐵絲、直立的環：只有上下偏會碰到，沿著鐵絲前後移不會。
func _test_upright_ring_on_level_wire() -> void:
	var wire := PackedVector3Array([Vector3(-5.0, 0.0, 0.0), Vector3(5.0, 0.0, 0.0)])
	var slack := RING_INNER - WIRE
	for lift: float in [slack - 0.01, -(slack - 0.01)]:
		_check(not _upright_ring_touches(wire, Vector3(0.0, lift, 0.0)), "上下偏到差一點還沒碰到內緣")
	for lift: float in [slack + 0.01, -(slack + 0.01)]:
		_check(_upright_ring_touches(wire, Vector3(0.0, lift, 0.0)), "上下偏到貼到內緣算碰到")
	for along: float in [-4.0, -0.5, 0.5, 4.0]:
		_check(
			not _upright_ring_touches(wire, Vector3(along, slack - 0.01, 0.0)),
			"沿著鐵絲前後移，鐵絲離內緣一樣遠，不算碰到"
		)


## 直立的環（長軸朝上）放在 center，照規則有沒有碰到 wire：內緣和兩端都看。
func _upright_ring_touches(wire: PackedVector3Array, center: Vector3) -> bool:
	var offset := INF
	for index: int in range(wire.size() - 1):
		var crossing := WireCollision.crossing_offset(
			wire[index], wire[index + 1], center, Vector3.UP
		)
		if absf(crossing) < absf(offset):
			offset = crossing
	if WireCollision.ring_touches_wire(offset, RING_INNER, WIRE):
		return true
	for ring_end: Vector3 in WireCollision.ring_ends(
		center, Vector3.UP, RING_INNER, RING_THICKNESS
	):
		if WireCollision.ring_end_touches_wire(wire, ring_end, RING_THICKNESS, WIRE):
			return true
	return false


func _test_ring_end_and_neighbor_wire() -> void:
	var ring_ends := WireCollision.ring_ends(
		Vector3(2.0, 1.0, 0.0), Vector3.UP, RING_INNER, RING_THICKNESS
	)
	_check(ring_ends[0].is_equal_approx(Vector3(2.0, 0.4, 0.0)), "環的一端在長軸負的那一頭，圓心離環心 洞半徑+粗細")
	_check(ring_ends[1].is_equal_approx(Vector3(2.0, 1.6, 0.0)), "另一端在長軸正的那一頭")
	# 兩條平行的橫線，上面那條是環套著的，下面那條是旁邊的別段
	var wire := PackedVector3Array(
		[
			Vector3(-5.0, 0.0, 0.0),
			Vector3(5.0, 0.0, 0.0),
			Vector3(5.0, -1.0, 0.0),
			Vector3(-5.0, -1.0, 0.0)
		]
	)
	_check(
		is_equal_approx(WireCollision.distance_to_wire(wire, Vector3(0.0, -0.7, 0.0)), 0.3),
		"整條鐵絲離一個點多遠，取最近的那一段"
	)
	_check(not _upright_ring_touches(wire, Vector3.ZERO), "環在正中間，下端離旁邊那一段還有空")
	# 下端的圓心在環心下面 0.6，旁邊那一段在下面 1.0；兩者相距不到 粗細+鐵絲 = 0.12 就碰到
	_check(not _upright_ring_touches(wire, Vector3(0.0, -0.27, 0.0)), "下端差一點還沒掃到旁邊那一段")
	_check(_upright_ring_touches(wire, Vector3(0.0, -0.29, 0.0)), "下端掃到旁邊平行的那一段算碰到")
	_check(
		not WireCollision.ring_touches_wire(-0.29, RING_INNER, WIRE), "這時候套著的那一段還沒貼到內緣，是環的一端先碰到的"
	)


func _test_segment_to_segment() -> void:
	var gap := WireCollision.distance_between_segments(
		Vector3(-1.0, 0.0, 0.0),
		Vector3(1.0, 0.0, 0.0),
		Vector3(0.0, -1.0, 2.0),
		Vector3(0.0, 1.0, 2.0)
	)
	_check(is_equal_approx(gap, 2.0), "兩條交叉但不同深度的線段，距離是深度差")
	var parallel := WireCollision.distance_between_segments(
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 4.0, 0.0),
		Vector3(1.5, 1.0, 0.0),
		Vector3(1.5, 9.0, 0.0)
	)
	_check(is_equal_approx(parallel, 1.5), "平行的線段不會除以零")
	var end_to_end := WireCollision.distance_between_segments(
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 1.0, 0.0),
		Vector3(0.0, 3.0, 0.0),
		Vector3(5.0, 3.0, 0.0)
	)
	_check(is_equal_approx(end_to_end, 2.0), "碰不到的兩條線段，距離算到端點")


## 一條 U 形鐵絲：往上 4 公尺、往右 1 公尺、再往下 4 公尺。兩臂相距 1 公尺。
func _u_shape() -> PackedVector3Array:
	return PackedVector3Array(
		[
			Vector3(0.0, 0.0, 0.0),
			Vector3(0.0, 4.0, 0.0),
			Vector3(1.0, 4.0, 0.0),
			Vector3(1.0, 0.0, 0.0)
		]
	)


func _test_other_stretch_of_u_shape() -> void:
	var wire := _u_shape()
	# 環套在左臂（第 0 段）的中間
	var on_left := Vector3(0.0, 2.0, 0.0)
	var gap := WireCollision.other_stretch_gap(wire, 0, on_left, REACH, on_left)
	_check(is_equal_approx(gap, 1.0), "環心在左臂上，別段（右臂）離 1 公尺")
	var right_end := Vector3(RING_INNER + RING_THICKNESS, 2.0, 0.0)
	var from_end := WireCollision.other_stretch_gap(wire, 0, on_left, REACH, right_end)
	_check(is_equal_approx(from_end, 0.4), "從環朝右的那一端量，右臂只離 0.4")
	# 同一個位置，環如果是套在右臂（第 2 段）上，別段就變成左臂
	var leaning := Vector3(0.4, 2.0, 0.0)
	var from_right := WireCollision.other_stretch_gap(wire, 2, leaning, REACH, leaning)
	_check(is_equal_approx(from_right, 0.4), "套在右臂時，往回走到左臂才是別段")
	var straight := PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(0.0, 9.0, 0.0)])
	var beside := Vector3(0.1, 3.0, 0.0)
	_check(
		WireCollision.other_stretch_gap(straight, 0, beside, REACH, beside) == INF, "只有一段直線就沒有別段"
	)


## 很尖的轉角整個在環的附近時，兩臂是環正套著的同一段，不算別段。
func _test_tight_tip_is_one_stretch() -> void:
	var tip := PackedVector3Array(
		[Vector3(-0.3, -3.0, 0.0), Vector3(0.0, 0.0, 0.0), Vector3(0.3, -3.0, 0.0)]
	)
	var at_tip := Vector3(0.0, -0.2, 0.0)
	_check(
		WireCollision.other_stretch_gap(tip, 0, at_tip, REACH, at_tip) == INF,
		"尖角在環的附近，另一臂是同一段，不算別段"
	)
	# 離開尖角夠遠之後，鐵絲走出環又繞回來，另一臂就是別段了
	var down_the_arm := Vector3(-0.2, -2.0, 0.0)
	var gap := WireCollision.other_stretch_gap(tip, 0, down_the_arm, REACH, down_the_arm)
	_check(gap < 0.45 and gap > 0.35, "離尖角 2 公尺的地方，另一臂大約離 0.4")


func _test_other_stretch_bad_segment() -> void:
	print("（下面兩行 ERROR 是故意餵壞資料測出來的，不是測試失敗）")
	var wire := _u_shape()
	var far_away := Vector3(5.0, 5.0, 0.0)
	_check(
		is_zero_approx(WireCollision.other_stretch_gap(wire, 3, far_away, REACH, far_away)),
		"段的編號超出範圍，當成貼在一起"
	)
	_check(
		is_zero_approx(WireCollision.other_stretch_gap(wire, -1, far_away, REACH, far_away)),
		"段的編號是負的，當成貼在一起"
	)
