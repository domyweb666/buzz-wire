extends SceneTree
## 一局規則的自動測試：走得過去、碰到就結束、往回走不扣、秒數和比紀錄、環越來越小、滋滋聲的遠近、
## 分數、走完的造型、驚險閃過、鐵絲留得夠不夠、機關掃到停著的環。
## 跑法：godot --headless --path . --script res://features/run/run_rules_test.gd

const RUN_SEED := 3
const STEP_METERS := 0.03
## 手可以抖的空間用掉這幾成：貼邊了但沒碰到（貼近程度大約 0.7）、只有一點點聲音（大約 0.4）
const BRUSH_USED := 0.82
const HUM_USED := 0.64
## 最高的手機畫面（像素）
const TALLEST_SCREEN := Vector2(720.0, 1560.0)
## 一層迷宮就有 30 到 90 公尺，走這麼遠才遇得到圖案、前面的鐵絲才會收掉
const FAR_METERS := 600.0

var _failures := 0


func _init() -> void:
	_test_walking_counts_meters()
	_test_touching_ends()
	_test_going_back_keeps_meters()
	_test_seconds()
	_test_beats()
	_test_ring_shrinks()
	_test_closeness()
	_test_score()
	_test_passed_pieces()
	_test_near_miss()
	_test_near_miss_spacing()
	_test_hit_is_no_near_miss()
	_test_wire_fills_view()
	_test_hazard_hits_still_ring()
	print("run_rules_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


## 收掉機關，只測鐵絲和成績時才不會撞到停在路上的。機關過不過得去由 hazard_test.gd 測。
func _clear_hazards(rules: RunRules) -> void:
	for piece: Track.Piece in rules.track.pieces:
		piece.hazards = []


## 沿著鐵絲正中間走到第 until 公尺，路上沒有機關。
func _walk(rules: RunRules, until: float) -> void:
	while rules.ring.meters < until and not rules.is_over:
		var before := rules.ring.meters
		_clear_hazards(rules)
		rules.drag_to(rules.track.path.point_at(before + STEP_METERS))
		if rules.ring.meters <= before:
			_check(false, "走到第 %.2f 公尺卡住了" % before)
			return


func _test_walking_counts_meters() -> void:
	var rules := RunRules.new(RUN_SEED)
	_check(rules.whole_meters() == 0, "一開始是 0 公尺")
	_walk(rules, 60.0)
	_check(not rules.is_over, "沿著正中間走不應該碰到")
	_check(rules.whole_meters() == 60, "走到第 60 公尺成績就是 60，現在 %d" % rules.whole_meters())


func _test_touching_ends() -> void:
	var rules := RunRules.new(RUN_SEED)
	_walk(rules, 1.0)
	rules.drag_to(rules.ring.center + rules.ring.axis * 0.4)
	_check(rules.is_over, "拉離鐵絲就結束")
	var stopped_at := rules.ring.center
	var meters := rules.furthest_meters
	rules.drag_to(stopped_at + Vector3.RIGHT)
	_check(rules.ring.center == stopped_at, "結束之後拖不動")
	_check(rules.furthest_meters == meters, "結束之後公尺數不會變")


func _test_going_back_keeps_meters() -> void:
	var rules := RunRules.new(RUN_SEED)
	_walk(rules, 10.0)
	_check(not rules.is_over and rules.whole_meters() == 10, "要先走得到第 10 公尺，才測得到往回走")
	var furthest := rules.furthest_meters
	while rules.ring.meters > 8.0 and not rules.is_over:
		rules.drag_to(rules.track.path.point_at(rules.ring.meters - STEP_METERS))
	_check(not rules.is_over, "沿著鐵絲往回走不算碰到")
	_check(rules.ring.meters <= 8.0, "真的有退回去")
	_check(rules.furthest_meters == furthest, "往回走，成績不會變少")


func _test_seconds() -> void:
	var rules := RunRules.new(RUN_SEED)
	rules.pass_time(5.0)
	_check(rules.run_seconds == 0.0, "還沒拖之前不算時間")
	_walk(rules, 1.0)
	rules.pass_time(100000.0)
	_check(not rules.is_over, "停在機關掃不到的地方，過再久都不會結束")
	_check(rules.whole_tenths() == 1000000, "拖了之後開始算時間")
	rules.drag_to(rules.ring.center + rules.ring.axis * 0.4)
	rules.pass_time(5.0)
	_check(rules.whole_tenths() == 1000000, "結束之後時間停住")


func _test_beats() -> void:
	var rules := RunRules.new(RUN_SEED)
	rules.furthest_meters = 12.9
	rules.run_seconds = 20.05
	_check(rules.beats(11, 10), "比較遠就贏，不管秒數")
	_check(not rules.beats(13, 900), "比較近就輸，不管秒數")
	_check(rules.beats(12, 201), "一樣遠，比較快就贏")
	_check(not rules.beats(12, 200), "寫出來的秒數一樣不算贏")
	_check(not rules.beats(12, 199), "一樣遠，比較慢就輸")
	_check(rules.beats(12, 0), "之前沒有記秒數，一樣遠就換成這次的")
	rules.furthest_meters = RunRules.record_line_meters(12) - 0.01
	_check(rules.whole_meters() == 12, "還沒到破紀錄線，不算比較遠")
	rules.furthest_meters = RunRules.record_line_meters(12)
	_check(rules.whole_meters() == 13, "一到破紀錄線就算比較遠")


func _test_ring_shrinks() -> void:
	_check(
		is_equal_approx(DifficultyCurve.ring_inner_radius(0.0), RingController.INNER_RADIUS),
		"開局畫的環跟判定的環要一樣大"
	)
	var before := INF
	for meters: float in DifficultyCurve.POINT_METERS:
		var inner := DifficultyCurve.ring_inner_radius(meters)
		_check(inner < before or inner == DifficultyCurve.SMALLEST_RING, "第 %.0f 公尺的環要更小" % meters)
		_check(inner > WirePath.RADIUS, "第 %.0f 公尺的環還套得下鐵絲" % meters)
		before = inner


func _test_closeness() -> void:
	var rules := RunRules.new(RUN_SEED)
	for meters: float in [0.0, 1000.0]:
		rules.furthest_meters = meters
		var slack := rules.inner_radius() - WirePath.RADIUS
		rules.ring.offset = 0.0
		_check(rules.closeness() == 0.0, "在正中間沒有滋滋聲")
		rules.ring.offset = -slack * 0.7
		_check(rules.closeness() > 0.0 and rules.closeness() < 1.0, "偏過去開始有滋滋聲")
		rules.ring.offset = slack
		_check(is_equal_approx(rules.closeness(), 1.0), "快碰到的時候最大聲")


## 在原地往旁邊偏，用掉手可以抖的空間 used 成。
func _lean(rules: RunRules, used: float) -> void:
	var middle := rules.track.path.point_at(rules.ring.meters)
	var axis := RingWalk.axis_at(rules.track.path, rules.ring.meters)
	rules.drag_to(middle + axis * used * (rules.inner_radius() - WirePath.RADIUS))


func _swing(rules: RunRules) -> void:
	_lean(rules, BRUSH_USED)
	_lean(rules, 0.0)


func _test_score() -> void:
	var rules := RunRules.new(RUN_SEED)
	_check(rules.score() == 0, "一開始 0 分")
	rules.furthest_meters = 9.99
	_check(rules.score() == 90, "沒走滿的公尺不算分")
	rules.furthest_meters = 10.0
	_check(rules.score() == 100, "走滿 1 公尺 10 分")
	rules.pictures = [PieceCatalog.CAT, PieceCatalog.CAT]
	_check(rules.score() == 200, "一個圖案 50 分，同一種走兩次算兩次")
	rules.near_misses = 3
	_check(rules.score() == 230, "驚險一次 10 分")
	rules.run_seconds = 999.0
	_check(rules.score() == 230, "秒數不影響分數")


func _test_passed_pieces() -> void:
	var rules := RunRules.new(RUN_SEED)
	var twin := Track.new(RUN_SEED)
	twin.extend_to(100.0)
	_walk(rules, FAR_METERS)
	var wanted: Array[StringName] = []
	var wanted_pictures: Array[StringName] = []
	var next_end := 0.0
	for piece: Track.Piece in twin.pieces:
		if piece.end_meters > rules.furthest_meters:
			next_end = piece.end_meters
			break
		if piece.kind != &"start":
			wanted.append(piece.kind)
		if PieceCatalog.UPRIGHT_KINDS.has(piece.kind):
			wanted_pictures.append(piece.kind)
	_check(rules.track.pieces[0].start_meters > 0.0, "走這麼遠，前面的鐵絲應該收掉了")
	_check(rules.passed_kinds == wanted, "走完的造型要照順序，收掉的也算，還沒走完的不算")
	_check(not wanted_pictures.is_empty(), "走過的路上要有圖案才測得到，沒有就換種子")
	_check(rules.pictures == wanted_pictures, "圖案只算貓、皇冠、愛心")
	_walk(rules, next_end - STEP_METERS * 2.0)
	_check(rules.passed_kinds.size() == wanted.size(), "差一點走完不算")
	_walk(rules, next_end + STEP_METERS)
	_check(rules.passed_kinds.size() == wanted.size() + 1, "走過尾端就算走完")


func _test_near_miss() -> void:
	var rules := RunRules.new(RUN_SEED)
	_walk(rules, 0.4)
	_lean(rules, HUM_USED)
	_lean(rules, 0.0)
	_check(rules.near_misses == 0, "沒有貼到 0.6，不算驚險")
	_check(is_inf(rules.first_brush_meters), "沒有貼到 0.6，不算貼過邊")
	_lean(rules, BRUSH_USED)
	_check(rules.closeness() >= RunRules.NEAR_MISS_FROM, "這樣偏要算貼邊")
	_check(rules.near_misses == 0, "還沒閃開不算")
	_check(rules.first_brush_meters == rules.furthest_meters, "記下第一次貼邊在哪裡")
	_lean(rules, HUM_USED)
	_check(rules.near_misses == 0, "還沒回到 0.1 以下不算")
	_lean(rules, 0.0)
	_check(rules.near_misses == 1, "閃開了算一次")
	_check(rules.score() == RunRules.NEAR_MISS_POINTS, "驚險有加分")


func _test_near_miss_spacing() -> void:
	var rules := RunRules.new(RUN_SEED)
	_walk(rules, 0.2)
	for count: int in range(20):
		_swing(rules)
	_check(rules.near_misses == 1, "同一個地方來回晃只算一次，現在 %d" % rules.near_misses)
	_check(rules.first_brush_meters < 0.3, "第一次貼邊的地方不會被後面的蓋掉")
	var counted_at := rules.furthest_meters
	_walk(rules, counted_at + 0.9)
	_swing(rules)
	_check(rules.near_misses == 1, "多走不到 1 公尺不算")
	_walk(rules, counted_at + 1.0 + STEP_METERS)
	_swing(rules)
	_check(not rules.is_over, "這幾次晃都不應該碰到")
	_check(rules.near_misses == 2, "多走 1 公尺以上再算一次")
	while rules.ring.meters > 0.3 and not rules.is_over:
		rules.drag_to(rules.track.path.point_at(rules.ring.meters - STEP_METERS))
	_swing(rules)
	_check(rules.near_misses == 2, "退回去晃，最遠沒有變，不算")


func _test_hit_is_no_near_miss() -> void:
	var rules := RunRules.new(RUN_SEED)
	_walk(rules, 0.4)
	_check(rules.hit_kind == &"", "還沒碰到")
	_lean(rules, BRUSH_USED)
	_lean(rules, 1.5)
	_check(rules.is_over, "偏過頭就碰到")
	_lean(rules, 0.0)
	_check(rules.near_misses == 0, "碰到的那次不算驚險")
	_check(rules.hit_kind == &"start", "起點那段碰到是 start")
	rules = RunRules.new(RUN_SEED)
	_walk(rules, 100.0)
	_lean(rules, 1.5)
	var wanted: StringName = &""
	for piece: Track.Piece in rules.track.pieces:
		if piece.start_meters <= rules.ring.meters and rules.ring.meters < piece.end_meters:
			wanted = piece.kind
	_check(rules.is_over and rules.hit_kind == wanted, "碰到的造型是環所在的那一塊")


## 最高的畫面從頭走到 FAR_METERS，鏡頭照遊戲的走法追，上緣的鐵絲都接好了，下緣的還沒收掉。
func _test_wire_fills_view() -> void:
	var rules := RunRules.new(RUN_SEED)
	var view_height := StageLook.view_size(TALLEST_SCREEN).y
	var view_bottom := rules.band_bottom_y() - Game.VIEW_BELOW_BAND
	_check(is_equal_approx(view_bottom, StageLook.VIEW_BOTTOM_Y), "開局的畫面下緣要剛好貼著木桌面")
	# 走最快的時候鏡頭落後最多，下緣看得到最低的地方
	var catch_up := 1.0 - exp(-Game.CAMERA_CATCH_UP * STEP_METERS / TiltSteer.TOP_SPEED)
	while rules.ring.meters < FAR_METERS and not rules.is_over:
		_walk(rules, rules.ring.meters + STEP_METERS)
		view_bottom = lerpf(view_bottom, rules.band_bottom_y() - Game.VIEW_BELOW_BAND, catch_up)
		_check(rules.track.top_y() >= view_bottom + view_height, "畫面上緣的鐵絲還沒接")
		var first := rules.track.pieces[0]
		_check(first.start_meters == 0.0 or first.bottom_y <= view_bottom, "畫面下緣的鐵絲收掉了")


## 環停著不動，滾輪從最右邊盪過來：碰到前不結束，碰到就結束。卡一下跳過半輪也不能穿過去。
func _test_hazard_hits_still_ring() -> void:
	var wheel := Hazard.new()
	wheel.reach = HazardPlan.WHEEL_ARM
	wheel.spread = HazardPlan.WHEEL_SWING
	wheel.spot = Vector2(Track.START.x, Track.START.y + wheel.reach)
	wheel.period = 4.0
	wheel.phase = 0.25
	var half_turn := wheel.period * 0.5
	for frame_seconds: float in [1.0 / 60.0, half_turn]:
		var rules := RunRules.new(RUN_SEED)
		_clear_hazards(rules)
		rules.track.pieces[0].hazards = [wheel]
		var rim := HazardTouch.rim(Track.START, rules.ring.axis, rules.inner_radius())
		_check(HazardTouch.gap(wheel, rim, half_turn) > 0.5, "過了半輪滾輪已經離開環")
		while not rules.is_over and rules.hazard_seconds < half_turn:
			var gap_now := HazardTouch.gap(wheel, rim, rules.hazard_seconds)
			_check(gap_now >= 0.0, "滾輪已經碰到環，這一局卻還沒結束")
			rules.pass_time(frame_seconds)
		_check(rules.is_over and rules.hit_kind == Hazard.WHEEL, "停著被掃到會結束，原因是滾輪")
		var stopped_at := rules.hazard_seconds
		_check(HazardTouch.gap(wheel, rim, stopped_at) < 0.0, "滾輪還沒碰到環就結束了")
		rules.pass_time(1.0)
		_check(rules.hazard_seconds == stopped_at, "結束之後機關停住")
