extends Node
## 自動試玩：用假的觸控事件帶著環走，存截圖，檢查規則有沒有照做，最後把結果印出來。
## 這個工具不會寫玩家的最佳紀錄。
##
## 用法：godot --path . res://features/run/smoke.tscn -- <截圖資料夾> <模式> <種子> <走幾秒>
## 模式 follow：沿鐵絲走完指定秒數。檢查還活著、公尺數有增加，量每一格花多久。
## 模式 offwire：走完指定秒數後把環拉離鐵絲。檢查立刻結束、太早點沒反應、等夠久點一下重來。
## 模式 idle：走完指定秒數後按著不動，再放開不動。檢查沒有時間壓力，等多久都不會結束。

const MODES: Array[String] = ["follow", "offwire", "idle"]
const PULL_PIXELS := Vector2(12.0, -12.0)
## 拉離鐵絲之後等結束最多等這麼久
const ENDING_LIMIT_SECONDS := 5.0
## 按著不動和放開不動各等這麼久。撿光點版停 8 秒就會沒電結束。
const IDLE_SECONDS := 10.0
## 結果畫面出來之後等這麼久再點，要比 Game.NEXT_DELAY_SECONDS 長
const PATIENT_WAIT_SECONDS := 0.9
## 送出觸控事件之後等幾格，讓遊戲收到並處理完
const SETTLE_FRAMES := 3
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
	# 一定要在遊戲開始之前關掉，試玩的分數才不會蓋掉玩家的最佳紀錄
	_game.saves_records = false
	add_child(_game)
	_game.start_run(_run_seed)
	await _wait_frames(SETTLE_FRAMES)
	await _save_shot("start")
	await _walk()
	var walked := _game.rules()
	_expect(not _game.is_over(), "沿著鐵絲走應該還活著，結果第 %.1f 公尺結束" % walked.furthest_meters)
	_expect(walked.whole_meters() > 0, "公尺數應該會增加")
	if _mode == "idle":
		await _stay_still()
	elif _mode == "offwire":
		await _end_and_restart()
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
		var target := _game.screen_point(player.next_target(rules, delta))
		_send_drag(target - _game.screen_point(rules.ring.center))
		if seconds >= _walk_seconds * float(shots + 1) / float(SHOTS):
			shots += 1
			await _save_shot("play%d" % shots)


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
	await _tap()
	_expect(_game.is_over(), "結束畫面剛出來就點，不應該有反應")
	await get_tree().create_timer(PATIENT_WAIT_SECONDS).timeout
	await _save_shot("card")
	await _tap()
	_expect(not _game.is_over(), "等夠久點一下應該重來")
	_expect(_game.rules().whole_meters() == 0, "重來之後公尺數要從 0 開始")
	await _save_shot("restarted")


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


## 點一下再放開，等遊戲處理完。
func _tap() -> void:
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
