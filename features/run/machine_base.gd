class_name MachineBase
extends Node3D
## 起點下方的金屬機台。怎麼畫寫在 machine_base.gdshader，這裡管它的閃電面板怎麼亮。
## 整局只有這一座，擺好就不動，往上走就離開畫面。
## 純裝飾，不參與判定。

const SHADER := preload("res://features/run/machine_base.gdshader")
## 機台連前面的桌面，從開局時的畫面下緣往上這麼高（公尺）
const HEIGHT := 2.0
## 放在鐵絲、握把、支架、柱子的後面
const DEPTH := -0.6
## 面板前面一盞紅燈，把附近的鐵絲下緣染一點紅
const RED_LIGHT_COLOR := Color(1.0, 0.2, 0.12)
const RED_LIGHT_AT := Vector3(0.0, -0.5, 1.2)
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

var _material: ShaderMaterial
var _red_light: OmniLight3D
var _clock := 0.0
var _flicker_left := 0.0
var _step_left := 0.0
var _flicker_power := 1.0


func _ready() -> void:
	var board := StageLook.new_painted_strip(SHADER, HEIGHT)
	board.position.z = DEPTH
	_material = board.material_override as ShaderMaterial
	_material.set_shader_parameter("lamp_x", StageScenery.LAMP_X)
	add_child(board)
	_red_light = OmniLight3D.new()
	_red_light.light_color = RED_LIGHT_COLOR
	_red_light.omni_range = RED_LIGHT_RANGE
	_red_light.position = RED_LIGHT_AT
	add_child(_red_light)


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
	_red_light.light_energy = RED_LIGHT_ENERGY * power


## 碰到的時候叫：面板亂閃一陣、整座機台泛紅。
func flicker() -> void:
	_flicker_left = FLICKER_SECONDS
	_step_left = 0.0
	# 第一下一定是最亮，碰到的那一刻才有被電到的感覺
	_flicker_power = FLICKER_BRIGHT


func calm() -> void:
	_flicker_left = 0.0
