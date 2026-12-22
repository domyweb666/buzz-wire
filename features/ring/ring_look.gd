class_name RingLook
extends Node3D
## 環的樣子：套在鐵絲上、從側面看的黃銅圈，一端接一支黑色握把，外面一圈光暈。
##
## 這個節點的「上下」就是環的長軸：圈直立在這條軸上，握把從下面那一端往外伸。
## 圈其實是一個正圓，稍微轉向鏡頭，所以看起來是窄橢圓；前半圈在鐵絲前面，後半圈被鐵絲擋住。
## 長軸方向的大小就是判定用的 INNER_RADIUS 和 OUTER_RADIUS。握把和光暈只是樣子，不參與判定。

## 圈轉向鏡頭多少（弧度）。0 是完全側面（只剩一條線），越大橢圓越胖。
const HOOP_TURN := 0.42
## 握把目前這一端翹到比水平高這麼多（長軸方向的 y 分量）才換到另一端。
## 不是一過水平就換：鐵絲接近直的時候，握把才不會兩端來回跳。
const HANDLE_FLIP_RISE := 0.35
const HANDLE_LENGTH := 0.5
const HANDLE_RADIUS := 0.052
## 環和握把之間那一小截金屬桿
const NECK_LENGTH := 0.1
const NECK_RADIUS := 0.02
const NECK_COLOR := Color(0.6, 0.62, 0.7)
const NECK_ROUGHNESS := 0.3
## 握把上的防滑紋：幾圈比握把粗一點的環
const RIDGE_COUNT := 5
const RIDGE_RADIUS := 0.06
const RIDGE_HEIGHT := 0.022
const RIDGE_SPACING := 0.055
const GRIP_COLOR := Color(0.045, 0.045, 0.055)
const RIDGE_COLOR := Color(0.12, 0.12, 0.14)
const GRIP_ROUGHNESS := 0.5
## 握把整支在鐵絲的平面後面這麼遠，鐵絲才會壓在握把上。只影響誰蓋住誰。
const HANDLE_DEPTH := -0.14
const NORMAL_COLOR := Color(1.0, 0.76, 0.3)
const HURT_COLOR := Color(1.0, 0.22, 0.26)
const HOOP_ROUGHNESS := 0.22
## 環自己發一點光，在暗的背景上線條才夠明顯
const HOOP_SELF_GLOW := 0.45
const GLOW_SHADER := preload("res://features/wire/glow_tube.gdshader")
## 光暈比環的線條往內外各多伸出這麼遠。只是光，環的大小還是 INNER_RADIUS 和 OUTER_RADIUS。
const HALO_REACH := 0.045
const HALO_IDLE := 0.3
## 按住拖動的時候光暈比較亮
const HALO_HELD := 0.8
const HALO_HURT := 1.2
## 光暈每秒往目標亮度靠近的快慢
const HALO_FADE_SPEED := 8.0

var _hoop_material: StandardMaterial3D
var _halo_material: ShaderMaterial
var _halo_strength := HALO_IDLE
var _halo_wanted := HALO_IDLE
## 握把接在長軸的哪一端：1 是正的那一端，-1 是負的那一端
var _handle_side := 1.0


func _ready() -> void:
	_hoop_material = new_hoop_material()
	_halo_material = new_halo_material()
	add_child(_new_hoop(0.0, _hoop_material))
	add_child(_new_hoop(HALO_REACH, _halo_material))
	_add_handle()


func _process(delta: float) -> void:
	_halo_strength = move_toward(_halo_strength, _halo_wanted, HALO_FADE_SPEED * delta)
	_halo_material.set_shader_parameter("strength", _halo_strength)


## 環那一圈：會反光的黃銅，自己再發一點光。
static func new_hoop_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = NORMAL_COLOR
	material.metallic = 1.0
	material.roughness = HOOP_ROUGHNESS
	material.emission_enabled = true
	material.emission = NORMAL_COLOR
	material.emission_energy_multiplier = HOOP_SELF_GLOW
	return material


