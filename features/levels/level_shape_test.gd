extends SceneTree
## 轉折點變成鐵絲的自動測試：圓角算得對不對。隨機造型過不過得去在 track_test.gd。
## 跑法：godot --headless --path . --script res://features/levels/level_shape_test.gd

var _failures := 0


func _init() -> void:
	_test_rounded_corner()
	_test_half_circle_from_two_corners()
	_test_bad_corners_are_refused()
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
