class_name Track
extends RefCounted
## 一路往上疊的迷宮，從頭到尾是同一條鐵絲。前面不夠高就再抽一層疊上去，下面離開畫面的收掉。
##
## 抽什麼只看亂數種子和這一層在第幾公尺，不看玩家玩得怎樣。同一個種子永遠是同一條鐵絲、同一批機關。

## 起點。左右的正中間是 x = 0。
const START := Vector3(0.0, 1.2, 0.0)
## 開頭這麼長是直的，讓環有地方套，接著橫著走到最旁邊，再進第一層
const FIRST_RUN_METERS := 0.95
## 開局那一層連起點的底座一起看，所以算是從這個高度開始
const FIRST_BAND_BOTTOM := -1.9


class Piece:
	extends RefCounted
	var kind: StringName = &""
	## 畫這一塊用的點，跟判定用的是同一串
	var points: PackedVector3Array = PackedVector3Array()
	var start_meters: float = 0.0
	var end_meters: float = 0.0
	## 這一塊所在的那一層的下緣和上緣。同一層的零件一起出現、一起收掉。
	var bottom_y: float = 0.0
	var top_y: float = 0.0
	## 疊在這一層上面的機關，掛在這一層的第一塊
	var hazards: Array[Hazard] = []


## 判定和畫面都讀這一條
var path := WirePath.new()
var pieces: Array[Piece] = []

var _rng := RandomNumberGenerator.new()
var _last_layout: StringName = &""
## 下一層的第 0 列在哪個高度、要不要左右翻面
var _next_row_y := 0.0
var _is_mirrored := false


func _init(track_seed: int) -> void:
	_rng.seed = track_seed
	_is_mirrored = _rng.randf() < 0.5
	var turn_y := START.y + FIRST_RUN_METERS
	_next_row_y = turn_y + MazeModules.CELL
	var side_x := _world(Vector3.ZERO).x
	var radius := MazeModules.TURN * MazeModules.CELL
	var pen := PiecePen.new()
	pen.to(START)
	pen.to(Vector3(START.x, turn_y, radius))
	pen.to(Vector3(side_x, turn_y, radius))
	pen.to(Vector3(side_x, _next_row_y - MazeModules.CELL * 0.5, 0.0))
	_add_piece(&"start", LevelShape.build(pen.fitted_corners()), FIRST_BAND_BOTTOM, _next_row_y)
	_add_band(MazeBand.first(), FIRST_BAND_BOTTOM)


func top_y() -> float:
	return pieces[pieces.size() - 1].top_y


## 把鐵絲接到至少有 height 這麼高，回傳這次新接的幾塊。
func extend_to(height: float) -> Array[Piece]:
	var added: Array[Piece] = []
	while top_y() < height:
		var band := MazeBand.pick(_rng, _last_layout, path.end_meters())
		added.append_array(_add_band(band, _next_row_y))
	return added


## 整塊都在 height 下面的收掉，回傳收掉幾塊。至少留兩塊。
func drop_below(height: float) -> int:
	var dropped := 0
	while pieces.size() > 2 and pieces[0].top_y < height:
		pieces.remove_at(0)
		dropped += 1
	if dropped > 0:
		path.drop_before(pieces[0].start_meters)
	return dropped


## 第 meters 公尺是哪一塊。
func piece_at(meters: float) -> Piece:
	var found := pieces[0]
	for piece: Piece in pieces:
		if piece.start_meters <= meters:
			found = piece
	return found


func _add_band(band: MazeBand, bottom_y: float) -> Array[Piece]:
	var added: Array[Piece] = []
	var top := _next_row_y + float(band.rows - 1) * MazeModules.CELL
	var hazards := HazardPlan.pick(band, _hazard_meters(), _rng)
	var joint := path.point_at(path.end_meters())
	for index: int in range(band.parts.size()):
		var part := band.parts[index]
		var leave := _world(part.cells[part.cells.size() - 1]) + Vector3.UP * MazeModules.CELL * 0.5
		if index + 1 < band.parts.size():
			leave = _middle(part.cells[part.cells.size() - 1], band.parts[index + 1].cells[0])
		added.append(_add_part(part, joint, leave, Vector2(bottom_y, top)))
		joint = leave
	for hazard: Hazard in hazards:
		_place_hazard(hazard)
	added[0].hazards = hazards
	_last_layout = band.layout
	_next_row_y = top + MazeModules.CELL
	_is_mirrored = not _is_mirrored
	return added


## 開局那一層前面還有一小段路，機關照 0 公尺算。
func _hazard_meters() -> float:
	return 0.0 if pieces.size() == 1 else path.end_meters()


## 頭尾都接在兩格的正中間，那裡一定是直的，兩塊才接得平。
func _add_part(part: MazeBand.Part, enter: Vector3, leave: Vector3, heights: Vector2) -> Piece:
	var pen := PiecePen.new()
	pen.to(Vector3(enter.x, enter.y, 0.0))
	for cell: Vector3 in part.cells:
		var corner := _world(cell)
		pen.to(Vector3(corner.x, corner.y, cell.z * MazeModules.CELL))
	pen.to(Vector3(leave.x, leave.y, 0.0))
	var points := LevelShape.build(pen.fitted_corners())
	if points.is_empty():
		push_error("Track：%s 做不出來，改接一段直的" % part.kind)
		points = PackedVector3Array([enter, leave])
	return _add_piece(part.kind, points, heights.x, heights.y)


func _add_piece(kind: StringName, points: PackedVector3Array, bottom_y: float, top: float) -> Piece:
	var piece := Piece.new()
	piece.kind = kind
	piece.points = points
	piece.start_meters = path.end_meters()
	path.append_points(points)
	piece.end_meters = path.end_meters()
	piece.bottom_y = bottom_y
	piece.top_y = top
	pieces.append(piece)
	return piece


## 這一層的格子換成公尺。左右的正中間是第 7 格。
func _world(cell: Vector3) -> Vector3:
	var across := (cell.x - float(MazeBand.COLUMNS - 1) * 0.5) * MazeModules.CELL
	return Vector3(
		-across if _is_mirrored else across, _next_row_y + cell.y * MazeModules.CELL, 0.0
	)


func _middle(first: Vector3, second: Vector3) -> Vector3:
	return (_world(first) + _world(second)) * 0.5


func _place_hazard(hazard: Hazard) -> void:
	var placed := _world(Vector3(hazard.spot.x, hazard.spot.y, 0.0))
	hazard.spot = Vector2(placed.x, placed.y)
	if _is_mirrored:
		hazard.side = -hazard.side
