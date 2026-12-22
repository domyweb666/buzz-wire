class_name HitSparks
extends Node3D
## 碰到那一下的電火花：往四面噴的火星、幾道亂跳的電弧、一團白光。
## 破紀錄時在環旁邊噴一把金色的火星。純裝飾，不參與判定。
##
## 火星自己算位置（不用引擎的粒子），因為要它們貼著畫面飛、拉成一條一條的。

const SPARK_COUNT := 64
const SPARK_SECONDS := 0.55
const SPARK_SLOWEST := 1.5
const SPARK_FASTEST := 6.5
const SPARK_GRAVITY := Vector2(0.0, -9.0)
## 每秒留下幾成的速度，火星才會越飛越慢
const SPARK_DRAG := 0.12
const SPARK_WIDTH := 0.05
## 火星拉多長：每秒飛 1 公尺就拉這麼長（公尺）
const SPARK_STRETCH := 0.06
const SPARK_SHORTEST := 0.03
## 顏色乘超過 1，後製的光暈才會把它暈開
const HIT_COLOR := Color(3.0, 2.4, 1.2)
const CHEER_COLOR := Color(2.4, 1.7, 0.5)
## 破紀錄的火星往上噴，散開的角度比較窄
const CHEER_SPREAD := 1.1
## 畫在所有東西前面
const FRONT_DEPTH := 0.4
const BOLT_COUNT := 5
const BOLT_JOINTS := 5
const BOLT_REACH := 0.6
const BOLT_JITTER := 0.1
const BOLT_WIDTH := 0.03
const BOLT_SECONDS := 0.24
## 電弧每隔這麼久換一次形狀，看起來才會亂跳
const BOLT_REDRAW_SECONDS := 0.04
const BOLT_COLOR := Color(1.6, 2.2, 3.0)
const FLASH_SECONDS := 0.22
const FLASH_SIZE := 0.9
const FLASH_COLOR := Color(2.5, 2.3, 2.0)
const FLASH_LIGHT_ENERGY := 9.0
const FLASH_LIGHT_RANGE := 3.0

var _sparks: MultiMesh
var _positions := PackedVector2Array()
var _velocities := PackedVector2Array()
var _spark_color := HIT_COLOR
var _spark_left := 0.0
var _bolts: MeshInstance3D
var _bolt_left := 0.0
var _bolt_redraw_left := 0.0
var _flash: MeshInstance3D
var _flash_material: StandardMaterial3D
var _flash_light: OmniLight3D
var _flash_left := 0.0
var _contact := Vector3.ZERO


func _ready() -> void:
	_positions.resize(SPARK_COUNT)
	_velocities.resize(SPARK_COUNT)
	var streak := QuadMesh.new()
	streak.size = Vector2(SPARK_WIDTH, 1.0)
	_sparks = MultiMesh.new()
	_sparks.transform_format = MultiMesh.TRANSFORM_3D
	_sparks.use_colors = true
	_sparks.mesh = streak
	_sparks.instance_count = SPARK_COUNT
	var spark_holder := MultiMeshInstance3D.new()
	spark_holder.multimesh = _sparks
	spark_holder.material_override = _new_light_material(true)
	add_child(spark_holder)
	_bolts = MeshInstance3D.new()
	var bolt_material := _new_light_material(false)
	bolt_material.albedo_color = BOLT_COLOR
	_bolts.material_override = bolt_material
	add_child(_bolts)
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * FLASH_SIZE
	_flash = MeshInstance3D.new()
	_flash.mesh = disc
	_flash_material = _new_light_material(true)
	_flash.material_override = _flash_material
	add_child(_flash)
	_flash_light = OmniLight3D.new()
	_flash_light.omni_range = FLASH_LIGHT_RANGE
	add_child(_flash_light)
	clear()


func _process(delta: float) -> void:
	if _spark_left > 0.0:
		_spark_left -= delta
		_move_sparks(delta)
	if _bolt_left > 0.0:
		_bolt_left -= delta
		_bolt_redraw_left -= delta
		if _bolt_redraw_left <= 0.0:
			_bolt_redraw_left = BOLT_REDRAW_SECONDS
			_bolts.mesh = _new_bolts_mesh()
		_bolts.visible = _bolt_left > 0.0
	if _flash_left > 0.0:
		_flash_left -= delta
		var left_ratio := maxf(_flash_left, 0.0) / FLASH_SECONDS
		_flash_material.albedo_color = FLASH_COLOR * left_ratio
		_flash.scale = Vector3.ONE * lerpf(1.0, 0.4, left_ratio)
		_flash.visible = _flash_left > 0.0
		_flash_light.light_energy = FLASH_LIGHT_ENERGY * left_ratio


