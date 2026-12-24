class_name FakeAd
extends AdSource
## 電腦上試位置用的假橫幅，不連網。什麼時候會用到見 AdBanner.pick_source。
##
## 故意用灰底直角，不用遊戲的配色：真的廣告長什麼樣子我們管不到，先當成別人的東西看。

const LOAD_SECONDS := 0.5
## 電腦視窗沒有「點」，假裝成 393 點寬、3 倍的 iPhone，大小才會跟手機上一樣
const PHONE_WINDOW_WIDTH := 1179
const PHONE_SCREEN_SCALE := 3.0
const FILL := Color("e9ecee")
const EDGE := Color("b9c0c4")
const TEXT_COLOR := Color("37424a")
## 以下的大小都是點
const PADDING := 12.0
const TAG_SIZE := Vector2(36.0, 21.0)
const TAG_FONT_SIZE := 12.0
const NOTE_FONT_SIZE := 15.0

## 自動檢查用：打開之後就一直載不到，像是沒有網路
var is_offline := false
## 自動檢查用：一共被要過幾次廣告
var ask_count := 0

var _seconds_left := 0.0
var _is_loaded := false
var _font := HudStyle.bold_font()


func _init() -> void:
	hide_ad()


func _process(delta: float) -> void:
	if _seconds_left <= 0.0:
		return
	_seconds_left -= delta
	if _seconds_left > 0.0:
		return
	if is_offline:
		push_warning("FakeAd：假裝沒有網路，這次沒載到")
		return
	_is_loaded = true


func load_ad() -> void:
	ask_count += 1
	_seconds_left = LOAD_SECONDS


func is_loaded() -> bool:
	return _is_loaded


func banner_height() -> float:
	return roundf(BANNER_POINTS.y * _point())


func show_at(top: float) -> void:
	size = (BANNER_POINTS * _point()).round()
	position = Vector2((get_viewport_rect().size.x - size.x) * 0.5, top).round()
	visible = true


func hide_ad() -> void:
	visible = false


func _point() -> float:
	return pixels_per_point(get_viewport_rect().size.x, PHONE_WINDOW_WIDTH, PHONE_SCREEN_SCALE)


func _draw() -> void:
	var point := _point()
	var middle_y := size.y * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), FILL)
	draw_rect(Rect2(Vector2.ZERO, size), EDGE, false, 2.0)
	var tag := Rect2(Vector2(PADDING * point, 0.0), TAG_SIZE * point)
	tag.position.y = middle_y - tag.size.y * 0.5
	draw_rect(tag, TEXT_COLOR, false, 2.0)
	var tag_font_size := roundi(TAG_FONT_SIZE * point)
	var center := HORIZONTAL_ALIGNMENT_CENTER
	HudStyle.write(self, _font, "廣告", tag.get_center(), tag_font_size, TEXT_COLOR, center)
	var note_spot := Vector2(tag.end.x + PADDING * point, middle_y)
	var note_font_size := roundi(NOTE_FONT_SIZE * point)
	HudStyle.write(self, _font, "測試橫幅 320×50", note_spot, note_font_size, TEXT_COLOR)
