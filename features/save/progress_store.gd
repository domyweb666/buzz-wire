class_name ProgressStore
extends RefCounted
## 本機的累計進度：最佳分數、玩了幾局、一共走幾公尺、拿到的成就、走過的造型。讀和寫都在這個檔案。
##
## 存檔是純文字，一行一個「名字=整數」，成就是 got_<id>=1，造型是 kind_<名字>=1，
## 學會斜手機是 learned_tilt=1。
## 看不懂的行一律跳過。最佳公尺在 BestStore，這裡不碰。
## 改成迷宮之後最佳分數從頭算，名字換成 best_maze_score，原本的 best_score 只留著不用。

const SAVE_PATH := "user://progress.cfg"
const SCORE_PREFIX := "best_maze_score="
const OLD_SCORE_PREFIX := "best_score="
const RUNS_PREFIX := "runs="
const TOTAL_METERS_PREFIX := "total_meters="
const GOT_PREFIX := "got_"
const KIND_PREFIX := "kind_"
const MARK_SUFFIX := "=1"
const LEARNED_TILT_LINE := "learned_tilt=1"
## 超過這些一定是存檔被改過或壞掉。公尺的上限是一百萬，換成分數再加圖案和驚險也到不了一億。
const HIGHEST_BELIEVABLE_SCORE := 100_000_000
const HIGHEST_BELIEVABLE_RUNS := 10_000_000
const HIGHEST_BELIEVABLE_TOTAL_METERS := 1_000_000_000
## 先擋長度再轉數字，超長的數字轉換時會溢位
const LONGEST_NUMBER_TEXT := 10
## 全部拿完的存檔也只有幾百個位元組
const LARGEST_FILE_BYTES := 4096


class Progress:
	extends RefCounted
	var best_score: int = 0
	## 迷宮之前的最佳分數。遊戲裡用不到，存檔時原樣寫回去，才不會弄丟。
	var old_score: int = 0
	var runs: int = 0
	var total_meters: int = 0
	## 拿到的成就 id
	var got: Array[StringName] = []
	## 走完過的造型，不重複
	var kinds: Array[StringName] = []
	## 斜著走過一段了，開局不用再播示範
	var has_learned_tilt: bool = false


## 存檔不存在、打不開、大得不合理，一律當成沒有進度。
##
## 不用 ConfigFile 讀：它會照存檔的內容建立物件、執行夾帶的程式。
static func load_progress() -> Progress:
	if not FileAccess.file_exists(SAVE_PATH):
		return Progress.new()
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("ProgressStore：存檔打不開，錯誤碼 %d，當成沒有進度" % FileAccess.get_open_error())
		return Progress.new()
	if file.get_length() > LARGEST_FILE_BYTES:
		push_warning("ProgressStore：存檔大得不合理，當成沒有進度")
		return Progress.new()
	return parse_progress(file.get_as_text())


## 哪一行不合理就只有那一行不算，其他的留著。
static func parse_progress(text: String) -> Progress:
	var progress := Progress.new()
	progress.best_score = _read_number(text, SCORE_PREFIX, HIGHEST_BELIEVABLE_SCORE)
	progress.old_score = _read_number(text, OLD_SCORE_PREFIX, HIGHEST_BELIEVABLE_SCORE)
	progress.runs = _read_number(text, RUNS_PREFIX, HIGHEST_BELIEVABLE_RUNS)
	progress.total_meters = _read_number(text, TOTAL_METERS_PREFIX, HIGHEST_BELIEVABLE_TOTAL_METERS)
	progress.got = _read_marks(text, GOT_PREFIX, _achievement_ids())
	progress.kinds = _read_marks(text, KIND_PREFIX, PieceCatalog.KINDS)
	progress.has_learned_tilt = _lines_of(text).has(LEARNED_TILT_LINE)
	return progress


