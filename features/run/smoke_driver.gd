extends Node
## 自動試玩：用假的觸控事件帶著環走，存截圖，檢查規則有沒有照做，最後把結果印出來。
## 這個工具不會讀也不會寫玩家的紀錄和進度。
##
## 用法：godot --path . res://features/run/smoke.tscn -- <截圖資料夾> <模式> <種子> <走幾秒>
## 模式 follow：沿鐵絲走完指定秒數。檢查還活著、公尺數有增加，量每一格花多久。
## 模式 offwire：走完指定秒數後把環拉離鐵絲。檢查立刻結束、太早按沒反應、點空白處不會重來、
## 成就頁開得了也關得掉、按「再玩一次」才重來。
## 模式 tilt：跟 follow 一樣走，但用假的重力方向斜手機，走完再看放開和換拿法會不會停。
## 模式 idle：走完指定秒數後按著不動，再放開不動。檢查沒有時間壓力，等多久都不會結束。

const MODES: Array[String] = ["follow", "offwire", "idle", "tilt"]
const PULL_PIXELS := Vector2(12.0, -12.0)
## 重來之後第一次按住，往上拖這麼多
const FIRST_PULL_PIXELS := 20.0
## 拉離鐵絲之後等結束最多等這麼久
const ENDING_LIMIT_SECONDS := 5.0
## 按著不動和放開不動各等這麼久。撿光點版停 8 秒就會沒電結束。
const IDLE_SECONDS := 10.0
## 結束畫面出來之後等這麼久再按，要比 Game.NEXT_DELAY_SECONDS 長
const PATIENT_WAIT_SECONDS := 0.9
## 結束畫面滑出來之後過這麼久，按鈕看得到但還不能按
const TOO_EARLY_SECONDS := 0.15
## 等成就卡和彩紙都停下來
const SETTLED_SECONDS := 3.0
const RETRY_TEXT := "再玩一次"
const BADGES_TEXT := "成就"
## 畫面左上角，不管哪一頁這裡都沒有按鈕
const BLANK_SPOT := Vector2(12.0, 12.0)
## 送出觸控事件之後等幾格，讓遊戲收到並處理完
const SETTLE_FRAMES := 3
## 假裝半躺著拿，和換成立著拿的重力方向
const HOLD_GRAVITY := Vector3(0.0, -6.93, -6.93)
const OTHER_GRAVITY := Vector3(0.0, -9.8, 0.0)
const SHOTS := 4
const LONGEST_FRAME_SECONDS := 1.0 / 30.0

var _game: Game
var _shots_folder := ""
var _mode := ""
var _run_seed := 0
var _walk_seconds := 0.0
var _finger := Vector2.ZERO
var _frame_seconds := PackedFloat32Array()
var _problems := PackedStringArray()


func _ready() -> void:
	if not _read_arguments(OS.get_cmdline_user_args()):
		push_error("smoke_driver：要給 截圖資料夾 模式(follow/offwire/idle) 種子 走幾秒")
		get_tree().quit(2)
		return
	_game = (load("res://features/run/main.tscn") as PackedScene).instantiate() as Game
	# 一定要在遊戲開始之前關掉，試玩才不會動到玩家的紀錄，玩家的紀錄也不會影響試玩
	_game.saves_records = false
	add_child(_game)
	if _mode == "tilt":
		Input.set_gravity(HOLD_GRAVITY)
		_game.steer_by_tilt(true)
	_game.start_run(_run_seed)
	await _wait_frames(SETTLE_FRAMES)
	await _save_shot("start")
	await _walk()
	var walked := _game.rules()
	_expect(not _game.is_over(), "沿著鐵絲走應該還活著，結果第 %.1f 公尺結束" % walked.furthest_meters)
	_expect(walked.furthest_meters > _walk_seconds, "只走了 %.1f 公尺，中途停住了" % walked.furthest_meters)
	if _mode == "idle":
		await _stay_still()
	elif _mode == "offwire":
		await _end_and_restart()
	elif _mode == "tilt":
		await _change_hold()
	_report(walked)
	get_tree().quit(0 if _problems.is_empty() else 1)


