class_name BestStore
extends RefCounted
## 本機的最佳紀錄：走到最遠第幾公尺、那一局用了多久。讀和寫都在這個檔案。
##
## 存檔是純文字，兩行：best_meters=123、best_tenths=456（十分之一秒）。看不懂的行一律跳過。
## 舊版的紀錄在別的檔案（三關版 user://best.cfg、撿光點版 user://best_endless.cfg、
## 迷宮之前的 user://best_meters.cfg），這裡不讀、不寫、不刪。迷宮難很多，紀錄從頭算。

const SAVE_PATH := "user://best_maze.cfg"
const METERS_PREFIX := "best_meters="
const TENTHS_PREFIX := "best_tenths="
## 還沒有紀錄
const NO_RECORD := 0
## 手穩的人一秒走幾公尺，連走好幾天也到不了這裡。超過一定是存檔被改過或壞掉。
const HIGHEST_BELIEVABLE_METERS := 1_000_000
## 沒有記到秒數（之前的存檔只有公尺）
const NO_TENTHS := 0
## 一局連開一年。超過一定是存檔被改過或壞掉。
const HIGHEST_BELIEVABLE_TENTHS := 315_360_000
## 正常的紀錄不會比這更長。先擋長度再轉數字，超長的數字轉換時會溢位。
const LONGEST_NUMBER_TEXT := 10
## 正常的存檔只有幾十個位元組
const LARGEST_FILE_BYTES := 4096


class Record:
	extends RefCounted
	var meters: int = NO_RECORD
	## 用了幾個十分之一秒
	var tenths: int = NO_TENTHS


## 存檔不存在、壞掉、數字不合理，一律當成沒有紀錄。
##
## 不用 ConfigFile 讀：它連「建立物件、附上程式」都會照做，拿到別人動過手腳的存檔會直接執行。
static func load_record() -> Record:
	if not FileAccess.file_exists(SAVE_PATH):
		return Record.new()
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("BestStore：存檔打不開，錯誤碼 %d，當成沒有紀錄" % FileAccess.get_open_error())
		return Record.new()
	if file.get_length() > LARGEST_FILE_BYTES:
		push_warning("BestStore：存檔大得不合理，當成沒有紀錄")
		return Record.new()
	return parse_record(file.get_as_text())


## 從存檔的文字裡找出最佳紀錄。公尺不合理就整筆不算，只有秒數不合理就當成沒有記到秒數。
static func parse_record(text: String) -> Record:
	var record := Record.new()
	record.meters = _read_number(text, METERS_PREFIX, HIGHEST_BELIEVABLE_METERS)
	if record.meters != NO_RECORD:
		record.tenths = _read_number(text, TENTHS_PREFIX, HIGHEST_BELIEVABLE_TENTHS)
	return record


## 一筆成績能不能當成紀錄：公尺要大於 0，兩個數字都不超過上限。
static func is_believable(record: Record) -> bool:
	var is_meters_fine := record.meters > NO_RECORD and record.meters <= HIGHEST_BELIEVABLE_METERS
	return (
		is_meters_fine and record.tenths >= NO_TENTHS and record.tenths <= HIGHEST_BELIEVABLE_TENTHS
	)


## 回傳有沒有存成功。不合理的成績一個字都不寫，原本的存檔留著。
static func save_record(record: Record) -> bool:
	if not is_believable(record):
		push_error("BestStore：不存不合理的成績 %d 公尺 %d" % [record.meters, record.tenths])
		return false
	var text := record_text(record)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("BestStore.save_record：寫檔失敗，錯誤碼 %d" % FileAccess.get_open_error())
		return false
	file.store_string(text)
	file.close()
	# 內容很短，會先放在緩衝區，磁碟滿了要到關檔才寫失敗，所以讀回來比對才算數
	if FileAccess.get_file_as_string(SAVE_PATH) != text:
		push_error("BestStore.save_record：存檔沒有寫成功")
		return false
	return true


static func record_text(record: Record) -> String:
	return "%s%d\n%s%d\n" % [METERS_PREFIX, record.meters, TENTHS_PREFIX, record.tenths]


## 找出 prefix 開頭那一行的數字。只收 1 到 highest 的純整數，其他一律回傳 0。
static func _read_number(text: String, prefix: String, highest: int) -> int:
	for line: String in text.split("\n"):
		if not line.begins_with(prefix):
			continue
		var number := line.trim_prefix(prefix).strip_edges()
		if number.length() > LONGEST_NUMBER_TEXT or not number.is_valid_int():
			push_warning("BestStore：%s 後面不是合理的整數，不採用" % prefix)
			return 0
		var amount := number.to_int()
		if amount < 0 or amount > highest:
			push_warning("BestStore：%s 後面的數字不合理，不採用" % prefix)
			return 0
		return amount
	return 0
