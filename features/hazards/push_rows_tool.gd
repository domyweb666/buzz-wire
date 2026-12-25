extends SceneTree
## 把 MazeBook 的每一條亂折都試過，印出推桿放在哪幾列過得去。印出來的貼進 push_rows.gd。
## 跑法：godot --headless --path . --script res://features/hazards/push_rows_tool.gd

## 用多快走。斜手機最快是 TiltSteer.TOP_SPEED，這裡抓慢一點，不能逼人全速衝。
const SPEED := 1.35
## 旁邊那塊漩渦的兩種樣子。推桿比 4 格寬的亂折還長，會掃到漩渦最右邊那條，所以要一起試。
const SWIRL_POWERS: Array[float] = [MazeModules.SWIRL_POWER, MazeModules.BOX_POWER]


func _init() -> void:
	for size: Vector2i in MazeBook.PATHS:
		if size.x == MazeBand.COLUMNS:
			continue
		var choices := MazeBook.PATHS[size]
		for index: int in range(choices.size()):
			_try_path(size, index, choices[index])
	quit()


func _try_path(size: Vector2i, index: int, steps: String) -> void:
	var paths: Array[WirePath] = []
	for power: float in SWIRL_POWERS:
		paths.append(_path_of(size, steps, power))
	var rows := PackedInt32Array()
	for row: int in range(1, size.y - 1):
		if _fits(paths, row):
			rows.append(row)
	if not rows.is_empty():
		print("\tVector3i(%d, %d, %d): %s," % [size.x, size.y, index, rows])


## 靠右邊牆的那一塊，連左邊的漩渦一起，跟遊戲裡放的位置一樣。
static func _path_of(size: Vector2i, steps: String, power: float) -> WirePath:
	var pen := PiecePen.new()
	var left := MazeBand.COLUMNS - size.x
	var cells := PackedVector3Array()
	# 漩渦是正方形，高度對不上的左邊是圖案。圖案旁邊的亂折有 6 格寬，推桿掃不到圖案，不用畫。
	if left == size.y:
		cells = MazeModules.swirl(left, power)
	else:
		cells.append(Vector3(float(left) - 1.0, float(size.y - 1), 0.0))
	cells.append_array(MazeModules.moved(MazeModules.tangle(size, steps), Vector2i(left, 0)))
	for cell: Vector3 in cells:
		pen.to(_world(cell))
	# 出口往上多畫一格，走到那裡才算真的離開推桿
	pen.to(_world(Vector3(float(MazeBand.COLUMNS - 1), float(size.y), 0.0)))
	var path := WirePath.new()
	path.append_points(LevelShape.build(pen.fitted_corners()))
	return path


static func _world(cell: Vector3) -> Vector3:
	return Vector3(cell.x - float(MazeBand.COLUMNS - 1) * 0.5, cell.y, cell.z) * MazeModules.CELL


## 只試動得最快的：環可以停下來等，所以慢的推桿一定比快的好過。
func _fits(paths: Array[WirePath], row: int) -> bool:
	var hazard := Hazard.new()
	hazard.kind = Hazard.PUSHER
	hazard.side = 1.0
	hazard.reach = HazardPlan.PUSH_REACH
	hazard.spot = Vector2(0.0, float(row) * MazeModules.CELL)
	hazard.period = HazardPlan.PUSH_PERIODS.y
	for path: WirePath in paths:
		var stretch := PassageCheck.stretch_near(path, hazard, Vector2(0.0, path.end_meters()))
		if not PassageCheck.is_passable(path, stretch, hazard, RingController.INNER_RADIUS, SPEED):
			return false
	return true