## 碰到的時候叫：在 contact 這個點爆開。
func burst_hit(contact: Vector3) -> void:
	_contact = contact
	_spark_color = HIT_COLOR
	_launch_sparks(Vector2.ZERO, PI)
	_bolt_left = BOLT_SECONDS
	_bolt_redraw_left = 0.0
	_flash_left = FLASH_SECONDS
	_flash.position = Vector3(contact.x, contact.y, FRONT_DEPTH)
	_flash_light.position = Vector3(contact.x, contact.y, FRONT_DEPTH)


## 破紀錄的時候叫：從 source 往上噴金色的火星。
func burst_cheer(source: Vector3) -> void:
	_contact = source
	_spark_color = CHEER_COLOR
	_launch_sparks(Vector2(0.0, 1.0), CHEER_SPREAD)


## 重來的時候叫：還沒飛完的火花全部收掉。
func clear() -> void:
	_spark_left = 0.0
	_bolt_left = 0.0
	_flash_left = 0.0
	_bolts.visible = false
	_flash.visible = false
	_flash_light.light_energy = 0.0
	for index: int in range(SPARK_COUNT):
		_sparks.set_instance_color(index, Color.BLACK)


## toward 是主要往哪邊噴（零向量就是四面八方），spread 是往兩旁散開幾弧度。
func _launch_sparks(toward: Vector2, spread: float) -> void:
	_spark_left = SPARK_SECONDS
	var middle := toward.angle() if toward != Vector2.ZERO else 0.0
	for index: int in range(SPARK_COUNT):
		var heading := middle + randf_range(-spread, spread)
		var speed := randf_range(SPARK_SLOWEST, SPARK_FASTEST)
		_positions[index] = Vector2(_contact.x, _contact.y)
		_velocities[index] = Vector2.from_angle(heading) * speed


func _move_sparks(delta: float) -> void:
	var left_ratio := maxf(_spark_left, 0.0) / SPARK_SECONDS
	var keep := pow(SPARK_DRAG, delta)
	for index: int in range(SPARK_COUNT):
		var velocity := (_velocities[index] + SPARK_GRAVITY * delta) * keep
		_velocities[index] = velocity
		_positions[index] += velocity * delta
		# 每一顆熄滅的時間錯開一點，才不會全部同時消失
		var life := clampf(
			left_ratio * (1.0 + float(index % 5) * 0.25) - float(index % 5) * 0.2, 0.0, 1.0
		)
		var length := maxf(velocity.length() * SPARK_STRETCH, SPARK_SHORTEST)
		var turned := Basis(Vector3.BACK, velocity.angle() - PI * 0.5).scaled_local(
			Vector3(1.0, length, 1.0)
		)
		var spot := Vector3(_positions[index].x, _positions[index].y, FRONT_DEPTH)
		_sparks.set_instance_transform(index, Transform3D(turned, spot))
		_sparks.set_instance_color(index, _spark_color * life)


## 幾道從接觸點往外亂折的電弧，每一小段是一片細長的板子。
func _new_bolts_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	for bolt: int in range(BOLT_COUNT):
		var heading := Vector2.from_angle(randf() * TAU)
		var reach := BOLT_REACH * randf_range(0.5, 1.0)
		var strip_start := Vector2(_contact.x, _contact.y)
		for joint: int in range(1, BOLT_JOINTS + 1):
			var along := heading * reach * float(joint) / float(BOLT_JOINTS)
			var wobble := heading.orthogonal() * randf_range(-BOLT_JITTER, BOLT_JITTER)
			var strip_end := Vector2(_contact.x, _contact.y) + along + wobble
			_append_strip(vertices, strip_start, strip_end)
			strip_start = strip_end
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _append_strip(vertices: PackedVector3Array, strip_start: Vector2, strip_end: Vector2) -> void:
	var half := (strip_end - strip_start).orthogonal().normalized() * BOLT_WIDTH * 0.5
	var corners: Array[Vector2] = [
		strip_start - half, strip_start + half, strip_end + half, strip_end - half
	]
	for corner: int in [0, 1, 2, 0, 2, 3]:
		vertices.append(Vector3(corners[corner].x, corners[corner].y, FRONT_DEPTH))


## 只加亮、不受燈光影響、永遠畫在最前面的材質。is_soft 的話邊緣是柔的（中間亮、往外淡掉）。
func _new_light_material(is_soft: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.vertex_color_use_as_albedo = true
	if is_soft:
		var fade := Gradient.new()
		fade.set_color(0, Color.WHITE)
		fade.set_color(1, Color.BLACK)
		var soft_dot := GradientTexture2D.new()
		soft_dot.gradient = fade
		soft_dot.fill = GradientTexture2D.FILL_RADIAL
		soft_dot.fill_from = Vector2(0.5, 0.5)
		soft_dot.fill_to = Vector2(0.5, 0.0)
		material.albedo_texture = soft_dot
	return material
