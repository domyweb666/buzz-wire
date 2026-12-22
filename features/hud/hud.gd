class_name Hud
extends CanvasLayer
## 畫面上的字：第幾關、這次的時間、這關的最佳時間、失敗和過關的畫面。只負責顯示，不算任何規則。
##
## 面板和字的長相在 HudStyle。

const MARGIN := 20.0
## 時間的數字留這麼寬，數字一直跳面板也不會跟著忽寬忽窄
const TIME_WIDTH := 178.0
const BEST_WIDTH := 124.0
const CARD_WIDTH := 560.0
const ROW_GAP := 12
const CARD_ROW_GAP := 14
## 結果畫面把後面的場景壓暗多少。不能全黑，過關時終點的燈和旗子要看得到。
const DIM_COLOR := Color(0.01, 0.01, 0.03, 0.62)
## 碰到的那一刻先閃一下白，再變紅淡掉
const FLASH_WHITE := Color(1.0, 0.95, 0.9, 0.2)
const FLASH_RED := Color(1.0, 0.12, 0.16, 0.28)
const FLASH_SECONDS := 0.4
## 閃光的前面這幾成時間是白的
const FLASH_WHITE_PART := 0.25
## 失敗的卡片晚這麼久才出來，先讓人看到火花。這只是畫面，能不能點由 Game 算。
const FAILED_CARD_DELAY := 0.35
const NO_RECORD_TEXT := "--:--.---"

var _level_label: Label
var _time_label: Label
var _best_label: Label
var _hint_panel: PanelContainer
var _dim: ColorRect
var _flash: ColorRect
var _flash_left := 0.0
var _card: PanelContainer
var _card_title: Label
var _card_time: Label
var _card_detail: Label
var _card_action: Label
## 卡片還要等多久才出來，0 以下就是沒有在等
var _card_wait := 0.0


func _ready() -> void:
	var font := HudStyle.bold_font()
	add_child(HudStyle.new_vignette())
	_level_label = HudStyle.new_label(font, 32, HudStyle.TEXT_COLOR)
	_corner_panel(_level_label, Control.PRESET_TOP_LEFT)
	_time_label = HudStyle.new_label(font, 32, HudStyle.TEXT_COLOR)
	_time_label.custom_minimum_size.x = TIME_WIDTH
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_corner_panel(_captioned(font, "時間", 18, _time_label), Control.PRESET_TOP_RIGHT)
	_best_label = HudStyle.new_label(font, 22, HudStyle.TEXT_COLOR)
	_best_label.custom_minimum_size.x = BEST_WIDTH
	_best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_corner_panel(_captioned(font, "最佳紀錄", 18, _best_label), Control.PRESET_BOTTOM_RIGHT)
	var hint := HudStyle.new_label(font, 20, HudStyle.TEXT_COLOR)
	hint.text = "按住畫面，沿著鐵絲拖到右邊的旗子"
	_hint_panel = _corner_panel(hint, Control.PRESET_CENTER_TOP)
	_dim = _full_rect(DIM_COLOR)
	_add_card(font)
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


## 時間寫成 分:秒.毫秒。沒有紀錄（0 或更小）寫成 --:--.---。
static func time_text(seconds: float) -> String:
	if not is_finite(seconds) or seconds <= 0.0:
		return NO_RECORD_TEXT
	# 先換成整數毫秒再拆，59.9996 秒才不會寫成 00:60.000
	var milliseconds := roundi(seconds * 1000.0)
	return "%02d:%02d.%03d" % [milliseconds / 60000, milliseconds / 1000 % 60, milliseconds % 1000]


func show_run(level_number: int, run_seconds: float, best_seconds: float) -> void:
	_level_label.text = "關卡 %d" % level_number
	# 還沒開始走的時候是 0 秒，要寫成 00:00.000，不是「沒有紀錄」
	_time_label.text = time_text(run_seconds) if run_seconds > 0.0 else "00:00.000"
	_best_label.text = time_text(best_seconds)


func show_hint(is_visible: bool) -> void:
	_hint_panel.visible = is_visible


