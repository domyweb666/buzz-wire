class_name RunRules
extends RefCounted
## 一局的規則：環沿鐵絲走，碰到鐵絲或會動的機關就結束。沒有時間限制，停在機關掃不到的地方，多久都可以。
## 走到最遠第幾公尺、走完幾個圖案、驚險閃過幾次，合起來是分數。秒數不影響分數。
##
## 純計算，不碰畫面。真人玩的和模擬玩家跑的是同一份。

## 鐵絲偏離環的正中間，用掉手可以抖的空間超過這幾成，就開始有滋滋聲。
## 用比例不用公尺：環會越來越小，用公尺的話走遠之後會一直響。
const BUZZ_FROM := 0.4
## 鐵絲要接到比環高這麼多（公尺）。照最高的畫面（23.4 公尺）算：畫面下緣比環所在那一層的下緣低 2，
## 上緣就比那一層高 21.4，畫面外 1.5 以內的要先做好，合起來 23，環最低就在那一層的下緣。
const LOOK_AHEAD_Y := 24.0
## 比環低這麼多的鐵絲收掉，收掉就回不來。一層最高 6.6，畫面下緣再低 2，
## 鏡頭剛換到下一層、還沒跟上來的時候又會多看到 5 左右。
const KEEP_BELOW_Y := 15.0
## 畫面卡一下時，機關一次最多往前這麼久就比一次，才不會整個跳過環
const LONGEST_HAZARD_STEP := 1.0 / 60.0
## 機關的範圍離環不到這麼遠才算附近，要比環一格走得到的還遠
const HAZARD_NEAR_METERS := 2.0
## 環一次拖很遠時，每走這麼遠跟機關比一次
const HAZARD_CHECK_METERS := 0.1
## 分數：走滿 1 公尺、走完一個圖案、驚險閃過一次各幾分
const METER_POINTS := 10
const PICTURE_POINTS := 50
const NEAR_MISS_POINTS := 10
## 貼近程度到這裡算貼邊，再回到 NEAR_MISS_CLEAR 以下才算閃過
const NEAR_MISS_FROM := 0.6
const NEAR_MISS_CLEAR := 0.1
## 算過一次驚險之後，最遠公尺數要再多這麼多才會再算，在同一個地方來回晃才刷不了分
const NEAR_MISS_SPACING_METERS := 1.0
## 秒數比到小數第一位，跟卡片上寫的一樣，才不會看起來同樣的秒數卻算破紀錄
const TENTHS_PER_SECOND := 10.0

var track: Track
var ring := RingWalk.Spot.new()
var is_over := false
## 這一局走到最遠是第幾公尺。往回走不會變少。
var furthest_meters := 0.0
## 從第一次拖動開始過了幾秒
var run_seconds := 0.0
## 這一局走完的造型，照順序，可以重複。鐵絲會收掉，所以邊走邊記。起點那段不算造型。
var passed_kinds: Array[StringName] = []
## 其中有圖案的（貓、皇冠、愛心）
var pictures: Array[StringName] = []
var near_misses := 0
## 第一次貼邊時走到最遠第幾公尺。還沒貼過就是 INF。
var first_brush_meters := INF
## 在哪個造型碰到，起點那段是 start；撞到機關就是機關的名字。還沒碰到是空的。
var hit_kind: StringName = &""
## 機關走到第幾秒。開局就開始動，跟環有沒有走無關，結束就停住。
var hazard_seconds := 0.0

var _has_started := false
## 走完的造型記到第幾公尺了
var _passed_until := 0.0
## 貼了邊，還沒閃開
var _is_brushing := false
var _last_near_miss_meters := -INF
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


func score() -> int:
	return (
		whole_meters() * METER_POINTS
		+ pictures.size() * PICTURE_POINTS
		+ near_misses * NEAR_MISS_POINTS
	)


## 這一局用了幾個十分之一秒。
func whole_tenths() -> int:
	return floori(run_seconds * TENTHS_PER_SECOND)


## 有沒有贏過公尺的最佳紀錄（分數的紀錄另外比）：先比公尺，一樣遠才比誰快。best_tenths 是 0 代表那時候沒有記秒數。
func beats(best_meters: int, best_tenths: int) -> bool:
	if whole_meters() != best_meters:
		return whole_meters() > best_meters
	return best_tenths == 0 or whole_tenths() < best_tenths


