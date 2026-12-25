class_name BadgeArt
extends RefCounted
## 成就徽章：一個圓牌，中間是數字或小圖。造型的小圖跟遊戲裡的鐵絲用同一套畫法做出來。

const GOT_RIM := Color("8a5c18")
const GOT_RING := Color("f5c04a")
const GOT_FACE := Color("f9e3b4")
const GOT_INK := Color("5a3210")
const LOCKED_RIM := Color("1c3d44")
const LOCKED_RING := Color("4f777b")
const LOCKED_FACE := Color("2a5057")
const LOCKED_INK := Color("7fa3a5")
const SHADOW := Color(0.043, 0.125, 0.149, 0.45)
const SHADOW_DROP := 0.067
const RING_PART := 0.947
const FACE_PART := 0.833
## 小圖的座標照半徑 30 的圓牌寫，跟設計稿一樣
const ART_RADIUS := 30.0
## 造型縮到離正中間最遠這麼遠
const WIRE_REACH := 17.0
const WIRE_WIDTH := 2.6
const RING_STEPS := 40
const ARROW_STEPS := 28

## 寫數字的徽章：字，和字級是半徑的幾成
const NUMBER_TEXTS: Dictionary[StringName, String] = {
	&"10": "10",
	&"25": "25",
	&"50": "50",
	&"100": "100",
	&"200": "200",
	&"400": "400",
	&"near": "-20",
	&"km": "1km",
}
const SHORT_TEXT_PART := 0.733
const LONG_TEXT_PART := 0.6
## 畫成鐵絲的徽章
const WIRE_IDS: Array[StringName] = [
	PieceCatalog.CAT,
	PieceCatalog.CROWN,
	PieceCatalog.HEART,
	PieceCatalog.SPIRAL,
	PieceCatalog.BIG_SPIRAL,
]
const WIRE_SEED := 1
## 螺旋的徽章用幾格的漩渦。遊戲裡大的有 9 和 11 格，縮進圓牌會糊成一團，所以小一號。
const BADGE_SWIRL := 5
const BADGE_BIG_SWIRL := 7
## 有圖案的造型頭兩個、尾兩個轉折點是進來和出去的路，徽章不畫
const PICTURE_APPROACH_CORNERS := 2
const PICTURE_LEAVE_CORNERS := 2

const BOLT: Array[Vector2] = [
	Vector2(1.15, -15.5),
	Vector2(-9.2, 1.7),
	Vector2(-1.15, 1.7),
	Vector2(-4.6, 15.5),
	Vector2(9.2, -4.0),
	Vector2(1.15, -4.0),
	Vector2(5.75, -15.5),
]

## 每種造型的點只算一次。成就頁一次要畫十八個，不能每一格重算。
static var _wires: Dictionary[StringName, PackedVector2Array] = {}


## 畫一個徽章。is_got 是拿到了沒，沒拿到的是暗的。
static func draw_badge(
	canvas: CanvasItem, id: StringName, center: Vector2, radius: float, is_got: bool, font: Font
) -> void:
	var rim := GOT_RIM if is_got else LOCKED_RIM
	var ring := GOT_RING if is_got else LOCKED_RING
	var face := GOT_FACE if is_got else LOCKED_FACE
	var ink := GOT_INK if is_got else LOCKED_INK
	_disc(canvas, center + Vector2(0.0, radius * SHADOW_DROP), radius, SHADOW)
	_disc(canvas, center, radius, rim)
	_disc(canvas, center, radius * RING_PART, ring)
	_disc(canvas, center, radius * FACE_PART, face)
	if NUMBER_TEXTS.has(id):
		_draw_number(canvas, NUMBER_TEXTS[id], center, radius, ink, font)
		return
	var zoom := radius / ART_RADIUS
	if WIRE_IDS.has(id):
		var place := Transform2D(0.0, Vector2(zoom, zoom), 0.0, center)
		_draw_line(canvas, place * _wire_of(id), ink, WIRE_WIDTH * zoom)
		return
	_draw_symbol(canvas, id, center, zoom, ink)


static func _draw_number(
	canvas: CanvasItem, text: String, center: Vector2, radius: float, ink: Color, font: Font
) -> void:
	var part := SHORT_TEXT_PART if text.length() <= 2 else LONG_TEXT_PART
	var font_size := roundi(radius * part)
	HudStyle.write(canvas, font, text, center, font_size, ink, HORIZONTAL_ALIGNMENT_CENTER)


static func _draw_symbol(
	canvas: CanvasItem, id: StringName, center: Vector2, zoom: float, ink: Color
) -> void:
	match id:
		&"all":
			_draw_dots(canvas, center, zoom, ink)
		&"close":
			# 鐵絲貼著環的下緣
			_draw_ring_on_wire(canvas, center, zoom, ink, Vector3(4.0, -5.0, 12.0))
		&"clean":
			_draw_ring_on_wire(canvas, center, zoom, ink, Vector3(0.0, 0.0, 13.0))
		&"early":
			var place := Transform2D(0.0, Vector2(zoom, zoom), 0.0, center)
			_draw_solid(canvas, place * PackedVector2Array(BOLT), ink)
		&"again":
			_draw_again(canvas, center, zoom, ink)
		_:
			push_error("BadgeArt：沒有這個徽章 %s" % id)


