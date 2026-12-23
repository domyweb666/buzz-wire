extends SceneTree
## 一局規則的自動測試：走得過去、碰到就結束、往回走不扣、秒數和比紀錄、環越來越小、滋滋聲的遠近。
## 跑法：godot --headless --path . --script res://features/run/run_rules_test.gd

const RUN_SEED := 3
const STEP_METERS := 0.03

var _failures := 0


func _init() -> void:
	_test_walking_counts_meters()
	_test_touching_ends()
	_test_going_back_keeps_meters()
	_test_seconds()
	_test_beats()
	_test_ring_shrinks()
	_test_closeness()
	print("run_rules_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


## 沿著鐵絲正中間走到第 until 公尺。
func _walk(rules: RunRules, until: float) -> void:
	while rules.ring.meters < until and not rules.is_over:
		var before := rules.ring.meters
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
	var furthest := rules.furthest_meters
	while rules.ring.meters > 8.0 and not rules.is_over:
		rules.drag_to(rules.track.path.point_at(rules.ring.meters - STEP_METERS))
	_check(not rules.is_over, "沿著鐵絲往回走不算碰到")
	_check(rules.furthest_meters == furthest, "往回走，成績不會變少")


func _test_seconds() -> void:
	var rules := RunRules.new(RUN_SEED)
	rules.pass_time(5.0)
	_check(rules.run_seconds == 0.0, "還沒拖之前不算時間")
	_walk(rules, 1.0)
	rules.pass_time(100000.0)
	_check(not rules.is_over, "過再久都不會結束")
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
		_check(inner < before, "第 %.0f 公尺的環要比前面小" % meters)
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
