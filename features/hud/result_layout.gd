class_name ResultLayout
extends RefCounted
## 結束畫面每一塊放在哪個高度。長螢幕照設計稿的鬆緊，短螢幕把空隙縮起來。
##
## 每一項都有兩個數字：最擠和最鬆的時候，離內容上緣多遠。螢幕在中間就取中間。

## 內容最擠和最鬆的時候一共多高
const TIGHT_HEIGHT := 1166.0
const LOOSE_HEIGHT := 1410.0
## 內容離畫面上下緣（或瀏海、橫條）至少多遠
const EDGE_TOP := 24.0
const EDGE_BOTTOM := 41.0
const INSET_GAP := 8.0
## 設計稿上緣比 EDGE_TOP 多留這麼多。螢幕比設計稿還長的話，再多的空白上下各一半。
const HEAD_ROOM := 83.0
const RETRY_HEIGHT := 110.0
const BADGES_HEIGHT := 81.0
const CARD_SLOTS := 2

var heading_y := 0.0
var score_y := 0.0
var score_size := 0
var verdict_y := 0.0
var bill_top := 0.0
var bill_height := 0.0
var line_y := 0.0
var section_y := 0.0
var cards_top := 0.0
var card_height := 0.0
var card_gap := 0.0
var retry_top := 0.0
var badges_top := 0.0

## 0 是最擠，1 是最鬆。成就頁也照它排。
var looseness := 0.0


## insets 是瀏海和橫條占掉的高度，card_count 是下面要放幾張成就卡。
func _init(view_height: float, insets: Vector2, card_count: int) -> void:
	var head := maxf(EDGE_TOP, insets.x + INSET_GAP)
	var foot := maxf(EDGE_BOTTOM, insets.y + INSET_GAP)
	var room := view_height - head - foot
	looseness = clampf(inverse_lerp(TIGHT_HEIGHT, LOOSE_HEIGHT, room), 0.0, 1.0)
	var spare := maxf(room - LOOSE_HEIGHT, 0.0)
	var top := head + minf(spare, HEAD_ROOM) + maxf(spare - HEAD_ROOM, 0.0) * 0.5
	card_height = _between(108.0, 122.0)
	card_gap = _between(12.0, 15.0)
	bill_height = _between(276.0, 312.0)
	# 按鈕永遠在同一個位置。成就卡少了，上面整塊往下移一半，才不會空一大塊。
	retry_top = top + _between(950.0, 1193.0)
	badges_top = top + _between(1085.0, 1329.0)
	top += float(CARD_SLOTS - card_count) * (card_height + card_gap) * 0.5
	heading_y = top + _between(20.0, 28.0)
	score_y = top + _between(118.0, 150.0)
	score_size = roundi(_between(170.0, 192.0))
	verdict_y = top + _between(222.0, 299.0)
	bill_top = top + _between(260.0, 362.0)
	line_y = top + _between(584.0, 761.0)
	section_y = top + _between(676.0, 870.0)
	cards_top = top + _between(702.0, 897.0)


func card_top(slot: int) -> float:
	return cards_top + float(slot) * (card_height + card_gap)


func _between(tight: float, loose: float) -> float:
	return lerpf(tight, loose, looseness)
