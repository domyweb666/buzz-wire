class_name Hud
extends CanvasLayer
## 畫面上的字：分數、倍數、電量、公尺、最佳分數、連段數字、結束的卡片。只負責顯示，不算任何規則。
##
## 面板和字的長相在 HudStyle，電量條、連段數字、結束卡片各自一個檔案。

const MARGIN := 20.0
## 數字留這麼寬，數字一直跳面板也不會跟著忽寬忽窄
const METERS_WIDTH := 84.0
const BEST_WIDTH := 72.0
const ROW_GAP := 12
## 結果畫面把後面的場景壓暗多少。不能全黑，要看得到是在哪裡碰到的。
const DIM_COLOR := Color(0.01, 0.01, 0.03, 0.62)
## 碰到的那一刻先閃一下白，再變紅淡掉
const FLASH_WHITE := Color(1.0, 0.95, 0.9, 0.2)
const FLASH_RED := Color(1.0, 0.12, 0.16, 0.28)
const FLASH_SECONDS := 0.4
## 閃光的前面這幾成時間是白的
const FLASH_WHITE_PART := 0.25
## 卡片晚這麼久才出來，先讓人看到火花。這只是畫面，能不能點由 Game 算。
const CARD_DELAY := 0.35
const HINT_TEXT := "按住拖環，沿著鐵絲走\n偏過去撿光點補電"

var _score_panel: PanelContainer
var _score_label: Label
var _multiplier_label: Label
var _meters_label: Label
var _best_label: Label
var _power_meter: PowerMeter
var _chain_badge: ChainBadge
var _hint_panel: PanelContainer
var _dim: ColorRect
var _flash: ColorRect
var _flash_left := 0.0
var _card: OverCard
## 卡片還要等多久才出來，0 以下就是沒有在等
var _card_wait := 0.0
var _shown_multiplier := 1


func _ready() -> void:
	var font := HudStyle.bold_font()
	add_child(HudStyle.new_vignette())
	# 連段數字會到處跑，放在面板底下，疊到的時候讓面板的字讀得到
	_chain_badge = ChainBadge.new(font)
	add_child(_chain_badge)
	_add_corner_panels(font)
	_power_meter = PowerMeter.new()
	_pin(_power_meter, Control.PRESET_CENTER_TOP)
	var hint := HudStyle.new_label(font, 22, HudStyle.TEXT_COLOR)
	hint.text = HINT_TEXT
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 放下緣，不蓋電量條，也不蓋中間的鐵絲
	_hint_panel = _corner_panel(hint, Control.PRESET_CENTER_BOTTOM)
	_dim = _full_rect(DIM_COLOR)
	_card = OverCard.new(font)
	add_child(_card)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	# 閃光疊在最上面，卡片出來了也蓋不住它
	_flash = _full_rect(FLASH_RED)
	_flash.visible = false
	hide_over()


func _process(delta: float) -> void:
	if _card_wait > 0.0:
		_card_wait -= delta
		if _card_wait <= 0.0:
			_set_over_visible(true)
	if _flash_left <= 0.0:
		return
	_flash_left -= delta
	var left_ratio := maxf(_flash_left, 0.0) / FLASH_SECONDS
	var white_ratio := clampf((left_ratio - (1.0 - FLASH_WHITE_PART)) / FLASH_WHITE_PART, 0.0, 1.0)
	_flash.color = FLASH_RED.lerp(FLASH_WHITE, white_ratio)
	_flash.color.a *= left_ratio
	_flash.visible = _flash_left > 0.0


func show_run(
	score: int, meters: float, power: float, multiplier: int, chain: int, best: int
) -> void:
	_score_label.text = str(score)
	_meters_label.text = str(floori(meters))
	_best_label.text = HudStyle.best_text(best)
	_power_meter.show_power(power)
	_chain_badge.show_chain(chain)
	_show_multiplier(multiplier)
	# 上一局的分數把面板撐寬了，重來要縮回來
	_score_panel.reset_size()


