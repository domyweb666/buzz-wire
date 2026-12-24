class_name HudStyle
extends RefCounted
## 介面的長相：字型、顏色、按鈕、寫字的工具，還有瀏海要讓開多少。要改介面的顏色從這裡下手。
##
## 尺寸都是遊戲像素。設計稿寬 390，遊戲寬 720，所以是設計稿的數字乘 1.846。

## 字型跟著遊戲走，不向系統借：iPhone 內建的中文字型 Godot 可能讀不出來。
## 介面加了新的字，要重跑 tools/font/subset_font.py。
const BOLD_FONT := preload("res://features/hud/noto_sans_tc_bold_subset.otf")
const CREAM := Color("fff1d6")
const GOLD := Color("ffc94d")
const CORAL := Color("ffb59a")
const COPPER := Color("e9a27c")
const BRONZE := Color("8a5c18")
const INK := Color("12262b")
const NIGHT := Color("0c1f24")
const PANEL := Color("1c3d44")
const PANEL_EDGE := Color("4f777b")
const BUTTON_EDGE := Color("6f9598")
const MUTED := Color("a9c4c4")
const SOFT := Color("c5d8d8")

## 內容都放在這麼寬的一欄裡，螢幕比較寬就置中
const COLUMN_WIDTH := 720.0
## 內容離這一欄的左右邊多遠
const SIDE := 37.0
const NO_RECORD_TEXT := "--"
## 字的正中間比基線高幾成字級。中文和數字一起看，對齊才不會一高一低。
const TEXT_MIDDLE := 0.37
const BUTTON_FONT_SIZE := 41
const OUTLINE_BUTTON_FONT_SIZE := 31
const BUTTON_RADIUS := 30
const OUTLINE_BUTTON_RADIUS := 26
const OUTLINE_BUTTON_BORDER := 3
## 黃色按鈕下面那道厚度，按下去就壓扁
const BUTTON_LIP := 9.0
const PRESSED_LIP := 3.0


static func bold_font() -> Font:
	return BOLD_FONT


## 最佳紀錄的寫法。還沒有紀錄（0 或更小）寫成 --。
static func best_text(best: int) -> String:
	return str(best) if best > 0 else NO_RECORD_TEXT


## 秒數的寫法，到小數第一位。tenths 是幾個十分之一秒。
static func seconds_text(tenths: int) -> String:
	return "%.1f 秒" % (float(tenths) / 10.0)


static func text_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


## 放不下就縮小，數字再大也不會爆出去。
static func fitted_size(font: Font, text: String, font_size: int, max_width: float) -> int:
	var width := text_width(font, text, font_size)
	if width <= max_width:
		return font_size
	return maxi(floori(float(font_size) * max_width / width), 1)


## 寫一行字。spot 的 y 是字的正中間，x 照 align 是字的左邊、中間或右邊。
static func write(
	canvas: CanvasItem,
	font: Font,
	text: String,
	spot: Vector2,
	font_size: int,
	color: Color,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
) -> void:
	var left := spot.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		left -= text_width(font, text, font_size) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		left -= text_width(font, text, font_size)
	var baseline := Vector2(left, spot.y + float(font_size) * TEXT_MIDDLE)
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static func new_box(fill: Color, radius: int, border: Color, border_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	return box


## 下緣多一道實心的厚度，看起來像一塊立著的木片。
static func new_thick_box(fill: Color, radius: int, lip: Color, lip_height: float) -> StyleBoxFlat:
	var box := new_box(fill, radius, fill, 0)
	box.shadow_color = lip
	box.shadow_size = 1
	box.shadow_offset = Vector2(0.0, lip_height)
	return box


static func new_main_button(font: Font, text: String) -> Button:
	var normal := new_thick_box(GOLD, BUTTON_RADIUS, BRONZE, BUTTON_LIP)
	var pressed := new_thick_box(GOLD.darkened(0.06), BUTTON_RADIUS, BRONZE, PRESSED_LIP)
	# 整塊往下移，字也跟著下去
	var sink := BUTTON_LIP - PRESSED_LIP
	pressed.expand_margin_top = -sink
	pressed.expand_margin_bottom = sink
	pressed.content_margin_top = sink * 2.0
	return _new_button(font, text, BUTTON_FONT_SIZE, INK, [normal, pressed])


static func new_outline_button(font: Font, text: String) -> Button:
	var normal := new_box(
		Color(NIGHT, 0.0), OUTLINE_BUTTON_RADIUS, BUTTON_EDGE, OUTLINE_BUTTON_BORDER
	)
	var pressed := new_box(PANEL, OUTLINE_BUTTON_RADIUS, BUTTON_EDGE, OUTLINE_BUTTON_BORDER)
	return _new_button(font, text, OUTLINE_BUTTON_FONT_SIZE, CREAM, [normal, pressed])


## 上緣和下緣被瀏海、橫條占掉多少遊戲像素：x 是上、y 是下。
## 只有手機要讓。電腦回報的是整個螢幕，拿來算視窗會留出怪空白。
static func safe_insets(viewport: Viewport) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	return insets_in(
		viewport.get_visible_rect().size,
		DisplayServer.window_get_size(),
		DisplayServer.get_display_safe_area()
	)


static func insets_in(view_size: Vector2, window_size: Vector2i, safe_area: Rect2i) -> Vector2:
	if window_size.y <= 0 or safe_area.size.y <= 0:
		return Vector2.ZERO
	var covered := Vector2(safe_area.position.y, window_size.y - safe_area.end.y)
	return covered.max(Vector2.ZERO) * (view_size.y / float(window_size.y))


## boxes 是平常和按下去的底。還不能按的時候長得跟平常一樣，免得一出來就閃一下。
static func _new_button(
	font: Font, text: String, font_size: int, color: Color, boxes: Array[StyleBoxFlat]
) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", font_size)
	for state: String in ["normal", "hover", "disabled"]:
		button.add_theme_stylebox_override(state, boxes[0])
	for state: String in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, boxes[1])
	for state: String in ["", "_hover", "_pressed", "_hover_pressed", "_disabled"]:
		button.add_theme_color_override("font%s_color" % state, color)
	return button
