class_name BadgePage
extends Control
## 成就頁：十八個徽章排成三欄六列，拿到的亮、沒拿到的暗。蓋在結束畫面上，按返回就關。

signal closed

## 比結束畫面再暗一點，後面的鐵絲才不會跟小字混在一起
const DIM_ALPHA := 0.88
const COLUMNS := 3
const ROWS := 6
const COLUMN_GAP := 227.0
const TITLE_SIZE := 55
const COUNT_SIZE := 44
const NAME_SIZE := 28
const DESC_SIZE := 22
const LOCKED_TEXT := Color("b4cbcb")
const TEXT_WIDTH := 222.0
const SIDE := 41.0
## 最擠和最鬆的時候：徽章多大、名字和說明離徽章正中間多遠、一列多高
const RADIUS := Vector2(45.0, 53.5)
const NAME_BELOW := Vector2(65.0, 77.5)
const DESC_BELOW := Vector2(94.0, 110.0)
const ROW_HEIGHT := Vector2(164.0, 194.0)
## 標題離第一列徽章的正中間、最後一列徽章的正中間離返回鈕上緣
const TITLE_ABOVE := Vector2(94.0, 148.0)
const BUTTON_BELOW := Vector2(128.0, 175.0)

var _font: Font
var _got: Array[StringName] = []
var _back: Button


func _init(font: Font) -> void:
	_font = font
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_back = HudStyle.new_outline_button(font, "返回")
	_back.pressed.connect(closed.emit)
	add_child(_back)
	resized.connect(_place)
	visible = false


func show_badges(got: Array[StringName]) -> void:
	_got = got
	visible = true
	_place()


## 返回鈕跟結束畫面的成就鈕放在同一個位置，手指不用找。
func _place() -> void:
	if not visible:
		return
	_back.position = Vector2(_column_left() + HudStyle.SIDE, _layout().badges_top)
	var width := HudStyle.COLUMN_WIDTH - HudStyle.SIDE * 2.0
	_back.size = Vector2(width, ResultLayout.BADGES_HEIGHT)
	queue_redraw()


func _layout() -> ResultLayout:
	var insets := HudStyle.safe_insets(get_viewport())
	return ResultLayout.new(size.y, insets, ResultLayout.CARD_SLOTS)


func _column_left() -> float:
	return roundf((size.x - HudStyle.COLUMN_WIDTH) * 0.5)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(HudStyle.NIGHT, DIM_ALPHA))
	draw_set_transform(Vector2(_column_left(), 0.0))
	var layout := _layout()
	var looseness := layout.looseness
	var last_row_y := layout.badges_top - _pick(BUTTON_BELOW, looseness)
	var row_height := _pick(ROW_HEIGHT, looseness)
	var first_row_y := last_row_y - row_height * float(ROWS - 1)
	var entries := Achievements.all()
	_draw_title(first_row_y - _pick(TITLE_ABOVE, looseness), entries.size())
	for index: int in range(entries.size()):
		var column := float(index % COLUMNS - 1)
		var middle := Vector2(
			HudStyle.COLUMN_WIDTH * 0.5 + COLUMN_GAP * column,
			first_row_y + row_height * float(index / COLUMNS)
		)
		_draw_entry(entries[index], middle, looseness)


func _draw_title(middle_y: float, whole_count: int) -> void:
	HudStyle.write(self, _font, "成就", Vector2(SIDE, middle_y), TITLE_SIZE, HudStyle.CREAM)
	HudStyle.write(
		self,
		_font,
		"%d/%d" % [_got.size(), whole_count],
		Vector2(HudStyle.COLUMN_WIDTH - SIDE, middle_y),
		COUNT_SIZE,
		HudStyle.GOLD,
		HORIZONTAL_ALIGNMENT_RIGHT
	)


func _draw_entry(entry: Achievements.Entry, middle: Vector2, looseness: float) -> void:
	var is_got := _got.has(entry.id)
	BadgeArt.draw_badge(self, entry.id, middle, _pick(RADIUS, looseness), is_got, _font)
	var name_spot := middle + Vector2(0.0, _pick(NAME_BELOW, looseness))
	var name_color := HudStyle.CREAM if is_got else LOCKED_TEXT
	_write_middle(entry.title, name_spot, NAME_SIZE, name_color)
	var desc_spot := middle + Vector2(0.0, _pick(DESC_BELOW, looseness))
	_write_middle(entry.desc, desc_spot, DESC_SIZE, LOCKED_TEXT)


func _write_middle(text: String, spot: Vector2, font_size: int, color: Color) -> void:
	var fitted := HudStyle.fitted_size(_font, text, font_size, TEXT_WIDTH)
	HudStyle.write(self, _font, text, spot, fitted, color, HORIZONTAL_ALIGNMENT_CENTER)


## ends 是最擠和最鬆的數字。
func _pick(ends: Vector2, looseness: float) -> float:
	return lerpf(ends.x, ends.y, looseness)
