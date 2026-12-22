class_name MachineBase
extends Node3D
## 畫面下方的金屬機台。怎麼畫寫在 machine_base.gdshader，這裡管它的閃電面板怎麼亮、跟著鏡頭捲到哪裡。
## 純裝飾，不參與判定。

const SHADER := preload("res://features/run/machine_base.gdshader")
## 機台佔畫面最下面這麼高（公尺），頂端比鐵絲最低的地方再低一截
const HEIGHT := 1.1
## 放在鐵絲、握把、支架、柱子的後面
const DEPTH := -0.6
## 第一座控制台在世界的哪裡、每隔多遠一座。
## 間隔不等於畫面寬（12.8），又比畫面寬加控制台寬短，所以畫面上一直看得到至少半座。
const CONSOLE_X := 5.9
const CONSOLE_PERIOD := 14.4
## 面板前面一盞紅燈，把附近的鐵絲下緣染一點紅
const RED_LIGHT_COLOR := Color(1.0, 0.2, 0.12)
const RED_LIGHT_Y := -0.5
const RED_LIGHT_DEPTH := 1.2
const RED_LIGHT_ENERGY := 1.6
const RED_LIGHT_RANGE := 5.0
## 平常面板慢慢地一亮一暗，像在待機
const IDLE_PULSE_HZ := 0.5
const IDLE_PULSE_DEPTH := 0.12
## 碰到之後面板亂閃這麼久，每隔一小段時間換一次亮度
const FLICKER_SECONDS := 0.55
const FLICKER_STEP_SECONDS := 0.05
const FLICKER_DIM := 0.2
const FLICKER_BRIGHT := 2.4

var _board: MeshInstance3D
var _material: ShaderMaterial
## 鏡頭左邊和右邊最近的控制台各一盞。換到下一座的時候那盞燈一定在畫面外，看不到跳。
var _red_lights: Array[OmniLight3D] = []
var _clock := 0.0
var _flicker_left := 0.0
var _step_left := 0.0
var _flicker_power := 1.0


func _ready() -> void:
	_board = StageLook.new_painted_strip(SHADER, 0.0, HEIGHT)
	_board.position.z = DEPTH
	_material = _board.material_override as ShaderMaterial
	add_child(_board)
	_material.set_shader_parameter("period", CONSOLE_PERIOD)
	for count: int in range(2):
		var red_light := OmniLight3D.new()
		red_light.light_color = RED_LIGHT_COLOR
		red_light.omni_range = RED_LIGHT_RANGE
		add_child(red_light)
		_red_lights.append(red_light)


func _process(delta: float) -> void:
	_clock += delta
	var power := 1.0 + IDLE_PULSE_DEPTH * sin(_clock * TAU * IDLE_PULSE_HZ)
	if _flicker_left > 0.0:
		_flicker_left -= delta
		_step_left -= delta
		if _step_left <= 0.0:
			_step_left = FLICKER_STEP_SECONDS
			_flicker_power = FLICKER_DIM if randf() < 0.5 else FLICKER_BRIGHT
		power = _flicker_power
	_material.set_shader_parameter("panel_power", power)
	_material.set_shader_parameter("alarm", maxf(_flicker_left, 0.0) / FLICKER_SECONDS)
	for red_light: OmniLight3D in _red_lights:
		red_light.light_energy = RED_LIGHT_ENERGY * power


## 每一格叫：機台跟鐵絲同速往左捲。lamp_offset 是背景的吊燈離鏡頭多遠，每隔 lamp_period 一盞。
func follow(camera_x: float, lamp_offset: float, lamp_period: float) -> void:
	_board.position.x = camera_x
	var from_console := fposmod(camera_x - CONSOLE_X, CONSOLE_PERIOD)
	_material.set_shader_parameter("scroll", from_console)
	_material.set_shader_parameter("lamp_offset", lamp_offset)
	_material.set_shader_parameter("lamp_period", lamp_period)
	for index: int in range(_red_lights.size()):
		var console_x := camera_x - from_console + float(index) * CONSOLE_PERIOD
		_red_lights[index].position = Vector3(console_x, RED_LIGHT_Y, RED_LIGHT_DEPTH)


## 碰到的時候叫：面板亂閃一陣、整座機台泛紅。
func flicker() -> void:
	_flicker_left = FLICKER_SECONDS
	_step_left = 0.0
	# 第一下一定是最亮，碰到的那一刻才有被電到的感覺
	_flicker_power = FLICKER_BRIGHT


func calm() -> void:
	_flicker_left = 0.0
