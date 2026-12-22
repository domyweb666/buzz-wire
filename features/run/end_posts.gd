class_name EndPosts
extends Node3D
## 起點的立柱，和終點的金屬柱、發黃光的小燈、黑白格子旗。只是記號，不參與判定。
##
## 柱子比鐵絲粗很多、顏色深、不鍍鉻，不會被看成鐵絲。全部放在鐵絲的平面後面。

const FLAG_SHADER := preload("res://features/run/checker_flag.gdshader")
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
const START_POST_RADIUS := 0.065
## 包住鐵絲頭的黃銅球，要比鐵絲的直徑（0.13）大
const START_KNOB_RADIUS := 0.12
const COLLAR_RADIUS := 0.105
const COLLAR_HEIGHT := 0.07
## 終點的柱子立在鐵絲尾端的右邊這麼遠，再比尾端高出一截
const END_POST_OFFSET := 0.36
const END_POST_RADIUS := 0.085
const END_POST_RISE := 0.12
## 從鐵絲尾端接到柱子的那一小段橫桿，比鐵絲粗一點，鐵絲像是插進去的
const SOCKET_RADIUS := 0.085
const LAMP_RADIUS := 0.085
## 小燈底下那一圈金屬燈座
const LAMP_SEAT_RADIUS := 0.105
const LAMP_SEAT_HEIGHT := 0.05
const LAMP_COLOR := Color(1.0, 0.8, 0.25)
const LAMP_IDLE_GLOW := 2.2
const LAMP_CLEARED_GLOW := 5.0
const LAMP_LIGHT_IDLE := 0.3
const LAMP_LIGHT_CLEARED := 3.5
const LAMP_LIGHT_RANGE := 3.0
## 過關後小燈一閃一閃，一秒幾下、最暗掉到幾成
const CHEER_PULSE_HZ := 3.0
const CHEER_PULSE_FLOOR := 0.55
const POLE_HEIGHT := 0.45
const POLE_RADIUS := 0.016
const FLAG_SIZE := Vector2(0.4, 0.26)
const FLAG_SUBDIVISIONS := 12
const FLAG_IDLE_WAVE := 0.012
const FLAG_IDLE_SPEED := 3.0
const FLAG_CLEARED_WAVE := 0.04
const FLAG_CLEARED_SPEED := 11.0

var _lamp_material: StandardMaterial3D
var _lamp_light: OmniLight3D
var _flag_material: ShaderMaterial
var _lamp_top := Vector3.ZERO
var _is_cheering := false
var _cheer_seconds := 0.0


func _ready() -> void:
	_lamp_material = StandardMaterial3D.new()
	_lamp_material.albedo_color = LAMP_COLOR
	_lamp_material.emission_enabled = true
	_lamp_material.emission = LAMP_COLOR
	_flag_material = ShaderMaterial.new()
	_flag_material.shader = FLAG_SHADER
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = LAMP_COLOR
	_lamp_light.omni_range = LAMP_LIGHT_RANGE
	add_child(_lamp_light)
	_set_cheering(false)


func _process(delta: float) -> void:
	if not _is_cheering:
		return
	_cheer_seconds += delta
	var beat := 0.5 + 0.5 * cos(_cheer_seconds * TAU * CHEER_PULSE_HZ)
	var level := lerpf(CHEER_PULSE_FLOOR, 1.0, beat)
	_lamp_material.emission_energy_multiplier = LAMP_CLEARED_GLOW * level
	_lamp_light.light_energy = LAMP_LIGHT_CLEARED * level


## 換關的時候叫：照這一關鐵絲的頭尾把柱子重新立起來，小燈和旗子回到平常的樣子。
func place(wire_start: Vector3, wire_end: Vector3) -> void:
	for old_part: Node in get_children():
		if old_part != _lamp_light:
			old_part.queue_free()
	_add_start_post(wire_start)
	_add_end_post(wire_end)
	_set_cheering(false)


## 過關的時候叫：小燈大亮並閃爍，旗子用力飄。
func cheer() -> void:
	_set_cheering(true)


## 小燈頂端的位置，過關的火星從這裡噴出來。
func lamp_top() -> Vector3:
	return _lamp_top


func _set_cheering(is_cheering: bool) -> void:
	_is_cheering = is_cheering
	_cheer_seconds = 0.0
	_lamp_material.emission_energy_multiplier = LAMP_CLEARED_GLOW if is_cheering else LAMP_IDLE_GLOW
	_lamp_light.light_energy = LAMP_LIGHT_CLEARED if is_cheering else LAMP_LIGHT_IDLE
	var wave := FLAG_CLEARED_WAVE if is_cheering else FLAG_IDLE_WAVE
	var speed := FLAG_CLEARED_SPEED if is_cheering else FLAG_IDLE_SPEED
	_flag_material.set_shader_parameter("wave_height", wave)
	_flag_material.set_shader_parameter("wave_speed", speed)