## 把一局的局數、公尺、分數加進去。加到上限就停住，不然之後每一次都會存不進去。
static func add_run(progress: Progress, meters: int, score: int) -> void:
	progress.runs = mini(progress.runs + 1, HIGHEST_BELIEVABLE_RUNS)
	progress.total_meters = mini(progress.total_meters + meters, HIGHEST_BELIEVABLE_TOTAL_METERS)
	progress.best_score = mini(maxi(progress.best_score, score), HIGHEST_BELIEVABLE_SCORE)


static func is_believable(progress: Progress) -> bool:
	return (
		_is_within(progress.best_score, HIGHEST_BELIEVABLE_SCORE)
		and _is_within(progress.runs, HIGHEST_BELIEVABLE_RUNS)
		and _is_within(progress.total_meters, HIGHEST_BELIEVABLE_TOTAL_METERS)
	)


## 回傳有沒有存成功。不合理的進度一個字都不寫，原本的存檔留著。
static func save_progress(progress: Progress) -> bool:
	if not is_believable(progress):
		push_error("ProgressStore：不存不合理的進度")
		return false
	var text := progress_text(progress)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("ProgressStore.save_progress：寫檔失敗，錯誤碼 %d" % FileAccess.get_open_error())
		return false
	file.store_string(text)
	file.close()
	# 磁碟滿了要到關檔才寫失敗，所以讀回來比對才算數
	if FileAccess.get_file_as_string(SAVE_PATH) != text:
		push_error("ProgressStore.save_progress：存檔沒有寫成功")
		return false
	return true


static func progress_text(progress: Progress) -> String:
	var lines := PackedStringArray()
	lines.append("%s%d" % [SCORE_PREFIX, progress.best_score])
	if progress.old_score > 0:
		lines.append("%s%d" % [OLD_SCORE_PREFIX, progress.old_score])
	lines.append("%s%d" % [RUNS_PREFIX, progress.runs])
	lines.append("%s%d" % [TOTAL_METERS_PREFIX, progress.total_meters])
	for id: StringName in progress.got:
		lines.append(_mark_line(GOT_PREFIX, id))
	for kind: StringName in progress.kinds:
		lines.append(_mark_line(KIND_PREFIX, kind))
	if progress.has_learned_tilt:
		lines.append(LEARNED_TILT_LINE)
	return "\n".join(lines) + "\n"


static func _achievement_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry: Achievements.Entry in Achievements.all():
		ids.append(entry.id)
	return ids


static func _mark_line(prefix: String, mark_name: StringName) -> String:
	return prefix + String(mark_name) + MARK_SUFFIX


## 只拿 known 裡的名字去找，存檔裡多出來的名字不會進到遊戲。
static func _read_marks(
	text: String, prefix: String, known: Array[StringName]
) -> Array[StringName]:
	var lines := _lines_of(text)
	var marks: Array[StringName] = []
	for mark_name: StringName in known:
		if lines.has(_mark_line(prefix, mark_name)):
			marks.append(mark_name)
	return marks


static func _lines_of(text: String) -> Array[String]:
	var lines: Array[String] = []
	for line: String in text.split("\n"):
		lines.append(line.strip_edges())
	return lines


static func _is_within(amount: int, highest: int) -> bool:
	return amount >= 0 and amount <= highest


## 找出 prefix 開頭那一行的數字。只收 0 到 highest 的純整數，其他一律回傳 0。
static func _read_number(text: String, prefix: String, highest: int) -> int:
	for line: String in text.split("\n"):
		if not line.begins_with(prefix):
			continue
		var number := line.trim_prefix(prefix).strip_edges()
		if number.length() > LONGEST_NUMBER_TEXT or not number.is_valid_int():
			push_warning("ProgressStore：%s 後面不是合理的整數，不採用" % prefix)
			return 0
		var amount := number.to_int()
		if not _is_within(amount, highest):
			push_warning("ProgressStore：%s 後面的數字不合理，不採用" % prefix)
			return 0
		return amount
	return 0
