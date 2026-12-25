class_name PassageCheck
extends RefCounted
## 事先檢查：沿著鐵絲的正中間走，這個機關過不過得去。遊戲中不跑，只給測試和 push_rows_tool 用。
##
## 把一輪切成一格一格的時間、把鐵絲切成一步一步，看從機關的前面走不走得到後面。
## 可以停、可以往回退，因為真人也可以。

## 切太粗兩頭都會錯：40 格時，過不去的會從兩格中間漏過去，剛好過得去的又會踩不到。
## 比過 40、80、160、320：160 跟 320 每一個都一樣，80 還有幾個會跟著相位變。
const TIME_STEPS := 160
## 離機關還有這麼遠才算安全，手不會永遠那麼準
const SPARE := 0.05
## 好幾個機關一起算的時候，每隔這麼久看一次，中間再多看一次。推桿的頭最快，一次也跨不過一個環。
const CHECK_SECONDS := 0.025
## 每一輪不一樣長的機關，湊在一起的樣子不會重複，所以多挑幾個時間點出發，每次都要走得到
const START_TIMES := 24
const START_EVERY := 7.31
## 等空檔最多等這麼久，再久就當成過不去
const LONGEST_WAIT := 80.0
const STUCK := -1.0


## 環停在鐵絲上的某一個位置
class Spot:
	extends RefCounted
	var middle := Vector2.ZERO
	var rim := PackedVector2Array()
	## 會掃到這裡的機關，一個都沒有就可以一直停著
	var hazards: Array[Hazard] = []
	var is_rest := true
	## 環心離紅色這麼遠，整圈就都碰不到
	var clear := 0.0

	func is_clear_at(seconds: float) -> bool:
		for hazard: Hazard in hazards:
			for moment: float in [seconds - CHECK_SECONDS * 0.5, seconds]:
				if hazard.gap(middle, moment) >= clear:
					continue
				if HazardTouch.gap(hazard, rim, moment) < SPARE:
					return false
		return true


## path 上從 first 到 last 公尺，用 speed 走，過不過得去。
static func is_passable(
	path: WirePath, stretch: Vector2, hazard: Hazard, inner_radius: float, speed: float
) -> bool:
	var stride := speed * hazard.period / float(TIME_STEPS)
	var steps := ceili((stretch.y - stretch.x) / stride) + 1
	var safe: Array[PackedByteArray] = []
	for step: int in range(steps):
		var meters := stretch.x + float(step) * stride
		safe.append(_safe_times(path, meters, hazard, inner_radius))
	return _can_cross(safe)


## 把 hazards 全部一起算，從 stretch.x 走到 stretch.y 之後第一個可以一直停著的位置，回傳那裡是第幾公尺。
## 停著可以等到任何時候，所以只要每一處可以停的都走得到下一處，整段就過得去。
## stretch.x 要是可以停的位置。過不去就回傳 STUCK。
static func walk_on(
	path: WirePath, stretch: Vector2, hazards: Array[Hazard], inner_radius: float, speed: float
) -> float:
	var stride := speed * CHECK_SECONDS
	var meters := stretch.x
	var spots: Array[Spot] = [_spot_at(path, meters, hazards, inner_radius)]
	if not spots[0].is_rest:
		return STUCK
	while meters < stretch.y or not spots[spots.size() - 1].is_rest:
		meters += stride
		if meters > path.end_meters():
			return STUCK
		spots.append(_spot_at(path, meters, hazards, inner_radius))
		if not spots[spots.size() - 1].is_rest:
			continue
		if spots.size() > 2 and not _can_reach(spots):
			return STUCK
		spots = [spots[spots.size() - 1]]
	return meters


static func _spot_at(
	path: WirePath, meters: float, hazards: Array[Hazard], inner_radius: float
) -> Spot:
	var spot := Spot.new()
	var center := path.point_at(meters)
	spot.middle = Vector2(center.x, center.y)
	spot.clear = inner_radius + RingController.THICKNESS * 2.0 + SPARE
	spot.rim = HazardTouch.rim(center, RingWalk.axis_at(path, meters), inner_radius)
	for hazard: Hazard in hazards:
		if HazardTouch.is_far(hazard, center, spot.clear):
			continue
		if _safe_times(path, meters, hazard, inner_radius).has(0):
			spot.hazards.append(hazard)
			spot.is_rest = false
	return spot


