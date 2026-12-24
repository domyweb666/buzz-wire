class_name RunNumbers
extends Control
## 玩的時候畫面上的數字：左上角走了幾公尺，右上角最佳紀錄。直接寫在牆上，沒有底。

const METERS_SIZE := 96
const UNIT_SIZE := 30
const BEST_SIZE := 31
## 鐵絲會走的範圍從這裡到這裡（這一欄裡的 x），字不能壓上去
const WIRE_LEFT := 160.0
const WIRE_RIGHT := 560.0
## 從鐵絲的中心線算起，要讓開鐵絲的一半粗和描邊，再留一點空
const WIRE_GAP := 18.0
const BEST_SIDE := 30.0
## 公尺數字的正中間離畫面上緣多遠：短螢幕和長螢幕
const SHORT_Y := 82.0
const TALL_Y := 151.0
const SHORT_HEIGHT := 1280.0
const TALL_HEIGHT := 1558.0
## 有瀏海的話，數字的正中間至少離瀏海這麼遠
const INSET_GAP := 48.0
const UNIT_BELOW := 80.0
## 「最佳」比公尺數字的正中間高一點，跟數字的上半部對齊
const BEST_ABOVE := 11.0

var _font: Font
var _meters := 0
var _best := 0


func _init(font: Font) -> void:
	_font = font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func show_numbers(meters: int, best: int) -> void:
	if meters == _meters and best == _best:
		return
	_meters = meters
	_best = best
	queue_redraw()


func _draw() -> void:
	var column_left := (size.x - HudStyle.COLUMN_WIDTH) * 0.5
	var tallness := clampf(inverse_lerp(SHORT_HEIGHT, TALL_HEIGHT, size.y), 0.0, 1.0)
	var middle := lerpf(SHORT_Y, TALL_Y, tallness)
	middle = maxf(middle, HudStyle.safe_insets(get_viewport()).x + INSET_GAP)
	var left := column_left + HudStyle.SIDE
	var meters_text := str(_meters)
	var meters_room := WIRE_LEFT - WIRE_GAP - HudStyle.SIDE
	var meters_size := HudStyle.fitted_size(_font, meters_text, METERS_SIZE, meters_room)
	HudStyle.write(self, _font, meters_text, Vector2(left, middle), meters_size, HudStyle.CREAM)
	var unit_spot := Vector2(left, middle + UNIT_BELOW)
	HudStyle.write(self, _font, "公尺", unit_spot, UNIT_SIZE, HudStyle.CREAM)
	var best_text := "最佳 %s" % HudStyle.best_text(_best)
	var best_room := HudStyle.COLUMN_WIDTH - BEST_SIDE - WIRE_RIGHT - WIRE_GAP
	HudStyle.write(
		self,
		_font,
		best_text,
		Vector2(column_left + HudStyle.COLUMN_WIDTH - BEST_SIDE, middle - BEST_ABOVE),
		HudStyle.fitted_size(_font, best_text, BEST_SIZE, best_room),
		HudStyle.GOLD,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
