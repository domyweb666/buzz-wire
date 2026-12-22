extends Node
## 自動試玩：用假的觸控事件帶著環走，存截圖，檢查規則有沒有照做，最後把結果印出來。
## 這個工具不會寫玩家的最佳紀錄。
##
## 用法：godot --path . res://features/run/smoke.tscn -- <截圖資料夾> <模式> <第幾關> <走了幾秒時截圖>
## 模式 follow：沿鐵絲走到終點。檢查過關、時間有記、點一下進下一關（最後一關是全部過關，再點回第一關）。
## 模式 offwire：走一小段後把環拉離鐵絲。檢查立刻失敗、太早點沒反應、等夠久點一下重來同一關。

const MODES: Array[String] = ["follow", "offwire"]
const STATE_NAMES: Array[String] = ["PLAYING", "FAILED", "CLEARED", "ALL_CLEARED"]
## offwire 模式先正常走這麼久才拉開
const PULL_AWAY_AFTER_SECONDS := 1.5
## 走這麼久還沒有結果就當成卡住
const TIME_LIMIT_SECONDS := 240.0
## 結果畫面出來之後等這麼久再點，要比 Game.NEXT_DELAY_SECONDS 長
const PATIENT_WAIT_SECONDS := 0.9
## 送出觸控事件之後等幾格，讓遊戲收到並處理完
const SETTLE_FRAMES := 3

var _game: Game
var _shots_folder := ""
var _mode := ""
var _level := 0
var _shot_at_seconds := 0.0
var _finger := Vector2.ZERO
## 試玩開始之前這一關的最佳時間
var _best_before := 0.0
var _problems: PackedStringArray = PackedStringArray()


func _ready() -> void:
	if not _read_arguments(OS.get_cmdline_user_args()):
		push_error("smoke_driver：要給 截圖資料夾 模式(follow/offwire) 第幾關 走了幾秒時截圖")
		get_tree().quit(2)
		return
	_game = (load("res://features/run/main.tscn") as PackedScene).instantiate() as Game
	# 一定要在遊戲開始之前關掉，試玩的時間才不會蓋掉玩家的最佳紀錄
	_game.saves_records = false
	add_child(_game)
	_game.start_level(_level)
	_best_before = _game.best_seconds(_level)
	await _walk()
	var reached := _game.state()
	var seconds := _game.run_seconds()
	_send_touch(false)
	# 等幾格再截，碰到的火花才飛得開
	await _wait_frames(SETTLE_FRAMES)
	await _save_shot(STATE_NAMES[reached].to_lower())
	if _mode == "follow":
		await _check_cleared(reached, seconds)
	else:
		await _check_failed(reached)
	for problem: String in _problems:
		printerr("SMOKE 不對：%s" % problem)
	print(
		(
			"SMOKE mode=%s level=%d result=%s seconds=%.3f best=%.3f then_level=%d then_state=%s problems=%d"
			% [
				_mode,
				_level,
				STATE_NAMES[reached],
				seconds,
				_game.best_seconds(_level),
				_game.level_number(),
				STATE_NAMES[_game.state()],
				_problems.size()
			]
		)
	)
	get_tree().quit(0 if _problems.is_empty() else 1)


func _read_arguments(arguments: PackedStringArray) -> bool:
	if arguments.size() != 4:
		return false
	_shots_folder = arguments[0]
	_mode = arguments[1]
	if not MODES.has(_mode) or not arguments[2].is_valid_int() or not arguments[3].is_valid_float():
		return false
	_level = arguments[2].to_int()
	_shot_at_seconds = arguments[3].to_float()
	return _level >= 1 and _level <= LevelCatalog.count() and _shot_at_seconds >= 0.0


func _expect(is_true: bool, what: String) -> void:
	if not is_true:
		_problems.append(what)


## 按住環一路拖，直到這一關有結果（過關或失敗）或超過時間。
func _walk() -> void:
	await _wait_frames(SETTLE_FRAMES)
	_finger = _game.ring_screen_point()
	_send_touch(true)
	var walked_seconds := 0.0
	var is_shot_saved := false
	while _game.state() == Game.State.PLAYING and walked_seconds < TIME_LIMIT_SECONDS:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		walked_seconds += delta
		if _mode == "offwire" and walked_seconds >= PULL_AWAY_AFTER_SECONDS:
			_send_drag(SimPlayer.pull_away_move(_game, delta))
		else:
			_send_drag(SimPlayer.follow_move(_game, delta))
		if not is_shot_saved and walked_seconds >= _shot_at_seconds:
			is_shot_saved = true
			await _save_shot("play")


func _check_cleared(reached: Game.State, seconds: float) -> void:
	var is_last_level := _level == LevelCatalog.count()
	var wanted := Game.State.ALL_CLEARED if is_last_level else Game.State.CLEARED
	_expect(reached == wanted, "走到終點應該是 %s，結果是 %s" % [STATE_NAMES[wanted], STATE_NAMES[reached]])
	_expect(seconds > 0.0, "過關的時間應該大於 0")
	var best := _game.best_seconds(_level)
	_expect(best > 0.0 and best <= seconds, "這一關的最佳時間應該記下來，而且不比這次慢")
	await _tap()
	_expect(_game.state() == reached, "結果畫面剛出來就點，不應該有反應")
	await get_tree().create_timer(PATIENT_WAIT_SECONDS).timeout
	await _tap()
	var next_level := 1 if is_last_level else _level + 1
	_expect(_game.level_number() == next_level, "點一下應該進第 %d 關" % next_level)
	_expect(_game.state() == Game.State.PLAYING, "進下一關之後應該可以玩")
	_expect(is_zero_approx(_game.run_seconds()), "新的一關計時要從 0 開始")
	await _save_shot("next")


func _check_failed(reached: Game.State) -> void:
	_expect(reached == Game.State.FAILED, "拉離鐵絲應該失敗，結果是 %s" % STATE_NAMES[reached])
	await _tap()
	_expect(_game.state() == Game.State.FAILED, "失敗畫面剛出來就點，不應該有反應")
	await get_tree().create_timer(PATIENT_WAIT_SECONDS).timeout
	# 失敗的卡片比碰到的那一刻晚一點才出來，等夠久之後再截一張才看得到
	await _save_shot("failed_card")
	await _tap()
	_expect(_game.state() == Game.State.PLAYING, "等夠久點一下應該重來")
	_expect(_game.level_number() == _level, "重來的應該是同一關")
	_expect(is_zero_approx(_game.ring_meters()), "重來之後環要回到起點")
	_expect(is_zero_approx(_game.run_seconds()), "重來之後計時要從 0 開始")
	_expect(_game.best_seconds(_level) == _best_before, "失敗不應該動到最佳時間")
	await _save_shot("restarted")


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
	Input.parse_input_event(touch)


func _send_drag(move: Vector2) -> void:
	_finger += move
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = _finger
	Input.parse_input_event(drag)


func _save_shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var shot_path := "%s/%s_level%d_%s.png" % [_shots_folder, _mode, _level, label]
	var result := image.save_png(shot_path)
	if result != OK:
		_problems.append("截圖存不了 %s" % shot_path)
