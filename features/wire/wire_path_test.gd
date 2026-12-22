extends SceneTree
## 鐵絲距離計算的自動測試。跑法：godot --headless --path . --script res://features/wire/wire_path_test.gd

var _failures := 0


func _init() -> void:
	_test_meters_and_seams()
	_test_nearest_stays_in_window()
	_test_points_are_what_went_in()
	_test_heading_turns_gradually()
	_test_thread_offset()
	print("wire_path_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


## 一條 U 形鐵絲：往上 10 公尺、往右 4 公尺、再往下 10 公尺。
func _u_shape() -> WirePath:
	var path := WirePath.new()
	path.append_points(PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(0.0, 10.0, 0.0)]))
	# 第二段的第一個點跟前一段的最後一個點重複，模擬轉角頭尾跟直線端點重複
	path.append_points(PackedVector3Array([Vector3(0.0, 10.0, 0.0), Vector3(4.0, 10.0, 0.0)]))
	path.append_points(PackedVector3Array([Vector3(4.0, 10.0, 0.0), Vector3(4.0, 0.0, 0.0)]))
	return path


func _test_meters_and_seams() -> void:
	var path := _u_shape()
	_check(is_equal_approx(path.end_meters(), 24.0), "接點重複的點不會多算長度")
	_check(path.point_at(5.0).is_equal_approx(Vector3(0.0, 5.0, 0.0)), "第 5 公尺在第一段中間")
	_check(path.point_at(12.0).is_equal_approx(Vector3(2.0, 10.0, 0.0)), "第 12 公尺在橫的那段")
	_check(path.point_at(999.0).is_equal_approx(Vector3(4.0, 0.0, 0.0)), "超過尾端就停在尾端")


func _test_nearest_stays_in_window() -> void:
	var path := _u_shape()
	var on_first := path.nearest(Vector3(0.3, 5.0, 0.0), 5.0, 2.0)
	_check(is_equal_approx(on_first.meters, 5.0), "環在第一段旁邊，距離是 5")
	_check(is_equal_approx(on_first.distance, 0.3), "離鐵絲 0.3")
	_check(on_first.segment == 0, "最近點落在第 0 段")
	var on_top := path.nearest(Vector3(2.0, 10.2, 0.0), 12.0, 2.0)
	_check(on_top.segment == 1, "環在橫的那段旁邊，最近點落在第 1 段")
	# 環隔空跳到 U 形的另一邊：那裡其實是第 19 公尺，但目前距離是 5，不准認
	var jumped := path.nearest(Vector3(4.0, 5.0, 0.0), 5.0, 2.0)
	_check(jumped.meters < 8.0, "隔空跳到另一段，距離不會跟著跳")
	_check(jumped.distance > 3.0, "隔空跳過去會被判成離開鐵絲")


func _test_points_are_what_went_in() -> void:
	var points := _u_shape().points()
	_check(points.size() == 4, "接點重複的點只留一個，U 形剩四個點")
	_check(points[1].is_equal_approx(Vector3(0.0, 10.0, 0.0)), "點的順序跟放進去的一樣")
	_check(points[3].is_equal_approx(Vector3(4.0, 0.0, 0.0)), "最後一個點是尾端")


func _test_heading_turns_gradually() -> void:
	var path := _u_shape()
	_check(path.heading_at(5.0, 0.5).is_equal_approx(Vector3.UP), "直的那段中間，走向朝上")
	_check(path.heading_at(12.0, 0.5).is_equal_approx(Vector3.RIGHT), "橫的那段中間，走向朝右")
	_check(path.heading_at(0.0, 0.5).is_equal_approx(Vector3.UP), "在起點，前後那一小段只剩前面，走向還是朝上")
	var at_corner := path.heading_at(10.0, 0.5)
	_check(at_corner.is_equal_approx(Vector3(1.0, 1.0, 0.0).normalized()), "正在直角上，走向是前後兩邊的平均")
	var before_corner := path.heading_at(9.75, 0.5)
	_check(before_corner.x > 0.0 and before_corner.x < at_corner.x, "快到直角時走向已經開始轉，還沒轉到一半")
	# 折回原路的髮夾彎：前後兩點重合，不能除以零
	var hairpin := WirePath.new()
	hairpin.append_points(
		PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(2.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.0)])
	)
	_check(is_equal_approx(hairpin.heading_at(2.0, 0.5).length(), 1.0), "髮夾彎的尖端也給得出走向")


func _test_thread_offset() -> void:
	var path := _u_shape()
	var beside := path.thread_offset(Vector3(0.3, 5.0, 0.0), Vector3.LEFT, 5.0, 2.0)
	_check(is_equal_approx(beside, 0.3), "環心在直的那段右邊 0.3，鐵絲從長軸往左 0.3 的地方穿過")
	var along := path.thread_offset(Vector3(0.3, 7.0, 0.0), Vector3.LEFT, 7.0, 2.0)
	_check(is_equal_approx(along, 0.3), "沿著鐵絲往前移，穿過的地方離環心一樣遠")
	var below_start := path.thread_offset(Vector3(0.0, -0.5, 0.0), Vector3.LEFT, 0.0, 2.0)
	_check(is_inf(below_start), "環心退到起點外面，鐵絲沒有穿過環")
	# 長軸橫著掃過去會碰到 U 形的另一臂，但那不在這附近的範圍裡
	var only_near := path.thread_offset(Vector3(3.9, 5.0, 0.0), Vector3.LEFT, 5.0, 2.0)
	_check(is_equal_approx(only_near, 3.9), "只認這附近的鐵絲，不認旁邊別段")
