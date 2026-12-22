class_name HudStyle
extends RefCounted
## 介面的長相：字型、深色圓角面板、細邊框。Hud 用這裡的零件拼畫面，要改介面的顏色大小從這裡下手。

## 字型跟著遊戲走，不向系統借：iPhone 內建的中文字型 Godot 可能讀不出來。
## 介面加了新的字，要重跑 tools/font/subset_font.py。
const BOLD_FONT := preload("res://features/hud/noto_sans_tc_bold_subset.otf")
const VIGNETTE_SHADER := preload("res://features/hud/vignette.gdshader")
const TEXT_COLOR := Color(0.96, 0.97, 1.0)
const DIM_COLOR := Color(0.7, 0.74, 0.86)
const PANEL_COLOR := Color(0.045, 0.05, 0.1, 0.86)
const BORDER_COLOR := Color(0.72, 0.78, 0.95, 0.75)
const FAILED_COLOR := Color(1.0, 0.36, 0.38)
## 沒電結束的主色。冷色，和碰到鐵絲的紅色一眼分得開。
const EMPTY_COLOR := Color(0.55, 0.72, 1.0)
const RECORD_COLOR := Color(1.0, 0.8, 0.3)
## 每一級倍數一個顏色，第一格是 1 倍。越後面越燙，不用電量警告的紅色。
const MULTIPLIER_COLORS: Array[Color] = [
	Color(0.96, 0.97, 1.0),
	Color(0.5, 0.92, 1.0),
	Color(0.45, 1.0, 0.68),
	Color(0.8, 1.0, 0.38),
	Color(1.0, 0.86, 0.3),
	Color(1.0, 0.68, 0.26),
	Color(1.0, 0.56, 0.42),
	Color(1.0, 0.52, 0.72),
	Color(0.94, 0.56, 1.0),
	Color(0.76, 0.66, 1.0),
]
const NO_RECORD_TEXT := "--"
const SHADOW_COLOR := Color(0.0, 0.0, 0.0, 0.45)
const CORNER_RADIUS := 14
const BORDER_WIDTH := 2
const SHADOW_SIZE := 8
## 面板的邊到裡面的字留多少空（像素）：左右、上下
const PADDING := Vector2(20.0, 8.0)
const CARD_PADDING := Vector2(48.0, 30.0)
const CARD_BORDER_WIDTH := 3
const CARD_CORNER_RADIUS := 22
## 字的外框，疊在亮的東西上也讀得出來
const OUTLINE_SIZE := 4
const OUTLINE_COLOR := Color(0.02, 0.02, 0.05, 0.9)


static func bold_font() -> Font:
	return BOLD_FONT


static func multiplier_color(multiplier: int) -> Color:
	return MULTIPLIER_COLORS[clampi(multiplier, 1, MULTIPLIER_COLORS.size()) - 1]


## 最佳分數的寫法。還沒有紀錄（0 或更小）寫成 --。
static func best_text(best: int) -> String:
	return str(best) if best > 0 else NO_RECORD_TEXT


static func new_label(font: Font, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", OUTLINE_SIZE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## 角落的小面板：深色半透明、圓角、細邊框。
static func panel_box(border: Color) -> StyleBoxFlat:
	var box := _box(border, CORNER_RADIUS, BORDER_WIDTH)
	box.content_margin_left = PADDING.x
	box.content_margin_right = PADDING.x
	box.content_margin_top = PADDING.y
	box.content_margin_bottom = PADDING.y
	return box


## 結束畫面中間那張大卡片，邊框用當下的主色。
static func card_box(border: Color) -> StyleBoxFlat:
	var box := _box(border, CARD_CORNER_RADIUS, CARD_BORDER_WIDTH)
	box.content_margin_left = CARD_PADDING.x
	box.content_margin_right = CARD_PADDING.x
	box.content_margin_top = CARD_PADDING.y
	box.content_margin_bottom = CARD_PADDING.y
	return box


## 把內容包進一個面板。面板不攔觸控，手指按在它上面一樣能拖環。
static func new_panel(content: Control, box: StyleBoxFlat) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", box)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(content)
	return panel


static func new_vignette() -> ColorRect:
	var material := ShaderMaterial.new()
	material.shader = VIGNETTE_SHADER
	var shade := ColorRect.new()
	shade.material = material
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return shade


static func _box(border: Color, corner_radius: int, border_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL_COLOR
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(corner_radius)
	box.shadow_color = SHADOW_COLOR
	box.shadow_size = SHADOW_SIZE
	return box
