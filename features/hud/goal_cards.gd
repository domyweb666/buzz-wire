class_name GoalCards
extends RefCounted
## 結束畫面下面的成就卡，一次最多兩張：這一局拿到的，沒拿到就放下一個成就和進度。

## 一次拿到超過兩個時，每兩張停這麼久就換下兩張
const TURN_SECONDS := 2.2
const FLIP_SECONDS := 0.2
## 第二張比第一張晚這麼久翻出來
const SLOT_DELAY := 0.18
const RADIUS := 22
const TITLE_SIZE := 30
const NAME_SIZE := 33
const DESC_SIZE := 26
const COUNT_SIZE := 30
const BADGE_X := 66.0
const BADGE_RADIUS := 44.0
const TEXT_LEFT := 137.0
const TEXT_RIGHT := 613.0
const TEXT_GAP := 16.0
const BAR_HEIGHT := 9.0
const BAR_BACK := Color("0f2a30")
## 名字、說明、進度條在卡片的幾成高。拿到的那種沒有進度條，字往中間靠。
const GOAL_NAME_AT := 0.27
const GOAL_DESC_AT := 0.57
const BAR_AT := 0.84
const GOT_NAME_AT := 0.33
const GOT_DESC_AT := 0.67

const WIDTH := HudStyle.COLUMN_WIDTH - HudStyle.SIDE * 2.0

var _font: Font
var _got_box := HudStyle.new_box(HudStyle.PANEL, RADIUS, HudStyle.GOLD, 4)
var _goal_box := HudStyle.new_box(HudStyle.PANEL, RADIUS, HudStyle.PANEL_EDGE, 2)
var _bar_box := HudStyle.new_box(BAR_BACK, 5, BAR_BACK, 0)
var _filled_box := HudStyle.new_box(HudStyle.GOLD, 5, HudStyle.GOLD, 0)


func _init(font: Font) -> void:
	_font = font


## 這一局下面要放幾張卡。
static func count_of(result: RunResult) -> int:
	var count := result.goals.size() if result.got.is_empty() else result.got.size()
	return mini(count, ResultLayout.CARD_SLOTS)


## 拿到的比放得下的多，要一直輪流。
static func is_turning(result: RunResult) -> bool:
	return result.got.size() > ResultLayout.CARD_SLOTS


## 全部翻出來要多久。
static func open_seconds() -> float:
	return SLOT_DELAY * float(ResultLayout.CARD_SLOTS - 1) + FLIP_SECONDS


## seconds 是卡片開始翻出來之後過了幾秒。
func draw(
	canvas: CanvasItem, origin: Vector2, layout: ResultLayout, result: RunResult, seconds: float
) -> void:
	var count := count_of(result)
	if count == 0 or seconds < 0.0:
		return
	var has_got := not result.got.is_empty()
	canvas.draw_set_transform(origin)
	var title := ResultText.got_title(result.got.size()) if has_got else "下一個成就"
	var title_color := HudStyle.GOLD if has_got else HudStyle.MUTED
	var title_spot := Vector2(HudStyle.SIDE + 4.0, layout.section_y)
	HudStyle.write(canvas, _font, title, title_spot, TITLE_SIZE, title_color)
	var turn := floori(seconds / TURN_SECONDS) if is_turning(result) else 0
	var turn_seconds := seconds - float(turn) * TURN_SECONDS
	for slot: int in range(count):
		var opened := clampf((turn_seconds - SLOT_DELAY * float(slot)) / FLIP_SECONDS, 0.0, 1.0)
		if opened <= 0.0:
			continue
		# 從中間往上下翻開，轉換的中心放在卡片正中間
		var middle_y := layout.card_top(slot) + layout.card_height * 0.5
		var spot := origin + Vector2(HudStyle.SIDE, middle_y)
		canvas.draw_set_transform(spot, 0.0, Vector2(1.0, opened))
		if has_got:
			var shown := (turn * ResultLayout.CARD_SLOTS + slot) % result.got.size()
			_draw_got(canvas, layout.card_height, result.got[shown])
		else:
			_draw_goal(canvas, layout.card_height, result.goals[slot])
	canvas.draw_set_transform(origin)


func _draw_got(canvas: CanvasItem, height: float, id: StringName) -> void:
	var entry := Achievements.find(id)
	if entry == null:
		push_error("GoalCards：沒有這個成就 %s" % id)
		return
	canvas.draw_style_box(_got_box, Rect2(0.0, -height * 0.5, WIDTH, height))
	BadgeArt.draw_badge(canvas, id, Vector2(BADGE_X, 0.0), BADGE_RADIUS, true, _font)
	_write_left(canvas, entry.title, height * (GOT_NAME_AT - 0.5), NAME_SIZE, HudStyle.CREAM)
	_write_left(canvas, entry.desc, height * (GOT_DESC_AT - 0.5), DESC_SIZE, HudStyle.SOFT)


func _draw_goal(canvas: CanvasItem, height: float, goal: RunResult.Goal) -> void:
	var entry := Achievements.find(goal.id)
	if entry == null or goal.goal <= 0:
		push_error("GoalCards：沒有這個成就 %s，或目標是 0" % goal.id)
		return
	canvas.draw_style_box(_goal_box, Rect2(0.0, -height * 0.5, WIDTH, height))
	BadgeArt.draw_badge(canvas, goal.id, Vector2(BADGE_X, 0.0), BADGE_RADIUS, false, _font)
	var name_y := height * (GOAL_NAME_AT - 0.5)
	_write_left(canvas, entry.title, name_y, NAME_SIZE, HudStyle.CREAM)
	HudStyle.write(
		canvas,
		_font,
		"%d/%d" % [goal.now, goal.goal],
		Vector2(TEXT_RIGHT, name_y),
		COUNT_SIZE,
		HudStyle.CREAM,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	var desc_y := height * (GOAL_DESC_AT - 0.5)
	_write_left(canvas, ResultText.goal_line(goal), desc_y, DESC_SIZE, HudStyle.SOFT)
	var meter := Rect2(
		TEXT_LEFT, height * (BAR_AT - 0.5) - BAR_HEIGHT * 0.5, TEXT_RIGHT - TEXT_LEFT, BAR_HEIGHT
	)
	canvas.draw_style_box(_bar_box, meter)
	var ratio := clampf(float(goal.now) / float(goal.goal), 0.0, 1.0)
	if ratio > 0.0:
		# 再少也要是一個圓點，不然圓角會擠成一條細線
		meter.size.x = maxf(meter.size.x * ratio, BAR_HEIGHT)
		canvas.draw_style_box(_filled_box, meter)


func _write_left(
	canvas: CanvasItem, text: String, middle_y: float, font_size: int, color: Color
) -> void:
	var fitted := HudStyle.fitted_size(_font, text, font_size, TEXT_RIGHT - TEXT_LEFT)
	HudStyle.write(canvas, _font, text, Vector2(TEXT_LEFT, middle_y), fitted, color)
