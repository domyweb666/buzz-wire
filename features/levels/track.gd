class_name Track
extends RefCounted
## 一路往右接下去的鐵絲。前面不夠長就再抽一塊接上，後面離開畫面的收掉。
##
## 抽什麼只看亂數種子和這一塊在第幾公尺，不看玩家玩得怎樣。同一個種子永遠是同一條鐵絲。

const START := Vector3(0.0, 1.2, 0.0)
## 開頭這麼長是直的，讓環有地方套
const FIRST_RUN_METERS := 0.8
## 最近出現過的這麼多種不會再抽到
const REMEMBER_KINDS := 2
## 剛解鎖的造型抽到的機會是其他的這麼多倍，新東西才看得到
const NEWEST_WEIGHT := 2.0


class Piece:
	extends RefCounted
	var kind: StringName = &""
	## 畫這一塊用的點，跟判定用的是同一串
	var points: PackedVector3Array = PackedVector3Array()
	var start_meters: float = 0.0
	var end_meters: float = 0.0
	var right_x: float = 0.0


## 判定和畫面都讀這一條
var path := WirePath.new()
var pieces: Array[Piece] = []

var _rng := RandomNumberGenerator.new()
var _recent_kinds: Array[StringName] = []


func _init(track_seed: int) -> void:
	_rng.seed = track_seed
	var run_end := START + Vector3.RIGHT * FIRST_RUN_METERS
	_add_piece(&"start", PackedVector3Array([START, run_end]))


func right_x() -> float:
	return pieces[pieces.size() - 1].right_x


## 把鐵絲接到至少蓋過 across，回傳這次新接的幾塊。
func extend_to(across: float) -> Array[Piece]:
	var added: Array[Piece] = []
	while right_x() < across:
		added.append(_grow())
	return added


## 整塊都在 across 左邊的收掉，回傳收掉幾塊。至少留兩塊。
func drop_left_of(across: float) -> int:
	var dropped := 0
	while pieces.size() > 2 and pieces[0].right_x < across:
		pieces.remove_at(0)
		dropped += 1
	if dropped > 0:
		path.drop_before(pieces[0].start_meters)
	return dropped


func _grow() -> Piece:
	var last := pieces[pieces.size() - 1]
	var joint := last.points[last.points.size() - 1]
	var kind := _pick_kind(last.end_meters)
	var tightness := DifficultyCurve.tightness(last.end_meters)
	var points := LevelShape.build(PieceCatalog.build(kind, _rng, tightness, joint.y))
	if points.is_empty():
		push_error("Track：%s 做不出來，改接一段直的" % kind)
		points = PackedVector3Array([Vector3(0.0, joint.y, 0.0), Vector3(1.0, joint.y, 0.0)])
	for index: int in range(points.size()):
		points[index].x += joint.x
	return _add_piece(kind, points)


func _add_piece(kind: StringName, points: PackedVector3Array) -> Piece:
	var piece := Piece.new()
	piece.kind = kind
	piece.points = points
	piece.start_meters = path.end_meters()
	path.append_points(points)
	piece.end_meters = path.end_meters()
	piece.right_x = points[points.size() - 1].x
	pieces.append(piece)
	return piece


func _pick_kind(meters: float) -> StringName:
	var choices: Array[StringName] = []
	var weights := PackedFloat32Array()
	var newest := 0.0
	for index: int in range(PieceCatalog.KINDS.size()):
		if PieceCatalog.UNLOCK_METERS[index] <= meters:
			newest = PieceCatalog.UNLOCK_METERS[index]
	for index: int in range(PieceCatalog.KINDS.size()):
		var kind := PieceCatalog.KINDS[index]
		var unlock := PieceCatalog.UNLOCK_METERS[index]
		if unlock > meters or _recent_kinds.has(kind):
			continue
		choices.append(kind)
		weights.append(NEWEST_WEIGHT if unlock == newest else 1.0)
	var picked := choices[_rng.rand_weighted(weights)]
	_recent_kinds.append(picked)
	if _recent_kinds.size() > REMEMBER_KINDS:
		_recent_kinds.remove_at(0)
	return picked
