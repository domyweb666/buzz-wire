class_name MazeBand
extends RefCounted
## 迷宮的一層：橫的佔滿 15 格，由一到三塊零件拼成。從左下角進、右上角出。
##
## 下一層左右翻過來接，所以整條鐵絲會左右左右一路往上。

const COLUMNS := 15
## 開局那一層固定是整排梳子：直的一上一下，滾輪橫著掃過去才躲得開
const FIRST_ROWS := 6
## 整條寬的亂折和梳子各有幾種高度
const TANGLE_ROWS: Array[int] = [3, 4, 5]
const COMB_ROWS: Array[int] = [6, 7, 8]
const SNAKE_ROWS := 3
const SMALL_SWIRL := 7
const SWIRLS: Array[int] = [7, 9, 11]
## 旁邊那塊是梳子的機會，其他是亂折
const SIDE_COMB_CHANCE := 0.45


## 一塊零件，座標已經是這一層的格子。
class Part:
	extends RefCounted
	var kind: StringName = &""
	var cells := PackedVector3Array()
	## 亂折是 MazeBook 裡的哪一條路：寬、高、第幾條。其他零件用不到。
	var book_spot := Vector3i.ZERO
	## 佔哪些格子
	var area := Rect2i()


var layout: StringName = &""
var rows := 0
var parts: Array[Part] = []


## 開局的那一層。
static func first() -> MazeBand:
	var band := MazeBand.new()
	band.layout = &"comb"
	band._add_comb(Rect2i(0, 0, COLUMNS, FIRST_ROWS), false)
	return band


## 抽從第 meters 公尺開始的那一層，跟上一層 before 的排法不一樣，迷宮才不會看起來都一樣。
static func pick(rng: RandomNumberGenerator, before: StringName, meters: float) -> MazeBand:
	var chances := DifficultyCurve.layout_chances(meters)
	var names: Array[StringName] = []
	var weights := PackedFloat32Array()
	for choice: StringName in chances:
		if choice != before:
			names.append(choice)
			weights.append(chances[choice])
	return laid_out(names[rng.rand_weighted(weights)], rng)


static func laid_out(name: StringName, rng: RandomNumberGenerator) -> MazeBand:
	var band := MazeBand.new()
	band.layout = name
	match name:
		&"swirl", &"box":
			band._lay_swirl(rng, name == &"box")
		&"twins":
			band._lay_twins()
		&"picture":
			var kind := PieceCatalog.UPRIGHT_KINDS[rng.randi_range(0, 2)]
			var size := MazeModules.PICTURE_SIZE
			band._add(kind, Rect2i(Vector2i.ZERO, size), MazeModules.picture(kind, rng))
			band._add_side(size.x, size.y, rng)
		&"comb":
			var tall := COMB_ROWS[rng.randi_range(0, COMB_ROWS.size() - 1)]
			band._add_comb(Rect2i(0, 0, COLUMNS, tall), false)
		&"tangle":
			var wide := Vector2i(COLUMNS, TANGLE_ROWS[rng.randi_range(0, TANGLE_ROWS.size() - 1)])
			band._add_tangle(Rect2i(Vector2i.ZERO, wide), rng)
		_:
			var low := Vector2i(COLUMNS, SNAKE_ROWS)
			band._add(PieceCatalog.SNAKE, Rect2i(Vector2i.ZERO, low), MazeModules.snake(low))
	return band


## 一個漩渦（或回字），旁邊一塊梳子或亂折。
func _lay_swirl(rng: RandomNumberGenerator, is_box: bool) -> void:
	var across := SWIRLS[rng.randi_range(0, SWIRLS.size() - 1)]
	var power := MazeModules.BOX_POWER if is_box else MazeModules.SWIRL_POWER
	var kind := PieceCatalog.BIG_SPIRAL if across > SMALL_SWIRL else PieceCatalog.SPIRAL
	if is_box:
		kind = PieceCatalog.BOX
	_add(kind, Rect2i(0, 0, across, across), MazeModules.swirl(across, power))
	_add_side(across, across, rng)


## 兩個小漩渦：第一個往上繞出來，第二個往下繞，再從最右邊走上去。
func _lay_twins() -> void:
	var across := SMALL_SWIRL
	var first_swirl := MazeModules.swirl(across, MazeModules.SWIRL_POWER)
	_add(PieceCatalog.SPIRAL, Rect2i(0, 0, across, across), first_swirl)
	var second := MazeModules.flipped_down(first_swirl, across)
	second.append(Vector3(across, 0.0, MazeModules.TURN))
	second.append(Vector3(across, across - 1, MazeModules.TURN))
	_add(PieceCatalog.SPIRAL, Rect2i(across, 0, across + 1, across), second)


## 左邊那塊從右上角出來，所以旁邊這塊從左上角進、右上角出。
func _add_side(left: int, tall: int, rng: RandomNumberGenerator) -> void:
	var area := Rect2i(left, 0, COLUMNS - left, tall)
	if rng.randf() < SIDE_COMB_CHANCE:
		_add_comb(area, true)
	else:
		_add_tangle(area, rng)


func _add_comb(area: Rect2i, is_from_top: bool) -> void:
	_add(PieceCatalog.COMB, area, MazeModules.comb(area.size, is_from_top))


func _add_tangle(area: Rect2i, rng: RandomNumberGenerator) -> void:
	var choices := MazeBook.PATHS[area.size]
	var picked := rng.randi_range(0, choices.size() - 1)
	var steps: String = choices[picked]
	_add(PieceCatalog.TANGLE, area, MazeModules.tangle(area.size, steps))
	parts[parts.size() - 1].book_spot = Vector3i(area.size.x, area.size.y, picked)


func _add(kind: StringName, area: Rect2i, cells: PackedVector3Array) -> void:
	var part := Part.new()
	part.kind = kind
	part.area = area
	part.cells = MazeModules.moved(cells, area.position)
	parts.append(part)
	rows = maxi(rows, area.end.y)
