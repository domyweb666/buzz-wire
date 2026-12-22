extends SceneTree
## 每關最佳時間的自動測試，只測文字的讀和寫，不碰真正的存檔。
## 跑法：godot --headless --path . --script res://features/save/best_store_test.gd

const LEVELS := 3

var _failures := 0


func _init() -> void:
	_test_reads()
	_test_writes()
	print("best_store_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


func _test_reads() -> void:
	_check_reads(
		"level_1_seconds=12.345\nlevel_2_seconds=40\nlevel_3_seconds=88.5\n", [12.345, 40.0, 88.5]
	)
	_check_reads("level_2_seconds=40.25\r\n", [0.0, 40.25, 0.0])
	_check_reads("", [0.0, 0.0, 0.0])
	_check_reads("亂碼 = = [[[", [0.0, 0.0, 0.0])
	# 舊版存的是最佳距離，那一行直接忽略
	_check_reads("[record]\n\nbest_meters=13.95931039378047\n", [0.0, 0.0, 0.0])
	_check_reads("level_1_seconds=-5.0\nlevel_2_seconds=0\nlevel_3_seconds=7\n", [0.0, 0.0, 7.0])
	_check_reads(
		"level_1_seconds=nan\nlevel_2_seconds=inf\nlevel_3_seconds=-inf\n", [0.0, 0.0, 0.0]
	)
	_check_reads("level_1_seconds=1e300\nlevel_2_seconds=86400.5\n", [0.0, 0.0, 0.0])
	_check_reads('level_1_seconds="123"\nlevel_2_seconds=\nlevel_3_seconds=abc\n', [0.0, 0.0, 0.0])
	# 物件字串只能當成看不懂的文字，不准建立出來
	_check_reads('level_1_seconds=Object(Node,"name":"x")\n', [0.0, 0.0, 0.0])
	# 存檔裡多出來的關卡不理它
	_check_reads("level_4_seconds=5\nlevel_0_seconds=5\nlevel_-1_seconds=5\n", [0.0, 0.0, 0.0])
	_check(BestStore.parse_times("level_1_seconds=5\n", -2).is_empty(), "關卡數是負的就回傳空的，不當機")


func _test_writes() -> void:
	var written := BestStore.format_times(PackedFloat64Array([12.3456, 0.0, 88.5]))
	_check(
		written == "level_1_seconds=12.346\nlevel_3_seconds=88.5\n",
		"只寫有紀錄的關卡，一關一行：%s" % written.c_escape()
	)
	_check_reads(written, [12.346, 0.0, 88.5])
	print("（下面幾行 ERROR 是故意餵壞資料測出來的，不是測試失敗）")
	for bad_seconds: float in [NAN, INF, -INF, -3.0, 1e300, 86400.5]:
		var refused := BestStore.format_times(PackedFloat64Array([5.0, bad_seconds, 6.0]))
		_check(refused.is_empty(), "有一關是 %s 就整份都不寫" % bad_seconds)
	_check(BestStore.format_times(PackedFloat64Array([0.0, 0.0, 0.0])).is_empty(), "一筆紀錄都沒有就不寫")


func _check_reads(text: String, wanted: Array[float]) -> void:
	var got := BestStore.parse_times(text, LEVELS)
	var is_same := got.size() == wanted.size()
	for index: int in range(mini(got.size(), wanted.size())):
		is_same = is_same and is_equal_approx(got[index], wanted[index])
	_check(is_same, "%s 應該讀成 %s，讀到 %s" % [text.c_escape(), wanted, got])
