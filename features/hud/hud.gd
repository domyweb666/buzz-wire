class_name Hud
extends CanvasLayer
## 畫面上的字：走了幾公尺、最佳紀錄、開局提示、結束畫面、成就頁。只負責顯示，不算任何規則。
##
## 玩的時候這裡的東西都不攔觸控，手指按在哪裡都能玩。結束畫面和成就頁開著才會攔。

## 「再玩一次」和「成就」。結束後多久才收由 ResultPage 管，收到就可以直接照做。
signal retry_pressed
signal badges_pressed

## 碰到的那一刻畫面四周閃紅再淡掉。中間不蓋顏色：紅色半透明蓋在藍綠色的牆上會變灰。
const FLASH_RED := Color("e8322f")
const FLASH_ALPHA := 0.75
const FLASH_SECONDS := 0.4
## 從畫面正中間往外，到幾成的地方才開始變紅
const FLASH_CLEAR_PART := 0.68
const HINT_TEXT := "按住拖環，沿著鐵絲走\n碰到就結束"
const TILT_HINT_TEXT := "按住畫面，斜手機帶著環走\n放開就停，碰到鐵絲就結束"
const TILT_MISSING_TEXT := "讀不到手機的傾斜\n把遊戲關掉重開試試"
const HINT_SIZE := 31
const HINT_LINE_GAP := 6
## 提示寫在木桌面上：這塊字的上緣和下緣離畫面下緣多遠
const HINT_TOP := 154.0
const HINT_BOTTOM := 54.0

var _numbers: RunNumbers
var _hint: Label
var _lesson: TiltLesson
## 還沒學會斜手機，開局提示就用會動的示範，不用字
var _shows_lesson := false
var _flash: TextureRect
var _flash_left := 0.0
var _result_page: ResultPage
var _badge_page: BadgePage
var _ads: AdBanner


func _ready() -> void:
	var font := HudStyle.bold_font()
	_numbers = RunNumbers.new(font)
	add_child(_numbers)
	_add_hint(font)
	_lesson = TiltLesson.new()
	add_child(_lesson)
	_result_page = ResultPage.new(font)
	_result_page.retry_pressed.connect(retry_pressed.emit)
	_result_page.badges_pressed.connect(badges_pressed.emit)
	_result_page.visibility_changed.connect(_on_result_visibility_changed)
	add_child(_result_page)
	_badge_page = BadgePage.new(font)
	_badge_page.closed.connect(_on_badges_closed)
	add_child(_badge_page)
	var is_trial := OS.has_feature(AdBanner.FAKE_FEATURE)
	_ads = AdBanner.new(
		AdBanner.pick_source(OS.is_debug_build(), OS.get_cmdline_user_args(), is_trial)
	)
	add_child(_ads)
	_add_flash()
	hide_over()


func _process(delta: float) -> void:
	_place_banner()
	if _flash_left <= 0.0:
		return
	_flash_left -= delta
	_flash.modulate.a = maxf(_flash_left, 0.0) / FLASH_SECONDS
	_flash.visible = _flash_left > 0.0


func show_run(meters: int, best_meters: int) -> void:
	_numbers.show_numbers(meters, best_meters)


func show_hint(is_visible: bool) -> void:
	_hint.visible = is_visible and not _shows_lesson
	_lesson.visible = is_visible and _shows_lesson


## 要在 show_hint 之前叫。
func set_lesson(is_needed: bool) -> void:
	_shows_lesson = is_needed


func set_hint_for_tilt(is_tilt: bool) -> void:
	_hint.text = TILT_HINT_TEXT if is_tilt else HINT_TEXT


## 環不會動的時候要說原因，不然玩家只會覺得壞了。
func show_tilt_missing() -> void:
	_hint.text = TILT_MISSING_TEXT
	set_lesson(false)
	show_hint(true)


func flash_hit() -> void:
	_flash_left = FLASH_SECONDS
	_flash.modulate.a = 1.0
	_flash.visible = true


## 碰到的那一刻就叫。結束畫面自己會等一下才滑出來，先讓人看到火花。
func show_over(result: RunResult) -> void:
	show_hint(false)
	_result_page.show_run(result, _ads.height_for(result))


func hide_over() -> void:
	_badge_page.hide()
	_result_page.close()
	_place_banner()
	_numbers.show()


## 蓋在結束畫面上的成就頁。按返回會自己回到結束畫面。
func show_badges(got: Array[StringName]) -> void:
	_set_result_covered(true)
	_badge_page.show_badges(got)


func _on_badges_closed() -> void:
	_badge_page.hide()
	_set_result_covered(false)


## 成就頁的底是半透明的，結束畫面不收起來會透出來。
func _set_result_covered(is_covered: bool) -> void:
	_result_page.visible = not is_covered
	_result_page.set_process(not is_covered)
	_place_banner()


## 橫幅只跟著結束畫面走：滑到定位才出現，一關掉或被成就頁蓋住就收。
func _place_banner() -> void:
	_ads.keep_at(_result_page.banner_top())


func _on_result_visibility_changed() -> void:
	if _result_page.visible:
		_numbers.hide()


func _add_hint(font: Font) -> void:
	_hint = Label.new()
	_hint.text = HINT_TEXT
	_hint.add_theme_font_override("font", font)
	_hint.add_theme_font_size_override("font_size", HINT_SIZE)
	_hint.add_theme_color_override("font_color", HudStyle.CREAM)
	_hint.add_theme_constant_override("line_spacing", HINT_LINE_GAP)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -HINT_TOP
	_hint.offset_bottom = -HINT_BOTTOM


## 閃光疊在最上面，結束畫面出來了也蓋不住它。
func _add_flash() -> void:
	var redness := Gradient.new()
	redness.offsets = PackedFloat32Array([FLASH_CLEAR_PART, 1.0])
	redness.colors = PackedColorArray([Color(FLASH_RED, 0.0), Color(FLASH_RED, FLASH_ALPHA)])
	var glow := GradientTexture2D.new()
	glow.gradient = redness
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 1.0)
	_flash = TextureRect.new()
	_flash.texture = glow
	_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.visible = false
	add_child(_flash)
