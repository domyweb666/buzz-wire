extends SceneTree
## 一局規則的自動測試：撿、漏、連段、倍數、充電、沒電、碰到、放手的寬限。
## 跑法：godot --headless --path . --script res://features/run/run_rules_test.gd

const RUN_SEED := 3
const STEP_METERS := 0.03

var _failures := 0


func _init() -> void:
	_test_picking_builds_chain()
	_test_missing_breaks_chain()
	_test_touching_ends()
	_test_running_out_ends()
	_test_lifting_does_not_stop_the_clock_forever()
	_test_fling_same_as_slow()
	_test_miss_then_pick_in_one_drag()
	print("run_rules_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


## 往前走到第 until 公尺。wants_sparks 是 true 就往下一顆光點偏，不然走正中間。
func _walk(rules: RunRules, until: float, wants_sparks: bool, stride: float = STEP_METERS) -> int:
	var broken := 0
	while rules.ring.meters < until and rules.ending == RunRules.Ending.NONE:
		var meters := rules.ring.meters + stride
		var shift := 0.0
		if wants_sparks and not rules.sparks.is_empty():
			var spark := rules.sparks[0]
			if absf(spark.meters - meters) < 0.35:
				var slack := rules.inner_radius() - WirePath.RADIUS
				shift = spark.side * (SparkField.needed_shift(spark.meters) + slack) * 0.5
		var axis := RingWalk.axis_at(rules.track.path, meters)
		var before := rules.ring.meters
		broken += rules.drag_to(rules.track.path.point_at(meters) + axis * shift).broken_chain
		if rules.ring.meters <= before:
			_check(false, "走到第 %.2f 公尺卡住了" % before)
			break
	return broken


func _test_picking_builds_chain() -> void:
	var rules := RunRules.new(RUN_SEED)
	rules.power = 0.2
	_walk(rules, 30.0, true)
	_check(rules.ending == RunRules.Ending.NONE, "照著光點走不應該碰到")
	_check(rules.chain >= 12, "一路撿，連段要一直往上，現在 %d" % rules.chain)
	_check(rules.multiplier() == mini(1 + rules.chain / 4, 10), "每 4 顆倍數加 1")
	_check(rules.power > 0.2, "撿光點要補電")
	_check(rules.score() > floori(rules.furthest_meters) + rules.picked_count, "倍數要讓分數變多")


func _test_missing_breaks_chain() -> void:
	var rules := RunRules.new(RUN_SEED)
	_walk(rules, 15.0, true)
	var chain := rules.chain
	_check(chain > 0, "先撿到幾顆")
	var broken := _walk(rules, 22.0, false)
	_check(broken >= chain, "漏掉要回報斷掉之前連了幾顆")
	_check(rules.longest_chain >= chain, "最長連段要留著")


func _test_touching_ends() -> void:
	var rules := RunRules.new(RUN_SEED)
	_walk(rules, 1.0, false)
	rules.drag_to(rules.ring.center + rules.ring.axis * 0.4)
	_check(rules.ending == RunRules.Ending.TOUCHED, "拉離鐵絲就結束")
	var score := rules.score()
	rules.drag_to(rules.ring.center + Vector3.RIGHT)
	_check(rules.score() == score, "結束之後拖不動")


func _test_running_out_ends() -> void:
	var rules := RunRules.new(RUN_SEED)
	rules.tick(100.0, true)
	_check(rules.ending == RunRules.Ending.NONE, "還沒開始拖不會掉電")
	_walk(rules, 0.5, false)
	for count: int in range(1200):
		rules.tick(1.0 / 60.0, true)
	_check(rules.ending == RunRules.Ending.EMPTY, "停著不動 20 秒一定沒電")


func _test_lifting_does_not_stop_the_clock_forever() -> void:
	var rules := RunRules.new(RUN_SEED)
	_walk(rules, 0.5, false)
	rules.tick(0.5, false)
	_check(rules.power == RunRules.FULL_POWER, "放開半秒內不掉電")
	for count: int in range(100):
		rules.tick(0.5, false)
		rules.tick(0.01, true)
	_check(rules.ending == RunRules.Ending.EMPTY, "一直放開再按，電還是會掉完")


## 直線上一次拖很遠，跟慢慢拖撿到的要一樣多。
func _test_fling_same_as_slow() -> void:
	var slow := RunRules.new(RUN_SEED)
	_walk(slow, 12.0, true, 0.02)
	var fast := RunRules.new(RUN_SEED)
	_walk(fast, 12.0, true, 0.06)
	_check(absi(slow.picked_count - fast.picked_count) <= 1, "快慢撿到的顆數要差不多")


## 一次拖很遠，先漏掉一顆、後面又撿到一顆：連段要從後面那顆重新算起，不能整個歸零。
func _test_miss_then_pick_in_one_drag() -> void:
	var rules := RunRules.new(RUN_SEED)
	_walk(rules, 1.0, false)
	var start := rules.ring.center
	var missed := SparkField.Spark.new()
	missed.meters = 1.1
	missed.side = 1.0
	missed.position = start + Vector3.UP * 2.0
	var threaded := SparkField.Spark.new()
	threaded.meters = 1.7
	threaded.side = 0.0
	rules.sparks.assign([missed, threaded])
	rules.chain = 5
	var step := rules.drag_to(rules.track.path.point_at(1.75))
	_check(step.broken_chain == 5, "漏掉的那顆要斷掉原本的 5 連")
	_check(rules.chain == 1, "後面撿到的那顆要算第 1 顆，現在 %d" % rules.chain)