## 環外面那一圈光暈，套在比環胖一點的模型上。亮度用 shader 參數 strength 調。
static func new_halo_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.set_shader_parameter("glow_color", NORMAL_COLOR)
	material.set_shader_parameter("strength", HALO_IDLE)
	return material


## 環和握把之間的金屬桿。
static func new_neck_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = NECK_COLOR
	material.metallic = 1.0
	material.roughness = NECK_ROUGHNESS
	return material


## 握把的黑色橡膠，color 給握柄或防滑紋的顏色。
static func new_rubber_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = GRIP_ROUGHNESS
	return material


## 把環轉到長軸朝 axis（判定用的那一個方向）。握把優先接在朝畫面下方的那一端。
func aim(axis: Vector3) -> void:
	if axis.y * _handle_side > HANDLE_FLIP_RISE:
		_handle_side = -_handle_side
	var toward_handle := axis * _handle_side
	# 握把是往這個節點的下方伸的，所以把「下方」轉到握把要去的方向
	rotation.z = atan2(toward_handle.y, toward_handle.x) + PI * 0.5


## 光暈的三種亮度：平常、按住、碰到。碰到的時候整個環變紅。
func show_state(is_held: bool, is_hurt: bool) -> void:
	_halo_wanted = HALO_HELD if is_held else HALO_IDLE
	if is_hurt:
		_halo_wanted = HALO_HURT
	var color := HURT_COLOR if is_hurt else NORMAL_COLOR
	_hoop_material.albedo_color = color
	_hoop_material.emission = color
	_halo_material.set_shader_parameter("glow_color", color)


## 一個立在長軸上、稍微轉向鏡頭的甜甜圈。extra 是線條往內外各加胖多少（光暈用）。
func _new_hoop(extra: float, material: Material) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = RingController.INNER_RADIUS - extra
	torus.outer_radius = RingController.OUTER_RADIUS + extra
	var hoop := MeshInstance3D.new()
	hoop.mesh = torus
	hoop.material_override = material
	# 甜甜圈模型的洞預設朝上：先放倒讓洞朝著鐵絲的走向，再繞長軸轉向鏡頭一點
	hoop.rotation = Vector3(0.0, HOOP_TURN, PI * 0.5)
	return hoop


## 握把由上往下：一截金屬桿、黑色的握柄、握柄上幾圈防滑紋。整支畫在鐵絲後面。
func _add_handle() -> void:
	var handle := Node3D.new()
	handle.position.z = HANDLE_DEPTH
	add_child(handle)
	var neck_top := RingController.OUTER_RADIUS
	handle.add_child(_new_rod(neck_top, NECK_LENGTH, NECK_RADIUS, new_neck_material()))
	var grip_top := neck_top + NECK_LENGTH
	var grip_length := HANDLE_LENGTH - NECK_LENGTH
	var grip_material := new_rubber_material(GRIP_COLOR)
	handle.add_child(_new_rod(grip_top, grip_length, HANDLE_RADIUS, grip_material))
	var ridge_material := new_rubber_material(RIDGE_COLOR)
	for count: int in range(RIDGE_COUNT):
		var ridge_top := grip_top + RIDGE_SPACING * (float(count) + 0.6)
		handle.add_child(_new_rod(ridge_top, RIDGE_HEIGHT, RIDGE_RADIUS, ridge_material))


## 握把上的一截圓柱：頂端在環心下面 top_below，往下 length 長。
func _new_rod(top_below: float, length: float, radius: float, material: Material) -> MeshInstance3D:
	var stick := CylinderMesh.new()
	stick.top_radius = radius
	stick.bottom_radius = radius
	stick.height = length
	var rod := MeshInstance3D.new()
	rod.mesh = stick
	rod.material_override = material
	rod.position.y = -top_below - length * 0.5
	return rod
