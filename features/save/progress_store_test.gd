extends SceneTree
## 累計進度的自動測試：文字怎麼讀、哪些不收、寫出去讀回來一不一樣。
## 真的寫檔的那幾項只在改過名字的暫存副本才跑，在專案裡直接跑也不會動到玩家的存檔。
## 跑法：godot --headless --path . --script res://features/save/progress_store_test.gd

const REAL_NAME := "電流棒"

var _failures := 0


func _init() -> void:
	_test_reads_good_text()
	_test_refuses_bad_numbers()
	_test_refuses_bad_marks()
	_test_round_trip()
	_test_add_run_stops_at_limit()
	_test_refuses_to_save()
	if ProjectSettings.get_setting("application/config/name") == REAL_NAME:
		print("（這裡是真的專案，跳過寫檔的測試）")
	else:
		_test_files()
	print("progress_store_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


func _is_blank(progress: ProgressStore.Progress) -> bool:
	var has_scores := progress.best_score != 0 or progress.old_score != 0
	var has_numbers := has_scores or progress.runs != 0 or progress.total_meters != 0
	var has_marks := progress.has_learned_tilt or not progress.got.is_empty()
	return not has_numbers and not has_marks and progress.kinds.is_empty()


func _sample() -> ProgressStore.Progress:
	var progress := ProgressStore.Progress.new()
	progress.best_score = 560
	progress.old_score = 1230
	progress.runs = 12
	progress.total_meters = 345
	progress.got = [&"10", &"big_spiral"]
	progress.kinds = [PieceCatalog.COMB, PieceCatalog.BIG_SPIRAL]
	progress.has_learned_tilt = true
	return progress


func _test_reads_good_text() -> void:
	var text := "best_maze_score= 560 \r\nruns=12\r\n看不懂\ntotal_meters=345\ngot_10=1\r\nkind_cat=1"
	var progress := ProgressStore.parse_progress(text)
	_check(progress.best_score == 560 and progress.runs == 12, "分數和局數讀得到")
	_check(progress.total_meters == 345, "總公尺讀得到")
	_check(progress.got == [&"10"] and progress.kinds == [&"cat"], "成就和造型讀得到")


func _test_refuses_bad_numbers() -> void:
	_check(_is_blank(ProgressStore.parse_progress("")), "空的存檔")
	_check(_is_blank(ProgressStore.parse_progress("亂碼 = = [[[\n===\n")), "亂碼")
	for bad_number: String in [
		"",
		"-5",
		"12.5",
		"1e3",
		"abc",
		'"123"',
		"nan",
		"0x10",
		"9999999999",
		"18446744073709551621",
		"9".repeat(4000),
		'Object(Node,"name":"x")',
	]:
		var text := "best_maze_score=%s\nbest_score=%s\nruns=%s\ntotal_meters=%s\n"
		var filled := text % [bad_number, bad_number, bad_number, bad_number]
		var progress := ProgressStore.parse_progress(filled)
		_check(_is_blank(progress), "%s 不能收" % bad_number.left(30))
	var partly := ProgressStore.parse_progress("best_maze_score=-1\nruns=7\ngot_cat=1\n")
	_check(partly.best_score == 0 and partly.runs == 7, "一行壞掉，別行還留著")
	_check(partly.got == [&"cat"], "一行壞掉，成就還留著")
	var highest := ProgressStore.HIGHEST_BELIEVABLE_SCORE
	_check(
		ProgressStore.parse_progress("best_maze_score=%d" % highest).best_score == highest,
		"剛好上限可以收"
	)
	_check(
		ProgressStore.parse_progress("best_maze_score=%d" % (highest + 1)).best_score == 0, "超過上限不收"
	)


func _test_refuses_bad_marks() -> void:
	for bad_line: String in [
		"got_10=0",
		"got_10=2",
		"got_10=-1",
		"got_10=11",
		"got_10=",
		"got_10",
		"got_nobody=1",
		"kind_start=1",
		"kind_=1",
		"kind_cat=true",
		"learned_tilt=0",
		"learned_tilt=11",
		"learned_tilt",
		'got_10=Object(Node,"name":"x")',
		'got_Object(Node,"name":"x")=1',
	]:
		_check(_is_blank(ProgressStore.parse_progress(bad_line + "\n")), "%s 不能收" % bad_line)
	var twice := ProgressStore.parse_progress("got_10=1\ngot_10=1\nkind_cat=1\nkind_cat=1\n")
	_check(twice.got.size() == 1 and twice.kinds.size() == 1, "重複的行只算一次")


func _test_round_trip() -> void:
	var text := ProgressStore.progress_text(_sample())
	_check(ProgressStore.progress_text(ProgressStore.parse_progress(text)) == text, "寫出去再讀回來要一樣")
	var old_file := ProgressStore.parse_progress("best_score=1230\n")
	_check(old_file.best_score == 0, "迷宮之前的分數不能當成現在的紀錄")
	_check(ProgressStore.progress_text(old_file).contains("best_score=1230\n"), "舊分數要原樣寫回去")
	_check(ProgressStore.parse_progress(text).has_learned_tilt, "學會斜手機要記得住")
	_check(not ProgressStore.parse_progress("runs=7\n").has_learned_tilt, "舊的存檔沒有這一行，當成還沒學會")
	var full := _sample()
	full.best_score = ProgressStore.HIGHEST_BELIEVABLE_SCORE
	full.runs = ProgressStore.HIGHEST_BELIEVABLE_RUNS
	full.total_meters = ProgressStore.HIGHEST_BELIEVABLE_TOTAL_METERS
	full.kinds = PieceCatalog.KINDS.duplicate()
	full.got.clear()
	for entry: Achievements.Entry in Achievements.all():
		full.got.append(entry.id)
	text = ProgressStore.progress_text(full)
	_check(text.to_utf8_buffer().size() < ProgressStore.LARGEST_FILE_BYTES, "全部拿完的存檔也讀得回來")
	var again := ProgressStore.parse_progress(text)
	_check(again.got.size() == 18 and again.kinds.size() == 9, "18 個成就、9 種造型都在")
	_check(again.total_meters == full.total_meters, "上限的數字也讀得回來")


func _test_add_run_stops_at_limit() -> void:
	var progress := _sample()
	ProgressStore.add_run(progress, 5, 100)
	_check(progress.runs == 13 and progress.total_meters == 350, "局數和公尺加上去")
	_check(progress.best_score == 560, "分數比較低就不換")
	progress.runs = ProgressStore.HIGHEST_BELIEVABLE_RUNS
	progress.total_meters = ProgressStore.HIGHEST_BELIEVABLE_TOTAL_METERS
	ProgressStore.add_run(progress, 5, 570)
	_check(progress.best_score == 570, "分數比較高就換")
	_check(ProgressStore.is_believable(progress), "加到上限就停住，還存得進去")


## 不合理的進度在開檔之前就會被擋掉，不會動到存檔。
func _test_refuses_to_save() -> void:
	print("（下面幾行 ERROR 是故意餵壞數字測出來的，不是測試失敗）")
	var progress := _sample()
	progress.best_score = -1
	_check(not ProgressStore.save_progress(progress), "負的分數不准存")
	progress = _sample()
	progress.runs = ProgressStore.HIGHEST_BELIEVABLE_RUNS + 1
	_check(not ProgressStore.save_progress(progress), "超過上限的局數不准存")
	progress = _sample()
	progress.total_meters = -1
	_check(not ProgressStore.save_progress(progress), "負的公尺不准存")


func _write_raw(bytes: PackedByteArray) -> void:
	var file := FileAccess.open(ProgressStore.SAVE_PATH, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _test_files() -> void:
	DirAccess.remove_absolute(ProgressStore.SAVE_PATH)
	_check(_is_blank(ProgressStore.load_progress()), "沒有存檔就是空的進度")
	_check(ProgressStore.save_progress(_sample()), "存得進去")
	var again := ProgressStore.progress_text(ProgressStore.load_progress())
	_check(again == ProgressStore.progress_text(_sample()), "從檔案讀回來要一樣")
	var too_long := "runs=7\n" + "x".repeat(ProgressStore.LARGEST_FILE_BYTES)
	_write_raw(too_long.to_utf8_buffer())
	_check(_is_blank(ProgressStore.load_progress()), "超長的檔案整個不讀")
	_write_raw(PackedByteArray([0, 255, 254, 0, 200, 10, 0]))
	_check(_is_blank(ProgressStore.load_progress()), "不是文字的檔案不會當機")
	DirAccess.remove_absolute(ProgressStore.SAVE_PATH)
