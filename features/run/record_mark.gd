class_name RecordMark
extends RefCounted
## 破紀錄線：鐵絲上一小段變成金色，後面透出金光，旁邊寫「最佳」。走過去就破紀錄。
##
## 純裝飾，不參與判定。鐵絲會來回折，橫過整個畫面的線會切到好幾段，所以只標鐵絲上的那一段。

## 金色那一段有多長，正中間就是破紀錄的地方
const LENGTH := 0.36
const SAMPLE_METERS := 0.02
## 只比鐵絲粗 0.2 像素，剛好蓋住鍍鉻，看不出變粗。真的變粗會讓人以為環過不去。
const COVER_THICKNESS := 0.002
## 金光是一團圓的柔光，邊緣淡到沒有。有硬邊的話會像擋路的東西。
const GLOW_SHADER := preload("res://features/wire/glow_tube.gdshader")
const GLOW_RADIUS := 0.75
const GLOW_STRENGTH := 0.2
const GLOW_FALLOFF := 5.0
## 金光和字都在鐵絲和環的後面，不會擋住「有沒有貼到」
const GLOW_DEPTH := -1.0
const TEXT_DEPTH := -0.45
const TEXT := "最佳"
const TEXT_SIZE := 30
## 字的 1 像素是幾公尺，跟畫面一樣
const TEXT_PIXEL := 0.01
const TEXT_OUTLINE := 8
## 字的中心離鐵絲多遠
const TEXT_AWAY := 0.6
## 字的中心離左右正中間最遠可以到這裡，再過去會蓋到鋼柱
const TEXT_EDGE_X := 2.8
const GOLD := Color(1.0, 0.76, 0.2)
const GLOW_COLOR := Color(1.0, 0.62, 0.1)
const GOLD_GLOW := 0.7


## path 只有這一塊鐵絲，mark_meters 從這一塊的頭算起。
static func build(path: WirePath, mark_meters: float) -> Node3D:
	var holder := Node3D.new()
	var section := _section(path, mark_meters)
	holder.add_child(_new_gold_wire(section))
	holder.add_child(_new_glow(path.point_at(mark_meters)))
	holder.add_child(_new_text(path, mark_meters))
	return holder


## 金色那一段的點，從判定用的那一串點上取。
static func _section(path: WirePath, mark_meters: float) -> PackedVector3Array:
	var section := WirePath.new()
	var steps := roundi(LENGTH / SAMPLE_METERS)
	for index: int in range(steps + 1):
		var meters := mark_meters - LENGTH * 0.5 + float(index) * SAMPLE_METERS
		section.append_points(PackedVector3Array([path.point_at(meters)]))
	return section.points()


static func _new_gold_wire(points: PackedVector3Array) -> MeshInstance3D:
	var tube := MeshInstance3D.new()
	tube.mesh = WireMesh.build(points, WirePath.RADIUS + COVER_THICKNESS)
	tube.material_override = _gold_paint()
	return tube


static func _gold_paint() -> StandardMaterial3D:
	var paint := StageLook.matte(GOLD, 0.4)
	paint.emission_enabled = true
	paint.emission = GOLD
	paint.emission_energy_multiplier = GOLD_GLOW
	return paint


static func _new_glow(mark: Vector3) -> MeshInstance3D:
	var paint := ShaderMaterial.new()
	paint.shader = GLOW_SHADER
	paint.set_shader_parameter("glow_color", GLOW_COLOR)
	paint.set_shader_parameter("strength", GLOW_STRENGTH)
	paint.set_shader_parameter("falloff", GLOW_FALLOFF)
	var ball := SphereMesh.new()
	ball.radius = GLOW_RADIUS
	ball.height = GLOW_RADIUS * 2.0
	var glow := MeshInstance3D.new()
	glow.mesh = ball
	glow.material_override = paint
	glow.position = mark + Vector3(0.0, 0.0, GLOW_DEPTH)
	return glow


static func _new_text(path: WirePath, mark_meters: float) -> Label3D:
	var text := Label3D.new()
	text.text = TEXT
	text.font = HudStyle.bold_font()
	text.font_size = TEXT_SIZE
	text.pixel_size = TEXT_PIXEL
	text.outline_size = TEXT_OUTLINE
	text.outline_modulate = HudStyle.OUTLINE_COLOR
	text.modulate = GOLD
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
	best_spot.z = TEXT_DEPTH
	return best_spot
