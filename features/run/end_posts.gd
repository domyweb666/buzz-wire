class_name EndPosts
extends RefCounted
## 起點的立柱，鐵絲的頭收在上面的黃銅球裡。只是記號，不參與判定。
##
## 柱子比鐵絲顏色深、不鍍鉻，不會被看成鐵絲。放在鐵絲的平面後面。

## 柱腳踩在機台頂面
const FOOT_Y := -0.28
const DEPTH := -0.3
const STEEL_COLOR := Color(0.34, 0.36, 0.45)
const STEEL_ROUGHNESS := 0.38
const BRASS_COLOR := Color(1.0, 0.74, 0.3)
const BRASS_ROUGHNESS := 0.25
const COLLAR_COLOR := Color(0.62, 0.1, 0.08)
const COLLAR_ROUGHNESS := 0.7
const FOOT_RADIUS := 0.13
const FOOT_HEIGHT := 0.1
const POST_RADIUS := 0.065
## 包住鐵絲頭的黃銅球，要比鐵絲的直徑（0.13）大
const KNOB_RADIUS := 0.12
const COLLAR_RADIUS := 0.105
const COLLAR_HEIGHT := 0.07


static func build_start(wire_start: Vector3) -> Node3D:
	var holder := Node3D.new()
	var steel := StageLook.steel(STEEL_COLOR, STEEL_ROUGHNESS)
	var collar := StageLook.matte(COLLAR_COLOR, COLLAR_ROUGHNESS)
	var foot := Vector3(wire_start.x, FOOT_Y, DEPTH)
	var post_height := wire_start.y - FOOT_Y
	holder.add_child(StageLook.new_column(foot, FOOT_HEIGHT, FOOT_RADIUS, steel))
	holder.add_child(StageLook.new_column(foot, post_height, POST_RADIUS, steel))
	var collar_foot := foot + Vector3(0.0, post_height - KNOB_RADIUS - COLLAR_HEIGHT, 0.0)
	holder.add_child(StageLook.new_column(collar_foot, COLLAR_HEIGHT, COLLAR_RADIUS, collar))
	# 鐵絲的頭收在一顆黃銅球裡
	var ball := SphereMesh.new()
	ball.radius = KNOB_RADIUS
	ball.height = KNOB_RADIUS * 2.0
	var knob := MeshInstance3D.new()
	knob.mesh = ball
	knob.material_override = StageLook.steel(BRASS_COLOR, BRASS_ROUGHNESS)
	knob.position = wire_start
	holder.add_child(knob)
	return holder