func flash_hit() -> void:
	_flash_left = FLASH_SECONDS
	_flash.color = FLASH_WHITE
	_flash.visible = true


func show_failed() -> void:
	_fill_card("碰到了", "", "環碰到鐵絲了", "點一下，這一關重來", HudStyle.FAILED_COLOR)
	_card_wait = FAILED_CARD_DELAY


func show_cleared(
	level_number: int, run_seconds: float, best_seconds: float, is_new_record: bool, is_saved: bool
) -> void:
	var record_line := _record_line(best_seconds, is_new_record, is_saved)
	_fill_card(
		"關卡 %d 過關" % level_number,
		time_text(run_seconds),
		record_line,
		"點一下進下一關",
		HudStyle.CLEARED_COLOR
	)
	_set_over_visible(true)


func show_all_cleared(
	run_seconds: float, best_seconds: float, is_new_record: bool, is_saved: bool
) -> void:
	var record_line := "最後一關　%s" % _record_line(best_seconds, is_new_record, is_saved)
	_fill_card("全部過關", time_text(run_seconds), record_line, "點一下，從第一關再玩", HudStyle.CLEARED_COLOR)
	_set_over_visible(true)


func hide_over() -> void:
	_card_wait = 0.0
	_set_over_visible(false)


func _set_over_visible(is_visible: bool) -> void:
	_dim.visible = is_visible
	_card.visible = is_visible


## 卡片由上往下：標題、這次的時間、一行說明、下一步要做什麼。time 給空字串就不顯示時間。
func _fill_card(title: String, time: String, detail: String, action: String, accent: Color) -> void:
	_card_title.text = title
	_card_time.text = time
	_card_time.visible = not time.is_empty()
	_card_detail.text = detail
	_card_action.text = action
	_card_action.add_theme_color_override("font_color", accent)
	_card.add_theme_stylebox_override("panel", HudStyle.card_box(accent))
	# 上一次的字比較長的話卡片會撐大，縮回剛好包住這一次的字
	_card.reset_size()


func _record_line(best_seconds: float, is_new_record: bool, is_saved: bool) -> String:
	var record_line := "新紀錄！" if is_new_record else "最佳 %s" % time_text(best_seconds)
	if not is_saved:
		record_line += "（沒有存成功，關掉就會不見）"
	return record_line


func _add_card(font: Font) -> void:
	_card_title = HudStyle.new_label(font, 52, HudStyle.TEXT_COLOR)
	_card_time = HudStyle.new_label(font, 44, HudStyle.CLEARED_COLOR)
	_card_detail = HudStyle.new_label(font, 24, HudStyle.DIM_COLOR)
	_card_action = HudStyle.new_label(font, 26, HudStyle.TEXT_COLOR)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", CARD_ROW_GAP)
	rows.custom_minimum_size.x = CARD_WIDTH
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for row: Label in [_card_title, _card_time, _card_detail, _card_action]:
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(row)
	_card = HudStyle.new_panel(rows, HudStyle.card_box(HudStyle.BORDER_COLOR))
	add_child(_card)
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH


## 左邊一個小小的說明字、右邊是數字，排成一列。
func _captioned(font: Font, caption: String, caption_size: int, value: Label) -> HBoxContainer:
	var caption_label := HudStyle.new_label(font, caption_size, HudStyle.DIM_COLOR)
	caption_label.text = caption
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ROW_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(caption_label)
	row.add_child(value)
	return row


## 把內容包成面板，貼在畫面的某個角落（或上緣中間），離邊緣 MARGIN。
func _corner_panel(content: Control, corner: Control.LayoutPreset) -> PanelContainer:
	var panel := HudStyle.new_panel(content, HudStyle.panel_box(HudStyle.BORDER_COLOR))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(corner, Control.PRESET_MODE_MINSIZE, int(MARGIN))
	# 字變長的時候面板往畫面裡面長，不會長出畫面外
	panel.grow_horizontal = _grow_toward_middle(panel.anchor_left)
	panel.grow_vertical = _grow_toward_middle(panel.anchor_top)
	return panel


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
