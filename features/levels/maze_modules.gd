class_name MazeModules
extends RefCounted
## 迷宮的一塊一塊零件。每一塊佔一個方方的範圍，從一個角落進去、另一個角落出來。
##
## 座標是格子：x 是第幾格往右、y 是第幾格往上，z 是圓角（也是幾格）。
## 每一格剛好走過一次，所以拼起來整片是滿的，還是同一條鐵絲。

## 一格多大（公尺）。環的兩端要塞得進隔壁兩段鐵絲中間，改小要重跑 track_test.gd。
const CELL := 0.66
## 一般轉角的圓角。隔壁兩個轉角要各分一半，所以不能到 0.5。
const TURN := 0.45
## 漩渦一步轉多少弧度、最裡面停在離中心幾格
const SWIRL_STEP := 0.1
const SWIRL_CORE := 1.0
## 漩渦外圈有多方：2 是正圓，越大越方。外圈要貼著旁邊的零件，裡面才慢慢變圓。
const ROUND_POWER := 2.0
const SWIRL_POWER := 5.2
const BOX_POWER := 9.0
## 漩渦正中間那條 S 彎多大、切成幾段
const CORE_BULGE := 1.5
const CORE_STEPS := 10
## 圖案那一塊多大，圖案在裡面多寬、離左邊多遠
const PICTURE_SIZE := Vector2i(9, 8)
const PICTURE_WIDTH := 6.2
const PICTURE_LEFT := 1.45
## 圖案底下進去和出來的缺口多寬
const GATE_WIDTH := 0.76


## 直的一上一下。從左邊進，is_from_top 是從上面還是下面進。
static func comb(size: Vector2i, is_from_top: bool) -> PackedVector3Array:
	var cells := PackedVector3Array()
	var top := float(size.y - 1)
	var is_at_top := is_from_top
	for column: int in range(size.x):
		cells.append(Vector3(column, top if is_at_top else 0.0, TURN))
		is_at_top = not is_at_top
		cells.append(Vector3(column, top if is_at_top else 0.0, TURN))
	return cells


## 橫的一來一回往上疊，從左下角進。列數要是奇數才會從右上角出來。
static func snake(size: Vector2i) -> PackedVector3Array:
	var cells := PackedVector3Array()
	var right := float(size.x - 1)
	for row: int in range(size.y):
		var is_rightward := row % 2 == 0
		cells.append(Vector3(0.0 if is_rightward else right, row, TURN))
		cells.append(Vector3(right if is_rightward else 0.0, row, TURN))
	return cells


## 亂折，steps 是 MazeBook 裡的一條路。整條寬的從左下角進，其他的從左上角進，都從右上角出來。
static func tangle(size: Vector2i, steps: String) -> PackedVector3Array:
	var is_wide := size.x == MazeBand.COLUMNS
	var here := Vector3(0.0, 0.0 if is_wide else float(size.y - 1), TURN)
	var cells := PackedVector3Array([here])
	var before := ""
	for step: String in steps:
		if step != before and not before.is_empty():
			cells.append(here)
		before = step
		here += _way(step)
	cells.append(here)
	return cells


## 兩條臂的漩渦，佔 across×across 格：左下角進、右上角出。power 越大外圈越方。
static func swirl(across: int, power: float) -> PackedVector3Array:
	var widest := float(across - 1) * 0.5
	var arm := PackedVector3Array()
	var turned := 0.0
	# 每轉半圈往裡一格，兩條臂剛好隔一格
	while widest - turned / PI >= SWIRL_CORE:
		arm.append(_swirl_point(widest, turned, power))
		turned += SWIRL_STEP
	var middle := Vector3(widest, widest, 0.0)
	var cells := PackedVector3Array([Vector3(0.0, 0.0, TURN)])
	for point: Vector3 in arm:
		cells.append(middle + point)
	for point: Vector3 in _core(arm):
		cells.append(middle + point)
	for index: int in range(arm.size() - 1, -1, -1):
		cells.append(middle - arm[index])
	cells.append(Vector3(widest * 2.0, widest * 2.0, TURN))
	return cells


## 有圖案的一塊：左下角進，描完圖案從右邊那條直的往上走，右上角出。
static func picture(kind: StringName, rng: RandomNumberGenerator) -> PackedVector3Array:
	var right := float(PICTURE_SIZE.x - 1)
	var top := float(PICTURE_SIZE.y - 1)
	var outline := PieceCatalog.outline(kind, rng)
	var tall := top - 1.0
	var stem := PICTURE_LEFT + outline[outline.size() - 1].x * PICTURE_WIDTH + GATE_WIDTH
	var tip := PieceCatalog.TIP_RADIUS / CELL
	# 先照「右下角進、左上角出」畫，再左右翻過來
	var cells := PackedVector3Array(
		[Vector3(right, 0.0, TURN), Vector3(stem, 0.0, TURN), Vector3(stem, 1.0, tip)]
	)
	for corner: Vector3 in outline:
		var across := PICTURE_LEFT + corner.x * PICTURE_WIDTH
		cells.append(Vector3(across, 1.0 + corner.y * tall, corner.z / CELL))
	cells.append(Vector3(0.0, 1.0, TURN))
	cells.append(Vector3(0.0, top, TURN))
	return flipped_across(cells, PICTURE_SIZE.x)


static func flipped_across(cells: PackedVector3Array, columns: int) -> PackedVector3Array:
	var flipped := PackedVector3Array()
	for cell: Vector3 in cells:
		flipped.append(Vector3(float(columns - 1) - cell.x, cell.y, cell.z))
	return flipped


static func flipped_down(cells: PackedVector3Array, rows: int) -> PackedVector3Array:
	var flipped := PackedVector3Array()
	for cell: Vector3 in cells:
		flipped.append(Vector3(cell.x, float(rows - 1) - cell.y, cell.z))
	return flipped


static func moved(cells: PackedVector3Array, by_cells: Vector2i) -> PackedVector3Array:
	var shifted := PackedVector3Array()
	for cell: Vector3 in cells:
		shifted.append(cell + Vector3(by_cells.x, by_cells.y, 0.0))
	return shifted


static func _way(step: String) -> Vector3:
	match step:
		"U":
			return Vector3.UP
		"D":
			return Vector3.DOWN
		"L":
			return Vector3.LEFT
		_:
			return Vector3.RIGHT


## 進來的那條臂轉了 turned 弧度之後在哪裡，從正中間算起。
static func _swirl_point(widest: float, turned: float, power: float) -> Vector3:
	var radius := widest - turned / PI
	var squareness := clampf((radius - 1.2) / widest, 0.0, 1.0)
	var bend := lerpf(ROUND_POWER, power, pow(squareness, 1.3))
	var way := Vector2.from_angle(PI - turned)
	var stretch := pow(pow(absf(way.x), bend) + pow(absf(way.y), bend), 1.0 / bend)
	return Vector3(way.x, way.y, 0.0) * radius / stretch


## 正中間用一條平滑的 S 把兩條臂接起來。
static func _core(arm: PackedVector3Array) -> PackedVector3Array:
	var last := arm[arm.size() - 1]
	var pull := (last - arm[arm.size() - 2]).normalized() * CORE_BULGE
	var curve := PackedVector3Array()
	for step: int in range(1, CORE_STEPS):
		var part := float(step) / float(CORE_STEPS)
		curve.append(last.bezier_interpolate(last + pull, -last - pull, -last, part))
	return curve