## 從第一個位置走到最後一個。頭尾都是可以一直停著的位置，中間的都不是。
static func _can_reach(spots: Array[Spot]) -> bool:
	var periods: Dictionary[float, bool] = {}
	for spot: Spot in spots:
		for hazard: Hazard in spot.hazards:
			periods[hazard.period] = true
	# 每一輪都一樣長的話樣子會一直重複，等得到一次就每次都等得到
	for index: int in range(1 if periods.size() == 1 else START_TIMES):
		if not _reaches_from(spots, float(index) * START_EVERY):
			return false
	return true


static func _reaches_from(spots: Array[Spot], start_seconds: float) -> bool:
	var last := spots.size() - 1
	var alive := PackedByteArray()
	alive.resize(spots.size())
	alive[0] = 1
	for step: int in range(1, roundi(LONGEST_WAIT / CHECK_SECONDS)):
		var seconds := start_seconds + float(step) * CHECK_SECONDS
		var later := PackedByteArray()
		later.resize(spots.size())
		later[0] = 1
		for index: int in range(1, spots.size()):
			var came := alive[index - 1] | alive[index] | alive[mini(index + 1, last)]
			if came == 1 and spots[index].is_clear_at(seconds):
				later[index] = 1
		if later[last] == 1:
			return true
		alive = later
	return false


## 機關掃得到的範圍，在鐵絲的第幾公尺到第幾公尺。前後各多留一點，那裡一定是安全的。
static func stretch_near(path: WirePath, hazard: Hazard, within: Vector2) -> Vector2:
	var first := INF
	var last := -INF
	var meters := within.x
	while meters <= within.y:
		if not HazardTouch.is_far(hazard, path.point_at(meters), 0.5):
			first = minf(first, meters)
			last = maxf(last, meters)
		meters += 0.1
	return Vector2(maxf(first - 0.3, within.x), minf(last + 0.3, within.y))


## 環停在第 meters 公尺，這一輪的哪些時間是安全的。
static func _safe_times(
	path: WirePath, meters: float, hazard: Hazard, inner_radius: float
) -> PackedByteArray:
	var times := PackedByteArray()
	times.resize(TIME_STEPS)
	times.fill(1)
	var center := path.point_at(meters)
	if HazardTouch.is_far(hazard, center, 0.5):
		return times
	var rim := HazardTouch.rim(center, RingWalk.axis_at(path, meters), inner_radius)
	var middle := Vector2(center.x, center.y)
	# 環心離紅色這麼遠，整圈就都碰不到，不用一點一點比。時間切細之後不省這個會跑太久。
	var clear := inner_radius + RingController.THICKNESS * 2.0 + SPARE
	for index: int in range(TIME_STEPS):
		var seconds := hazard.period * float(index) / float(TIME_STEPS)
		if hazard.gap(middle, seconds) >= clear:
			continue
		if HazardTouch.gap(hazard, rim, seconds) < SPARE:
			times[index] = 0
	return times


## 一個狀態是「第幾步、第幾格時間」，編號是 步 * TIME_STEPS + 時間。
static func _can_cross(safe: Array[PackedByteArray]) -> bool:
	var seen := PackedByteArray()
	seen.resize(safe.size() * TIME_STEPS)
	var waiting := PackedInt32Array()
	for index: int in range(TIME_STEPS):
		if safe[0][index] == 1:
			seen[index] = 1
			waiting.append(index)
	while not waiting.is_empty():
		var here := waiting[waiting.size() - 1]
		waiting.remove_at(waiting.size() - 1)
		var step := here / TIME_STEPS
		if step == safe.size() - 1:
			return true
		var later := (here + 1) % TIME_STEPS
		for move: int in [-1, 0, 1]:
			var next_step := maxi(step + move, 0)
			var next := next_step * TIME_STEPS + later
			if safe[next_step][later] == 1 and seen[next] == 0:
				seen[next] = 1
				waiting.append(next)
	return false
