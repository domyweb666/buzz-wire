class_name RecordMark
extends RefCounted
## 破紀錄線：鐵絲上一小段變成金色，旁邊貼一張寫著「最佳」的小標籤。走過金色那段就破紀錄。
##
## 純裝飾，不參與判定。迷宮塞滿了鐵絲，旁邊沒有空地，所以標籤疊在鐵絲上面、環的下面，
## 位置挑蓋到最少鐵絲的地方，而且不蓋到金色那一段。

## 金色那一段有多長。破紀錄的地方在正中間，太靠近這一塊的頭尾才會偏一邊。
const LENGTH := 0.6
const SAMPLE_METERS := 0.02
const TEXT := "最佳"
## 字放大兩倍做再縮小，手機的畫面比較細才不會糊
const TEXT_SIZE := 42
const TEXT_PIXEL := 0.5 / StageLook.PIXELS_PER_METER
## 標籤多大、圓角多大（公尺），和底圖的一格是幾公尺
const TAG_SIZE := Vector2(54.0, 30.0) / StageLook.PIXELS_PER_METER
const TAG_CORNER := 8.0 / StageLook.PIXELS_PER_METER
const TAG_TEXEL := 0.5 / StageLook.PIXELS_PER_METER
## 標籤的邊離金色那段的中心線至少這麼遠
const TAG_GAP := 0.14
## 標籤的邊最遠到這裡，再過去會被畫面切掉
const TAG_EDGE_X := 4.9
## 找位置：繞著金色那段看這麼多個方向，每個方向由近到遠看這幾個距離
const DIRECTIONS := 16
const DISTANCES: Array[float] = [0.45, 0.55, 0.65, 0.8, 0.95]
## 看標籤會蓋到多少鐵絲時，沿著鐵絲每隔這麼遠看一個點
const COVER_SAMPLE_METERS := 0.1
## 離金色那段每遠 1 公尺，跟多蓋住幾個點一樣糟
const FAR_COST := 6.0
const TAG_COLOR := Color("173a40")
const TEXT_COLOR := Color("ffc94d")
## 銅線偏粉，金色要黃得很明顯才分得出來
const LINE_COLOR := Color("3a2206")
const GOLD_COLOR := Color("ffb300")
const LIGHT_COLOR := Color("fff27a")

## 標籤的底圖和字型每次都一樣，做一次就好。光是找字型就要十幾毫秒，每局都做會卡一下。
static var _tag_picture: ImageTexture
static var _tag_font: Font


## path 只有這一塊鐵絲，mark_meters 從這一塊的頭算起。
static func build(path: WirePath, mark_meters: float) -> Node3D:
	var holder := Node3D.new()
	var section := _section(path, mark_meters)
	holder.add_child(_new_gold_wire(section))
	var tag := _new_tag()
	tag.position = _tag_spot(path, path.point_at(mark_meters), section)
	holder.add_child(tag)
	return holder


## 金色那一段的點，從判定用的那一串點上取。
static func _section(path: WirePath, mark_meters: float) -> PackedVector3Array:
	var section := WirePath.new()
	var steps := roundi(LENGTH / SAMPLE_METERS)
	var latest_start := maxf(path.end_meters() - LENGTH, 0.0)
	var start := clampf(mark_meters - LENGTH * 0.5, 0.0, latest_start)
	for index: int in range(steps + 1):
		var meters := start + float(index) * SAMPLE_METERS
		section.append_points(PackedVector3Array([path.point_at(meters)]))
	return section.points()


## 跟鐵絲一樣粗，只換顏色。真的變粗會讓人以為環過不去。
static func _new_gold_wire(points: PackedVector3Array) -> MeshInstance3D:
	var paint := StageScenery.new_wire_paint(StageLook.LAYER_MARK)
	paint.set_shader_parameter("line_color", LINE_COLOR)
	paint.set_shader_parameter("body_color", GOLD_COLOR)
	paint.set_shader_parameter("light_color", LIGHT_COLOR)
	var section := MeshInstance3D.new()
	section.mesh = WireMesh.build(points, StageScenery.WIRE_HALF_WIDTH)
	section.material_override = paint
	return section


