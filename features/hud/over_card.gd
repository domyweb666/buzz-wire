class_name OverCard
extends PanelContainer
## 一局結束的卡片，由上往下：碰到了、這次走幾公尺、用了幾秒、離最佳多遠或新紀錄、下一步。

const CARD_WIDTH := 560.0
const ROW_GAP := 10
const NOT_SAVED_TEXT := "\n（沒有存成功，關掉就會不見）"

var _meters: Label
var _seconds: Label
var _verdict: Label


func _init(font: Font) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := HudStyle.new_label(font, 40, HudStyle.FAILED_COLOR)
	title.text = "碰到了"
	_meters = HudStyle.new_label(font, 88, HudStyle.TEXT_COLOR)
	var unit := HudStyle.new_label(font, 24, HudStyle.DIM_COLOR)
	unit.text = "公尺"
	_seconds = HudStyle.new_label(font, 24, HudStyle.DIM_COLOR)
	_verdict = HudStyle.new_label(font, 28, HudStyle.TEXT_COLOR)
	var action := HudStyle.new_label(font, 24, HudStyle.TEXT_COLOR)
	action.text = "點一下再來一局"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", ROW_GAP)
	rows.custom_minimum_size.x = CARD_WIDTH
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for row: Label in [title, _meters, unit, _seconds, _verdict, action]:
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(row)
	add_child(rows)
	add_theme_stylebox_override("panel", HudStyle.card_box(HudStyle.FAILED_COLOR))


## 跟之前的最佳比起來怎樣。誰贏由 RunRules 算，這裡只寫成字。
static func verdict_text(
	record: BestStore.Record, best: BestStore.Record, is_new_record: bool
) -> String:
	var is_same_meters := record.meters == best.meters
	if is_new_record:
		return "新紀錄！一樣遠，但更快" if is_same_meters else "新紀錄！"
	if best.meters == BestStore.NO_RECORD:
		return "最佳 %s" % HudStyle.NO_RECORD_TEXT
	if not is_same_meters:
		return "離最佳還差 %d 公尺" % (best.meters - record.meters)
	if record.tenths == best.tenths:
		return "跟最佳一模一樣"
	return "跟最佳一樣遠，慢了 %s" % HudStyle.seconds_text(record.tenths - best.tenths)


func fill(record: BestStore.Record, verdict: String, is_new_record: bool) -> void:
	_meters.text = str(record.meters)
	_seconds.text = "用了 %s" % HudStyle.seconds_text(record.tenths)
	_verdict.text = verdict
	var color := HudStyle.RECORD_COLOR if is_new_record else HudStyle.TEXT_COLOR
	_verdict.add_theme_color_override("font_color", color)
	_meters.add_theme_color_override("font_color", color)
	# 上一次的字比較長的話卡片會撐大，縮回剛好包住這一次的字
	reset_size()
