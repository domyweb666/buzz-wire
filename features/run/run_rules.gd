class_name RunRules
extends RefCounted
## 一局的規則：環沿鐵絲走、電量一直掉、撿光點補電、連著撿倍數往上，碰到鐵絲或沒電就結束。
##
## 純計算，不碰畫面。真人玩的和模擬玩家跑的是同一份。

enum Ending { NONE, TOUCHED, EMPTY }

const FULL_POWER := 1.0
## 光點每涵蓋 1 公尺鐵絲補多少電。全部都撿的話，每秒要走「掉電速度 ÷ 這個數字」公尺才撐得住。
const CHARGE_PER_METER := 0.12
## 一顆最多當成涵蓋這麼多公尺
const LONGEST_COVER := 4.0
## 連著撿這麼多顆，倍數加 1
const PICKS_PER_STEP := 4
const TOP_MULTIPLIER := 10
## 環超過光點這麼遠還沒撿到，就算漏掉
const MISS_AFTER_METERS := 0.4
## 環離光點的公尺數在這個範圍內才撿得到，不會隔著別段鐵絲撿
const PICK_WITHIN_METERS := 0.6
## 檢查撿到沒有的時候，環一次最多移這麼遠
const PICK_STEP := 0.04
## 放開手的時候有這麼多秒不會掉電，手拖到螢幕邊可以放開重按
const LIFT_GRACE_SECONDS := 0.6
## 往前走這麼遠才會補滿上面那幾秒，不能靠一直點來停住電量
const GRACE_REFILL_METERS := 4.0
## 鐵絲離環的內緣不到這麼近（公尺）就開始有滋滋聲
const NEAR_WIRE := 0.12
## 鐵絲要比環多接出去這麼遠（公尺）
const LOOK_AHEAD_X := 14.0
## 離環左邊超過這麼遠的鐵絲收掉
const KEEP_BEHIND_X := 8.0


## 拖這一下發生了什麼事，給畫面和聲音用。
class Step:
	extends RefCounted
	var picked: Array[SparkField.Spark] = []
	var missed: Array[SparkField.Spark] = []
	## 斷掉之前連了幾顆，0 是沒有斷
	var broken_chain: int = 0


var track: Track
## 還沒撿、也還沒漏掉的光點，由近到遠
var sparks: Array[SparkField.Spark] = []
var ending := Ending.NONE
var power := FULL_POWER
var ring := RingWalk.Spot.new()
## 這一局走到最遠是第幾公尺。往回走不會變少。
var furthest_meters := 0.0
## 連著撿了幾顆
var chain := 0
var longest_chain := 0
var picked_count := 0
var has_started := false

var _spark_score := 0
var _field: SparkField
var _fresh_pieces: Array[Track.Piece] = []
var _fresh_sparks: Array[SparkField.Spark] = []
var _grace_left := LIFT_GRACE_SECONDS
var _grace_refill_at := GRACE_REFILL_METERS


func _init(run_seed: int) -> void:
	track = Track.new(run_seed)
	_field = SparkField.new(run_seed)
	_fresh_pieces.append_array(track.pieces)
	ring.center = track.path.point_at(0.0)
	ring.axis = RingWalk.axis_at(track.path, 0.0)
	_grow()


func inner_radius() -> float:
	return DifficultyCurve.ring_inner_radius(furthest_meters)


## 現在撿一顆算幾分
func multiplier() -> int:
	return mini(1 + chain / PICKS_PER_STEP, TOP_MULTIPLIER)


## 走 1 公尺 1 分，撿一顆是當時的倍數那麼多分。
func score() -> int:
	return floori(furthest_meters) + _spark_score


## 貼得多近：0 是還很遠，1 是快碰到了。
func closeness() -> float:
	if is_inf(ring.offset):
		return 0.0
	var gap := inner_radius() - WirePath.RADIUS - absf(ring.offset)
	return clampf(1.0 - gap / NEAR_WIRE, 0.0, 1.0)