## 走超過第幾公尺才算比 best_meters 遠。成績只算走滿的公尺，所以是下一公尺。
static func record_line_meters(best_meters: int) -> float:
	return float(best_meters + 1)


## 每一格叫，delta 是過了幾秒。機關往前動，掃到停著的環也會結束。
## 秒數要拖過才開始算，結束就停住。
func pass_time(delta: float) -> void:
	if is_over:
		return
	if _has_started:
		run_seconds += delta
	var nearby := hazards_nearby()
	var steps := 1 if nearby.is_empty() else ceili(delta / LONGEST_HAZARD_STEP)
	for step: int in range(steps):
		hazard_seconds += delta / float(steps)
		if _is_hit_by(nearby):
			return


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
	_move_ring(target)
	if is_over:
		return
	furthest_meters = maxf(furthest_meters, ring.meters)
	_note_passed_pieces()
	_note_closeness()
	_grow()


## 離環不遠、有可能碰到的機關。
func hazards_nearby() -> Array[Hazard]:
	var nearby: Array[Hazard] = []
	for piece: Track.Piece in track.pieces:
		for hazard: Hazard in piece.hazards:
			if not HazardTouch.is_far(hazard, ring.center, HAZARD_NEAR_METERS):
				nearby.append(hazard)
	return nearby


## 環現在所在的那一層，下緣在哪個高度。鏡頭照這個走，環在同一層裡上上下下，畫面都不動。
func band_bottom_y() -> float:
	return track.piece_at(ring.meters).bottom_y


## 附近沒有機關就一次走完；有的話分成小段，每走一小段都跟機關比一次。
func _move_ring(target: Vector3) -> void:
	var nearby := hazards_nearby()
	var from_center := ring.center
	var steps := 1
	if not nearby.is_empty():
		steps = maxi(ceili(from_center.distance_to(target) / HAZARD_CHECK_METERS), 1)
	for step: int in range(1, steps + 1):
		var next_center := from_center.lerp(target, float(step) / float(steps))
		ring = RingWalk.sweep(track.path, ring.meters, ring.center, next_center, inner_radius())
		if ring.is_touching:
			is_over = true
			hit_kind = track.piece_at(ring.meters).kind
			return
		if _is_hit_by(nearby):
			return


func _is_hit_by(nearby: Array[Hazard]) -> bool:
	var touch := HazardTouch.find(nearby, ring, inner_radius(), hazard_seconds)
	if touch == null:
		return false
	is_over = true
	hit_kind = touch.hazard.kind
	ring.is_touching = true
	ring.contact = touch.contact
	return true


## 上次問到現在新接的鐵絲，問完就清掉。
func take_fresh_pieces() -> Array[Track.Piece]:
	var fresh := _fresh_pieces
	_fresh_pieces = []
	return fresh


## 要在 _grow 收掉鐵絲之前叫。
func _note_passed_pieces() -> void:
	for piece: Track.Piece in track.pieces:
		if piece.end_meters <= _passed_until or piece.end_meters > furthest_meters:
			continue
		_passed_until = piece.end_meters
		if not PieceCatalog.KINDS.has(piece.kind):
			continue
		passed_kinds.append(piece.kind)
		if PieceCatalog.UPRIGHT_KINDS.has(piece.kind):
			pictures.append(piece.kind)


## 只在沒碰到的時候叫，所以碰到結束的那次不會算成驚險。
func _note_closeness() -> void:
	var closeness_now := closeness()
	if closeness_now >= NEAR_MISS_FROM:
		_is_brushing = true
		first_brush_meters = minf(first_brush_meters, furthest_meters)
	elif _is_brushing and closeness_now <= NEAR_MISS_CLEAR:
		_is_brushing = false
		if furthest_meters >= _last_near_miss_meters + NEAR_MISS_SPACING_METERS:
			near_misses += 1
			_last_near_miss_meters = furthest_meters


func _grow() -> void:
	_fresh_pieces.append_array(track.extend_to(ring.center.y + LOOK_AHEAD_Y))
	track.drop_below(ring.center.y - KEEP_BELOW_Y)
