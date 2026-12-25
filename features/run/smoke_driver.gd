extends Node
## 自動試玩：用假的觸控事件帶著環走，存截圖，檢查規則有沒有照做，印出結果。不會讀也不會寫玩家的紀錄和進度。
##
## 用法：godot --path . --fixed-fps 60 res://features/run/smoke.tscn -- <截圖資料夾> <模式> <種子> <走幾秒>
## 一定要固定 60 格：不然電腦一忙，每格長短不一，模擬玩家算好的空檔就會差一點，同一個種子有時過有時不過。
## 模式 follow：沿鐵絲走完指定秒數。檢查還活著、公尺數有增加，用時鐘量每一格花多久。
## 模式 offwire：走完把環拉離鐵絲。檢查立刻結束、太早按和點空白處沒反應、成就頁開關得了、按了才重來。
## 模式 tilt：跟 follow 一樣走，但用假的重力方向斜手機，走完再看放開和換拿法會不會停。
## 模式 idle：先在起點停一下，走完再按著不動、放開不動。檢查停在機關掃不到的地方，等多久都不會結束。

const MODES: Array[String] = ["follow", "offwire", "idle", "tilt"]
const PULL_PIXELS := Vector2(12.0, -12.0)
## 重來之後第一次按住，往上拖這麼多
const FIRST_PULL_PIXELS := 20.0
## 拉離鐵絲之後等結束最多等這麼久
const ENDING_LIMIT_SECONDS := 5.0
## 按著不動和放開不動各等這麼久，比最慢的機關動一輪（9 秒）還久
const IDLE_SECONDS := 10.0
## 結束畫面出來之後等這麼久再按，要比 Game.NEXT_DELAY_SECONDS 長
const PATIENT_WAIT_SECONDS := 0.9
## 結束畫面滑出來之後過這麼久，按鈕看得到但還不能按
const TOO_EARLY_SECONDS := 0.15
## 等成就卡和彩紙都停下來
const SETTLED_SECONDS := 3.0
const RETRY_TEXT := "再玩一次"
## 畫面左上角，不管哪一頁這裡都沒有按鈕
const BLANK_SPOT := Vector2(12.0, 12.0)
## 送出觸控事件之後等幾格，讓遊戲收到並處理完
const SETTLE_FRAMES := 3
## 假裝半躺著拿，和換成立著拿的重力方向
const HOLD_GRAVITY := Vector3(0.0, -6.93, -6.93)
const OTHER_GRAVITY := Vector3(0.0, -9.8, 0.0)
const SHOTS := 4
## 離機關掃得到的範圍至少這麼遠才停下來，要比環的外緣大
const SAFE_METERS := 0.4

var _game: Game
var _shots_folder := ""
var _mode := ""
var _run_seed := 0
var _walk_seconds := 0.0
var _finger: SmokeFinger
var _frame_msec := PackedFloat32Array()
var _was_let_go := false
var _problems := 0


func _ready() -> void:
	if not _read_arguments(OS.get_cmdline_user_args()):
		push_error("smoke_driver：要給 截圖資料夾 模式(follow/offwire/idle) 種子 走幾秒")
		get_tree().quit(2)
		return
	_finger = SmokeFinger.new(get_window())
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
	if _mode == "idle":
		await _stay_still("still_at_start")
	await _walk()
	var walked := _game.rules()
	_expect(not _game.is_over(), "沿著鐵絲走應該還活著，結果第 %.1f 公尺結束" % walked.furthest_meters)
	_expect(walked.furthest_meters > _walk_seconds, "只走了 %.1f 公尺，中途停住了" % walked.furthest_meters)
	if _mode == "idle":
		await _stay_still("still")
	elif _mode == "offwire":
		await _end_and_restart()
	elif _mode == "tilt":
		await _change_hold()
	_frame_msec.sort()
	var last := _frame_msec.size() - 1
	var line := "SMOKE %s seed=%d meters=%.1f" % [_mode, _run_seed, walked.furthest_meters]
	for share: float in [0.5, 0.99, 1.0]:
		line += " p%d=%.1fms" % [share * 100.0, _frame_msec[int(last * share)]]
	print("%s bad=%d" % [line, _problems])
	get_tree().quit(0 if _problems == 0 else 1)


