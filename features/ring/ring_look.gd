class_name RingLook
extends Node3D
## 環的樣子：套在鐵絲上、從側面看的黃銅圈，一端接一支黑色握把和握著它的手，外面一圈光暈。
##
## 這個節點的「上下」就是環的長軸：圈直立在這條軸上，握把平常從下面那一端往外伸。
## 握把換到另一端時不會瞬間跳過去：握把有自己的角度，沿著圈的外緣從下方滑到另一端。環本身不受影響。
## 圈其實是一個正圓，稍微轉向鏡頭，所以看起來是窄橢圓；前半圈在鐵絲前面，後半圈被鐵絲擋住。
## 長軸方向的大小就是判定用的那個洞的半徑（resize 給的）。握把、手、光暈只是樣子，不參與判定。

## 圈轉向鏡頭多少（弧度）。0 是完全側面（只剩一條線），越大橢圓越胖。
const HOOP_TURN := 0.42
## 握把目前這一端翹到比水平高這麼多（長軸方向的 y 分量）才換到另一端。
## 不是一過水平就換：鐵絲接近直的時候，握把才不會兩端來回跳。
const HANDLE_FLIP_RISE := 0.35
## 握把每秒最多轉多快（弧度）。換端要轉將近半圈，連最後放慢大約 0.4 秒。
const HANDLE_TURN_SPEED := 11.0
## 握把每秒追上目標角度的幾倍：越大跟得越緊，越小快到的時候煞得越軟
const HANDLE_CATCH_UP := 16.0
## 畫面卡一下的時候，一格最多當成這麼久，握把才不會一次跳一大段
const LONGEST_FRAME_SECONDS := 1.0 / 30.0
## 碰到的時候手抖一下：抖多大（弧度）、多久、每秒來回的快慢（弧度）
const SHAKE_ANGLE := 0.09
const SHAKE_SECONDS := 0.35
const SHAKE_SPEED := 70.0
const HANDLE_LENGTH := 0.95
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
## 拳頭中心離握把尾端這麼遠，握把尾端會從小指下面露出一點點
const HAND_FROM_GRIP_END := 0.27
const NORMAL_COLOR := Color(1.0, 0.76, 0.3)
const HURT_COLOR := Color(1.0, 0.22, 0.26)
const HOOP_ROUGHNESS := 0.22
## 環自己發一點光，在暗的背景上線條才夠明顯
const HOOP_SELF_GLOW := 0.45
const GLOW_SHADER := preload("res://features/wire/glow_tube.gdshader")
## 光暈比環的線條往內外各多伸出這麼遠。只是光，環的大小還是判定用的那一個。
const HALO_REACH := 0.045
const HALO_IDLE := 0.3
## 按住拖動的時候光暈比較亮
const HALO_HELD := 0.8
const HALO_HURT := 1.2
## 光暈每秒往目標亮度靠近的快慢
const HALO_FADE_SPEED := 8.0

var _inner_radius := RingController.INNER_RADIUS
var _hoop_mesh: TorusMesh
var _halo_mesh: TorusMesh
var _hoop_material: StandardMaterial3D
var _halo_material: ShaderMaterial
var _halo_strength := HALO_IDLE
var _halo_wanted := HALO_IDLE
## 握把接在長軸的哪一端：1 是正的那一端，-1 是負的那一端
var _handle_side := 1.0
var _handle: Node3D
## 握把在畫面上的角度，0 是朝正下方。目標不會朝正上方，直接從一個數字走到另一個數字就一定從下面繞。
## 起點的鐵絲是直的，握把一開始就橫在左邊，開場才不會先甩一下。
var _handle_angle := -PI * 0.5
var _handle_wanted := 0.0
var _is_hurt := false
var _shake_left := 0.0


func _ready() -> void:
	_hoop_material = new_hoop_material()
	_halo_material = new_halo_material()
	_hoop_mesh = TorusMesh.new()
	_halo_mesh = TorusMesh.new()
	add_child(_new_hoop(_hoop_mesh, _hoop_material))
	add_child(_new_hoop(_halo_mesh, _halo_material))
	_fit_hoops()
	_add_handle()


func _process(delta: float) -> void:
	_halo_strength = move_toward(_halo_strength, _halo_wanted, HALO_FADE_SPEED * delta)
	_halo_material.set_shader_parameter("strength", _halo_strength)
	_turn_handle(delta)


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
	_handle_wanted = wrapf(rotation.z, -PI, PI)


## 洞的半徑變了就重做圈的模型。沒變就什麼都不做，所以每一格都可以叫。
func resize(inner_radius: float) -> void:
	if is_equal_approx(inner_radius, _inner_radius):
		return
	_inner_radius = inner_radius
	_fit_hoops()


