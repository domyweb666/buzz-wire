class_name RunNumbers
extends Control
## 玩的時候畫面最上面的深色板子：左邊走了幾公尺，右邊最佳紀錄。
##
## 迷宮塞滿了鐵絲，數字直接寫在上面會看不清楚，所以底下墊一塊板子，左右一路到畫面的邊。

const METERS_SIZE := 96
const UNIT_SIZE := 30
const BEST_SIDE := 30.0
const BEST_SIZE := 31
## 大數字和「最佳」各自最寬可以到這裡，再長就縮小。兩個加起來比一欄窄，永遠碰不到一起。
const METERS_ROOM := 330.0
const BEST_ROOM := 270.0
## 公尺數字的正中間離畫面上緣多遠：短螢幕和長螢幕
const SHORT_Y := 70.0
const TALL_Y := 151.0
const SHORT_HEIGHT := 1280.0
const TALL_HEIGHT := 1558.0
## 有瀏海的話，數字的正中間至少離瀏海這麼遠
const INSET_GAP := 48.0
## 「公尺」在大數字下面多遠，短螢幕擠近一點
const SHORT_UNIT_BELOW := 68.0
const TALL_UNIT_BELOW := 80.0
## 板子的下緣（木色線的下面）在「公尺」的正中間下面多遠
const SHORT_PLATE_BELOW := 36.0
const TALL_PLATE_BELOW := 46.0
## 「最佳」比公尺數字的正中間高一點，跟數字的上半部對齊
const BEST_ABOVE := 11.0
const PLATE_COLOR := Color("173a40")
const TRIM_COLOR := Color("c79a66")
const TRIM_HEIGHT := 7.0
## 板子落在牆上的影子：往下拉多長，由濃到淡
const SHADOW_HEIGHT := 40.0
const SHADOW_COLOR := Color("0e2a30")
const SHADOW_STOPS: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
const SHADOW_ALPHAS: Array[float] = [0.45, 0.32, 0.15, 0.04, 0.0]

var _font: Font
var _shadow: GradientTexture2D
var _meters := 0
var _best := 0


func _init(font: Font) -> void:
	_font = font
	_shadow = _new_shadow()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func show_numbers(meters: int, best: int) -> void:
	if meters == _meters and best == _best:
		return
	_meters = meters
	_best = best
	queue_redraw()


## 板子的下緣在畫面第幾像素（畫布座標）。要先加進場景才問得到瀏海。
func plate_bottom() -> float:
	return _unit_y() + lerpf(SHORT_PLATE_BELOW, TALL_PLATE_BELOW, _tallness())


func _draw() -> void:
	_draw_plate()
	var column_left := (size.x - HudStyle.COLUMN_WIDTH) * 0.5
	var middle := _meters_y()
	var left := column_left + HudStyle.SIDE
	var meters_text := str(_meters)
	var meters_size := HudStyle.fitted_size(_font, meters_text, METERS_SIZE, METERS_ROOM)
	HudStyle.write(self, _font, meters_text, Vector2(left, middle), meters_size, HudStyle.CREAM)
	HudStyle.write(self, _font, "公尺", Vector2(left, _unit_y()), UNIT_SIZE, HudStyle.CREAM)
	var best_text := "最佳 %s" % HudStyle.best_text(_best)
	HudStyle.write(
		self,
		_font,
		best_text,
		Vector2(column_left + HudStyle.COLUMN_WIDTH - BEST_SIDE, middle - BEST_ABOVE),
		HudStyle.fitted_size(_font, best_text, BEST_SIZE, BEST_ROOM),
		HudStyle.GOLD,
		HORIZONTAL_ALIGNMENT_RIGHT
	)


func _draw_plate() -> void:
	var bottom := plate_bottom()
	draw_texture_rect(_shadow, Rect2(0.0, bottom, size.x, SHADOW_HEIGHT), false)
	draw_rect(Rect2(0.0, 0.0, size.x, bottom), PLATE_COLOR)
	draw_rect(Rect2(0.0, bottom - TRIM_HEIGHT, size.x, TRIM_HEIGHT), TRIM_COLOR)


## 短螢幕是 0，長螢幕是 1，中間的照比例。
func _tallness() -> float:
	return clampf(inverse_lerp(SHORT_HEIGHT, TALL_HEIGHT, size.y), 0.0, 1.0)


func _meters_y() -> float:
	var middle := lerpf(SHORT_Y, TALL_Y, _tallness())
	return maxf(middle, HudStyle.safe_insets(get_viewport()).x + INSET_GAP)


func _unit_y() -> float:
	return _meters_y() + lerpf(SHORT_UNIT_BELOW, TALL_UNIT_BELOW, _tallness())


static func _new_shadow() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array(SHADOW_STOPS)
	var colors := PackedColorArray()
	for alpha: float in SHADOW_ALPHAS:
		colors.append(Color(SHADOW_COLOR, alpha))
	fade.colors = colors
	var shadow := GradientTexture2D.new()
	shadow.gradient = fade
	shadow.width = 1
	shadow.fill_to = Vector2(0.0, 1.0)
	return shadow
