class_name SimDodger
extends RefCounted
## 模擬玩家躲機關：把接下來幾秒每一種走走停停都想過，挑活得下來、又走得最遠的那一種。
##
## 不能只比「一直往前、一直停、一直退」：站在兩個機關中間時，那三種都會被掃到，
## 要先退再停再衝才過得去，只比三種就會在原地來回踱步，永遠走不出去。
## 只給假玩家用。真人也是這樣看著機關的節奏等空檔，但沒有拿真人校準過。

## 往後想這麼久。機關最久 5 秒左右就會重複，想得比一輪短，會走進等一下才發現沒路的地方。
const THINK_SECONDS := 5.0
## 每隔這麼久看一次。滾輪最快每秒 6 公尺，再粗就會從兩次中間穿過去。
const THINK_STEP := 0.05
## 離機關還有這麼遠就當成會撞到，自己留一點餘裕
const SPARE := 0.07
## 機關的範圍離環不到這麼遠才想
const LOOK_METERS := 4.0
## 環心離機關的範圍超過這麼遠就碰不到，要比環加餘裕大
const HAZARD_REACH := 0.5
## 第一步往前、停著、往回，各記成一個位元，才能一路帶到最後
const FIRST_FORWARD := 1
const FIRST_HOLD := 2
const FIRST_BACK := 4


## 環走到某個位置的樣子。同一個位置會問很多次，算一次就記著。
class Stop:
	extends RefCounted
	var meters := 0.0
	## 在這裡一格時間走多遠，轉彎會比較短
	var stride := 0.0
	var is_on_wire := true
	var middle := Vector2.ZERO
	var rim := PackedVector2Array()
	var hazards: Array[Hazard] = []


var _rules: RunRules
var _nearby: Array[Hazard] = []
## 給第幾公尺，回傳在那裡每秒走幾公尺
var _pace: Callable
## 從鐵絲的第幾公尺開始想
var _from_meters := 0.0
## 以為開始想的那一刻是機關的第幾秒
var _believed_seconds := 0.0
## 環心離機關這麼遠，整圈就都碰不到
var _clear := 0.0
var _stops: Dictionary[int, Stop] = {}


## 1 是往前，0 是停著，-1 是往回退。pace 給第幾公尺，回傳在那裡打算每秒走幾公尺，
## misjudged 是把機關的時機看早或看晚幾秒，0 就是看得完全準。
## committed 是已經決定、手還沒做的走法，每個做一格時間。人知道自己手會慢，會先算進去，
## 所以從那些都做完的地方開始想。
static func choose(rules: RunRules, pace: Callable, misjudged: float, committed: Array[int]) -> int:
	var dodger := SimDodger.new()
	dodger._rules = rules
	dodger._pace = pace
	dodger._from_meters = rules.ring.meters
	for way: int in committed:
		dodger._from_meters += dodger._stride_at(dodger._from_meters) * float(way)
	dodger._believed_seconds = (
		rules.hazard_seconds + misjudged + THINK_STEP * float(committed.size())
	)
	dodger._clear = rules.inner_radius() + RingController.THICKNESS * 2.0 + SPARE
	for piece: Track.Piece in rules.track.pieces:
		for hazard: Hazard in piece.hazards:
			if not HazardTouch.is_far(hazard, rules.ring.center, LOOK_METERS):
				dodger._nearby.append(hazard)
	if dodger._nearby.is_empty() or dodger._is_straight_clear():
		return 1
	return dodger._best_first_move()


func _is_straight_clear() -> bool:
	for step: int in range(1, _step_count() + 1):
		if not _is_safe(step, step):
			return false
	return _is_resting_place(_stops[_step_count()])


