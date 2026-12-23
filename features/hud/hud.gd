class_name Hud
extends CanvasLayer
## 畫面上的字：走了幾公尺、最佳紀錄、開局提示、結束的卡片。只負責顯示，不算任何規則。
##
## 面板和字的長相在 HudStyle，結束卡片自己一個檔案。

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
const HINT_TEXT := "按住拖環，沿著鐵絲走\n碰到就結束"
const TILT_HINT_TEXT := "按住畫面，斜手機帶著環走\n放開就停，碰到鐵絲就結束"
const TILT_MISSING_TEXT := "讀不到手機的傾斜\n把遊戲關掉重開試試"

var _meters_label: Label
var _best_label: Label
var _hint_label: Label
var _hint_panel: PanelContainer
var _dim: ColorRect
var _flash: ColorRect
var _flash_left := 0.0
var _card: OverCard
## 卡片還要等多久才出來，0 以下就是沒有在等
var _card_wait := 0.0


func _ready() -> void:
	var font := HudStyle.bold_font()
	add_child(HudStyle.new_vignette())
	_add_number_panels(font)
	_hint_label = HudStyle.new_label(font, 22, HudStyle.TEXT_COLOR)
	_hint_label.text = HINT_TEXT
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 放下緣，蓋在機台前面的桌面上，不蓋鐵絲，也不蓋閃電面板
	_hint_panel = _corner_panel(_hint_label, Control.PRESET_CENTER_BOTTOM)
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


func show_run(meters: int, best: int) -> void:
	_meters_label.text = str(meters)
	_best_label.text = HudStyle.best_text(best)


func show_hint(is_visible: bool) -> void:
	_hint_panel.visible = is_visible


func set_hint_for_tilt(is_tilt: bool) -> void:
	_hint_label.text = TILT_HINT_TEXT if is_tilt else HINT_TEXT


## 環不會動的時候要說原因，不然玩家只會覺得壞了。
func show_tilt_missing() -> void:
	_hint_label.text = TILT_MISSING_TEXT
	show_hint(true)


func flash_hit() -> void:
	_flash_left = FLASH_SECONDS
	_flash.color = FLASH_WHITE
	_flash.visible = true


func show_over(record: BestStore.Record, verdict: String, is_new_record: bool) -> void:
	_card.fill(record, verdict, is_new_record)
	_card_wait = CARD_DELAY


func hide_over() -> void:
	_card_wait = 0.0
	_set_over_visible(false)


func _set_over_visible(is_visible: bool) -> void:
	_dim.visible = is_visible
	_card.visible = is_visible


func _add_number_panels(font: Font) -> void:
	_meters_label = _number_label(font, 48, METERS_WIDTH)
	var unit := _caption(font, "公尺")
	_corner_panel(_row([_meters_label, unit]), Control.PRESET_CENTER_TOP)
	_best_label = _number_label(font, 22, BEST_WIDTH)
	var best_caption := _caption(font, "最佳紀錄")
	_corner_panel(_row([best_caption, _best_label]), Control.PRESET_TOP_RIGHT)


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
