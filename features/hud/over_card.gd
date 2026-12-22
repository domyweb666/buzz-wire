class_name OverCard
extends PanelContainer
## 一局結束的卡片，由上往下：怎麼結束的、這次幾分、走多遠和最長連段、最佳或新紀錄、下一步。

const CARD_WIDTH := 560.0
const ROW_GAP := 10

var _title: Label
var _score: Label
var _distance: Label
var _best: Label
var _action: Label


func _init(font: Font) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = HudStyle.new_label(font, 40, HudStyle.TEXT_COLOR)
	_score = HudStyle.new_label(font, 88, HudStyle.TEXT_COLOR)
	_distance = HudStyle.new_label(font, 24, HudStyle.DIM_COLOR)
	_best = HudStyle.new_label(font, 28, HudStyle.TEXT_COLOR)
	_action = HudStyle.new_label(font, 24, HudStyle.TEXT_COLOR)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", ROW_GAP)
	rows.custom_minimum_size.x = CARD_WIDTH
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for row: Label in [_title, _score, _distance, _best, _action]:
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(row)
	add_child(rows)


func fill_ending(is_touched: bool) -> void:
	var accent := HudStyle.FAILED_COLOR if is_touched else HudStyle.EMPTY_COLOR
	_title.text = "碰到了" if is_touched else "沒電了"
	_title.add_theme_color_override("font_color", accent)
	_action.text = "點一下再來一局"
	add_theme_stylebox_override("panel", HudStyle.card_box(accent))


func fill_result(score: int, meters: float, longest_chain: int) -> void:
	_score.text = str(score)
	_distance.text = "%d 公尺　最長連段 %d" % [floori(meters), longest_chain]


func fill_best(best: int, is_new_record: bool, is_saved: bool) -> void:
	_best.text = "新紀錄！" if is_new_record else "最佳 %s" % HudStyle.best_text(best)
	if not is_saved:
		_best.text += "（沒有存成功，關掉就會不見）"
	var color := HudStyle.RECORD_COLOR if is_new_record else HudStyle.TEXT_COLOR
	_best.add_theme_color_override("font_color", color)
	_score.add_theme_color_override("font_color", color)
	# 上一次的字比較長的話卡片會撐大，縮回剛好包住這一次的字
	reset_size()
