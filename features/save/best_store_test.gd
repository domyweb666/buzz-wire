extends SceneTree
## 最佳分數的自動測試，只測文字怎麼讀、哪些分數不收，不碰真正的存檔。
## 跑法：godot --headless --path . --script res://features/save/best_store_test.gd

var _failures := 0


func _init() -> void:
	_test_reads_good_text()
	_test_refuses_bad_text()
	_test_believable()
	_test_refuses_to_save()
	print("best_store_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


func _check_reads(text: String, wanted: int) -> void:
	var got := BestStore.parse_score(text)
	_check(got == wanted, "%s 應該讀成 %d，讀到 %d" % [text.left(60).c_escape(), wanted, got])


func _test_reads_good_text() -> void:
	_check_reads("best_score=123\n", 123)
	_check_reads("best_score=123", 123)
	_check_reads("best_score= 40 \r\n", 40)
	_check_reads("看不懂的一行\nbest_score=7\n", 7)
	_check_reads("best_score=%d\n" % BestStore.HIGHEST_BELIEVABLE_SCORE, 10_000_000)


func _test_refuses_bad_text() -> void:
	_check_reads("", BestStore.NO_RECORD)
	_check_reads("亂碼 = = [[[", BestStore.NO_RECORD)
	# 三關版存的是每關幾秒，不能當成分數
	_check_reads("level_1_seconds=12.345\nlevel_2_seconds=40\n", BestStore.NO_RECORD)
	for bad_number: String in [
		"", "0", "-5", "12.5", "1e3", "abc", '"123"', "nan", "inf", "0x10", "10000001"
	]:
		_check_reads("best_score=%s\n" % bad_number, BestStore.NO_RECORD)
	# 超長的數字轉換時會溢位，不能繞一圈變成合理的分數
	_check_reads("best_score=18446744073709551621\n", BestStore.NO_RECORD)
	_check_reads("best_score=%s\n" % "9".repeat(4000), BestStore.NO_RECORD)
	# 物件字串只能當成看不懂的文字，不准建立出來
	_check_reads('best_score=Object(Node,"name":"x")\n', BestStore.NO_RECORD)


func _test_believable() -> void:
	_check(BestStore.is_believable(1), "1 分可以當紀錄")
	_check(BestStore.is_believable(BestStore.HIGHEST_BELIEVABLE_SCORE), "剛好上限可以當紀錄")
	_check(not BestStore.is_believable(BestStore.NO_RECORD), "0 分不算紀錄")
	_check(not BestStore.is_believable(-1), "負的不算紀錄")
	_check(not BestStore.is_believable(BestStore.HIGHEST_BELIEVABLE_SCORE + 1), "超過上限不算紀錄")


## 這幾個分數在開檔之前就會被擋掉，所以不會動到真正的存檔。
func _test_refuses_to_save() -> void:
	print("（下面幾行 ERROR 是故意餵壞分數測出來的，不是測試失敗）")
	for bad_score: int in [0, -3, BestStore.HIGHEST_BELIEVABLE_SCORE + 1]:
		_check(not BestStore.save_score(bad_score), "%d 分不准存" % bad_score)
