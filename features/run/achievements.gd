class_name Achievements
extends RefCounted
## 18 個成就：什麼時候拿到、下一個是哪個、舊紀錄怎麼補。純計算，不讀檔也不寫檔。
##
## game.gd 這樣接：
##   開遊戲時（_ready，_best 讀好之後）：
##     _progress = ProgressStore.load_progress()
##     Achievements.backfill(_progress, _best.meters)
##   一局結束時（_finish），要在 _best 換成新紀錄「之前」叫，一局只叫一次：
##     var result := Achievements.finish_run(_rules, _progress, _best.meters)
##     if saves_records:
##         result.is_saved = ProgressStore.save_progress(_progress)
##     接著照舊處理 _best 和 BestStore，那邊存失敗也要把 result.is_saved 改成 false
##     _hud.show_over(result)
##   成就頁：_hud.show_badges(_progress.got)
## finish_run 會直接改 _progress。best_meters 傳成新紀錄的話，這一局的距離成就會被當成舊的，不會通知。

const ALL_KINDS := &"all"
const AGAIN := &"again"
const TOTAL_KM := &"km"
## 走到幾公尺，由近到遠
const DISTANCES: Dictionary[StringName, int] = {
	&"10": 10, &"25": 25, &"50": 50, &"100": 100, &"200": 200, &"400": 400
}
## 走完一次就拿到的造型，成就 id 跟造型同名
const KIND_IDS: Array[StringName] = [
	PieceCatalog.CAT,
	PieceCatalog.CROWN,
	PieceCatalog.HEART,
	PieceCatalog.SPIRAL,
	PieceCatalog.BIG_SPIRAL,
]
const CLOSE_NEAR_MISSES := 10
const CLEAN_METERS := 20.0
const EARLY_METERS := 1.0
## 原紀錄至少要這麼多分，差這麼多分以內沒破才算「就差一點」
const NEAR_OLD_SCORE := 200
const NEAR_POINTS := 20
const AGAIN_RUNS := 50
const KM_METERS := 1000
const MOST_GOALS := 2
## id、名字、說明。順序就是成就頁的順序。
const ROWS: Array[Array] = [
	[&"10", "暖身完成", "走到 10 公尺"],
	[&"25", "手很穩", "走到 25 公尺"],
	[&"50", "半百", "走到 50 公尺"],
	[&"100", "百米選手", "走到 100 公尺"],
	[&"200", "外科醫生", "走到 200 公尺"],
	[&"400", "機器手臂", "走到 400 公尺"],
	[&"cat", "摸到貓了", "走完一隻貓"],
	[&"crown", "戴上皇冠", "走完一頂皇冠"],
	[&"heart", "心動了", "走完一顆愛心"],
	[&"spiral", "繞得出來", "走完一個螺旋"],
	[&"big_spiral", "頭沒暈", "走完大螺旋"],
	[&"all", "全部走過", "九種造型都走完"],
	[&"close", "差點碰到", "一局驚險 10 次"],
	[&"clean", "滴水不漏", "20 公尺都沒貼邊"],
	[&"early", "還沒出發", "1 公尺內就碰到"],
	[&"near", "就差一點", "差 20 分沒破紀錄"],
	[&"again", "再一局就好", "玩了 50 局"],
	[&"km", "走了一公里", "加起來 1000 公尺"],
]


class Entry:
	extends RefCounted
	var id: StringName = &""
	var title: String = ""
	var desc: String = ""


static func all() -> Array[Entry]:
	var entries: Array[Entry] = []
	for row: Array in ROWS:
		var entry := Entry.new()
		entry.id = row[0]
		entry.title = row[1]
		entry.desc = row[2]
		entries.append(entry)
	return entries


## 沒有這個 id 就回傳 null。
static func find(id: StringName) -> Entry:
	for entry: Entry in all():
		if entry.id == id:
			return entry
	push_error("Achievements：沒有 %s 這個成就" % id)
	return null


## 已經有舊紀錄的人，距離成就直接補給他。best_meters 是這一局之前走到最遠幾公尺。
static func backfill(progress: ProgressStore.Progress, best_meters: int) -> void:
	for id: StringName in DISTANCES:
		if best_meters >= DISTANCES[id] and not progress.got.has(id):
			progress.got.append(id)


