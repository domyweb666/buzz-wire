extends SceneTree
## 成就的自動測試：每個成就的門檻剛好和差一點、補舊紀錄、下一個成就怎麼挑、結果填得對不對。
## 跑法：godot --headless --path . --script res://features/run/achievements_test.gd

const RUN_SEED := 3

var _failures := 0


func _init() -> void:
	_test_table()
	_test_distances()
	_test_kinds()
	_test_all_kinds()
	_test_one_run_feats()
	_test_near_record()
	_test_totals()
	_test_backfill()
	_test_result()
	_test_goals()
	_test_goals_run_out()
	print("achievements_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


## 一局走到第 meters 公尺，中間貼過邊，所以不會順便拿到「滴水不漏」。
func _run_to(meters: float) -> RunRules:
	var rules := RunRules.new(RUN_SEED)
	rules.furthest_meters = meters
	rules.first_brush_meters = 0.0
	return rules


## 新的進度，玩這一局會拿到哪些。
func _got_from(rules: RunRules) -> Array[StringName]:
	return Achievements.finish_run(rules, ProgressStore.Progress.new(), 0).got


func _all_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry: Achievements.Entry in Achievements.all():
		ids.append(entry.id)
	return ids


func _test_table() -> void:
	var seen: Dictionary[StringName, bool] = {}
	for entry: Achievements.Entry in Achievements.all():
		_check(not entry.title.is_empty() and not entry.desc.is_empty(), "%s 要有名字和說明" % entry.id)
		seen[entry.id] = true
	_check(seen.size() == 18, "要有 18 個不重複的成就，現在 %d" % seen.size())
	_check(Achievements.find(&"cat").title == "摸到貓了", "用 id 找得到")


func _test_distances() -> void:
	for id: StringName in Achievements.DISTANCES:
		var wanted := float(Achievements.DISTANCES[id])
		_check(_got_from(_run_to(wanted)).has(id), "剛好 %s 公尺要拿到" % id)
		_check(not _got_from(_run_to(wanted - 0.01)).has(id), "差一點到 %s 公尺不能拿到" % id)
	_check(_got_from(_run_to(50.0)) == [&"10", &"25", &"50"], "一局走很遠，中間的一起拿到")


func _test_kinds() -> void:
	for id: StringName in Achievements.KIND_IDS:
		var rules := _run_to(5.0)
		_check(_got_from(rules).is_empty(), "什麼都沒走完，不能拿到 %s" % id)
		rules.passed_kinds = [id]
		_check(_got_from(rules) == [id], "走完 %s 只拿到它自己" % id)


func _test_all_kinds() -> void:
	var progress := ProgressStore.Progress.new()
	progress.kinds = PieceCatalog.KINDS.slice(0, 7)
	var rules := _run_to(5.0)
	rules.passed_kinds = [PieceCatalog.KINDS[7], PieceCatalog.COMB]
	var result := Achievements.finish_run(rules, progress, 0)
	_check(not result.got.has(&"all"), "八種還不能拿到")
	_check(progress.kinds.size() == 8, "重複的造型不多算")
	rules.passed_kinds = [PieceCatalog.KINDS[8]]
	result = Achievements.finish_run(rules, progress, 0)
	_check(result.got.has(&"all"), "跨局湊滿九種就拿到")


func _test_one_run_feats() -> void:
	var rules := _run_to(5.0)
	rules.near_misses = 9
	_check(not _got_from(rules).has(&"close"), "驚險 9 次不夠")
	rules.near_misses = 10
	_check(_got_from(rules).has(&"close"), "驚險 10 次拿到")
	rules = _run_to(20.0)
	rules.first_brush_meters = INF
	_check(_got_from(rules).has(&"clean"), "20 公尺都沒貼邊")
	rules.first_brush_meters = 20.0
	_check(_got_from(rules).has(&"clean"), "過了 20 公尺才貼邊還是算")
	rules.first_brush_meters = 19.99
	_check(not _got_from(rules).has(&"clean"), "20 公尺前貼過邊不算")
	rules.furthest_meters = 19.99
	rules.first_brush_meters = INF
	_check(not _got_from(rules).has(&"clean"), "沒走到 20 公尺不算")
	_check(_got_from(_run_to(0.99)) == [&"early"], "1 公尺內碰到")
	_check(not _got_from(_run_to(1.0)).has(&"early"), "走滿 1 公尺就不算")


## 原紀錄 old_score 分，這一局走 meters 公尺，有沒有拿到「就差一點」。
func _is_near(old_score: int, meters: float) -> bool:
	var progress := ProgressStore.Progress.new()
	progress.best_score = old_score
	return Achievements.finish_run(_run_to(meters), progress, 0).got.has(&"near")


func _test_near_record() -> void:
	_check(_is_near(200, 18.0), "原紀錄 200，差 20 分")
	_check(not _is_near(200, 17.0), "差 30 分不算")
	_check(_is_near(200, 20.0), "一樣分數沒破，也是就差一點")
	_check(not _is_near(200, 21.0), "破了就不是差一點")
	_check(not _is_near(190, 18.0), "原紀錄不到 200 不算")


func _test_totals() -> void:
	var progress := ProgressStore.Progress.new()
	progress.runs = 48
	progress.total_meters = 989
	var result := Achievements.finish_run(_run_to(5.0), progress, 0)
	_check(result.got.is_empty(), "49 局、994 公尺都還差一點")
	result = Achievements.finish_run(_run_to(6.0), progress, 0)
	_check(result.got == [&"again", &"km"], "第 50 局、剛好 1000 公尺都拿到")
	result = Achievements.finish_run(_run_to(6.0), progress, 0)
	_check(result.got.is_empty(), "拿過的不會再拿一次")
	_check(result.got_total == 2, "總數不變")


func _test_backfill() -> void:
	var progress := ProgressStore.Progress.new()
	Achievements.backfill(progress, 24)
	_check(progress.got == [&"10"], "舊紀錄 24 公尺只補 10")
	Achievements.backfill(progress, 25)
	Achievements.backfill(progress, 25)
	_check(progress.got == [&"10", &"25"], "剛好 25 就補，補幾次都一樣")
	progress = ProgressStore.Progress.new()
	var result := Achievements.finish_run(_run_to(50.0), progress, 44)
	_check(result.got == [&"50"], "舊紀錄就有的不通知，這一局新到的才通知")
	_check(result.got_total == 3, "補發的也算在總數裡")


func _test_result() -> void:
	var progress := ProgressStore.Progress.new()
	var rules := _run_to(12.5)
	rules.run_seconds = 20.05
	rules.passed_kinds = [PieceCatalog.COMB, PieceCatalog.CAT]
	rules.pictures = [PieceCatalog.CAT]
	rules.near_misses = 2
	rules.hit_kind = PieceCatalog.SNAKE
	var result := Achievements.finish_run(rules, progress, 0)
	_check(result.meters == 12 and result.tenths == 200, "公尺和秒數")
	_check(result.score == 190 and result.old_best_score == 0, "分數和原本的紀錄")
	_check(result.is_record and result.is_saved, "第一局有分數就是紀錄")
	_check(result.pictures == [PieceCatalog.CAT] and result.near_misses == 2, "圖案和驚險")
	_check(result.hit_kind == PieceCatalog.SNAKE, "在哪裡碰到")
	_check(result.got == [&"10", &"cat"] and result.got_total == 2, "新拿到的照成就頁的順序")
	_check(progress.best_score == 190, "新紀錄要記到進度裡")
	_check(progress.runs == 1 and progress.total_meters == 12, "局數和總公尺要加上去")
	_check(progress.kinds == [PieceCatalog.COMB, PieceCatalog.CAT], "走過的造型要記下來")
	result = Achievements.finish_run(rules, progress, 12)
	_check(not result.is_record and result.old_best_score == 190, "一樣分數不算破")
	_check(not Achievements.finish_run(_run_to(3.0), progress, 12).is_record, "比較低不算破")
	_check(progress.best_score == 190, "沒破紀錄，最佳分數不變")
	var empty := Achievements.finish_run(_run_to(0.5), ProgressStore.Progress.new(), 0)
	_check(not empty.is_record, "0 分不算紀錄")


func _goal_ids(progress: ProgressStore.Progress, meters: int) -> Array[StringName]:
	var ids: Array[StringName] = []
	for goal: RunResult.Goal in Achievements.next_goals(progress, meters):
		ids.append(goal.id)
	return ids


func _test_goals() -> void:
	var progress := ProgressStore.Progress.new()
	_check(_goal_ids(progress, 0) == [&"10", &"all"], "都是 0 就照固定順序")
	Achievements.backfill(progress, 44)
	progress.runs = 45
	progress.total_meters = 500
	var goals := Achievements.next_goals(progress, 44)
	_check(goals.size() == 2, "最多兩個")
	_check(goals[0].id == &"again" and goals[0].now == 45 and goals[0].goal == 50, "九成的在前")
	_check(goals[1].id == &"50" and goals[1].now == 44 and goals[1].goal == 50, "八成八的在後")
	progress.runs = 1
	progress.kinds = PieceCatalog.KINDS.slice(0, 6)
	_check(_goal_ids(progress, 44) == [&"50", &"all"], "距離只會有最近的一個")
	var result := Achievements.finish_run(_run_to(50.0), ProgressStore.Progress.new(), 0)
	_check(result.goals[0].id == &"100" and result.goals[0].now == 50, "這局剛拿到的不再當目標")


func _test_goals_run_out() -> void:
	var progress := ProgressStore.Progress.new()
	progress.got = _all_ids()
	progress.got.erase(&"km")
	_check(_goal_ids(progress, 400) == [&"km"], "只剩一個就只給一個")
	progress.got = _all_ids()
	_check(_goal_ids(progress, 400).is_empty(), "全部拿完就沒有下一個")
	var result := Achievements.finish_run(_run_to(500.0), progress, 400)
	_check(result.got.is_empty() and result.got_total == 18, "全部拿完還能照常結束一局")
	progress.got.erase(&"near")
	_check(_goal_ids(progress, 400).is_empty(), "剩下的沒有進度可以畫，也不放")
