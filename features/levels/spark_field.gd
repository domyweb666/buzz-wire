class_name SparkField
extends RefCounted
## 光點排在鐵絲的哪裡。一小串一小串地排，有時在這一側、有時在另一側。
##
## 環走在鐵絲正中間撿不到，一定要往那一側偏過去才掃得到，偏太多就碰到鐵絲。
## 兩邊都太窄放不下的地方（例如大螺旋裡面），隔一段就直接串一顆在鐵絲上，走過去就撿得到。
## 排在哪裡只看亂數種子和鐵絲，不看玩家玩得怎樣。

## 光點的半徑。畫出來的和撿不撿得到都用這一個數字。
const RADIUS := 0.07
## 開頭這麼長沒有光點，先讓人看懂怎麼拖
const FIRST_METERS := 2.0
## 一串裡面兩顆隔多遠，串跟串之間隔多遠
const NEAR_GAP := Vector2(0.55, 0.75)
const FAR_GAP := Vector2(1.3, 2.2)
const GROUP_SIZE := Vector2i(2, 5)
## 這裡放不下就往前挪這麼遠再試
const RETRY_METERS := 0.12
## 兩顆光點的中心至少隔這麼遠，不同段鐵絲的光點才不會疊成一顆
const APART := 0.3
## 只跟最近排的這麼多顆比，更早的都在很左邊
const REMEMBER := 60
## 連續這麼長都放不下，就串一顆在鐵絲上
const THREAD_AFTER_METERS := 2.8
## 環偏過去撿的時候，兩端離任何一段鐵絲的表面至少還要空這麼多
const ROOM := 0.03
## 撿之前和撿之後這麼遠也要過得去
const APPROACH_METERS := 0.12
## 檢查時只看這個範圍內的鐵絲
const NEARBY := 1.1


class Spark:
	extends RefCounted
	## 在鐵絲的第幾公尺旁邊
	var meters: float = 0.0
	var position: Vector3 = Vector3.ZERO
	## 在環的長軸的哪一側，1 或 -1。0 是串在鐵絲上，走過去就撿到。
	var side: float = 1.0
	## 跟上一顆隔多遠。隔越遠補越多電，光點疏的地方才不會變成死路。
	var covers_meters: float = 0.0


var _rng := RandomNumberGenerator.new()
var _next_meters := FIRST_METERS
var _last_meters := 0.0
var _group_left := 0
var _side := 1.0
var _placed: Array[Vector3] = []


func _init(field_seed: int) -> void:
	_rng.seed = field_seed


## 環在第 meters 公尺時，至少要往旁邊偏多少才撿得到。
static func needed_shift(meters: float) -> float:
	var slack := DifficultyCurve.ring_inner_radius(meters) - WirePath.RADIUS
	return slack * DifficultyCurve.spark_bite(meters)


## 把光點排到最後一塊的前面為止，回傳新排的。最後一塊要等它後面也接好了才排，才知道旁邊有沒有別段。
func extend_along(track: Track) -> Array[Spark]:
	var added: Array[Spark] = []
	var limit := track.pieces[track.pieces.size() - 1].start_meters
	while _next_meters < limit:
		if _group_left <= 0:
			_group_left = _rng.randi_range(GROUP_SIZE.x, GROUP_SIZE.y)
			_side = 1.0 if _rng.randf() < 0.5 else -1.0
		var spark := _fit(track, _next_meters)
		if spark == null and _next_meters - _last_meters >= THREAD_AFTER_METERS:
			spark = _new_spark(track.path, _next_meters, 0.0)
		if spark == null:
			_next_meters += RETRY_METERS
			continue
		added.append(spark)
		_remember(spark.position)
		_last_meters = spark.meters
		_group_left -= 1
		var gap := NEAR_GAP if _group_left > 0 else FAR_GAP
		_next_meters += _rng.randf_range(gap.x, gap.y)
	return added


## 先試這一串的那一側，放不下就試另一側，都不行回傳 null。
func _fit(track: Track, meters: float) -> Spark:
	var near := _segments_near(track, meters)
	for side: float in [_side, -_side]:
		if _is_apart(_spot(track.path, meters, side)) and _has_room(track.path, near, meters, side):
			_side = side
			return _new_spark(track.path, meters, side)
	return null


func _remember(spot: Vector3) -> void:
	_placed.append(spot)
	if _placed.size() > REMEMBER:
		_placed.remove_at(0)


func _is_apart(spot: Vector3) -> bool:
	for other: Vector3 in _placed:
		if other.distance_to(spot) < APART:
			return false
	return true


func _new_spark(path: WirePath, meters: float, side: float) -> Spark:
	var spark := Spark.new()
	spark.meters = meters
	spark.side = side
	spark.position = _spot(path, meters, side)
	spark.covers_meters = meters - _last_meters
	return spark


static func _spot(path: WirePath, meters: float, side: float) -> Vector3:
	var out := (
		DifficultyCurve.ring_inner_radius(meters)
		+ RingController.THICKNESS * 2.0
		+ needed_shift(meters)
		+ RADIUS
	)
	return path.point_at(meters) + RingWalk.axis_at(path, meters) * side * out


## 每兩個點是一小段：頭、尾、頭、尾……
func _segments_near(track: Track, meters: float) -> PackedVector3Array:
	var center := track.path.point_at(meters)
	var ends := PackedVector3Array()
	for piece: Track.Piece in track.pieces:
		if piece.right_x < center.x - NEARBY or piece.points[0].x > center.x + NEARBY:
			continue
		for index: int in range(piece.points.size() - 1):
			var closest := WireCollision.closest_point_on_segment(
				center, piece.points[index], piece.points[index + 1]
			)
			if center.distance_squared_to(closest) < NEARBY * NEARBY:
				ends.append(piece.points[index])
				ends.append(piece.points[index + 1])
	return ends


func _has_room(path: WirePath, near: PackedVector3Array, meters: float, side: float) -> bool:
	var spot := _spot(path, meters, side)
	# 離光點最近的鐵絲要是它自己這一段，不能塞在兩段中間讓人看不出是誰的
	if _gap(near, spot) < spot.distance_to(path.point_at(meters)) - ROOM:
		return false
	var inner := DifficultyCurve.ring_inner_radius(meters)
	var needed := needed_shift(meters)
	# 剛好撿得到跟差點碰到的正中間，是手最舒服的位置，檢查這個位置過不過得去
	var shift := (needed + inner - WirePath.RADIUS) * 0.5
	for away: float in [-APPROACH_METERS, 0.0, APPROACH_METERS]:
		var axis := RingWalk.axis_at(path, meters + away)
		var center := path.point_at(meters + away) + axis * side * shift
		for ring_end: Vector3 in WireCollision.ring_ends(
			center, axis, inner, RingController.THICKNESS
		):
			if _gap(near, ring_end) < RingController.THICKNESS + WirePath.RADIUS + ROOM:
				return false
	return true


static func _gap(segments: PackedVector3Array, probe: Vector3) -> float:
	var smallest := INF
	for index: int in range(0, segments.size(), 2):
		smallest = minf(
			smallest, WireCollision.distance_to_segment(probe, segments[index], segments[index + 1])
		)
	return smallest