## 用斜的時候，電腦上別的視窗搶到最前面，遊戲會當成來電，把環放開。記下來，下一格再按一次。
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _mode == "tilt":
		_was_let_go = true


## 視窗不在最前面時，遊戲會把機關停住，模擬玩家就一直等不到空檔。試玩時自己推進時間。
func _process(delta: float) -> void:
	if _game != null and _game.is_processing() and not get_window().has_focus():
		_game.rules().pass_time(delta)


func _read_arguments(arguments: PackedStringArray) -> bool:
	if arguments.size() != 4 or not MODES.has(arguments[1]):
		return false
	_shots_folder = arguments[0]
	_mode = arguments[1]
	_run_seed = arguments[2].to_int()
	_walk_seconds = arguments[3].to_float()
	return arguments[2].is_valid_int() and _walk_seconds > 0.0


func _expect(is_true: bool, what: String) -> void:
	if not is_true:
		_problems += 1
		printerr("SMOKE 不對：%s" % what)


func _walk() -> void:
	var player := SimPlayer.new(&"perfect", _run_seed)
	_finger.spot = _game.screen_point(_game.rules().ring.center)
	_finger.touch(true)
	var seconds := 0.0
	var shots := 0
	while not _game.is_over() and (seconds < _walk_seconds or _is_in_reach()):
		# 從這裡才開始量，截圖和模擬玩家想事情的時間不算
		var before := Time.get_ticks_usec()
		await get_tree().process_frame
		_frame_msec.append((Time.get_ticks_usec() - before) / 1000.0)
		var delta := get_process_delta_time()
		seconds += delta
		_hold_again()
		_lead_to(player.next_target(_game.rules(), delta), delta)
		if seconds >= _walk_seconds * float(shots + 1) / float(SHOTS):
			shots += 1
			await _save_shot("play%d" % shots)


## 重新按下會把當下的拿法當成水平，所以要先轉回原本的拿法。
func _hold_again() -> void:
	if not _was_let_go:
		return
	_was_let_go = false
	Input.set_gravity(HOLD_GRAVITY)
	_finger.touch(true)


## 停在機關掃得到的地方，本來就會被撞，所以要多走一點，走到掃不到的地方才停。
func _is_in_reach() -> bool:
	var rules := _game.rules()
	for hazard: Hazard in rules.hazards_nearby():
		if not HazardTouch.is_far(hazard, rules.ring.center, SAFE_METERS):
			return true
	return false


## 用拖的或用斜的，把環帶往 target。
func _lead_to(target: Vector3, delta: float) -> void:
	var center := _game.rules().ring.center
	if _mode != "tilt":
		_finger.drag(_game.screen_point(target) - _game.screen_point(center))
		return
	var wanted := (target - center) / delta
	Input.set_gravity(TiltSteer.gravity_for(HOLD_GRAVITY, Vector2(wanted.x, wanted.y)))


## 放開之後怎麼轉手機環都不能動，再按下去要從新的拿法重新算。
func _change_hold() -> void:
	_finger.touch(false)
	await _wait_frames(SETTLE_FRAMES)
	var stopped_at := _game.rules().ring.center
	Input.set_gravity(OTHER_GRAVITY)
	await get_tree().create_timer(PATIENT_WAIT_SECONDS).timeout
	_expect(_game.rules().ring.center == stopped_at, "放開之後轉手機，環不應該動")
	_finger.touch(true)
	await get_tree().create_timer(PATIENT_WAIT_SECONDS).timeout
	_expect(_game.rules().ring.center == stopped_at, "換拿法再按下去，環不應該自己動")
	Input.set_gravity(TiltSteer.gravity_for(OTHER_GRAVITY, Vector2(0.0, -0.3)))
	await _wait_frames(SETTLE_FRAMES)
	_expect(_game.rules().ring.center.y < stopped_at.y, "換拿法之後往下斜，環要往下走")
	_expect(not _game.is_over(), "換拿法不應該碰到")
	await _save_shot("held")


