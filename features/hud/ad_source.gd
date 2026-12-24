class_name AdSource
extends Control
## 橫幅廣告從哪裡來。這一份是「沒有廣告」：永遠載不到，畫面上什麼都不會出現。
##
## 換一種來源就繼承它，把下面五個函式蓋掉。什麼時候出現、什麼時候收，都由 AdBanner 決定。
## 高度一律用遊戲像素，廣告的「點」用 pixels_per_point 換。

## 標準橫幅的大小，單位是點
const BANNER_POINTS := Vector2(320.0, 50.0)


## 1 點是幾個遊戲像素。view_width 是畫面寬度（遊戲像素），window_width 是實際螢幕寬度（螢幕像素），
## screen_scale 是 1 點等於幾個螢幕像素。問不到螢幕大小就回傳 0，廣告會因為沒有高度而不放。
static func pixels_per_point(view_width: float, window_width: int, screen_scale: float) -> float:
	if view_width <= 0.0 or window_width <= 0 or screen_scale <= 0.0:
		return 0.0
	return view_width * screen_scale / float(window_width)


## 開始載。載好之前不准自己跑出來，載好了也要等 show_at。
func load_ad() -> void:
	pass


func is_loaded() -> bool:
	return false


## 橫幅實際多高。只有載好了才會問。
func banner_height() -> float:
	return 0.0


## 橫幅左右置中，上緣放在離畫面上緣 top 的地方。
func show_at(_top: float) -> void:
	pass


func hide_ad() -> void:
	pass
