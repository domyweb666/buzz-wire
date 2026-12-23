class_name RunRules
extends RefCounted
## 一局的規則：環沿鐵絲走，碰到就結束，成績是走到最遠第幾公尺。沒有時間限制。
## 秒數只在公尺數一樣時拿來比誰快，停多久都不會結束。
##
## 純計算，不碰畫面。真人玩的和模擬玩家跑的是同一份。

## 鐵絲偏離環的正中間，用掉手可以抖的空間超過這幾成，就開始有滋滋聲。
## 用比例不用公尺：環會越來越小，用公尺的話走遠之後會一直響。
const BUZZ_FROM := 0.4
## 鐵絲要接到比環高這麼多（公尺）。畫面上緣最多比環高 10.5，還要留一點給畫面先做好。
const LOOK_AHEAD_Y := 14.0
## 比環低這麼多的鐵絲收掉。畫面下緣平常比環低 4.3，環走太快、鏡頭還沒追上的時候會更低。
const KEEP_BELOW_Y := 8.0
## 秒數比到小數第一位，跟卡片上寫的一樣，才不會看起來同樣的秒數卻算破紀錄
const TENTHS_PER_SECOND := 10.0

var track: Track
var ring := RingWalk.Spot.new()
var is_over := false
## 這一局走到最遠是第幾公尺。往回走不會變少。
var furthest_meters := 0.0
## 從第一次拖動開始過了幾秒
var run_seconds := 0.0

var _has_started := false
var _fresh_pieces: Array[Track.Piece] = []


func _init(run_seed: int) -> void:
	track = Track.new(run_seed)
	_fresh_pieces.append_array(track.pieces)
	ring.center = track.path.point_at(0.0)
	ring.axis = RingWalk.axis_at(track.path, 0.0)
	_grow()


func inner_radius() -> float:
	return DifficultyCurve.ring_inner_radius(furthest_meters)


## 成績：走滿幾公尺就是幾。
func whole_meters() -> int:
	return floori(furthest_meters)


## 這一局用了幾個十分之一秒。
func whole_tenths() -> int:
	return floori(run_seconds * TENTHS_PER_SECOND)


## 這一局有沒有贏過最佳紀錄：先比公尺，一樣遠才比誰快。best_tenths 是 0 代表那時候沒有記秒數。
func beats(best_meters: int, best_tenths: int) -> bool:
	if whole_meters() != best_meters:
		return whole_meters() > best_meters
	return best_tenths == 0 or whole_tenths() < best_tenths


## 走超過第幾公尺才算比 best_meters 遠。成績只算走滿的公尺，所以是下一公尺。
static func record_line_meters(best_meters: int) -> float:
	return float(best_meters + 1)


## 每一格叫，delta 是過了幾秒。還沒拖過、已經結束都不算。
func pass_time(delta: float) -> void:
	if _has_started and not is_over:
		run_seconds += delta


## 貼得多近：0 是還很遠，1 是快碰到了。
func closeness() -> float:
	if is_inf(ring.offset):
		return 0.0
	var used := absf(ring.offset) / (inner_radius() - WirePath.RADIUS)
	return clampf((used - BUZZ_FROM) / (1.0 - BUZZ_FROM), 0.0, 1.0)


## 把環往 target 拖。
func drag_to(target: Vector3) -> void:
	if is_over:
		return
	_has_started = true
	ring = RingWalk.sweep(track.path, ring.meters, ring.center, target, inner_radius())
	if ring.is_touching:
		is_over = true
		return
	furthest_meters = maxf(furthest_meters, ring.meters)
	_grow()


## 上次問到現在新接的鐵絲，問完就清掉。
func take_fresh_pieces() -> Array[Track.Piece]:
	var fresh := _fresh_pieces
	_fresh_pieces = []
	return fresh


func _grow() -> void:
	_fresh_pieces.append_array(track.extend_to(ring.center.y + LOOK_AHEAD_Y))
	track.drop_below(ring.center.y - KEEP_BELOW_Y)
