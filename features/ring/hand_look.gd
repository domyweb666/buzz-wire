class_name HandLook
extends MeshInstance3D
## 握著握把的卡通手，整隻半透明。只是樣子，不參與判定。
##
## 這個節點的原點是拳頭中心，握把沿著它的「上下」穿過拳頭，環在上面那一頭。
## 手的形狀、三階明暗、框線都在 hand.gdshader；這裡放顏色、透明度和擺在哪一層。

const HAND_SHADER := preload("res://features/ring/hand.gdshader")
## 整隻手多不透明。越高越像一隻真的手，越低越不搶鐵絲。
const OPACITY := 0.45
const SKIN_LIGHT := Color(1.0, 0.83, 0.66)
const SKIN_MIDDLE := Color(0.95, 0.65, 0.46)
const SKIN_DARK := Color(0.74, 0.4, 0.3)
const CUFF_LIGHT := Color(0.75, 0.88, 1.0)
const CUFF_MIDDLE := Color(0.42, 0.6, 0.86)
const CUFF_DARK := Color(0.25, 0.36, 0.62)
const LINE_COLOR := Color(0.26, 0.1, 0.1)
## 畫手的那片板子，要蓋得住整隻手連框線（相對拳頭中心，公尺）
const BOARD := Rect2(-0.26, -0.52, 0.72, 0.8)
## 板子比握把前面這麼多，手指才會包在握把外面；又要在鐵絲後面，鐵絲才壓得住手
const IN_FRONT_OF_GRIP := 0.07


func _ready() -> void:
	var board := QuadMesh.new()
	board.size = BOARD.size
	board.center_offset = Vector3(BOARD.get_center().x, BOARD.get_center().y, 0.0)
	mesh = board
	var material := ShaderMaterial.new()
	material.shader = HAND_SHADER
	# 半透明的東西裡最先畫，鐵絲和環的光暈才會疊在手上面
	material.render_priority = Material.RENDER_PRIORITY_MIN
	material.set_shader_parameter("skin_light", SKIN_LIGHT)
	material.set_shader_parameter("skin_middle", SKIN_MIDDLE)
	material.set_shader_parameter("skin_dark", SKIN_DARK)
	material.set_shader_parameter("cuff_light", CUFF_LIGHT)
	material.set_shader_parameter("cuff_middle", CUFF_MIDDLE)
	material.set_shader_parameter("cuff_dark", CUFF_DARK)
	material.set_shader_parameter("line_color", LINE_COLOR)
	material.set_shader_parameter("opacity", OPACITY)
	material_override = material
