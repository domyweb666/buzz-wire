class_name RecordMark
extends RefCounted
## 破紀錄線：鐵絲上一小段變成金色，旁邊寫「最佳」，用小箭頭指著。走過箭頭就破紀錄。
##
## 純裝飾，不參與判定。鐵絲會來回折，橫過整個畫面的線會切到好幾段，所以只標鐵絲上的那一段。

## 金色那一段有多長。破紀錄的地方在正中間，太靠近這一塊的頭尾才會偏一邊。
const LENGTH := 0.6
const SAMPLE_METERS := 0.02
const TEXT := "最佳"
const TEXT_SIZE := 30
## 字的 1 像素是幾公尺，跟畫面一樣
const TEXT_PIXEL := 1.0 / StageLook.PIXELS_PER_METER
const TEXT_OUTLINE := 8
## 字的中心離鐵絲多遠
const TEXT_AWAY := 0.74
## 箭頭的尖端和尾巴離鐵絲中心多遠、尾巴一半寬、外框多粗。跟鐵絲分開，才不會像鐵絲變粗。
const ARROW_TIP := 0.15
const ARROW_TAIL := 0.34
const ARROW_HALF_WIDTH := 0.11
const ARROW_OUTLINE := 0.035
## 字的中心離左右正中間最遠可以到這裡，再過去會被畫面切掉
const TEXT_EDGE_X := 2.8
const TEXT_COLOR := Color("ffc94d")
const TEXT_OUTLINE_COLOR := Color("1b3f46")
## 銅線偏粉，金色要黃得很明顯才分得出來
const LINE_COLOR := Color("3a2206")
const GOLD_COLOR := Color("ffb300")
const LIGHT_COLOR := Color("fff27a")


## path 只有這一塊鐵絲，mark_meters 從這一塊的頭算起。
static func build(path: WirePath, mark_meters: float) -> Node3D:
	var holder := Node3D.new()
	var section := _section(path, mark_meters)
	holder.add_child(_new_gold_wire(section))
	var text := _new_text(path, mark_meters)
	holder.add_child(text)
	var mark := path.point_at(mark_meters)
	_add_arrow(holder, mark, (text.position - mark).normalized())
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


## 從字那一邊指著鐵絲的小箭頭，深色外框在下面。跟字一樣在鐵絲和環的後面。
static func _add_arrow(holder: Node3D, mark: Vector3, away: Vector3) -> void:
	var side := away.cross(Vector3.BACK)
	for is_outline: bool in [true, false]:
		var spare := ARROW_OUTLINE if is_outline else 0.0
		var tail := mark + away * (ARROW_TAIL + spare)
		# 尖端比較尖，外框要多往前一點看起來才一樣粗
		var corners := PackedVector3Array(
			[
				mark + away * (ARROW_TIP - spare * 1.4),
				tail + side * (ARROW_HALF_WIDTH + spare * 1.4),
				tail - side * (ARROW_HALF_WIDTH + spare * 1.4),
			]
		)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = corners
		var arrow := MeshInstance3D.new()
		var shape := ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		arrow.mesh = shape
		arrow.material_override = _new_arrow_paint(is_outline)
		holder.add_child(arrow)


static func _new_arrow_paint(is_outline: bool) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# 半透明的東西才照順序畫，不然會畫到牆的影子後面
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.no_depth_test = true
	paint.albedo_color = TEXT_OUTLINE_COLOR if is_outline else TEXT_COLOR
	paint.render_priority = StageLook.LAYER_BRACKET - (1 if is_outline else 0)
	return paint


static func _new_text(path: WirePath, mark_meters: float) -> Label3D:
	var text := Label3D.new()
	text.text = TEXT
	text.font = HudStyle.bold_font()
	text.font_size = TEXT_SIZE
	text.pixel_size = TEXT_PIXEL
	text.outline_size = TEXT_OUTLINE
	text.outline_modulate = TEXT_OUTLINE_COLOR
	text.modulate = TEXT_COLOR
	# 字在鐵絲和環的後面，不會擋住「有沒有貼到」
	text.render_priority = StageLook.LAYER_BRACKET
	text.outline_render_priority = StageLook.LAYER_BRACKET - 1
	text.position = _text_spot(path, mark_meters)
	return text


## 字放在鐵絲的哪一側：離這一塊鐵絲比較遠的那一側。
static func _text_spot(path: WirePath, mark_meters: float) -> Vector3:
	var mark := path.point_at(mark_meters)
	var away := RingWalk.axis_at(path, mark_meters) * TEXT_AWAY
	var best_spot := mark
	var widest := -1.0
	for side: float in [-1.0, 1.0]:
		var spot := mark + away * side
		spot.x = clampf(spot.x, -TEXT_EDGE_X, TEXT_EDGE_X)
		var room := WireCollision.distance_to_wire(path.points(), spot)
		if room > widest:
			widest = room
			best_spot = spot
	return best_spot
