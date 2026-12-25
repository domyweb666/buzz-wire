class_name HazardPlan
extends RefCounted
## 這一層迷宮上面要疊哪些機關、放在哪裡、動多快。
##
## 位置只挑一定過得去的：機關要橫著掃過鐵絲，順著鐵絲掃的話環沒地方躲。
## 所以滾輪和撥片只放在梳子（直的一上一下）上面，亂折上面只放推桿，
## 而且只放在 PushRows 事先試過的高度。漩渦中間那幾排大致是直的，推桿從牆邊伸進去也是橫著切。
## 整條寬的亂折和蛇形不放：橫的太多，推桿會順著鐵絲掃。改了這裡任何數字都要重跑 hazard_test.gd。

## 滾輪的吊臂多長、往一邊盪幾弧度
const WHEEL_ARM := 2.9
const WHEEL_SWING := 0.74
## 近的滾輪吊在第幾格：盪到最邊剛好在牆邊，一進這一層就遇得到
const NEAR_COLUMN := 3.3
## 遠的機關在第幾格，跟近的那個掃不到同一個地方
const FAR_COLUMN := 10.8
const FAR_GATE_COLUMN := 10.5
## 推桿的頭伸到離牆多遠
const PUSH_REACH := 3.3
const SWIRL_KINDS: Array[StringName] = [
	PieceCatalog.SPIRAL, PieceCatalog.BIG_SPIRAL, PieceCatalog.BOX
]
## 旁邊那塊梳子至少這麼高（格）才放得下上下兩個推桿，各離正中間幾排。
## 再靠近，中間就沒有地方停；再離遠一排，9 格高的就過不去。
const SIDE_PAIR_ROWS := 9
const SIDE_PAIR_OFFSET := 2.0
## 伸進漩渦和回字的推桿：漩渦多寬，頭就伸到離牆多遠、可以放在第幾排到第幾排（最下面是 0）。
## 用最快的一輪和第 40 公尺的環試過都過得去。再伸長半公尺，就有幾排過不去。
const SWIRL_REACHES: Dictionary[int, float] = {7: 2.8, 9: 3.8, 11: 4.3}
const SWIRL_ROWS: Dictionary[int, Vector2i] = {
	7: Vector2i(2, 3), 9: Vector2i(3, 5), 11: Vector2i(4, 6)
}
## 大的漩渦放得下兩個推桿，一個在下面一個在上面，中間那幾排留給環停。小的只放得下一個。
const SWIRL_PAIRS: Dictionary[int, Vector2i] = {9: Vector2i(2, 5), 11: Vector2i(3, 7)}
## 雙漩渦的第二個是上下翻過來的，可以放的排也跟著翻
const FLIPPED_SWIRL_ROWS := Vector2i(3, 4)
## 撥片的大小、缺口和快慢是一組一組試出來的，差一點就會過不去
const GATE_RADIUS := 1.15
## 撥片一個缺口開幾弧度
const GATE_OPENING := 2.2
const GATE_COLUMNS := 6
## 放得下撥片的梳子至少要這麼高（格）
const GATE_ROWS := 7
## 每一種機關動一輪幾秒：開局和最遠的時候。中間照難度表的 tightness 走。
## 滾輪的 3.655 是配合 1.9 算的，開局那一層（tightness 是 0.1）才會剛好 3.48 秒一輪。
const WHEEL_PERIODS := Vector2(3.655, 1.9)
const PUSH_PERIODS := Vector2(4.8, 3.6)
const GATE_PERIODS := Vector2(9.0, 7.0)


## band 是這一層，meters 是它從第幾公尺開始。回傳的座標是這一層的格子（還沒翻面、還沒換成公尺）。
static func pick(band: MazeBand, meters: float, rng: RandomNumberGenerator) -> Array[Hazard]:
	var hazards: Array[Hazard] = []
	var tightness := DifficultyCurve.tightness(meters)
	for part: MazeBand.Part in band.parts:
		if part.kind == PieceCatalog.COMB and part.area.size.x == MazeBand.COLUMNS:
			_fill_wide_comb(hazards, part.area, rng)
		elif part.kind in SWIRL_KINDS:
			_fill_swirl(hazards, part.area, meters, rng)
		elif rng.randf() < DifficultyCurve.hazard_chance(meters):
			_add_beside(hazards, part, meters, rng)
	for hazard: Hazard in hazards:
		var periods := _periods(hazard.kind)
		hazard.period = lerpf(periods.x, periods.y, tightness)
		hazard.phase = rng.randf()
	return hazards


static func _periods(kind: StringName) -> Vector2:
	match kind:
		Hazard.WHEEL:
			return WHEEL_PERIODS
		Hazard.PUSHER:
			return PUSH_PERIODS
		_:
			return GATE_PERIODS


