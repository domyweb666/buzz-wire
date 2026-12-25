extends SceneTree
## 真的打開遊戲、用假廣告走一遍，檢查橫幅只在該出現的時候出現，順便存截圖。
## 不會讀也不會寫玩家的紀錄和進度。
##
## 用法：godot --path . --resolution 720x1558 --script res://features/hud/ad_smoke.gd --
##       --ads=fake <截圖資料夾> <模式>
## 模式 tall：放得下橫幅的長螢幕，走完所有規則。
## 模式 short：放不下的矮螢幕，載好了也不放。
## 模式 offline：一直載不到，用原本的版面。

const MODES: Array[String] = ["tall", "short", "offline"]
const RUN_SEED := 17
const WALK_SECONDS := 1.0
const LONGEST_FRAME_SECONDS := 1.0 / 30.0
const LIMIT_SECONDS := 5.0
## 等成就卡和彩紙都停下來
const SETTLED_SECONDS := 2.5
const OLD_BEST_SCORE := 612
const OLD_BEST_METERS := 44
const PLAIN_METERS := 41.0
const RECORD_METERS := 70.0
const MORE_RUNS := 10
const RETRY_TEXT := "再玩一次"

var _game: Game
var _fake: FakeAd
var _shots_folder := ""
var _mode := ""
var _finger := Vector2.ZERO
var _problems := 0


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 3 or not MODES.has(arguments[2]):
		push_error("ad_smoke：要給 --ads=fake 截圖資料夾 模式(tall/short/offline)")
		quit(2)
		return
	_shots_folder = arguments[1]
	_mode = arguments[2]
	await _open_game()
	if _fake == null:
		push_error("ad_smoke：沒有假廣告，要用 debug 版跑，第一個參數要是 --ads=fake")
		quit(2)
		return
	if _mode == "tall":
		await _check_late_load()
		await _check_banner()
		await _check_record()
		await _check_many_runs()
	else:
		await _check_never()
	print("AD_SMOKE %s bad=%d" % [_mode, _problems])
	quit(0 if _problems == 0 else 1)


func _expect(is_true: bool, what: String) -> void:
	if is_true:
		return
	_problems += 1
	printerr("AD_SMOKE 不對：%s" % what)


func _open_game() -> void:
	_game = (load("res://features/run/main.tscn") as PackedScene).instantiate() as Game
	_game.saves_records = false
	root.add_child(_game)
	# 剛開始時畫面還沒準備好，過一格遊戲才會真的打開
	await process_frame
	for node: Node in _game.find_children("*", "FakeAd", true, false):
		_fake = node as FakeAd
	if _fake == null:
		return
	_fake.is_offline = _mode == "offline"
	if _mode == "tall":
		# 第一局先不讓它載好，看中途載好會不會跳版面
		_fake.set_process(false)
	_game._best.meters = OLD_BEST_METERS
	_game._progress.best_score = OLD_BEST_SCORE
	_game._progress.runs = 22
	Achievements.backfill(_game._progress, OLD_BEST_METERS)
	_game._progress.got.append_array([&"crown", &"heart", &"spiral", &"cat"] as Array[StringName])


func _check_late_load() -> void:
	await _play_to_end(PLAIN_METERS)
	await _wait_for_buttons()
	_fake.set_process(true)
	await create_timer(SETTLED_SECONDS).timeout
	_expect(_fake.is_loaded(), "假廣告這時候應該載好了")
	_expect(not _fake.visible, "中途載好，這一局不能出現")
	await _save_shot("late")
	await _tap_button(RETRY_TEXT)


func _check_banner() -> void:
	await _play_to_end(PLAIN_METERS)
	await _wait_for_buttons()
	_expect(not _fake.visible, "還在滑進來的時候不能出現")
	await create_timer(ResultPage.SLIDE_SECONDS + 0.1).timeout
	_expect(_fake.visible, "滑到定位之後要出現")
	var place := _fake.get_global_rect()
	await create_timer(SETTLED_SECONDS).timeout
	_expect(_fake.get_global_rect() == place, "出現之後不能再動")
	await _save_shot("banner")
	await _tap_button("成就")
	_expect(_find_button("返回") != null, "成就頁要打得開")
	_expect(not _fake.visible, "成就頁不能有橫幅")
	await _save_shot("badges")
	await _tap_button("返回")
	_expect(_fake.visible and _fake.get_global_rect() == place, "返回之後要在原位出現")
	await _tap(place.get_center())
	_expect(_game.is_over(), "點到橫幅不能重來")
	_find_button(RETRY_TEXT).pressed.emit()
	_expect(not _fake.visible and not _game.is_over(), "按再玩一次的當下就要收掉並開始")


