class_name ResultBill
extends RefCounted
## 結束畫面的奶油色明細卡：走了幾公尺、走完哪些造型、驚險閃過幾次，各得幾分，最下面是用了幾秒。

const PAPER := Color("f6e6c6")
const PAPER_LIP := Color("a98654")
const DARK := Color("2e1d0a")
const BROWN := Color("75542b")
const RULE := Color("d4b98a")
const WARNING := Color("b3321e")
const RADIUS := 30
const LIP := 7.0
const PADDING := 37.0
const NOTE_LEFT := 207.0
const NOTE_GAP := 16.0
const LABEL_SIZE := 33
const POINTS_SIZE := 41
const SECONDS_SIZE := 28
## 每一列的正中間在卡片的幾成高
const FIRST_ROW := 0.165
const ROW_STEP := 0.219
const RULE_AT := 0.74
const SECONDS_AT := 0.865

const LEFT := HudStyle.SIDE
const WIDTH := HudStyle.COLUMN_WIDTH - HudStyle.SIDE * 2.0


class Row:
	extends RefCounted
	var label := ""
	var note := ""
	var points := 0

	func _init(row_label: String, row_note: String, row_points: int) -> void:
		label = row_label
		note = row_note
		points = row_points


var _font: Font
var _box := HudStyle.new_thick_box(PAPER, RADIUS, PAPER_LIP, LIP)


func _init(font: Font) -> void:
	_font = font


static func rows_of(result: RunResult) -> Array[Row]:
	var pictures := ResultText.pictures_line(result.pictures)
	return [
		Row.new("走了", "%d 公尺" % result.meters, result.meters * RunRules.METER_POINTS),
		Row.new("走完造型", pictures, result.pictures.size() * RunRules.PICTURE_POINTS),
		Row.new(
			"驚險閃過", "%d 次" % result.near_misses, result.near_misses * RunRules.NEAR_MISS_POINTS
		),
	]


## shares 是每一列跑出來幾成，0 是還沒出來。
func draw(
	canvas: CanvasItem, layout: ResultLayout, result: RunResult, shares: PackedFloat32Array
) -> void:
	canvas.draw_style_box(_box, Rect2(LEFT, layout.bill_top, WIDTH, layout.bill_height))
	var rows := rows_of(result)
	for index: int in range(rows.size()):
		if shares[index] > 0.0:
			var row_at := FIRST_ROW + ROW_STEP * float(index)
			_draw_row(
				canvas, layout.bill_top + layout.bill_height * row_at, rows[index], shares[index]
			)
	var rule_y := layout.bill_top + layout.bill_height * RULE_AT
	canvas.draw_rect(Rect2(LEFT + PADDING, rule_y, WIDTH - PADDING * 2.0, 2.0), RULE)
	_draw_foot(canvas, layout.bill_top + layout.bill_height * SECONDS_AT, result)


func _draw_row(canvas: CanvasItem, middle_y: float, row: Row, share: float) -> void:
	var left := LEFT + PADDING
	var right := LEFT + WIDTH - PADDING
	HudStyle.write(
		canvas, _font, row.label, Vector2(left, middle_y), LABEL_SIZE, Color(DARK, share)
	)
	# 照最後的寬度留位置，數字往上跑的時候旁邊的字才不會忽大忽小
	var points_width := HudStyle.text_width(_font, "+%d" % row.points, POINTS_SIZE)
	var note_left := LEFT + NOTE_LEFT
	var note_room := right - points_width - NOTE_GAP - note_left
	var note_size := HudStyle.fitted_size(_font, row.note, LABEL_SIZE, note_room)
	var note_spot := Vector2(note_left, middle_y)
	HudStyle.write(canvas, _font, row.note, note_spot, note_size, Color(BROWN, share))
	HudStyle.write(
		canvas,
		_font,
		"+%d" % roundi(float(row.points) * share),
		Vector2(right, middle_y),
		POINTS_SIZE,
		Color(DARK, share),
		HORIZONTAL_ALIGNMENT_RIGHT
	)


func _draw_foot(canvas: CanvasItem, middle_y: float, result: RunResult) -> void:
	var left := LEFT + PADDING
	var right := LEFT + WIDTH - PADDING
	var seconds := "用了 %s" % HudStyle.seconds_text(result.tenths)
	HudStyle.write(canvas, _font, seconds, Vector2(left, middle_y), SECONDS_SIZE, BROWN)
	if result.is_saved:
		return
	var room := right - left - NOTE_GAP - HudStyle.text_width(_font, seconds, SECONDS_SIZE)
	var font_size := HudStyle.fitted_size(_font, ResultText.NOT_SAVED, SECONDS_SIZE, room)
	var spot := Vector2(right, middle_y)
	HudStyle.write(
		canvas, _font, ResultText.NOT_SAVED, spot, font_size, WARNING, HORIZONTAL_ALIGNMENT_RIGHT
	)