## 連段數字跟著環走。screen_point 是環的中心在畫面上的位置。
func follow_ring(screen_point: Vector2) -> void:
	_chain_badge.follow(screen_point)


func pop_pick() -> void:
	_chain_badge.pop_pick()


## 連段斷掉，chain 是斷掉之前連了幾顆。
func break_chain(chain: int) -> void:
	_chain_badge.break_chain(chain)


func show_hint(is_visible: bool) -> void:
	_hint_panel.visible = is_visible


func flash_hit() -> void:
	_flash_left = FLASH_SECONDS
	_flash.color = FLASH_WHITE
	_flash.visible = true


func show_over(
	is_touched: bool,
	score: int,
	meters: float,
	longest_chain: int,
	best: int,
	is_new_record: bool,
	is_saved: bool
) -> void:
	_card.fill_ending(is_touched)
	_card.fill_result(score, meters, longest_chain)
	_card.fill_best(best, is_new_record, is_saved)
	_card_wait = CARD_DELAY


func hide_over() -> void:
	_card_wait = 0.0
	_set_over_visible(false)
	_chain_badge.clear()


func _set_over_visible(is_visible: bool) -> void:
	_dim.visible = is_visible
	_card.visible = is_visible


func _show_multiplier(multiplier: int) -> void:
	if multiplier == _shown_multiplier:
		return
	var color := HudStyle.multiplier_color(multiplier)
	if multiplier > _shown_multiplier:
		_chain_badge.pop_step(color)
	else:
		_chain_badge.set_color(color)
	_shown_multiplier = multiplier
	_multiplier_label.text = "×%d" % multiplier
	# 和連段數字同一個顏色，看得出兩個是同一件事
	_multiplier_label.add_theme_color_override("font_color", color)


func _add_corner_panels(font: Font) -> void:
	_score_label = HudStyle.new_label(font, 48, HudStyle.TEXT_COLOR)
	_multiplier_label = HudStyle.new_label(font, 32, HudStyle.multiplier_color(1))
	_multiplier_label.text = "×1"
	var score_row := _row([_score_label, _multiplier_label])
	_score_panel = _corner_panel(score_row, Control.PRESET_TOP_LEFT)
	_meters_label = _number_label(font, 32, METERS_WIDTH)
	var unit := _caption(font, "公尺")
	_corner_panel(_row([_meters_label, unit]), Control.PRESET_TOP_RIGHT)
	_best_label = _number_label(font, 22, BEST_WIDTH)
	var best_caption := _caption(font, "最佳分數")
	_corner_panel(_row([best_caption, _best_label]), Control.PRESET_BOTTOM_RIGHT)


func _number_label(font: Font, font_size: int, width: float) -> Label:
	var label := HudStyle.new_label(font, font_size, HudStyle.TEXT_COLOR)
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label


func _caption(font: Font, text: String) -> Label:
	var label := HudStyle.new_label(font, 18, HudStyle.DIM_COLOR)
	label.text = text
	return label


func _row(labels: Array[Label]) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ROW_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label: Label in labels:
		row.add_child(label)
	return row


## 把內容包成面板，貼在畫面的某個角落（或上下緣中間）。
func _corner_panel(content: Control, corner: Control.LayoutPreset) -> PanelContainer:
	var panel := HudStyle.new_panel(content, HudStyle.panel_box(HudStyle.BORDER_COLOR))
	_pin(panel, corner)
	return panel


## 貼在畫面的某個角落（或上下緣中間），離邊緣 MARGIN。
func _pin(control: Control, corner: Control.LayoutPreset) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, int(MARGIN))
	# 字變長的時候面板往畫面裡面長，不會長出畫面外
	control.grow_horizontal = _grow_toward_middle(control.anchor_left)
	control.grow_vertical = _grow_toward_middle(control.anchor_top)


func _grow_toward_middle(anchor: float) -> Control.GrowDirection:
	if anchor <= 0.0:
		return Control.GROW_DIRECTION_END
	if anchor >= 1.0:
		return Control.GROW_DIRECTION_BEGIN
	return Control.GROW_DIRECTION_BOTH


func _full_rect(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect
