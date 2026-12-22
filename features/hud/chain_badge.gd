class_name ChainBadge
extends Control
## 跟在環後上方的連段數字。撿到時彈一下，斷掉時變灰掉下去。
##
## 只有字、沒有面板，才不會把後面的鐵絲整塊蓋住。

const FONT_SIZE := 44
## 數字的右下角離環的中心這麼遠（像素）。環往右走，所以放左上方。
const CORNER_OFFSET := Vector2(-32.0, -34.0)
## 數字離畫面邊緣至少這麼遠。上下多留一點，不要疊到分數、電量條和最佳分數。
const EDGE_GAP := 20.0
const TOP_GAP := 84.0
const BOTTOM_GAP := 74.0
## 彈出來的瞬間放大多少，0.35 就是變成 1.35 倍
const PICK_POP := 0.35
const STEP_POP := 0.9
## 彈完縮回原樣的速度，越大越快
const POP_SETTLE := 9.0
const FALL_SECONDS := 0.7
const FALL_PIXELS := 90.0
const BROKEN_COLOR := Color(0.62, 0.64, 0.7)

var _number: Label
var _fallen: Label
var _pop := 0.0
var _fall_left := 0.0
var _fall_from := Vector2.ZERO
var _ring_point := Vector2.ZERO


func _init(font: Font) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fallen = HudStyle.new_label(font, FONT_SIZE, BROKEN_COLOR)
	_fallen.visible = false
	add_child(_fallen)
	_number = HudStyle.new_label(font, FONT_SIZE, HudStyle.TEXT_COLOR)
	_number.visible = false
	add_child(_number)


func _process(delta: float) -> void:
	_pop *= exp(-POP_SETTLE * delta)
	_place_number()
	if _fall_left <= 0.0:
		return
	_fall_left = maxf(_fall_left - delta, 0.0)
	var fallen_ratio := 1.0 - _fall_left / FALL_SECONDS
	# 平方讓它越掉越快，看起來有重量
	_fallen.position = _fall_from + Vector2(0.0, FALL_PIXELS * fallen_ratio * fallen_ratio)
	# 前半段幾乎不淡，先讓人看清楚斷了幾顆
	_fallen.modulate.a = 1.0 - pow(fallen_ratio, 3.0)
	_fallen.visible = _fall_left > 0.0


func show_chain(chain: int) -> void:
	_number.visible = chain > 0
	if chain > 0:
		_number.text = str(chain)


func follow(screen_point: Vector2) -> void:
	_ring_point = screen_point
	_place_number()


func pop_pick() -> void:
	# 同一格也升倍數的話，留著比較大的那一下
	_pop = maxf(_pop, PICK_POP)


func pop_step(color: Color) -> void:
	_pop = STEP_POP
	set_color(color)


func set_color(color: Color) -> void:
	_number.add_theme_color_override("font_color", color)


func break_chain(chain: int) -> void:
	if chain <= 0:
		return
	_fallen.text = str(chain)
	_fallen.reset_size()
	_fall_from = _corner_for(_fallen.size) - _fallen.size
	_fallen.position = _fall_from
	_fallen.modulate.a = 1.0
	_fallen.visible = true
	_fall_left = FALL_SECONDS
	_number.visible = false


## 重來的時候把上一局留下的數字收掉。
func clear() -> void:
	_pop = 0.0
	_fall_left = 0.0
	_fallen.visible = false
	_number.visible = false


func _place_number() -> void:
	if not _number.visible:
		return
	_number.reset_size()
	# 從右下角放大，變大的時候往後上方長，不會壓到環
	_number.pivot_offset = _number.size
	_number.scale = Vector2.ONE * (1.0 + _pop)
	_number.position = _corner_for(_number.size * _number.scale) - _number.size


## 這麼大的數字，右下角該放在畫面的哪裡。
func _corner_for(number_size: Vector2) -> Vector2:
	var lowest := Vector2(EDGE_GAP, TOP_GAP) + number_size
	var highest := get_viewport_rect().size - Vector2(EDGE_GAP, BOTTOM_GAP)
	return (_ring_point + CORNER_OFFSET).clamp(lowest, highest)
