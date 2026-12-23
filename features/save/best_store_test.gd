extends SceneTree
## 最佳紀錄的自動測試，只測文字怎麼讀、哪些數字不收，不碰真正的存檔。
## 跑法：godot --headless --path . --script res://features/save/best_store_test.gd

var _failures := 0


func _init() -> void:
	_test_reads_good_text()
	_test_refuses_bad_text()
	_test_seconds()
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
	var got := BestStore.parse_record(text).meters
	_check(got == wanted, "%s 應該讀成 %d，讀到 %d" % [text.left(60).c_escape(), wanted, got])


func _test_reads_good_text() -> void:
	_check_reads("best_meters=123\n", 123)
	_check_reads("best_meters=123", 123)
	_check_reads("best_meters= 40 \r\n", 40)
	_check_reads("看不懂的一行\nbest_meters=7\n", 7)
	_check_reads("best_meters=%d\n" % BestStore.HIGHEST_BELIEVABLE_METERS, 1_000_000)


func _test_refuses_bad_text() -> void:
	_check_reads("", BestStore.NO_RECORD)
	_check_reads("亂碼 = = [[[", BestStore.NO_RECORD)
	# 三關版存的是每關幾秒，不能當成公尺數
	_check_reads("level_1_seconds=12.345\nlevel_2_seconds=40\n", BestStore.NO_RECORD)
	# 撿光點版存的是分數，也不能當成公尺數
	_check_reads("best_score=521\n", BestStore.NO_RECORD)
	for bad_number: String in [
		"", "0", "-5", "12.5", "1e3", "abc", '"123"', "nan", "inf", "0x10", "1000001"
	]:
		_check_reads("best_meters=%s\n" % bad_number, BestStore.NO_RECORD)
	# 超長的數字轉換時會溢位，不能繞一圈變成合理的紀錄
	_check_reads("best_meters=18446744073709551621\n", BestStore.NO_RECORD)
	_check_reads("best_meters=%s\n" % "9".repeat(4000), BestStore.NO_RECORD)
	# 物件字串只能當成看不懂的文字，不准建立出來
	_check_reads('best_meters=Object(Node,"name":"x")\n', BestStore.NO_RECORD)


func _test_seconds() -> void:
	var record := BestStore.parse_record("best_meters=12\nbest_tenths=345\n")
	_check(record.meters == 12 and record.tenths == 345, "公尺和秒數都讀得到")
	var again := BestStore.parse_record(BestStore.record_text(record))
	_check(again.meters == 12 and again.tenths == 345, "寫出去再讀回來要一樣")
	for bad_tenths: String in ["", "best_tenths=-5", "best_tenths=1.5", "best_tenths=9999999999"]:
		record = BestStore.parse_record("best_meters=12\n%s\n" % bad_tenths)
		_check(record.meters == 12, "秒數壞掉，公尺還是要留著：%s" % bad_tenths)
		_check(record.tenths == BestStore.NO_TENTHS, "壞掉的秒數不採用：%s" % bad_tenths)
	record = BestStore.parse_record("best_meters=abc\nbest_tenths=345\n")
	_check(record.tenths == BestStore.NO_TENTHS, "公尺壞掉，秒數也不算")


func _record(meters: int, tenths: int) -> BestStore.Record:
	var record := BestStore.Record.new()
	record.meters = meters
	record.tenths = tenths
	return record


func _test_believable() -> void:
	_check(BestStore.is_believable(_record(1, 0)), "1 公尺可以當紀錄")
	_check(BestStore.is_believable(_record(BestStore.HIGHEST_BELIEVABLE_METERS, 0)), "剛好上限可以當紀錄")
	_check(not BestStore.is_believable(_record(BestStore.NO_RECORD, 0)), "0 公尺不算紀錄")
	_check(not BestStore.is_believable(_record(-1, 0)), "負的不算紀錄")
	_check(not BestStore.is_believable(_record(5, -1)), "負的秒數不算紀錄")
	_check(
		not BestStore.is_believable(_record(BestStore.HIGHEST_BELIEVABLE_METERS + 1, 0)), "超過上限不算紀錄"
	)


## 這幾個數字在開檔之前就會被擋掉，所以不會動到真正的存檔。
func _test_refuses_to_save() -> void:
	print("（下面幾行 ERROR 是故意餵壞數字測出來的，不是測試失敗）")
	for bad_meters: int in [0, -3, BestStore.HIGHEST_BELIEVABLE_METERS + 1]:
		_check(not BestStore.save_record(_record(bad_meters, 10)), "%d 公尺不准存" % bad_meters)