func _check_record() -> void:
	await _play_to_end(RECORD_METERS)
	await create_timer(SETTLED_SECONDS).timeout
	_expect(not _fake.visible, "破紀錄不能有橫幅")
	await _save_shot("record")
	await _tap_button(RETRY_TEXT)


func _check_many_runs() -> void:
	for count: int in range(MORE_RUNS):
		await _play_to_end(PLAIN_METERS)
		await create_timer(1.0).timeout
		_expect(_fake.visible, "第 %d 次重來後沒有橫幅" % count)
		await _tap_button(RETRY_TEXT)
	_expect(_fake.ask_count == 1, "一共要了 %d 次廣告，應該只有 1 次" % _fake.ask_count)


func _check_never() -> void:
	await create_timer(FakeAd.LOAD_SECONDS + 0.2).timeout
	_expect(_fake.is_loaded() == (_mode == "short"), "假廣告的狀態不對")
	await _play_to_end(PLAIN_METERS)
	await create_timer(SETTLED_SECONDS).timeout
	_expect(_find_button(RETRY_TEXT) != null, "結束畫面要照樣出來")
	_expect(not _fake.visible, "這個模式不能有橫幅")
	await _save_shot("card")


## 走一小段，再讓這一局用指定的成績結束。整段都不能看到橫幅。
func _play_to_end(meters: float) -> void:
	_game.start_run(RUN_SEED)
	_expect(not _fake.visible, "開局不能有橫幅")
	var player := SimPlayer.new(SimPlayer.PERFECT, RUN_SEED)
	_finger = _game.screen_point(_game.rules().ring.center)
	_send_touch(true)
	var seconds := 0.0
	while seconds < WALK_SECONDS:
		await process_frame
		var delta := minf(root.get_process_delta_time(), LONGEST_FRAME_SECONDS)
		seconds += delta
		var rules := _game.rules()
		var target := _game.screen_point(player.next_target(rules, delta))
		_send_drag(target - _game.screen_point(rules.ring.center))
		_expect(not _fake.visible, "遊玩中不能有橫幅")
	_expect(_game.rules().furthest_meters > 0.5, "環沒有走動")
	_send_touch(false)
	_end_with(meters)
	await process_frame
	await process_frame
	_expect(_game.is_over(), "這一局應該結束了")
	_expect(not _fake.visible, "碰到的瞬間不能有橫幅")


func _end_with(meters: float) -> void:
	var rules := _game.rules()
	rules.furthest_meters = meters
	rules.first_brush_meters = 1.0
	rules.run_seconds = 58.4
	rules.near_misses = 7
	rules.pictures = [PieceCatalog.CROWN]
	rules.hit_kind = PieceCatalog.HEART
	rules.is_over = true


func _wait_for_buttons() -> void:
	var waited := 0.0
	while _find_button(RETRY_TEXT) == null and waited < LIMIT_SECONDS:
		await process_frame
		waited += root.get_process_delta_time()


func _find_button(text: String) -> Button:
	for node: Node in _game.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text.begins_with(text) and button.is_visible_in_tree():
			return button
	return null


func _tap_button(text: String) -> void:
	var button := _find_button(text)
	if button == null:
		_expect(false, "畫面上找不到「%s」按鈕" % text)
		return
	await _tap(button.get_global_rect().get_center())


func _tap(spot: Vector2) -> void:
	_finger = spot
	for is_pressed: bool in [true, false]:
		_send_touch(is_pressed)
		for count: int in range(3):
			await process_frame


func _send_touch(is_pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = _finger
	touch.pressed = is_pressed
	_send(touch)


func _send_drag(move: Vector2) -> void:
	_finger += move
	var drag := InputEventScreenDrag.new()
	drag.position = _finger
	_send(drag)


func _send(event: InputEvent) -> void:
	# 視窗可能比 720 寬小，手指的位置要換算成視窗上的像素
	Input.parse_input_event(event.xformed_by(root.get_final_transform()))
	Input.flush_buffered_events()


func _save_shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var shot_path := "%s/ad_%s_%s_%s.png" % [_shots_folder, _mode, label, image.get_size().y]
	_expect(image.save_png(shot_path) == OK, "截圖存不了 %s" % shot_path)
	print("截圖 %s %s" % [shot_path, image.get_size()])
