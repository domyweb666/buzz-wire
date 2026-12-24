extends SceneTree
## 橫幅廣告的自動測試：點換遊戲像素、版面讓位、什麼時候有假廣告、什麼時候要廣告。
## 跑法：godot --headless --path . --script res://features/hud/ad_banner_test.gd
## 真的打開遊戲按按鈕的檢查在 ad_smoke.gd。

const IPHONE_BANNER := 92.0
## 標題那行字的正中間離字的上緣大約多遠
const HEADING_HALF := ResultScore.HEADING_SIZE * 0.5
## 畫面高度、瀏海和橫條占掉的高度（遊戲像素）。後三個是 iPhone 15、13 mini、15 Pro Max。
const TALL_SCREENS: Array[Vector3] = [
	Vector3(1558.0, 0.0, 0.0),
	Vector3(1600.0, 0.0, 0.0),
	Vector3(1561.0, 108.0, 62.0),
	Vector3(1559.0, 96.0, 65.0),
	Vector3(1564.0, 97.0, 56.0),
]
## 720×1280、960×1280 和 iPhone SE 的畫面都是這麼高
const SHORT_VIEW := 1280.0

var _failures := 0


func _initialize() -> void:
	# 不開視窗的時候預設是橫的，要改成手機的樣子大小才對。第一格之後改才算數。
	await process_frame
	root.size = Vector2i(720, 1558)
	_test_points()
	_test_tall_layout()
	_test_short_layout()
	_test_pick_source()
	await _test_no_ads()
	await _test_loading()
	await _test_offline()
	print("ad_banner_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


func _test_points() -> void:
	var iphone := AdSource.pixels_per_point(720.0, 1179, 3.0)
	_check(is_equal_approx(iphone, 720.0 / 393.0), "iPhone 是 393 點對 720 像素")
	_check(roundf(iphone * 50.0) == IPHONE_BANNER, "50 點高的橫幅在 iPhone 上是 92 像素")
	var tablet := AdSource.pixels_per_point(960.0, 1536, 2.0)
	_check(is_equal_approx(tablet, 960.0 / 768.0), "平板是 768 點對 960 像素")
	_check(AdSource.pixels_per_point(720.0, 0, 3.0) == 0.0, "問不到螢幕寬度就是 0")
	_check(AdSource.pixels_per_point(720.0, 1179, 0.0) == 0.0, "問不到縮放就是 0")
	_check(AdSource.pixels_per_point(0.0, 1179, 3.0) == 0.0, "畫面沒有寬度就是 0")


func _test_tall_layout() -> void:
	for screen: Vector3 in TALL_SCREENS:
		var insets := Vector2(screen.y, screen.z)
		for cards: int in range(ResultLayout.CARD_SLOTS + 1):
			var plain := ResultLayout.new(screen.x, insets, cards)
			var with_ad := ResultLayout.new(screen.x, insets, cards, IPHONE_BANNER)
			var label := "%s，%d 張卡" % [screen, cards]
			_check(plain.banner_top == ResultLayout.NO_BANNER, "%s：沒有廣告就不留位置" % label)
			_check(with_ad.retry_top == plain.retry_top, "%s：再玩一次不能動" % label)
			_check(with_ad.badges_top == plain.badges_top, "%s：成就不能動" % label)
			_check(with_ad.banner_top >= insets.x + ResultLayout.INSET_GAP, "%s：避開瀏海" % label)
			_check_spacing(with_ad, cards, label)


## 由上往下每一塊都不能疊到下一塊。
func _check_spacing(layout: ResultLayout, cards: int, label: String) -> void:
	var banner_end := layout.banner_top + IPHONE_BANNER
	var heading_top := layout.heading_y - HEADING_HALF
	_check(heading_top - banner_end >= ResultLayout.BANNER_GAP, "%s：橫幅太靠近標題" % label)
	_check(layout.score_y > layout.heading_y, "%s：分數在標題下面" % label)
	_check(layout.bill_top > layout.verdict_y + HEADING_HALF, "%s：明細疊到上面" % label)
	_check(layout.line_y > layout.bill_top + layout.bill_height, "%s：距離線疊到明細" % label)
	_check(layout.cards_top > layout.section_y, "%s：成就卡疊到標題" % label)
	_check(layout.card_gap > 0.0, "%s：兩張卡疊在一起" % label)
	if cards > 0:
		var cards_end := layout.card_top(cards - 1) + layout.card_height
		_check(cards_end < layout.retry_top, "%s：成就卡疊到按鈕" % label)


func _test_short_layout() -> void:
	var plain := ResultLayout.new(SHORT_VIEW, Vector2.ZERO, 2)
	var with_ad := ResultLayout.new(SHORT_VIEW, Vector2.ZERO, 2, IPHONE_BANNER)
	_check(with_ad.banner_top == ResultLayout.NO_BANNER, "矮螢幕不放橫幅")
	for field: String in [
		"heading_y", "score_y", "score_size", "bill_top", "cards_top", "retry_top"
	]:
		_check(with_ad.get(field) == plain.get(field), "矮螢幕的 %s 要跟沒有廣告一樣" % field)


func _test_pick_source() -> void:
	var asked := PackedStringArray(["--ads=fake"])
	var cases: Array[Array] = [
		[true, asked, false, true],
		[true, PackedStringArray(), false, false],
		[false, asked, false, false],
		[false, PackedStringArray(), false, false],
		[false, PackedStringArray(), true, true],
	]
	for case: Array in cases:
		var is_debug: bool = case[0]
		var arguments: PackedStringArray = case[1]
		var is_trial: bool = case[2]
		var source := AdBanner.pick_source(is_debug, arguments, is_trial)
		_check((source is FakeAd) == case[3], "選錯廣告來源：%s" % [case])
		source.free()


func _test_no_ads() -> void:
	var banner := await _new_banner(AdSource.new())
	_check(banner.height_for(_plain_run()) == 0.0, "沒有廣告來源就不留位置")
	banner.free()


func _test_loading() -> void:
	var fake := FakeAd.new()
	var banner := await _new_banner(fake)
	_check(fake.ask_count == 1, "一打開遊戲就先要一次")
	_check(banner.height_for(_plain_run()) == 0.0, "還沒載好就不留位置")
	_check(fake.ask_count == 1, "還在載就不要再要")
	await _wait_for_load()
	_check(not fake.visible, "載好了不能自己跑出來")
	_check(banner.height_for(_plain_run()) == IPHONE_BANNER, "載好之後下一局就有位置")
	var record := _plain_run()
	record.is_record = true
	_check(banner.height_for(record) == 0.0, "破紀錄不放")
	for count: int in range(10):
		banner.height_for(_plain_run())
	_check(fake.ask_count == 1, "重來十局不會再要，實際要了 %d 次" % fake.ask_count)
	banner.keep_at(100.0)
	_check(fake.visible and fake.position.y == 100.0, "放在指定的高度")
	_check(fake.size == Vector2(586.0, IPHONE_BANNER), "橫幅大小不對：%s" % fake.size)
	banner.keep_at(ResultLayout.NO_BANNER)
	_check(not fake.visible, "叫它收就要收")
	banner.free()


func _test_offline() -> void:
	var fake := FakeAd.new()
	fake.is_offline = true
	var banner := await _new_banner(fake)
	await _wait_for_load()
	_check(banner.height_for(_plain_run()) == 0.0, "載入失敗就不留位置")
	_check(fake.ask_count == 1, "剛失敗不要馬上再要")
	fake.is_offline = false
	# 假裝上一次是很久以前要的
	banner._asked_at -= AdBanner.RETRY_MSEC
	_check(banner.height_for(_plain_run()) == 0.0, "重新要的這一局還是不放")
	_check(fake.ask_count == 2, "隔夠久之後，下一次結束要再要一次")
	await _wait_for_load()
	_check(banner.height_for(_plain_run()) == IPHONE_BANNER, "重新要到之後下一局就有")
	banner.free()


func _new_banner(source: AdSource) -> AdBanner:
	var banner := AdBanner.new(source)
	root.add_child(banner)
	await process_frame
	return banner


func _plain_run() -> RunResult:
	return RunResult.new()


func _wait_for_load() -> void:
	await create_timer(FakeAd.LOAD_SECONDS + 0.2).timeout
