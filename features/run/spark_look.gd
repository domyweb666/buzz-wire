class_name SparkLook
extends Node3D
## 光點的樣子：電光藍白的小珠子，輕輕呼吸；撿到往外散開，漏掉變暗淡掉。
##
## 全部光點是同一批畫的（MultiMesh），一次畫完，手機才跑得動。怎麼畫在 spark_glow.gdshader。
## 撿不撿得到由 RunRules 決定，這裡只是照它說的演。

const SHADER := preload("res://features/run/spark_glow.gdshader")
## 同時最多這麼多顆，包含畫面外先排好的和正在消失的
const CAPACITY := 160
## 每顆畫在這麼寬的方片上，要裝得下光暈
const QUAD_SIZE := 0.7
## 撿到時方片放大這麼多倍，散開的光才不會被切掉
const TAKEN_SCALE := 2.0
## 在鐵絲（半徑 0.065）的前面，串在鐵絲上的才不會被鐵絲蓋住
const DEPTH := 0.09
const TAKEN_SECONDS := 0.4
const MISSED_SECONDS := 0.6
## 涵蓋的公尺數從 COVER_PLAIN 到 COVER_RICH，光暈從 1 倍亮到 RICH_GLOW 倍。核心大小不變。
const COVER_PLAIN := 1.0
const COVER_RICH := 4.0
const RICH_GLOW := 1.6
## 相鄰兩顆的呼吸錯開這麼多（一輪是 1）
const PHASE_STEP := 0.381


## 正在消失的一顆。
class Farewell:
	extends RefCounted
	var slot: int = 0
	var seconds: float = 0.0
	var is_taken: bool = false


var _swarm: MultiMesh
var _slots: Dictionary[SparkField.Spark, int] = {}
var _free_slots: Array[int] = []
var _farewells: Array[Farewell] = []
var _next_phase := 0.0


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * QUAD_SIZE
	_swarm = MultiMesh.new()
	_swarm.transform_format = MultiMesh.TRANSFORM_3D
	_swarm.use_colors = true
	_swarm.use_custom_data = true
	_swarm.mesh = quad
	_swarm.instance_count = CAPACITY
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("core_radius", SparkField.RADIUS)
	# 鐵絲的光暈也是半透明的，光點要疊在它上面
	material.render_priority = 1
	var holder := MultiMeshInstance3D.new()
	holder.multimesh = _swarm
	holder.material_override = material
	add_child(holder)
	clear()


func _process(delta: float) -> void:
	for index: int in range(_farewells.size() - 1, -1, -1):
		var farewell := _farewells[index]
		farewell.seconds += delta
		var length := TAKEN_SECONDS if farewell.is_taken else MISSED_SECONDS
		if farewell.seconds >= length:
			_release(farewell.slot)
			_farewells.remove_at(index)
			continue
		_show_progress(farewell, farewell.seconds / length)


func clear() -> void:
	_slots.clear()
	_farewells.clear()
	_free_slots.clear()
	for slot: int in range(CAPACITY):
		_release(slot)


func add(spark: SparkField.Spark) -> void:
	if _free_slots.is_empty():
		push_error("SparkLook.add：光點超過 %d 顆，這一顆畫不出來" % CAPACITY)
		return
	var slot: int = _free_slots.pop_back()
	_slots[spark] = slot
	var spot := Vector3(spark.position.x, spark.position.y, DEPTH)
	_swarm.set_instance_transform(slot, Transform3D(Basis.IDENTITY, spot))
	var richness := clampf(inverse_lerp(COVER_PLAIN, COVER_RICH, spark.covers_meters), 0.0, 1.0)
	var threaded := 1.0 if spark.side == 0.0 else 0.0
	_next_phase = fposmod(_next_phase + PHASE_STEP, 1.0)
	_swarm.set_instance_color(slot, Color(threaded, lerpf(1.0, RICH_GLOW, richness), _next_phase))
	_swarm.set_instance_custom_data(slot, Color(0.0, 0.0, 0.0, 0.0))


## 在 across 左邊的收掉，不用演。
func drop_left_of(across: float) -> void:
	for spark: SparkField.Spark in _slots.keys():
		if spark.position.x < across:
			_release(_slots[spark])
			_slots.erase(spark)


## 撿到：亮一下、往外散開。
func take(spark: SparkField.Spark) -> void:
	_say_farewell(spark, true)


## 漏掉：變暗淡掉。
func miss(spark: SparkField.Spark) -> void:
	_say_farewell(spark, false)


func _say_farewell(spark: SparkField.Spark, is_taken: bool) -> void:
	if not _slots.has(spark):
		push_error("SparkLook：這顆光點沒有畫過，或已經收掉了")
		return
	var farewell := Farewell.new()
	farewell.slot = _slots[spark]
	farewell.is_taken = is_taken
	_slots.erase(spark)
	_farewells.append(farewell)
	if is_taken:
		var place := _swarm.get_instance_transform(farewell.slot)
		place.basis = Basis.from_scale(Vector3(TAKEN_SCALE, TAKEN_SCALE, 1.0))
		_swarm.set_instance_transform(farewell.slot, place)


func _show_progress(farewell: Farewell, progress: float) -> void:
	var taken := progress if farewell.is_taken else 0.0
	var missed := 0.0 if farewell.is_taken else progress
	_swarm.set_instance_custom_data(farewell.slot, Color(taken, missed, 0.0, 0.0))


## 縮成零就畫不出來，格子還給下一顆用。
func _release(slot: int) -> void:
	_swarm.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_free_slots.append(slot)
