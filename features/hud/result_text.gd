class_name ResultText
extends RefCounted
## 結束畫面上的字怎麼寫。成績都由 RunRules 和 Achievements 算好，這裡只寫成字。

const NOT_SAVED := "沒有存成功，關掉就會不見"
const KIND_NAMES: Dictionary[StringName, String] = {
	PieceCatalog.COMB: "梳子",
	PieceCatalog.SNAKE: "蛇",
	PieceCatalog.TANGLE: "亂折",
	PieceCatalog.BOX: "回字",
	PieceCatalog.CAT: "貓",
	PieceCatalog.CROWN: "皇冠",
	PieceCatalog.HEART: "愛心",
	PieceCatalog.SPIRAL: "螺旋",
	PieceCatalog.BIG_SPIRAL: "大螺旋",
}
const HAZARD_NAMES: Dictionary[StringName, String] = {
	Hazard.WHEEL: "滾輪",
	Hazard.PUSHER: "推桿",
	Hazard.GATE: "撥片",
}


## 在哪個造型碰到的，或是被哪個機關撞到。
static func hit_line(kind: StringName) -> String:
	if HAZARD_NAMES.has(kind):
		return "被%s撞到了" % HAZARD_NAMES[kind]
	if not KIND_NAMES.has(kind):
		return "剛出發就碰到了"
	return "在%s碰到了" % KIND_NAMES[kind]


## 走完哪些圖案，照第一次走完的順序。同一種走完兩次寫成 ×2。
static func pictures_line(pictures: Array[StringName]) -> String:
	if pictures.is_empty():
		return "沒有"
	var words := PackedStringArray()
	var seen: Array[StringName] = []
	for kind: StringName in pictures:
		if seen.has(kind):
			continue
		seen.append(kind)
		var times := pictures.count(kind)
		var word: String = KIND_NAMES.get(kind, String(kind))
		words.append(word if times == 1 else "%s ×%d" % [word, times])
	return "、".join(words)


## 沒破紀錄的時候，跟紀錄比起來怎樣。
static func behind_line(result: RunResult) -> String:
	if result.old_best_score <= 0:
		return "最佳 %s" % HudStyle.NO_RECORD_TEXT
	var missing := result.old_best_score - result.score
	if missing <= 0:
		return "最佳 %d 分，跟紀錄一樣" % result.old_best_score
	return "最佳 %d 分，還差 %d 分" % [result.old_best_score, missing]


static func got_title(count: int) -> String:
	return "拿到 %d 個成就！" % count


## 下一個成就走到哪裡了、還差多少。
static func goal_line(goal: RunResult.Goal) -> String:
	var missing := maxi(goal.goal - goal.now, 0)
	match goal.id:
		&"all":
			return "走完 %d 種，還差 %d 種" % [goal.now, missing]
		&"again":
			return "玩了 %d 局，還差 %d 局" % [goal.now, missing]
		&"km":
			return "加起來 %d 公尺，還差 %d 公尺" % [goal.now, missing]
		_:
			return "最遠 %d 公尺，還差 %d 公尺" % [goal.now, missing]
