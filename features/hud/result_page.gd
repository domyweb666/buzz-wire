class_name ResultPage
extends Control
## 一局結束的畫面。碰到之後等一下滑出來，分數一列一列加進大分數，最後放成就卡。
##
## 整頁都照 _seconds（碰到之後過了幾秒）畫，要跳到最後只要把它往後撥。
## 開著的時候整頁都攔觸控，點空白處不會漏到後面的遊戲。

signal retry_pressed
signal badges_pressed

## 碰到之後晚這麼久才出來，先讓人看到火花
const SHOW_AT := 0.35
const SLIDE_SECONDS := 0.3
const DIM_SECONDS := 0.2
const DIM_ALPHA := 0.8
const ROWS_AT := 0.7
const ROW_EVERY := 0.25
const ROW_SECONDS := 0.2
const ROW_COUNT := 3
## 大分數數完的時間。破紀錄從這裡開始慶祝。
const SCORE_AT := ROWS_AT + ROW_EVERY * ROW_COUNT
const CARDS_AT := SCORE_AT + 0.2

var _font: Font
var _result: RunResult
var _layout: ResultLayout
var _banner_height := 0.0
var _seconds := 0.0
var _score: ResultScore
var _bill: ResultBill
var _cards: GoalCards
var _retry: Button
var _badges: Button


func _init(font: Font) -> void:
	_font = font
	_score = ResultScore.new(font)
	_bill = ResultBill.new(font)
	_cards = GoalCards.new(font)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_retry = HudStyle.new_main_button(font, "再玩一次")
	_retry.pressed.connect(retry_pressed.emit)
	add_child(_retry)
	_badges = HudStyle.new_outline_button(font, "")
	_badges.pressed.connect(badges_pressed.emit)
	add_child(_badges)
	resized.connect(_place)
	close()


func _process(delta: float) -> void:
	var was_moving := _is_moving()
	_seconds += delta
	visible = _seconds >= SHOW_AT
	# 剛碰到時手指還在畫面上亂動，太早收會不小心點掉
	var is_locked := _seconds < Game.NEXT_DELAY_SECONDS
	_retry.disabled = is_locked
	_badges.disabled = is_locked
	if was_moving:
		_place()


## 點空白處就不等動畫。
func _gui_input(event: InputEvent) -> void:
	var is_tap := event is InputEventScreenTouch or event is InputEventMouseButton
	if is_tap and event.is_pressed() and _seconds >= Game.NEXT_DELAY_SECONDS:
		skip()


## 碰到的那一刻就叫，什麼時候滑出來、按鈕什麼時候能按都由這一頁自己算。
## banner_height 是上面要幫橫幅廣告留多高，0 是不留。這一局就照這個排到底。
func show_run(result: RunResult, banner_height: float) -> void:
	_result = result
	_banner_height = banner_height
	_seconds = 0.0
	_badges.text = "成就 %d/%d" % [result.got_total, Achievements.all().size()]
	visible = false
	set_process(true)


## 動畫直接跳到最後。
func skip() -> void:
	if _result == null:
		return
	_seconds = maxf(_seconds, _settled_at())
	_place()


func close() -> void:
	_result = null
	visible = false
	set_process(false)


## 現在橫幅該放在哪個高度。這一頁沒開、還在滑、或這一局沒有橫幅，都是 ResultLayout.NO_BANNER。
func banner_top() -> float:
	if not visible or _layout == null or _share(SHOW_AT, SLIDE_SECONDS) < 1.0:
		return ResultLayout.NO_BANNER
	return _layout.banner_top


func _settled_at() -> float:
	return CARDS_AT + maxf(GoalCards.open_seconds(), ResultScore.CONFETTI_SECONDS)


## 停好之後就不用每一格重畫，除非成就卡要一直輪流。
func _is_moving() -> bool:
	return _seconds < _settled_at() or GoalCards.is_turning(_result)


## 從 from 開始、花 length 秒，現在走了幾成。
func _share(from: float, length: float) -> float:
	return clampf((_seconds - from) / length, 0.0, 1.0)


func _origin() -> Vector2:
	var still_below := pow(1.0 - _share(SHOW_AT, SLIDE_SECONDS), 3.0)
	return Vector2((size.x - HudStyle.COLUMN_WIDTH) * 0.5, still_below * size.y).round()


func _place() -> void:
	if _result == null:
		return
	var insets := HudStyle.safe_insets(get_viewport())
	_layout = ResultLayout.new(size.y, insets, GoalCards.count_of(_result), _banner_height)
	var corner := _origin() + Vector2(HudStyle.SIDE, 0.0)
	var width := HudStyle.COLUMN_WIDTH - HudStyle.SIDE * 2.0
	_retry.position = corner + Vector2(0.0, _layout.retry_top)
	_retry.size = Vector2(width, ResultLayout.RETRY_HEIGHT)
	_badges.position = corner + Vector2(0.0, _layout.badges_top)
	_badges.size = Vector2(width, ResultLayout.BADGES_HEIGHT)
	queue_redraw()


func _draw() -> void:
	if _result == null or _layout == null:
		return
	var dim := Color(HudStyle.NIGHT, DIM_ALPHA * _share(SHOW_AT, DIM_SECONDS))
	draw_rect(Rect2(Vector2.ZERO, size), dim)
	var shares := PackedFloat32Array()
	for row: int in range(ROW_COUNT):
		shares.append(_share(ROWS_AT + ROW_EVERY * float(row), ROW_SECONDS))
	var origin := _origin()
	_score.draw(self, origin, _layout, _result, _shown_score(shares), _seconds - SCORE_AT)
	draw_set_transform(origin)
	_bill.draw(self, _layout, _result, shares)
	DistanceLine.draw(self, _font, _layout.line_y, float(_result.meters) * shares[0])
	_cards.draw(self, origin, _layout, _result, _seconds - CARDS_AT)


## 大分數跟著每一列往上加。數完一律寫 RunRules 算的那個數字。
func _shown_score(shares: PackedFloat32Array) -> int:
	if _seconds >= SCORE_AT:
		return _result.score
	var shown := 0.0
	var rows := ResultBill.rows_of(_result)
	for index: int in range(rows.size()):
		shown += float(rows[index].points) * shares[index]
	return roundi(shown)