## 停在機關掃不到的地方，不管手有沒有按著，都不能結束。
func _stay_still(label: String) -> void:
	await _wait_frames(SETTLE_FRAMES)
	var meters := _game.rules().furthest_meters
	await get_tree().create_timer(IDLE_SECONDS).timeout
	_expect(not _game.is_over(), "按著不動不應該結束")
	_finger.touch(false)
	await get_tree().create_timer(IDLE_SECONDS).timeout
	_expect(not _game.is_over(), "放開不動不應該結束")
	_expect(_game.rules().furthest_meters == meters, "停著不動公尺數不應該變")
	await _save_shot(label)


func _end_and_restart() -> void:
	var waited := 0.0
	while not _game.is_over() and waited < ENDING_LIMIT_SECONDS:
		await get_tree().process_frame
		waited += get_process_delta_time()
		_finger.drag(PULL_PIXELS)
	_expect(_game.is_over(), "拉離鐵絲應該結束")
	_finger.touch(false)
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
	await _tap(_finger.spot)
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
	_finger.spot = BLANK_SPOT
	_finger.touch(true)
	_finger.drag(PULL_PIXELS)
	await _wait_frames(SETTLE_FRAMES)
	_finger.touch(false)
	await _wait_frames(SETTLE_FRAMES)
	_expect(_game.is_over(), "點空白處不應該重來")
	_expect(_game.rules().ring.center == stopped_at, "結束畫面開著的時候拖，環不應該動")
	await get_tree().create_timer(SETTLED_SECONDS).timeout
	await _save_shot("card")
	await _tap_button("成就")
	_expect(_find_button("返回") != null, "按「成就」應該打開成就頁")
	await _save_shot("badges")
	await _tap_button("返回")
	_expect(_find_button("返回") == null, "按「返回」應該關掉成就頁")
	_expect(_find_button(RETRY_TEXT) != null, "關掉成就頁之後，結束畫面應該還在")


## 按「再玩一次」的那一下不能算按住環，真的按住才走，而且第一次按就要能走。
func _check_first_hold() -> void:
	var start := _game.rules().ring.center
	_finger.spot = _game.screen_point(start)
	_finger.drag(Vector2(0.0, -FIRST_PULL_PIXELS))
	await _wait_frames(SETTLE_FRAMES)
	_expect(_game.rules().ring.center == start, "重來之後還沒按住，環不應該動")
	_finger.touch(true)
	_finger.drag(Vector2(0.0, -FIRST_PULL_PIXELS))
	await _wait_frames(SETTLE_FRAMES)
	_expect(_game.rules().ring.center.y > start.y, "重來之後第一次按住，環就要能走")
	_finger.touch(false)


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
	_expect(button != null, "畫面上找不到「%s」按鈕" % text)
	if button != null:
		await _tap(button.get_global_rect().get_center())


## 在 spot 點一下再放開，等遊戲處理完。
func _tap(spot: Vector2) -> void:
	_finger.spot = spot
	for is_pressed: bool in [true, false]:
		_finger.touch(is_pressed)
		await _wait_frames(SETTLE_FRAMES)


## 存檔會卡一下。這段時間遊戲先停住，不然機關會一次跳很遠，還會被當成遊戲自己卡住。
func _save_shot(label: String) -> void:
	_game.set_process(false)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var shot_path := "%s/%s_%s.png" % [_shots_folder, _mode, label]
	_expect(image.save_png(shot_path) == OK, "截圖存不了 %s" % shot_path)
	await _wait_frames(2)
	_game.set_process(true)