func _add_start_post(wire_start: Vector3) -> void:
	var steel := StageLook.steel(STEEL_COLOR, STEEL_ROUGHNESS)
	var collar := StageLook.matte(COLLAR_COLOR, COLLAR_ROUGHNESS)
	var foot := Vector3(wire_start.x, FOOT_Y, DEPTH)
	var post_height := wire_start.y - FOOT_Y
	add_child(StageLook.new_column(foot, FOOT_HEIGHT, FOOT_RADIUS, steel))
	add_child(StageLook.new_column(foot, post_height, START_POST_RADIUS, steel))
	var collar_foot := foot + Vector3(0.0, post_height - START_KNOB_RADIUS - COLLAR_HEIGHT, 0.0)
	add_child(StageLook.new_column(collar_foot, COLLAR_HEIGHT, COLLAR_RADIUS, collar))
	# 鐵絲的頭收在一顆黃銅球裡
	var ball := SphereMesh.new()
	ball.radius = START_KNOB_RADIUS
	ball.height = START_KNOB_RADIUS * 2.0
	var knob := MeshInstance3D.new()
	knob.mesh = ball
	knob.material_override = StageLook.steel(BRASS_COLOR, BRASS_ROUGHNESS)
	knob.position = wire_start
	add_child(knob)


func _add_end_post(wire_end: Vector3) -> void:
	var steel := StageLook.steel(STEEL_COLOR, STEEL_ROUGHNESS)
	var collar := StageLook.matte(COLLAR_COLOR, COLLAR_ROUGHNESS)
	var foot := Vector3(wire_end.x + END_POST_OFFSET, FOOT_Y, DEPTH)
	var post_height := wire_end.y + END_POST_RISE - FOOT_Y
	add_child(StageLook.new_column(foot, FOOT_HEIGHT, FOOT_RADIUS, steel))
	add_child(StageLook.new_column(foot, post_height, END_POST_RADIUS, steel))
	# 橫桿是一根躺平的圓柱，從鐵絲尾端接到柱子
	var socket := StageLook.new_column(Vector3.ZERO, END_POST_OFFSET, SOCKET_RADIUS, steel)
	socket.rotation.z = PI * 0.5
	socket.position = wire_end + Vector3(END_POST_OFFSET * 0.5, 0.0, DEPTH * 0.5)
	add_child(socket)
	var ring := StageLook.new_column(Vector3.ZERO, COLLAR_HEIGHT, COLLAR_RADIUS, collar)
	ring.rotation.z = PI * 0.5
	ring.position = wire_end + Vector3(COLLAR_HEIGHT * 0.5, 0.0, DEPTH * 0.5)
	add_child(ring)
	var post_top := foot + Vector3(0.0, post_height, 0.0)
	add_child(StageLook.new_column(post_top, LAMP_SEAT_HEIGHT, LAMP_SEAT_RADIUS, steel))
	# 小燈是一顆半埋在燈座裡的球
	var bulb := SphereMesh.new()
	bulb.radius = LAMP_RADIUS
	bulb.height = LAMP_RADIUS * 2.0
	var lamp := MeshInstance3D.new()
	lamp.mesh = bulb
	lamp.material_override = _lamp_material
	lamp.position = post_top + Vector3(0.0, LAMP_SEAT_HEIGHT + LAMP_RADIUS * 0.5, 0.0)
	add_child(lamp)
	_lamp_top = Vector3(post_top.x, lamp.position.y + LAMP_RADIUS, 0.0)
	_lamp_light.position = _lamp_top + Vector3(0.0, 0.0, 0.5)
	# 旗桿立在小燈後面，旗子從桿頂往右飄
	var pole_foot := post_top + Vector3(0.0, 0.0, -END_POST_RADIUS)
	add_child(StageLook.new_column(pole_foot, POLE_HEIGHT, POLE_RADIUS, steel))
	var cloth := QuadMesh.new()
	cloth.size = FLAG_SIZE
	cloth.subdivide_width = FLAG_SUBDIVISIONS
	var end_flag := MeshInstance3D.new()
	end_flag.mesh = cloth
	end_flag.material_override = _flag_material
	end_flag.position = (
		pole_foot + Vector3(FLAG_SIZE.x * 0.5, POLE_HEIGHT - FLAG_SIZE.y * 0.5, 0.0)
	)
	add_child(end_flag)
