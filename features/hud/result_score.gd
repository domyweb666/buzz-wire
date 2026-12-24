class_name ResultScore
extends RefCounted
## 結束畫面最上面：在哪裡碰到、大分數、跟紀錄比。破紀錄時數字變金色彈一下，灑紙片。

const HEADING_SIZE := 37
const UNIT_SIZE := 44
const UNIT_GAP := 15.0
## 「分」的正中間比大數字的正中間低大數字字級的幾成，兩個字的底才會對齊
const UNIT_DROP := 0.286
const VERDICT_SIZE := 33
const TAG_HEIGHT := 60.0
const TAG_PADDING := 22.0
const TAG_GAP := 19.0
const TAG_RADIUS := 26
const POP_SECONDS := 0.3
const POP_SIZE := 0.12
const CONFETTI_SECONDS := 0.6
const PAPER_SIZE := Vector2(13.0, 20.0)
## 每張紙片最後停在哪裡（離大分數的正中間）、轉幾度
const PAPERS: Array[Vector3] = [
	Vector3(-283.0, -87.0, 20.0),
	Vector3(-232.0, 81.0, -35.0),
	Vector3(-311.0, 15.0, 60.0),
	Vector3(284.0, -78.0, -20.0),
	Vector3(243.0, 81.0, 40.0),
	Vector3(312.0, 22.0, 10.0),
	Vector3(-183.0, -127.0, -12.0),
	Vector3(196.0, -131.0, 33.0),
]
const PAPER_COLORS: Array[Color] = [
	HudStyle.GOLD,
	HudStyle.COPPER,
	Color("8fd0cb"),
	Color("8fd0cb"),
	HudStyle.GOLD,
	HudStyle.COPPER,
	Color("8fd0cb"),
	HudStyle.COPPER,
]

const MIDDLE := HudStyle.COLUMN_WIDTH * 0.5

var _font: Font
var _tag_box := HudStyle.new_box(HudStyle.GOLD, TAG_RADIUS, HudStyle.GOLD, 0)


func _init(font: Font) -> void:
	_font = font


## origin 是這一欄的左上角。shown_score 是數到幾分，settled_seconds 是數完之後過了幾秒，還沒數完是負的。
func draw(
	canvas: CanvasItem,
	origin: Vector2,
	layout: ResultLayout,
	result: RunResult,
	shown_score: int,
	settled_seconds: float
) -> void:
	canvas.draw_set_transform(origin)
	var heading := ResultText.hit_line(result.hit_kind)
	_write_middle(canvas, heading, layout.heading_y, HEADING_SIZE, HudStyle.CORAL)
	var is_settled := settled_seconds >= 0.0
	var is_cheering := result.is_record and is_settled
	var score_middle := Vector2(MIDDLE, layout.score_y)
	var grow := 1.0
	if is_cheering:
		_draw_papers(canvas, origin + score_middle, settled_seconds)
		grow += POP_SIZE * sin(PI * clampf(settled_seconds / POP_SECONDS, 0.0, 1.0))
	canvas.draw_set_transform(origin + score_middle, 0.0, Vector2.ONE * grow)
	var color := HudStyle.GOLD if is_cheering else HudStyle.CREAM
	_draw_score(canvas, layout.score_size, result.score, shown_score, color)
	canvas.draw_set_transform(origin)
	if is_cheering:
		_draw_record_line(canvas, layout.verdict_y, result)
	elif is_settled:
		var behind := ResultText.behind_line(result)
		_write_middle(canvas, behind, layout.verdict_y, VERDICT_SIZE, HudStyle.CREAM)


## 照最後的寬度置中、數字靠右，往上數的時候才不會左右晃。
func _draw_score(
	canvas: CanvasItem, wanted_size: int, score: int, shown_score: int, color: Color
) -> void:
	var unit_width := HudStyle.text_width(_font, "分", UNIT_SIZE)
	var room := HudStyle.COLUMN_WIDTH - (HudStyle.SIDE + unit_width + UNIT_GAP) * 2.0
	var font_size := HudStyle.fitted_size(_font, str(score), wanted_size, room)
	var score_width := HudStyle.text_width(_font, str(score), font_size)
	var right := (score_width - UNIT_GAP - unit_width) * 0.5
	var drop := UNIT_DROP * float(font_size)
	HudStyle.write(
		canvas,
		_font,
		str(shown_score),
		Vector2(right, 0.0),
		font_size,
		color,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	HudStyle.write(canvas, _font, "分", Vector2(right + UNIT_GAP, drop), UNIT_SIZE, color)


func _draw_record_line(canvas: CanvasItem, middle_y: float, result: RunResult) -> void:
	var tag := "新紀錄"
	var note := "比之前多 %d 分" % (result.score - result.old_best_score)
	if result.old_best_score <= 0:
		tag = "第一筆紀錄"
		note = ""
	var tag_width := HudStyle.text_width(_font, tag, VERDICT_SIZE) + TAG_PADDING * 2.0
	var whole_width := tag_width
	if not note.is_empty():
		whole_width += TAG_GAP + HudStyle.text_width(_font, note, VERDICT_SIZE)
	var left := MIDDLE - whole_width * 0.5
	var tag_rect := Rect2(left, middle_y - TAG_HEIGHT * 0.5, tag_width, TAG_HEIGHT)
	canvas.draw_style_box(_tag_box, tag_rect)
	var tag_spot := Vector2(left + TAG_PADDING, middle_y)
	HudStyle.write(canvas, _font, tag, tag_spot, VERDICT_SIZE, HudStyle.INK)
	var note_spot := Vector2(left + tag_width + TAG_GAP, middle_y)
	HudStyle.write(canvas, _font, note, note_spot, VERDICT_SIZE, HudStyle.GOLD)


## 從大分數後面往外噴，停在數字的四周。
func _draw_papers(canvas: CanvasItem, middle: Vector2, seconds: float) -> void:
	var spread := 1.0 - pow(1.0 - clampf(seconds / CONFETTI_SECONDS, 0.0, 1.0), 3.0)
	for index: int in range(PAPERS.size()):
		var paper := PAPERS[index]
		var spot := middle + Vector2(paper.x, paper.y) * spread
		canvas.draw_set_transform(spot, deg_to_rad(paper.z) + (1.0 - spread) * TAU)
		canvas.draw_rect(Rect2(-PAPER_SIZE * 0.5, PAPER_SIZE), PAPER_COLORS[index])


func _write_middle(
	canvas: CanvasItem, text: String, middle_y: float, font_size: int, color: Color
) -> void:
	var room := HudStyle.COLUMN_WIDTH - HudStyle.SIDE * 2.0
	var fitted := HudStyle.fitted_size(_font, text, font_size, room)
	var spot := Vector2(MIDDLE, middle_y)
	HudStyle.write(canvas, _font, text, spot, fitted, color, HORIZONTAL_ALIGNMENT_CENTER)