func _read_arguments(arguments: PackedStringArray) -> bool:
	if arguments.size() != 4 or not MODES.has(arguments[1]):
		return false
	if not arguments[2].is_valid_int() or not arguments[3].is_valid_float():
		return false
	_shots_folder = arguments[0]
	_mode = arguments[1]
	_run_seed = arguments[2].to_int()
	_walk_seconds = arguments[3].to_float()
	return _walk_seconds > 0.0


func _expect(is_true: bool, what: String) -> void:
	if not is_true:
		_problems.append(what)


func _walk() -> void:
	var player := SimPlayer.new(&"perfect", _run_seed)
	_finger = _game.screen_point(_game.rules().ring.center)
	_send_touch(true)
	var seconds := 0.0
	var shots := 0
	while not _game.is_over() and seconds < _walk_seconds:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		_frame_seconds.append(delta)
		delta = minf(delta, LONGEST_FRAME_SECONDS)
		seconds += delta
		var rules := _game.rules()
		_lead_to(player.next_target(rules, delta), delta)
		if seconds >= _walk_seconds * float(shots + 1) / float(SHOTS):
			shots += 1
			await _save_shot("play%d" % shots)


## 用拖的或用斜的，把環帶往 target。
func _lead_to(target: Vector3, delta: float) -> void:
	var center := _game.rules().ring.center
	if _mode != "tilt":
		_send_drag(_game.screen_point(target) - _game.screen_point(center))
		return
	var wanted := (target - center) / delta
	Input.set_gravity(TiltSteer.gravity_for(HOLD_GRAVITY, Vector2(wanted.x, wanted.y)))


## 放開之後怎麼轉手機環都不能動，再按下去要從新的拿法重新算。
func _change_hold() -> void:
	_send_touch(false)
	await _wait_frames(SETTLE_FRAMES)
	var stopped_at := _game.rules().ring.center
	Input.set_gravity(OTHER_GRAVITY)
	await get_tree().create_timer(PATIENT_WAIT_SECONDS).timeout
	_expect(_game.rules().ring.center == stopped_at, "放開之後轉手機，環不應該動")
	_send_touch(true)
	await get_tree().create_timer(PATIENT_WAIT_SECONDS).timeout
	_expect(_game.rules().ring.center == stopped_at, "換拿法再按下去，環不應該自己動")
	Input.set_gravity(TiltSteer.gravity_for(OTHER_GRAVITY, Vector2(0.0, -0.3)))
	await _wait_frames(SETTLE_FRAMES)
	_expect(_game.rules().ring.center.y < stopped_at.y, "換拿法之後往下斜，環要往下走")
	_expect(not _game.is_over(), "換拿法不應該碰到")
	await _save_shot("held")


## 停著不動，不管手有沒有按著，都不能結束。
func _stay_still() -> void:
	var meters := _game.rules().furthest_meters
	await get_tree().create_timer(IDLE_SECONDS).timeout
	_expect(not _game.is_over(), "按著不動不應該結束")
	_send_touch(false)
	await get_tree().create_timer(IDLE_SECONDS).timeout
	_expect(not _game.is_over(), "放開不動不應該結束")
	_expect(_game.rules().furthest_meters == meters, "停著不動公尺數不應該變")
	await _save_shot("still")


func _end_and_restart() -> void:
	var waited := 0.0
	while not _game.is_over() and waited < ENDING_LIMIT_SECONDS:
		await get_tree().process_frame
		waited += get_process_delta_time()
		_send_drag(PULL_PIXELS)
	_expect(_game.is_over(), "拉離鐵絲應該結束")
	_send_touch(false)
	await _wait_frames(SETTLE_FRAMES)
	await _save_shot("ending")
	await _check_too_early()
	await _check_blank_and_badges()
	await _tap_button(RETRY_TEXT)
	_expect(not _game.is_over(), "按「再玩一次」應該重來")
	_expect(_game.rules().whole_meters() == 0, "重來之後公尺數要從 0 開始")
	_expect(_find_button(RETRY_TEXT) == null, "重來之後結束畫面要收掉")
	await _save_shot("restarted")
	await _check_first_hold()