## 整排梳子放得下兩個：近的那一半一定是滾輪，遠的那一半三選一。
static func _fill_wide_comb(
	hazards: Array[Hazard], area: Rect2i, rng: RandomNumberGenerator
) -> void:
	hazards.append(_wheel(NEAR_COLUMN, area))
	var choice := rng.randf()
	if choice < 0.34:
		hazards.append(_pusher(area, _middle_row(area)))
	elif choice < 0.67 and area.size.y >= GATE_ROWS:
		hazards.append(_gate(FAR_GATE_COLUMN, area))
	else:
		hazards.append(_wheel(FAR_COLUMN, area))


## 漩渦或圖案旁邊的那一塊。
static func _add_beside(
	hazards: Array[Hazard], part: MazeBand.Part, meters: float, rng: RandomNumberGenerator
) -> void:
	if part.area.end.x != MazeBand.COLUMNS or part.area.position.x == 0:
		return
	if part.kind == PieceCatalog.COMB:
		var is_roomy := part.area.size.x >= GATE_COLUMNS and part.area.size.y >= GATE_ROWS
		if is_roomy and rng.randf() < 0.5:
			var middle := float(part.area.position.x + part.area.size.x / 2) - 0.5
			hazards.append(_gate(middle, part.area))
		else:
			_push_side_comb(hazards, part.area, meters, rng)
	elif part.kind == PieceCatalog.TANGLE:
		var row := PushRows.pick(part.book_spot, rng)
		if row != PushRows.NONE:
			hazards.append(_pusher(part.area, float(row)))


static func _push_side_comb(
	hazards: Array[Hazard], area: Rect2i, meters: float, rng: RandomNumberGenerator
) -> void:
	var middle := _middle_row(area)
	if area.size.y < SIDE_PAIR_ROWS or rng.randf() >= DifficultyCurve.side_pair_chance(meters):
		hazards.append(_pusher(area, middle))
		return
	hazards.append(_pusher(area, middle - SIDE_PAIR_OFFSET))
	hazards.append(_pusher(area, middle + SIDE_PAIR_OFFSET))


static func _middle_row(area: Rect2i) -> float:
	return float(area.position.y) + float(area.size.y - 1) * 0.5


## 盪到最低的時候剛好在這一排梳子的正中間，上下兩頭都留得下環。
static func _wheel(column: float, area: Rect2i) -> Hazard:
	var hazard := Hazard.new()
	hazard.kind = Hazard.WHEEL
	hazard.reach = WHEEL_ARM
	hazard.spread = WHEEL_SWING
	hazard.spot = Vector2(column, _middle_row(area) + WHEEL_ARM / MazeModules.CELL)
	return hazard


static func _pusher(area: Rect2i, row: float) -> Hazard:
	var hazard := Hazard.new()
	hazard.kind = Hazard.PUSHER
	hazard.reach = PUSH_REACH
	hazard.side = 1.0
	hazard.spot = Vector2(float(area.end.x), row)
	return hazard


## 難度表給的是平均幾個：1.4 就是一定有一個，四成有第二個。
static func _fill_swirl(
	hazards: Array[Hazard], area: Rect2i, meters: float, rng: RandomNumberGenerator
) -> void:
	var wanted := DifficultyCurve.swirl_pushers(meters)
	if rng.randf() >= wanted:
		return
	if SWIRL_PAIRS.has(area.size.y) and rng.randf() < wanted - 1.0:
		var pair := SWIRL_PAIRS[area.size.y]
		hazards.append(_swirl_pusher(area, pair.x))
		hazards.append(_swirl_pusher(area, pair.y))
		return
	# 只有一個的時候放在第幾排用抽的，每次看起來才不一樣
	var rows := SWIRL_ROWS[area.size.y] if area.position.x == 0 else FLIPPED_SWIRL_ROWS
	hazards.append(_swirl_pusher(area, rng.randi_range(rows.x, rows.y)))


## 從漩渦靠著的那面牆伸進去。
static func _swirl_pusher(area: Rect2i, row: int) -> Hazard:
	var is_left := area.position.x == 0
	var hazard := Hazard.new()
	hazard.kind = Hazard.PUSHER
	hazard.reach = SWIRL_REACHES[area.size.y]
	hazard.side = -1.0 if is_left else 1.0
	hazard.spot = Vector2(0.0 if is_left else float(area.end.x), row)
	return hazard


## 撥片夾在兩條直的鐵絲正中間。左邊那條是往上走的就逆時針轉，環可以跟著缺口走，反過來轉就過不去。
static func _gate(column: float, area: Rect2i) -> Hazard:
	var hazard := Hazard.new()
	hazard.kind = Hazard.GATE
	hazard.reach = GATE_RADIUS
	hazard.spread = GATE_OPENING
	var is_from_top := area.position.x > 0
	var is_even := (floori(column) - area.position.x) % 2 == 0
	hazard.side = 1.0 if is_even != is_from_top else -1.0
	hazard.spot = Vector2(column, _middle_row(area))
	return hazard
