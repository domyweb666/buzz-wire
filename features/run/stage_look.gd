class_name StageLook
extends RefCounted
## 場景的底子：環境光、金屬反射的東西、後製的光暈、燈、鏡頭，還有幾種共用的材質。
## 跟規則無關，只管好不好看。
##
## 背景、機台、起點、火花各有自己的檔案，由 StageScenery 組起來。
## 環的樣子在 RingController，字在 Hud。

const BACKGROUND_COLOR := Color(0.015, 0.016, 0.03)
const AMBIENT_COLOR := Color(0.32, 0.34, 0.46)
const AMBIENT_ENERGY := 0.5
## 鏡頭正對著鐵絲的平面，看得到這麼多公尺（寬、高）。畫面是 720×1280 像素，所以 1 公尺是 100 像素。
const VIEW_SIZE := Vector2(7.2, 12.8)
## 開局時畫面下緣在哪個高度。機台從這裡往上畫，鐵絲的起點在它上面。
const VIEW_BOTTOM_Y := -2.2
## 鏡頭離鐵絲的平面多遠。鏡頭沒有透視，這個數字只要夠遠、東西不被切掉就好。
const CAMERA_DISTANCE := 10.0
## 亮的東西往外暈開多少。門檻以上的亮度才會暈，所以只有鐵絲的高光、燈、火花會發光。
const GLOW_INTENSITY := 0.85
const GLOW_BLOOM := 0.03
const GLOW_THRESHOLD := 0.95
## 主燈從左前上方打下來，在每一段鐵絲上留一條固定位置的高光
const KEY_LIGHT_TILT := Vector3(-38.0, 28.0, 0.0)
const KEY_LIGHT_ENERGY := 0.8
const WIRE_COLOR := Color(0.93, 0.95, 1.0)
## 越小越像鏡子
const WIRE_ROUGHNESS := 0.16
## 鐵絲自己發一點點光：就算某一段剛好反射到暗的地方，也不會暗到看不見
const WIRE_SELF_GLOW := 0.06


static func add_backdrop(stage: Node3D) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = BACKGROUND_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = AMBIENT_COLOR
	environment.ambient_light_energy = AMBIENT_ENERGY
	# 背景還是純色，全景圖只拿來給金屬反射
	environment.sky = StudioSky.build()
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = GLOW_INTENSITY
	environment.glow_bloom = GLOW_BLOOM
	environment.glow_hdr_threshold = GLOW_THRESHOLD
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var world := WorldEnvironment.new()
	world.environment = environment
	stage.add_child(world)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = KEY_LIGHT_TILT
	key_light.light_energy = KEY_LIGHT_ENERGY
	stage.add_child(key_light)


## 正面鏡頭：左右和大小不變，上下由 Game 跟著環移。
static func add_camera(stage: Node3D) -> Camera3D:
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = VIEW_SIZE.y
	var seen := view_rect()
	camera.position = Vector3(seen.get_center().x, seen.get_center().y, CAMERA_DISTANCE)
	stage.add_child(camera)
	return camera


## 開局時鏡頭在鐵絲的平面上看得到的範圍（公尺）。左右的正中間是 x = 0。
static func view_rect() -> Rect2:
	return Rect2(Vector2(-VIEW_SIZE.x * 0.5, VIEW_BOTTOM_Y), VIEW_SIZE)


## 鍍鉻的鐵絲。
static func chrome_wire() -> StandardMaterial3D:
	var material := steel(WIRE_COLOR, WIRE_ROUGHNESS)
	material.emission_enabled = true
	material.emission = WIRE_COLOR
	material.emission_energy_multiplier = WIRE_SELF_GLOW
	return material


## 會反光的金屬。
static func steel(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 1.0
	material.roughness = roughness
	return material


## 不反光的烤漆或橡膠。
static func matte(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


## 跟畫面一樣寬、用 shader 畫的一片板子，從開局時的畫面下緣往上 height 這麼高（公尺）。
static func new_painted_strip(shader: Shader, height: float) -> MeshInstance3D:
	var seen := view_rect()
	var strip := Rect2(seen.position, Vector2(seen.size.x, height))
	var quad := QuadMesh.new()
	quad.size = strip.size
	var material := ShaderMaterial.new()
	material.shader = shader
	var board := MeshInstance3D.new()
	board.mesh = quad
	board.material_override = material
	board.position = Vector3(strip.get_center().x, strip.get_center().y, 0.0)
	# shader 要知道這片板子的大小，才能用公尺來畫
	material.set_shader_parameter("strip_size", strip.size)
	return board


## 一根直立的圓柱，底在 foot、頂在 foot 上面 height。
static func new_column(
	foot: Vector3, height: float, radius: float, material: Material
) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	var column := MeshInstance3D.new()
	column.mesh = cylinder
	column.material_override = material
	column.position = foot + Vector3(0.0, height * 0.5, 0.0)
	return column
