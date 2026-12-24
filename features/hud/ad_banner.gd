class_name AdBanner
extends Control
## 結束畫面最上面那條橫幅的規則：什麼時候要廣告、這一局放不放、什麼時候出現和收掉。
## 廣告從哪裡來由 AdSource 管，擺在哪個高度由 ResultLayout 算。

## 沒載到的話，至少隔這麼久才再要一次
const RETRY_MSEC := 30000
const FAKE_ARGUMENT := "--ads=fake"
## 打包設定的 custom_features 寫了這個，試玩版才會有假廣告。上架的版本不准寫。
const FAKE_FEATURE := "fake_ads"

var _source: AdSource
var _asked_at := -RETRY_MSEC
var _shown_top := ResultLayout.NO_BANNER


func _init(source: AdSource) -> void:
	_source = source
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_source)


func _ready() -> void:
	_ask()


## 假廣告只有兩種情況會出現：debug 版帶了參數，或打包時特地開了 FAKE_FEATURE（is_trial）。
static func pick_source(is_debug: bool, arguments: PackedStringArray, is_trial: bool) -> AdSource:
	if is_trial or (is_debug and arguments.has(FAKE_ARGUMENT)):
		return FakeAd.new()
	return AdSource.new()


## 一局結束時叫一次：這一局要幫橫幅留多高，0 是不放。
## 還沒載好就不放，之後載好了也留給下一局，畫面才不會看到一半跳一下。
func height_for(result: RunResult) -> float:
	var height := 0.0
	if not result.is_record and _source.is_loaded():
		height = _source.banner_height()
	_ask()
	return height


## 每一格都可以叫，位置有變才會去動廣告。top 是 ResultLayout.NO_BANNER 就收掉。
func keep_at(top: float) -> void:
	if top == _shown_top:
		return
	_shown_top = top
	if top == ResultLayout.NO_BANNER:
		_source.hide_ad()
	else:
		_source.show_at(top)


## 載好的那一條會一直用下去，不用每一局重新要。
func _ask() -> void:
	var now := Time.get_ticks_msec()
	if _source.is_loaded() or now - _asked_at < RETRY_MSEC:
		return
	_asked_at = now
	_source.load_ad()
