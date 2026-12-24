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
## 「再玩一次」離內容上緣多遠
const TIGHT_RETRY := 950.0
const LOOSE_RETRY := 1193.0
## 橫幅廣告的下緣離下面的內容多遠
const BANNER_GAP := 28.0
const NO_BANNER := -1.0

## 橫幅的上緣。這一局沒有要放，或螢幕太矮放不下，就是 NO_BANNER。
var banner_top := NO_BANNER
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


## insets 是瀏海和橫條占掉的高度，card_count 是下面要放幾張成就卡，banner_height 是 0 就不放橫幅。
func _init(
	view_height: float, insets: Vector2, card_count: int, banner_height: float = 0.0
) -> void:
	var head := maxf(EDGE_TOP, insets.x + INSET_GAP)
	var foot := maxf(EDGE_BOTTOM, insets.y + INSET_GAP)
	var room := view_height - head - foot
	looseness = clampf(inverse_lerp(TIGHT_HEIGHT, LOOSE_HEIGHT, room), 0.0, 1.0)
	var spare := maxf(room - LOOSE_HEIGHT, 0.0)
	var top := head + minf(spare, HEAD_ROOM) + maxf(spare - HEAD_ROOM, 0.0) * 0.5
	# 按鈕永遠在同一個位置，有沒有橫幅都一樣，所以要在讓位給橫幅之前算。
	retry_top = top + _between(TIGHT_RETRY, LOOSE_RETRY)
	badges_top = top + _between(1085.0, 1329.0)
	if banner_height > 0.0:
		top = _make_room(top, banner_height)
	card_height = _between(108.0, 122.0)
	card_gap = _between(12.0, 15.0)
	bill_height = _between(276.0, 312.0)
	# 成就卡少了，按鈕上面整塊往下移一半，才不會空一大塊。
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


## 把橫幅放在 top，按鈕上面的東西擠進剩下的高度。回傳內容新的上緣。
## 擠到最緊還是放不下，就什麼都不動，跟沒有橫幅一樣。
func _make_room(top: float, banner_height: float) -> float:
	var below := top + banner_height + BANNER_GAP
	var squeezed := inverse_lerp(TIGHT_RETRY, LOOSE_RETRY, retry_top - below)
	if squeezed < 0.0:
		return top
	banner_top = top
	looseness = minf(squeezed, 1.0)
	return below


func _between(tight: float, loose: float) -> float:
	return lerpf(tight, loose, looseness)