## 剛碰到、還有按鈕剛滑出來的時候按，都不能有反應。
func _check_too_early() -> void:
	await _tap(_finger)
	_expect(_game.is_over(), "剛碰到就點，不應該有反應")
	var waited := 0.0
	while _find_button(RETRY_TEXT) == null and waited < ENDING_LIMIT_SECONDS:
		await get_tree().process_frame
		waited += get_process_delta_time()
	await get_tree().create_timer(TOO_EARLY_SECONDS).timeout
	await _tap_button(RETRY_TEXT)
	_expect(_game.is_over(), "結束畫面剛出來就按「再玩一次」，不應該有反應")
	await get_tree().create_timer(PATIENT_WAIT_SECONDS).timeout


func _check_blank_and_badges() -> void:
	var stopped_at := _game.rules().ring.center
	_finger = BLANK_SPOT
	_send_touch(true)
	_send_drag(PULL_PIXELS)
	await _wait_frames(SETTLE_FRAMES)
	_send_touch(false)
	await _wait_frames(SETTLE_FRAMES)
	_expect(_game.is_over(), "點空白處不應該重來")
	_expect(_game.rules().ring.center == stopped_at, "結束畫面開著的時候拖，環不應該動")
	await get_tree().create_timer(SETTLED_SECONDS).timeout
	await _save_shot("card")
	await _tap_button(BADGES_TEXT)
	_expect(_find_button("返回") != null, "按「成就」應該打開成就頁")
	await _save_shot("badges")
	await _tap_button("返回")
	_expect(_find_button("返回") == null, "按「返回」應該關掉成就頁")
	_expect(_find_button(RETRY_TEXT) != null, "關掉成就頁之後，結束畫面應該還在")


## 按「再玩一次」的那一下不能算按住環，真的按住才走，而且第一次按就要能走。
func _check_first_hold() -> void:
	var start := _game.rules().ring.center
	_finger = _game.screen_point(start)
	_send_drag(Vector2(0.0, -FIRST_PULL_PIXELS))
	await _wait_frames(SETTLE_FRAMES)
	_expect(_game.rules().ring.center == start, "重來之後還沒按住，環不應該動")
	_send_touch(true)
	_send_drag(Vector2(0.0, -FIRST_PULL_PIXELS))
	await _wait_frames(SETTLE_FRAMES)
	_expect(_game.rules().ring.center.y > start.y, "重來之後第一次按住，環就要能走")
	_send_touch(false)


func _report(rules: RunRules) -> void:
	for problem: String in _problems:
		printerr("SMOKE 不對：%s" % problem)
	_frame_seconds.sort()
	var frames := _frame_seconds.size()
	print(
		(
			"SMOKE %s seed=%d meters=%.1f ms_p50=%.1f p99=%.1f max=%.1f bad=%d"
			% [
				_mode,
				_run_seed,
				rules.furthest_meters,
				_frame_seconds[frames / 2] * 1000.0,
				_frame_seconds[frames * 99 / 100] * 1000.0,
				_frame_seconds[frames - 1] * 1000.0,
				_problems.size()
			]
		)
	)


func _wait_frames(frames: int) -> void:
	for count: int in range(frames):
		await get_tree().process_frame


## 現在看得到、字是 text 開頭的按鈕。沒有就回傳 null。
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


## 在 spot 點一下再放開，等遊戲處理完。
func _tap(spot: Vector2) -> void:
	_finger = spot
	_send_touch(true)
	await _wait_frames(SETTLE_FRAMES)
	_send_touch(false)
	await _wait_frames(SETTLE_FRAMES)


func _send_touch(is_pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = _finger
	touch.pressed = is_pressed
	_send(touch)


func _send_drag(move: Vector2) -> void:
	_finger += move
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = _finger
	_send(drag)


## 馬上送到，不等下一格：不然模擬玩家看到的環永遠慢一格，會越拖越歪。
func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _save_shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var shot_path := "%s/%s_%s.png" % [_shots_folder, _mode, label]
	if image.save_png(shot_path) != OK:
		_problems.append("截圖存不了 %s" % shot_path)