## firsts 記著「走到這個位置而且還活著的走法，第一步是什麼」。一格一格時間往後推，
## 最後看最遠的那個位置是從哪個第一步來的。先挑可以一直停著的位置，不然想得到的這幾秒活著，
## 再下去卻沒路。沒有那種位置就挑最遠的，全都活不了就挑撐最久的。
func _best_first_move() -> int:
	var count := _step_count()
	var middle := count + 1
	var firsts := PackedByteArray()
	firsts.resize(middle * 2 + 1)
	firsts[middle - 1] = FIRST_BACK
	firsts[middle] = FIRST_HOLD
	firsts[middle + 1] = FIRST_FORWARD
	for offset: int in [-1, 0, 1]:
		if not _is_safe(offset, 1):
			firsts[middle + offset] = 0
	for step: int in range(2, count + 1):
		var later := PackedByteArray()
		later.resize(firsts.size())
		var is_alive := false
		for offset: int in range(-step, step + 1):
			var index := middle + offset
			var reached := firsts[index - 1] | firsts[index] | firsts[index + 1]
			if reached != 0 and _is_safe(offset, step):
				later[index] = reached
				is_alive = true
		if not is_alive:
			break
		firsts = later
	return _farthest_first(firsts)


func _farthest_first(firsts: PackedByteArray) -> int:
	var middle := _step_count() + 1
	var farthest := 0
	for index: int in range(firsts.size() - 1, -1, -1):
		if firsts[index] == 0:
			continue
		if farthest == 0:
			farthest = firsts[index]
		var stop: Stop = _stops.get(index - middle)
		if stop != null and _is_resting_place(stop):
			return _way_of(firsts[index])
	return _way_of(farthest)


## 同一個位置有好幾種第一步走得到時，先往前，再來停著。
static func _way_of(first: int) -> int:
	if first & FIRST_FORWARD:
		return 1
	if first & FIRST_HOLD or first == 0:
		return 0
	return -1


static func _step_count() -> int:
	return roundi(THINK_SECONDS / THINK_STEP)


## 從現在的位置往前 offset 步（負的是往回），過了 step 格時間，會不會被撞到。
## 前後各一格也要看：推桿預告時會突然探頭，差一格畫面就會被掃到。
func _is_safe(offset: int, step: int) -> bool:
	var stop: Stop = _stops.get(offset)
	if stop == null:
		stop = _look_at(offset)
	if not stop.is_on_wire:
		return false
	var seconds := _believed_seconds + float(step) * THINK_STEP
	return (
		_is_clear_at(stop, seconds)
		and _is_clear_at(stop, seconds - THINK_STEP)
		and _is_clear_at(stop, seconds + THINK_STEP)
	)


func _is_clear_at(stop: Stop, seconds: float) -> bool:
	for hazard: Hazard in stop.hazards:
		if hazard.gap(stop.middle, seconds) >= _clear:
			continue
		if HazardTouch.gap(hazard, stop.rim, seconds) < SPARE:
			return false
	return true


func _stride_at(meters: float) -> float:
	return float(_pace.call(meters)) * THINK_STEP


## 停在這裡不動，機關動完一整輪也掃不到，就可以一直停下去。
func _is_resting_place(stop: Stop) -> bool:
	for hazard: Hazard in stop.hazards:
		var seconds := 0.0
		while seconds < hazard.period:
			if HazardTouch.gap(hazard, stop.rim, seconds) < SPARE:
				return false
			seconds += THINK_STEP
	return true


## 位置是一格時間一格時間排的，所以要從隔壁那一格往外推。
func _look_at(offset: int) -> Stop:
	var path := _rules.track.path
	var stop := Stop.new()
	stop.meters = _from_meters
	if offset != 0:
		var outward := signi(offset)
		var inner: Stop = _stops.get(offset - outward)
		if inner == null:
			inner = _look_at(offset - outward)
		stop.meters = inner.meters + inner.stride * float(outward)
	stop.stride = _stride_at(stop.meters)
	stop.is_on_wire = stop.meters >= path.start_meters()
	var center := path.point_at(stop.meters)
	stop.middle = Vector2(center.x, center.y)
	stop.rim = HazardTouch.rim(center, RingWalk.axis_at(path, stop.meters), _rules.inner_radius())
	for hazard: Hazard in _nearby:
		if not HazardTouch.is_far(hazard, center, HAZARD_REACH):
			stop.hazards.append(hazard)
	_stops[offset] = stop
	return stop
