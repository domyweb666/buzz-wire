class_name BestStore
extends RefCounted
## 本機每一關的最佳時間（秒，越短越好）。讀和寫都在這個檔案。
##
## 存檔是純文字，一關一行：level_1_seconds=12.345。看不懂的行一律跳過，
## 所以舊版留下的最佳距離那一行會被忽略。

const SAVE_PATH := "user://best.cfg"
const KEY_FORMAT := "level_%d_seconds"
## 這一關還沒有紀錄
const NO_RECORD := 0.0
## 一關玩超過一天一定是存檔被改過或壞掉
const LONGEST_BELIEVABLE_SECONDS := 86400.0
## 正常的存檔只有幾十個位元組
const LARGEST_FILE_BYTES := 4096


## 回傳 level_count 個數字，第幾格就是第幾關。存檔不存在、壞掉、數字不合理，那一關一律當成沒有紀錄。
##
## 不用 ConfigFile 讀：它連「建立物件、附上程式」都會照做，拿到別人動過手腳的存檔會直接執行。
static func load_times(level_count: int) -> PackedFloat64Array:
	if not FileAccess.file_exists(SAVE_PATH):
		return parse_times("", level_count)
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("BestStore：存檔打不開，錯誤碼 %d，當成沒有紀錄" % FileAccess.get_open_error())
		return parse_times("", level_count)
	if file.get_length() > LARGEST_FILE_BYTES:
		push_warning("BestStore：存檔大得不合理，當成沒有紀錄")
		return parse_times("", level_count)
	return parse_times(file.get_as_text(), level_count)


## 從存檔的文字裡找出每一關的最佳時間。只收純數字，其他一律當成沒有紀錄。
static func parse_times(text: String, level_count: int) -> PackedFloat64Array:
	var times := PackedFloat64Array()
	times.resize(maxi(level_count, 0))
	times.fill(NO_RECORD)
	var lines := text.split("\n")
	for index: int in range(times.size()):
		times[index] = _find_seconds(lines, (KEY_FORMAT % (index + 1)) + "=")
	return times


## 一筆時間能不能當成紀錄：要是數字、有限、大於 0、不超過一天。
static func is_believable(seconds: float) -> bool:
	return is_finite(seconds) and seconds > 0.0 and seconds <= LONGEST_BELIEVABLE_SECONDS


## 把每一關的最佳時間變成存檔的文字。裡面有不合理的數字就回傳空字串，一個字都不寫。
static func format_times(times: PackedFloat64Array) -> String:
	var text := ""
	for index: int in range(times.size()):
		if times[index] == NO_RECORD:
			continue
		if not is_believable(times[index]):
			push_error("BestStore：不存不合理的時間 %s（第 %d 關）" % [times[index], index + 1])
			return ""
		text += "%s=%s\n" % [KEY_FORMAT % (index + 1), String.num(times[index], 3)]
	return text


## 回傳有沒有存成功。
static func save_times(times: PackedFloat64Array) -> bool:
	var text := format_times(times)
	if text.is_empty():
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("BestStore.save_times：寫檔失敗，錯誤碼 %d" % FileAccess.get_open_error())
		return false
	file.store_string(text)
	file.close()
	# 內容很短，會先放在緩衝區，磁碟滿了要到關檔才寫失敗，所以讀回來比對才算數
	if FileAccess.get_file_as_string(SAVE_PATH) != text:
		push_error("BestStore.save_times：存檔沒有寫成功")
		return false
	return true


static func _find_seconds(lines: PackedStringArray, prefix: String) -> float:
	for line: String in lines:
		if not line.begins_with(prefix):
			continue
		var number := line.trim_prefix(prefix).strip_edges()
		if not number.is_valid_float():
			push_warning("BestStore：最佳時間不是數字，當成沒有紀錄")
			return NO_RECORD
		var seconds := number.to_float()
		if not is_believable(seconds):
			push_warning("BestStore：最佳時間不合理，當成沒有紀錄")
			return NO_RECORD
		return seconds
	return NO_RECORD
