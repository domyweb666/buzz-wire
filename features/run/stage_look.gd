class_name StageLook
extends RefCounted
## 場景的底子：底色、鏡頭、洞洞板和影子共用的材質、誰畫在誰前面。
## 跟規則無關，只管好不好看。
##
## 整個場景都是平塗的：沒有燈、沒有即時陰影、沒有後製，顏色直接就是設計稿上的顏色。
## 顏色和大小照 .vibe/設計稿/機關/ 和 洞洞板/，設計稿寬 390 對到這裡的 10.8 公尺。

const WALL_SHADER := preload("res://features/run/pegboard.gdshader")
const WALL_COLOR := Color("3c6a6f")
## 1 公尺在畫面上永遠是這麼多像素（720 寬的畫面看得到 10.8 公尺），視窗變大只會多看到一點
const PIXELS_PER_METER := 200.0 / 3.0
## 設計稿的 1 像素在畫面上是幾公尺。底座、孔、木棒、機關這些照設計稿大小畫的用這個。
const SCREEN_PIXEL := 10.8 / 390.0
## 鐵絲還沒縮小時的 1 像素。跟著鐵絲一起縮小的東西（圓環、鐵絲的影子）才用這個。
const DESIGN_PIXEL := 7.2 / 390.0
## 開局時畫面下緣在哪個高度。木桌面從這裡往上畫，鐵絲的起點在它上面。
const VIEW_BOTTOM_Y := -3.9
## 鏡頭離鐵絲的平面多遠，和最遠看到哪裡。鏡頭沒有透視，只要東西不被切掉就好。
const CAMERA_DISTANCE := 10.0
const CAMERA_FAR := 20.0
## 橫的東西（桌面、木棒）一律畫這麼長，再寬的螢幕也看不到頭
const WIDEST_VIEW := 60.0
const WALL_DEPTH := -4.0
## 影子帶子的兩邊離牆多近，中心線再高多少
const SHADOW_DEPTH := -3.95
const SHADOW_RIDGE := 0.4
## 影子帶子的一半寬，要蓋得住整圈暈開的邊
const SHADOW_HALF_WIDTH := 0.24
## 光從左上來，影子往右下偏這麼多
const SHADOW_OFFSET := Vector2(7.0, -11.0) * DESIGN_PIXEL

## 誰畫在誰前面，數字大的在前面。全部都不看深度，只照這個順序。
const LAYER_BRACKET := 1
const LAYER_RING_BACK := 2
const LAYER_WIRE := 3
const LAYER_MARK := 4
## 「最佳」小標籤的底和字。蓋得住鐵絲，蓋不住環的前半圈。
const LAYER_TAG := 5
const LAYER_TAG_TEXT := 6
const LAYER_RING_FRONT := 7
const LAYER_BASE := 8
## 機關整個疊在鐵絲和環上面：影子、軌跡和軌道、會動的、蓋在最外面的零件
const LAYER_HAZARD_SHADOW := 9
const LAYER_HAZARD_BACK := 10
const LAYER_HAZARD := 11
const LAYER_HAZARD_FRONT := 12
const LAYER_SPARKS := 13

static var _wall_paint: ShaderMaterial


static func add_backdrop(stage: Node3D) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = WALL_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)


## 正面鏡頭：左右不變，上下和看得到多高由 Game 管。
static func add_camera(stage: Node3D) -> Camera3D:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = CAMERA_FAR
	camera.position.z = CAMERA_DISTANCE
	stage.add_child(camera)
	return camera


## 畫面這麼大（像素）時，鏡頭看得到多寬多高（公尺）。視窗縮到最小時大小會是零，鏡頭不收零。
static func view_size(canvas_size: Vector2) -> Vector2:
	return canvas_size.max(Vector2.ONE) / PIXELS_PER_METER


## 洞洞板的材質。牆、鐵絲的影子、環的影子要用同一份，捲動才會永遠對在一起。
static func wall_paint() -> ShaderMaterial:
	if _wall_paint == null:
		_wall_paint = ShaderMaterial.new()
		_wall_paint.shader = WALL_SHADER
	return _wall_paint


static func new_paint(shader: Shader, layer: int) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = shader
	paint.render_priority = layer
	return paint


## 沿著 points 的一條影子，已經往右下偏好了。points 是投影子的東西的中心線。
static func new_shadow(points: PackedVector3Array) -> MeshInstance3D:
	var shadow := MeshInstance3D.new()
	shadow.mesh = WireMesh.build_shadow(points, SHADOW_HALF_WIDTH, SHADOW_RIDGE)
	shadow.material_override = wall_paint()
	shadow.position = Vector3(SHADOW_OFFSET.x, SHADOW_OFFSET.y, SHADOW_DEPTH)
	return shadow


## 一片正對鏡頭的板子，area 是它蓋住的範圍（公尺）。畫什麼由 paint 決定。
static func new_board(area: Rect2, paint: Material) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = area.size
	quad.center_offset = Vector3(area.get_center().x, area.get_center().y, 0.0)
	var board := MeshInstance3D.new()
	board.mesh = quad
	board.material_override = paint
	return board