## 九種造型都走過：九個點排成一塊。
static func _draw_dots(canvas: CanvasItem, center: Vector2, zoom: float, ink: Color) -> void:
	for column: int in range(-1, 2):
		for row: int in range(-1, 2):
			_disc(canvas, center + Vector2(column, row) * 10.0 * zoom, 3.6 * zoom, ink)


## 橫的鐵絲穿過直的環。heights 是鐵絲的高度、環的正中間的高度、環的長半徑。
static func _draw_ring_on_wire(
	canvas: CanvasItem, center: Vector2, zoom: float, ink: Color, heights: Vector3
) -> void:
	var wire := PackedVector2Array([Vector2(-16.0, heights.x), Vector2(16.0, heights.x)])
	var ring := PackedVector2Array()
	for step: int in range(RING_STEPS + 1):
		var angle := TAU * float(step) / float(RING_STEPS)
		ring.append(Vector2(cos(angle) * 6.0, heights.y + sin(angle) * heights.z))
	var place := Transform2D(0.0, Vector2(zoom, zoom), 0.0, center)
	_draw_line(canvas, place * wire, ink, 4.0 * zoom)
	_draw_line(canvas, place * ring, ink, 3.0 * zoom)


## 轉一圈的箭頭。
static func _draw_again(canvas: CanvasItem, center: Vector2, zoom: float, ink: Color) -> void:
	var arc := PackedVector2Array()
	for step: int in range(ARROW_STEPS + 1):
		var angle := lerpf(-0.4, -TAU + 0.4, float(step) / float(ARROW_STEPS))
		arc.append(Vector2(cos(angle), sin(angle)) * 13.0 + Vector2(0.0, 1.0))
	var place := Transform2D(0.0, Vector2(zoom, zoom), 0.0, center)
	_draw_line(canvas, place * arc, ink, 3.4 * zoom)
	var head := PackedVector2Array([Vector2(16, -13), Vector2(16, -1), Vector2(4, -1)])
	_draw_solid(canvas, place * head, ink)


static func _wire_of(kind: StringName) -> PackedVector2Array:
	if not _wires.has(kind):
		_wires[kind] = _build_wire(kind)
	return _wires[kind]


## 用遊戲的造型做一塊，縮進圓牌裡。
static func _build_wire(kind: StringName) -> PackedVector2Array:
	var pen := PiecePen.new()
	for cell: Vector3 in _wire_cells(kind):
		pen.to(cell)
	var wire := PackedVector2Array()
	for point: Vector3 in LevelShape.build(pen.fitted_corners()):
		# 畫面的 y 是往下的，所以反過來
		wire.append(Vector2(point.x, -point.y))
	if wire.is_empty():
		push_error("BadgeArt：%s 的圖做不出來" % kind)
		return wire
	return _shrunk(wire)


static func _wire_cells(kind: StringName) -> PackedVector3Array:
	if PieceCatalog.UPRIGHT_KINDS.has(kind):
		var rng := RandomNumberGenerator.new()
		rng.seed = WIRE_SEED
		var cells := MazeModules.picture(kind, rng)
		return cells.slice(PICTURE_APPROACH_CORNERS, cells.size() - PICTURE_LEAVE_CORNERS)
	var across := BADGE_BIG_SWIRL if kind == PieceCatalog.BIG_SPIRAL else BADGE_SWIRL
	var swirl := MazeModules.swirl(across, MazeModules.ROUND_POWER)
	# 頭尾兩點是方塊的角落，拿掉才是圓的
	return swirl.slice(1, swirl.size() - 1)


static func _shrunk(wire: PackedVector2Array) -> PackedVector2Array:
	var bounds := Rect2(wire[0], Vector2.ZERO)
	for point: Vector2 in wire:
		bounds = bounds.expand(point)
	var zoom := WIRE_REACH * 2.0 / maxf(bounds.size.x, bounds.size.y)
	var place := Transform2D(0.0, Vector2(zoom, zoom), 0.0, -bounds.get_center() * zoom)
	return place * wire


static func _disc(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_circle(center, radius, color, true, -1.0, true)


## 填滿的多邊形邊緣會有鋸齒，沿著邊再描一條細線蓋掉。
static func _draw_solid(canvas: CanvasItem, corners: PackedVector2Array, color: Color) -> void:
	canvas.draw_colored_polygon(corners, color)
	corners.append(corners[0])
	canvas.draw_polyline(corners, color, 1.5, true)


## 兩頭是圓的線。
static func _draw_line(
	canvas: CanvasItem, points: PackedVector2Array, color: Color, width: float
) -> void:
	if points.size() < 2:
		return
	canvas.draw_polyline(points, color, width, true)
	_disc(canvas, points[0], width * 0.5, color)
	_disc(canvas, points[points.size() - 1], width * 0.5, color)
