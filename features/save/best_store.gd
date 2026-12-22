class_name BestStore
extends RefCounted
## 本機的最佳分數（越高越好）。讀和寫都在這個檔案。
##
## 存檔是純文字，只有一行：best_score=123。看不懂的行一律跳過。
## 三關版的紀錄在另一個檔案（user://best.cfg），這裡不讀、不寫、不刪。

const SAVE_PATH := "user://best_endless.cfg"
const SCORE_PREFIX := "best_score="
## 還沒有紀錄
const NO_RECORD := 0
## 走 1 公尺 1 分、一顆光點最多 10 分，連玩好幾天也到不了這裡。超過一定是存檔被改過或壞掉。
const HIGHEST_BELIEVABLE_SCORE := 10_000_000
## 正常的分數不會比這更長。先擋長度再轉數字，超長的數字轉換時會溢位。
const LONGEST_NUMBER_TEXT := 10
## 正常的存檔只有幾十個位元組
const LARGEST_FILE_BYTES := 4096


## 存檔不存在、壞掉、數字不合理，一律當成沒有紀錄。
##
## 不用 ConfigFile 讀：它連「建立物件、附上程式」都會照做，拿到別人動過手腳的存檔會直接執行。
static func load_score() -> int:
	if not FileAccess.file_exists(SAVE_PATH):
		return NO_RECORD
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("BestStore：存檔打不開，錯誤碼 %d，當成沒有紀錄" % FileAccess.get_open_error())
		return NO_RECORD
	if file.get_length() > LARGEST_FILE_BYTES:
		push_warning("BestStore：存檔大得不合理，當成沒有紀錄")
		return NO_RECORD
	return parse_score(file.get_as_text())


## 從存檔的文字裡找出最佳分數。只收純整數，其他一律當成沒有紀錄。
static func parse_score(text: String) -> int:
	for line: String in text.split("\n"):
		if not line.begins_with(SCORE_PREFIX):
			continue
		var number := line.trim_prefix(SCORE_PREFIX).strip_edges()
		if number.length() > LONGEST_NUMBER_TEXT or not number.is_valid_int():
			push_warning("BestStore：最佳分數不是合理的整數，當成沒有紀錄")
			return NO_RECORD
		var score := number.to_int()
		if not is_believable(score):
			push_warning("BestStore：最佳分數不合理，當成沒有紀錄")
			return NO_RECORD
		return score
	return NO_RECORD


## 一個分數能不能當成紀錄：要大於 0、不超過上限。
static func is_believable(score: int) -> bool:
	return score > NO_RECORD and score <= HIGHEST_BELIEVABLE_SCORE


## 回傳有沒有存成功。不合理的分數一個字都不寫，原本的存檔留著。
static func save_score(score: int) -> bool:
	if not is_believable(score):
		push_error("BestStore：不存不合理的分數 %d" % score)
		return false
	var text := "%s%d\n" % [SCORE_PREFIX, score]
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("BestStore.save_score：寫檔失敗，錯誤碼 %d" % FileAccess.get_open_error())
		return false
	file.store_string(text)
	file.close()
	# 內容很短，會先放在緩衝區，磁碟滿了要到關檔才寫失敗，所以讀回來比對才算數
	if FileAccess.get_file_as_string(SAVE_PATH) != text:
		push_error("BestStore.save_score：存檔沒有寫成功")
		return false
	return true
