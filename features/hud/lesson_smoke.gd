extends SceneTree
## 真的打開遊戲，檢查開場示範什麼時候出現、什麼時候收，順便把示範的幾個時刻存成截圖。
## 不會讀也不會寫玩家的紀錄和進度。
##
## 用法：godot --path . --resolution 720x1558 --script res://features/hud/lesson_smoke.gd -- <截圖資料夾>

const RUN_SEED := 17
const SETTLE_FRAMES := 3
const LONGEST_FRAME_SECONDS := 1.0 / 30.0
const REST := Vector3(0.0, -6.93, -6.93)
## 一輪裡要拍的時刻：還沒按、往前斜、往右斜、再往前斜、放開
const SHOT_SHARES: Array[float] = [0.05, 0.28, 0.48, 0.68, 0.88]

var _game: Game
var _lesson: TiltLesson
var _problems := 0


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		push_error("lesson_smoke：要給 截圖資料夾")
		quit(2)
		return
	_check_moves()
	_game = (load("res://features/run/main.tscn") as PackedScene).instantiate() as Game
	_game.saves_records = false
	root.add_child(_game)
	await process_frame
	_lesson = _game.find_children("*", "TiltLesson", true, false)[0] as TiltLesson
	_game.start_run(RUN_SEED)
	_expect(not _lesson.visible, "用滑鼠拖的時候不播斜手機的示範")
	Input.set_gravity(REST)
	_game.steer_by_tilt(true)
	_game.start_run(RUN_SEED)
	_expect(_lesson.visible, "第一次用斜的要播示範")
	await _save_shots(arguments[0])
	await _check_press_and_release()
	await _check_learned()
	print("LESSON_SMOKE bad=%d" % _problems)
	quit(0 if _problems == 0 else 1)


func _expect(is_true: bool, what: String) -> void:
	if is_true:
		return
	_problems += 1
	printerr("LESSON_SMOKE 不對：%s" % what)


## 示範要跟真的玩法一樣：沒按住環就不動，環往哪走手機就往哪斜。
func _check_moves() -> void:
	var walk := LessonMoves.new_wire(LessonMoves.WALK_FROM, LessonMoves.WALK_TO)
	var before := LessonMoves.walked(0.0)
	for step: int in range(1, 101):
		var share := float(step) / 100.0
		var now := LessonMoves.walked(share)
		_expect(now >= before, "環不能往回走（%.2f）" % share)
		if now > before:
			_expect(LessonMoves.is_held(share), "環在走的時候要按著（%.2f）" % share)
			_expect(LessonMoves.lean(share) > 0.0, "環在走的時候手機要斜著（%.2f）" % share)
		before = now
	_expect(LessonMoves.ring_spot(walk, 0.0).is_equal_approx(LessonMoves.WALK_FROM), "從起點開始")
	_expect(LessonMoves.ring_spot(walk, 0.9).is_equal_approx(LessonMoves.WALK_TO), "走到終點")


func _save_shots(folder: String) -> void:
	for share: float in SHOT_SHARES:
		_lesson.show_moment(share)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_expect(
			image.save_png("%s/lesson_%02d.png" % [folder, roundi(share * 100.0)]) == OK, "截圖要存得了"
		)


func _check_press_and_release() -> void:
	await _touch(true)
	_expect(not _lesson.visible, "一按住就收掉示範")
	await _touch(false)
	_expect(_lesson.visible, "還沒走就放開，要再播一次")


## 走不到 LEARNED_METERS 就結束，下一局還要播；走過了就不再播。
func _check_learned() -> void:
	await _play_until(float(Game.LEARNED_METERS) - 1.0)
	_expect(not _lesson.visible, "結束畫面上不能有示範")
	_game.start_run(RUN_SEED)
	_expect(_lesson.visible, "沒走滿 %d 公尺，下一局還要播" % Game.LEARNED_METERS)
	await _play_until(float(Game.LEARNED_METERS) + 1.0)
	_game.start_run(RUN_SEED)
	_expect(not _lesson.visible, "走過 %d 公尺就不再播" % Game.LEARNED_METERS)


## 直接叫規則走到第幾公尺，再甩出鐵絲讓這一局結束。
func _play_until(meters: float) -> void:
	await _touch(true)
	var rules := _game.rules()
	var player := SimPlayer.new(&"perfect", RUN_SEED)
	while rules.furthest_meters < meters and not rules.is_over:
		rules.drag_to(player.next_target(rules, LONGEST_FRAME_SECONDS))
	_expect(not rules.is_over, "走到 %.0f 公尺之前不應該碰到" % meters)
	await process_frame
	_expect(not _lesson.visible, "走的時候不能有示範")
	rules.drag_to(rules.ring.center + rules.ring.axis)
	await _touch(false)
	_expect(_game.is_over(), "甩出鐵絲要結束")


func _touch(is_pressed: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = root.get_visible_rect().get_center()
	touch.pressed = is_pressed
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	for count: int in range(SETTLE_FRAMES):
		await process_frame