## 把環往 target 拖。
func drag_to(target: Vector3) -> Step:
	var step := Step.new()
	if ending != Ending.NONE:
		return step
	has_started = true
	var before := ring
	ring = RingWalk.sweep(track.path, before.meters, before.center, target, inner_radius())
	_pick_along(before, step)
	if ring.is_touching:
		ending = Ending.TOUCHED
		return step
	furthest_meters = maxf(furthest_meters, ring.meters)
	if furthest_meters >= _grace_refill_at:
		_grace_refill_at = furthest_meters + GRACE_REFILL_METERS
		_grace_left = LIFT_GRACE_SECONDS
	_grow()
	return step


func tick(delta: float, is_held: bool) -> void:
	if ending != Ending.NONE or not has_started:
		return
	if not is_held and _grace_left > 0.0:
		_grace_left -= delta
		return
	power -= DifficultyCurve.drain_per_second(furthest_meters) * delta
	if power <= 0.0:
		power = 0.0
		ending = Ending.EMPTY


## 上次問到現在新接的鐵絲，問完就清掉。
func take_fresh_pieces() -> Array[Track.Piece]:
	var fresh := _fresh_pieces
	_fresh_pieces = []
	return fresh


## 上次問到現在新排的光點，問完就清掉。
func take_fresh_sparks() -> Array[SparkField.Spark]:
	var fresh := _fresh_sparks
	_fresh_sparks = []
	return fresh


func _grow() -> void:
	var added := track.extend_to(ring.center.x + LOOK_AHEAD_X)
	if not added.is_empty():
		_fresh_pieces.append_array(added)
		var placed := _field.extend_along(track)
		sparks.append_array(placed)
		_fresh_sparks.append_array(placed)
	track.drop_left_of(ring.center.x - KEEP_BEHIND_X)


## 環從 before 走到現在的位置，路上掃到的光點都撿起來，走過頭的算漏掉。
## 撿和漏照路上的先後算，甩很快一次走很遠，連段才不會算錯。
func _pick_along(before: RingWalk.Spot, step: Step) -> void:
	var steps := maxi(ceili(before.center.distance_to(ring.center) / PICK_STEP), 1)
	for count: int in range(1, steps + 1):
		var ratio := float(count) / float(steps)
		var center := before.center.lerp(ring.center, ratio)
		var axis := before.axis.lerp(ring.axis, ratio).normalized()
		var meters := lerpf(before.meters, ring.meters, ratio)
		for index: int in range(sparks.size() - 1, -1, -1):
			if _is_swept(sparks[index], center, axis, meters):
				_pick(sparks[index], step)
				sparks.remove_at(index)
		_drop_missed(meters, step)


func _is_swept(spark: SparkField.Spark, center: Vector3, axis: Vector3, meters: float) -> bool:
	if absf(spark.meters - meters) > PICK_WITHIN_METERS:
		return false
	if spark.side == 0.0:
		return absf(spark.meters - meters) <= SparkField.RADIUS
	var outer := inner_radius() + RingController.THICKNESS * 2.0
	var tip := center + axis * spark.side * outer
	return WireCollision.distance_to_segment(spark.position, center, tip) <= SparkField.RADIUS


func _pick(spark: SparkField.Spark, step: Step) -> void:
	chain += 1
	longest_chain = maxi(longest_chain, chain)
	picked_count += 1
	_spark_score += multiplier()
	power = minf(power + minf(spark.covers_meters, LONGEST_COVER) * CHARGE_PER_METER, FULL_POWER)
	step.picked.append(spark)


## 已經走過頭的光點算漏掉，連段歸零。
func _drop_missed(meters: float, step: Step) -> void:
	var is_any_missed := false
	while not sparks.is_empty() and sparks[0].meters < meters - MISS_AFTER_METERS:
		step.missed.append(sparks.pop_front())
		is_any_missed = true
	if is_any_missed and chain > 0:
		step.broken_chain = chain
		chain = 0