## 一局結束時叫一次：把這一局加進 progress，回傳填好的結果（is_saved 由 game.gd 存完再填）。
## best_meters 是這一局之前走到最遠幾公尺。
static func finish_run(
	rules: RunRules, progress: ProgressStore.Progress, best_meters: int
) -> RunResult:
	backfill(progress, best_meters)
	var result := RunResult.new()
	result.meters = rules.whole_meters()
	result.tenths = rules.whole_tenths()
	result.score = rules.score()
	result.old_best_score = progress.best_score
	result.is_record = result.score > result.old_best_score
	result.pictures = rules.pictures.duplicate()
	result.near_misses = rules.near_misses
	result.hit_kind = rules.hit_kind
	ProgressStore.add_run(progress, result.meters, result.score)
	for kind: StringName in rules.passed_kinds:
		if not progress.kinds.has(kind):
			progress.kinds.append(kind)
	result.got = _newly_got(rules, result, progress)
	progress.got.append_array(result.got)
	result.got_total = progress.got.size()
	result.goals = next_goals(progress, maxi(best_meters, result.meters))
	return result


## 還沒拿到、又有進度可以畫的成就，完成比例高的在前，最多兩個。furthest_meters 是到現在走到最遠幾公尺。
static func next_goals(
	progress: ProgressStore.Progress, furthest_meters: int
) -> Array[RunResult.Goal]:
	var waiting: Array[RunResult.Goal] = []
	# 距離只取最近的那一個，免得兩張卡都是距離
	for id: StringName in DISTANCES:
		if not progress.got.has(id):
			waiting.append(_goal(id, furthest_meters, DISTANCES[id]))
			break
	var counted: Array[RunResult.Goal] = [
		_goal(ALL_KINDS, progress.kinds.size(), PieceCatalog.KINDS.size()),
		_goal(AGAIN, progress.runs, AGAIN_RUNS),
		_goal(TOTAL_KM, progress.total_meters, KM_METERS),
	]
	for goal: RunResult.Goal in counted:
		if not progress.got.has(goal.id):
			waiting.append(goal)
	var picked: Array[RunResult.Goal] = []
	while picked.size() < MOST_GOALS and not waiting.is_empty():
		var closest := _closest_goal(waiting)
		picked.append(closest)
		waiting.erase(closest)
	return picked


## 一樣接近就取排在前面的，每次挑出來的才會一樣。
static func _closest_goal(goals: Array[RunResult.Goal]) -> RunResult.Goal:
	var closest := goals[0]
	for goal: RunResult.Goal in goals:
		# 交叉相乘比大小，不用除，才不會有小數誤差
		if goal.now * closest.goal > closest.now * goal.goal:
			closest = goal
	return closest


static func _goal(id: StringName, now: int, wanted: int) -> RunResult.Goal:
	var goal := RunResult.Goal.new()
	goal.id = id
	goal.now = mini(now, wanted)
	goal.goal = wanted
	return goal


## progress 要已經加進這一局。
static func _newly_got(
	rules: RunRules, result: RunResult, progress: ProgressStore.Progress
) -> Array[StringName]:
	var is_met: Dictionary[StringName, bool] = {
		ALL_KINDS: progress.kinds.size() >= PieceCatalog.KINDS.size(),
		&"close": rules.near_misses >= CLOSE_NEAR_MISSES,
		&"clean": minf(rules.furthest_meters, rules.first_brush_meters) >= CLEAN_METERS,
		&"early": rules.furthest_meters < EARLY_METERS,
		&"near": _is_near_record(result),
		AGAIN: progress.runs >= AGAIN_RUNS,
		TOTAL_KM: progress.total_meters >= KM_METERS,
	}
	for id: StringName in DISTANCES:
		is_met[id] = result.meters >= DISTANCES[id]
	for id: StringName in KIND_IDS:
		is_met[id] = rules.passed_kinds.has(id)
	var fresh: Array[StringName] = []
	for entry: Entry in all():
		if is_met[entry.id] and not progress.got.has(entry.id):
			fresh.append(entry.id)
	return fresh


static func _is_near_record(result: RunResult) -> bool:
	if result.is_record or result.old_best_score < NEAR_OLD_SCORE:
		return false
	return result.old_best_score - result.score <= NEAR_POINTS