## 光暈的三種亮度：平常、按住、碰到。碰到的時候整個環變紅。
func show_state(is_held: bool, is_hurt: bool) -> void:
	_halo_wanted = HALO_HELD if is_held else HALO_IDLE
	if is_hurt:
		_halo_wanted = HALO_HURT
	if is_hurt != _is_hurt:
		_is_hurt = is_hurt
		_shake_left = SHAKE_SECONDS if is_hurt else 0.0
	var color := HURT_COLOR if is_hurt else NORMAL_COLOR
	_hoop_material.albedo_color = color
	_hoop_material.emission = color
	_halo_material.set_shader_parameter("glow_color", color)


## 握把往目標角度轉一格，轉的時候根部一直貼著圈的外緣。
func _turn_handle(delta: float) -> void:
	var seconds := minf(delta, LONGEST_FRAME_SECONDS)
	var fastest := HANDLE_TURN_SPEED * seconds
	var catch_up := (_handle_wanted - _handle_angle) * minf(HANDLE_CATCH_UP * seconds, 1.0)
	_handle_angle += clampf(catch_up, -fastest, fastest)
	_shake_left = maxf(_shake_left - delta, 0.0)
	var shake := SHAKE_ANGLE * sin(_shake_left * SHAKE_SPEED) * _shake_left / SHAKE_SECONDS
	# 握把裝在環底下，環的角度要先扣掉
	var from_axis := _handle_angle + shake - rotation.z
	_handle.rotation.z = from_axis
	var slide := _hoop_edge(from_axis) - RingController.OUTER_RADIUS
	_handle.position = Vector3(sin(from_axis), -cos(from_axis), 0.0) * slide
	_handle.position.z = HANDLE_DEPTH


## 從環心往偏離長軸 from_axis 的方向看，圈的外緣有多遠。圈在畫面上是一個窄橢圓。
func _hoop_edge(from_axis: float) -> float:
	var long_half := _inner_radius + RingController.THICKNESS * 2.0
	var hoop_middle := _inner_radius + RingController.THICKNESS
	var short_half := hoop_middle * sin(HOOP_TURN) + RingController.THICKNESS
	var across := Vector2(short_half * cos(from_axis), long_half * sin(from_axis))
	return long_half * short_half / across.length()


## 圈的模型照現在的洞重做。光暈那一圈線條往內外各胖一點。
func _fit_hoops() -> void:
	var outer_radius := _inner_radius + RingController.THICKNESS * 2.0
	_hoop_mesh.inner_radius = _inner_radius
	_hoop_mesh.outer_radius = outer_radius
	_halo_mesh.inner_radius = _inner_radius - HALO_REACH
	_halo_mesh.outer_radius = outer_radius + HALO_REACH


## 一個立在長軸上、稍微轉向鏡頭的甜甜圈。
func _new_hoop(torus: TorusMesh, material: Material) -> MeshInstance3D:
	var hoop := MeshInstance3D.new()
	hoop.mesh = torus
	hoop.material_override = material
	# 甜甜圈模型的洞預設朝上：先放倒讓洞朝著鐵絲的走向，再繞長軸轉向鏡頭一點
	hoop.rotation = Vector3(0.0, HOOP_TURN, PI * 0.5)
	return hoop


## 握把由上往下：一截金屬桿、黑色的握柄、握柄上幾圈防滑紋、握在尾端的手。整支畫在鐵絲後面。
func _add_handle() -> void:
	_handle = Node3D.new()
	add_child(_handle)
	var neck_top := RingController.OUTER_RADIUS
	_handle.add_child(_new_rod(neck_top, NECK_LENGTH, NECK_RADIUS, new_neck_material()))
	var grip_top := neck_top + NECK_LENGTH
	var grip_length := HANDLE_LENGTH - NECK_LENGTH
	var grip_material := new_rubber_material(GRIP_COLOR)
	_handle.add_child(_new_rod(grip_top, grip_length, HANDLE_RADIUS, grip_material))
	var ridge_material := new_rubber_material(RIDGE_COLOR)
	for count: int in range(RIDGE_COUNT):
		var ridge_top := grip_top + RIDGE_SPACING * (float(count) + 0.6)
		_handle.add_child(_new_rod(ridge_top, RIDGE_HEIGHT, RIDGE_RADIUS, ridge_material))
	var hand := HandLook.new()
	var hand_below := neck_top + HANDLE_LENGTH - HAND_FROM_GRIP_END
	hand.position = Vector3(0.0, -hand_below, HandLook.IN_FRONT_OF_GRIP)
	_handle.add_child(hand)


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