static func _new_tag() -> Node3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.no_depth_test = true
	paint.albedo_texture = _new_tag_picture()
	paint.render_priority = StageLook.LAYER_TAG
	var tag := StageLook.new_board(Rect2(-TAG_SIZE * 0.5, TAG_SIZE), paint)
	if _tag_font == null:
		_tag_font = HudStyle.bold_font()
	var text := Label3D.new()
	text.text = TEXT
	text.font = _tag_font
	text.font_size = TEXT_SIZE
	text.pixel_size = TEXT_PIXEL
	text.outline_size = 0
	text.modulate = TEXT_COLOR
	text.no_depth_test = true
	text.render_priority = StageLook.LAYER_TAG_TEXT
	tag.add_child(text)
	return tag


## 深色的圓角底，邊緣自己算平滑。
static func _new_tag_picture() -> ImageTexture:
	if _tag_picture != null:
		return _tag_picture
	var cells := Vector2i((TAG_SIZE / TAG_TEXEL).round())
	var corner := TAG_CORNER / TAG_TEXEL
	var straight := Vector2(cells) * 0.5 - Vector2.ONE * corner
	var picture := Image.create_empty(cells.x, cells.y, false, Image.FORMAT_RGBA8)
	for row: int in range(cells.y):
		for column: int in range(cells.x):
			var away := (Vector2(column, row) + Vector2.ONE * 0.5 - Vector2(cells) * 0.5).abs()
			var edge := (away - straight).max(Vector2.ZERO).length() - corner
			picture.set_pixel(column, row, Color(TAG_COLOR, clampf(-edge, 0.0, 1.0)))
	_tag_picture = ImageTexture.create_from_image(picture)
	return _tag_picture


## 標籤的正中間放哪裡：不碰到金色那段，蓋到的鐵絲越少越好，一樣少就挑近的。
static func _tag_spot(path: WirePath, mark: Vector3, gold: PackedVector3Array) -> Vector3:
	var nearby := _wire_near(path, mark)
	var edge_x := TAG_EDGE_X - TAG_SIZE.x * 0.5
	var best_spot := mark
	var lowest_cost := INF
	for direction: int in range(DIRECTIONS):
		var toward := Vector2.from_angle(TAU * float(direction) / float(DIRECTIONS))
		for distance: float in DISTANCES:
			var spot := mark + Vector3(toward.x, toward.y, 0.0) * distance
			spot.x = clampf(spot.x, -edge_x, edge_x)
			if _count_inside(gold, spot, TAG_GAP) > 0:
				continue
			var covered := _count_inside(nearby, spot, WirePath.RADIUS)
			var cost := float(covered) + spot.distance_to(mark) * FAR_COST
			if cost < lowest_cost:
				lowest_cost = cost
				best_spot = spot
	return best_spot


## 標籤有可能蓋到的鐵絲，切成一點一點。
static func _wire_near(path: WirePath, mark: Vector3) -> PackedVector3Array:
	var nearby := PackedVector3Array()
	var farthest := DISTANCES[DISTANCES.size() - 1] + TAG_SIZE.length()
	for index: int in range(ceili(path.end_meters() / COVER_SAMPLE_METERS)):
		var point := path.point_at(float(index) * COVER_SAMPLE_METERS)
		if point.distance_to(mark) < farthest:
			nearby.append(point)
	return nearby


## 標籤放在 spot、四邊各加寬 spare 的話，裡面有幾個點。
static func _count_inside(points: PackedVector3Array, spot: Vector3, spare: float) -> int:
	var reach := TAG_SIZE * 0.5 + Vector2.ONE * spare
	var count := 0
	for point: Vector3 in points:
		if absf(point.x - spot.x) < reach.x and absf(point.y - spot.y) < reach.y:
			count += 1
	return count
