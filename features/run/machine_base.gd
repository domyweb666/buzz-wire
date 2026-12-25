class_name MachineBase
extends Node3D
## 起點的木桌面和木頭底座，鐵絲從黃銅套管裡伸出來。怎麼畫寫在 machine_base.gdshader，
## 這裡管底座上的閃電什麼時候亮。整局只有這一座，擺好就不動，往上走就離開畫面。
## 純裝飾，不參與判定。

const SHADER := preload("res://features/run/machine_base.gdshader")
## 桌面的上緣在哪個高度（公尺），照設計稿離畫面下緣 110 像素。黃銅套管的頂端再高 66 像素，
## 剛好在鐵絲的頭下面一點，開局時套在那裡的環才不會壓到它。
const TABLE_TOP_Y := StageLook.VIEW_BOTTOM_Y + 110.0 * StageLook.SCREEN_PIXEL
## 從鐵絲的頭往下接到黃銅套管裡的那一小截有多長。環走不到那裡，只是畫起來接得上。
const STUB_LENGTH := 0.35
## 板子從畫面下緣再往下一點，一路蓋到黃銅套管的頂端
const BOTTOM_SPARE := 1.0
const TOP_Y := 1.25
## 碰到之後閃電亂閃這麼久，每隔一小段時間換一次亮度
const FLICKER_SECONDS := 0.55
const FLICKER_STEP_SECONDS := 0.05
const FLICKER_DIM := 0.15

var _paint: ShaderMaterial
var _flicker_left := 0.0
var _step_left := 0.0


func _ready() -> void:
	_paint = StageLook.new_paint(SHADER, StageLook.LAYER_BASE)
	_paint.set_shader_parameter("screen_pixel", StageLook.SCREEN_PIXEL)
	_paint.set_shader_parameter("table_top_y", TABLE_TOP_Y)
	var bottom_y := StageLook.VIEW_BOTTOM_Y - BOTTOM_SPARE
	var area := Rect2(
		-StageLook.WIDEST_VIEW * 0.5, bottom_y, StageLook.WIDEST_VIEW, TOP_Y - bottom_y
	)
	add_child(StageLook.new_board(area, _paint))
	_add_stub()


func _process(delta: float) -> void:
	if _flicker_left <= 0.0:
		return
	_flicker_left -= delta
	_step_left -= delta
	if _flicker_left <= 0.0:
		_light_bolt(0.0)
	elif _step_left <= 0.0:
		_step_left = FLICKER_STEP_SECONDS
		_light_bolt(FLICKER_DIM if randf() < 0.5 else 1.0)


## 碰到的時候叫：底座上的閃電亂閃一陣。
func flicker() -> void:
	_flicker_left = FLICKER_SECONDS
	_step_left = FLICKER_STEP_SECONDS
	# 第一下一定是最亮，碰到的那一刻才有被電到的感覺
	_light_bolt(1.0)


func calm() -> void:
	_flicker_left = 0.0
	_light_bolt(0.0)


func _add_stub() -> void:
	var points := PackedVector3Array([Track.START + Vector3.DOWN * STUB_LENGTH, Track.START])
	var stub := MeshInstance3D.new()
	stub.mesh = WireMesh.build(points, StageScenery.WIRE_HALF_WIDTH)
	stub.material_override = StageScenery.new_wire_paint(StageLook.LAYER_WIRE)
	add_child(stub)
	add_child(StageLook.new_shadow(points))


func _light_bolt(power: float) -> void:
	_paint.set_shader_parameter("bolt_power", power)
