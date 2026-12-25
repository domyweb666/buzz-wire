class_name HitSparks
extends Node3D
## 碰到那一下：環碰到鐵絲的地方蹦出一顆暖黃色的星形爆點，火星往四面噴。
## 破紀錄時在環旁邊噴一把金色的火星。純裝飾，不參與判定。
##
## 火星自己算位置（不用引擎的粒子），因為要它們貼著畫面飛、拉成一條一條的。

const STAR_SHADER := preload("res://features/run/hit_star.gdshader")
const SPARK_COUNT := 40
const SPARK_SECONDS := 0.6
const SPARK_SLOWEST := 2.25
const SPARK_FASTEST := 10.5
const SPARK_GRAVITY := Vector2(0.0, -13.5)
## 每秒留下幾成的速度，火星才會越飛越慢
const SPARK_DRAG := 0.12
const SPARK_WIDTH := 0.0675
## 火星拉多長：每秒飛 1 公尺就拉這麼長（公尺）
const SPARK_STRETCH := 0.05
const SPARK_SHORTEST := 0.0675
## 火星的顏色輪流用這幾個
const HIT_COLORS: Array[Color] = [Color("ffc94d"), Color("fff1d6"), Color("ff9a3c")]
const CHEER_COLORS: Array[Color] = [Color("ffc94d"), Color("fff0b8"), Color("f5b52e")]
## 破紀錄的火星往上噴，散開的角度比較窄
const CHEER_SPREAD := 1.1
## 星形爆點最長的尖角到對面多寬。不能大到把環整個蓋住。
const STAR_SIZE := 0.8
## 爆點先放大、停一下、再淡掉
const STAR_SECONDS := 0.6
const STAR_GROW_SECONDS := 0.07
const STAR_FADE_SECONDS := 0.2
const STAR_SMALLEST := 0.35

var _sparks: MultiMesh
var _positions := PackedVector2Array()
var _velocities := PackedVector2Array()
var _spark_colors := HIT_COLORS
var _spark_left := 0.0
var _star: MeshInstance3D
var _star_paint: ShaderMaterial
var _star_left := 0.0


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
	spark_holder.material_override = _new_spark_paint()
	add_child(spark_holder)
	_star_paint = StageLook.new_paint(STAR_SHADER, StageLook.LAYER_SPARKS)
	var half := Vector2.ONE * 0.5
	_star = StageLook.new_board(Rect2(-half, Vector2.ONE), _star_paint)
	add_child(_star)
	clear()


func _process(delta: float) -> void:
	if _spark_left > 0.0:
		_spark_left -= delta
		_move_sparks(delta)
	if _star_left > 0.0:
		_star_left -= delta
		_show_star()


## 碰到的時候叫：在 contact 這個點爆開。
func burst_hit(contact: Vector3) -> void:
	_spark_colors = HIT_COLORS
	_launch_sparks(contact, Vector2.ZERO, PI)
	_star_left = STAR_SECONDS
	_star.position = contact
	_star_paint.set_shader_parameter("roll", randf())
	_show_star()


## 破紀錄的時候叫：從 source 往上噴金色的火星。
func burst_cheer(source: Vector3) -> void:
	_spark_colors = CHEER_COLORS
	_launch_sparks(source, Vector2(0.0, 1.0), CHEER_SPREAD)


## 重來的時候叫：還沒飛完的火花全部收掉。
func clear() -> void:
	_spark_left = 0.0
	_star_left = 0.0
	_star.visible = false
	for index: int in range(SPARK_COUNT):
		_sparks.set_instance_color(index, Color.TRANSPARENT)


func _show_star() -> void:
	var shown := STAR_SECONDS - _star_left
	var grown := clampf(shown / STAR_GROW_SECONDS, 0.0, 1.0)
	_star.visible = _star_left > 0.0
	_star.scale = Vector3.ONE * STAR_SIZE * lerpf(STAR_SMALLEST, 1.0, grown)
	_star_paint.set_shader_parameter("fade", clampf(_star_left / STAR_FADE_SECONDS, 0.0, 1.0))


## toward 是主要往哪邊噴（零向量就是四面八方），spread 是往兩旁散開幾弧度。
func _launch_sparks(source: Vector3, toward: Vector2, spread: float) -> void:
	_spark_left = SPARK_SECONDS
	var middle := toward.angle() if toward != Vector2.ZERO else 0.0
	for index: int in range(SPARK_COUNT):
		var heading := middle + randf_range(-spread, spread)
		var speed := randf_range(SPARK_SLOWEST, SPARK_FASTEST)
		_positions[index] = Vector2(source.x, source.y)
		_velocities[index] = Vector2.from_angle(heading) * speed


func _move_sparks(delta: float) -> void:
	var left_ratio := maxf(_spark_left, 0.0) / SPARK_SECONDS
	var keep := pow(SPARK_DRAG, delta)
	for index: int in range(SPARK_COUNT):
		var velocity := (_velocities[index] + SPARK_GRAVITY * delta) * keep
		_velocities[index] = velocity
		_positions[index] += velocity * delta
		# 每一顆熄滅的時間錯開一點，才不會全部同時消失
		var late := float(index % 5)
		var life := clampf(left_ratio * (1.0 + late * 0.25) - late * 0.2, 0.0, 1.0)
		var length := maxf(velocity.length() * SPARK_STRETCH, SPARK_SHORTEST)
		# 快熄滅的時候是縮小，不是變透明，在亮的牆上才不會髒髒的
		var size := Vector3(minf(life * 2.0, 1.0), length * minf(life * 2.0, 1.0), 1.0)
		var turned := Basis(Vector3.BACK, velocity.angle() - PI * 0.5).scaled_local(size)
		var spot := Vector3(_positions[index].x, _positions[index].y, 0.0)
		_sparks.set_instance_transform(index, Transform3D(turned, spot))
		_sparks.set_instance_color(index, _spark_colors[index % _spark_colors.size()])


## 平塗、頭尾圓的一小條，畫在所有東西前面。
func _new_spark_paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.no_depth_test = true
	paint.render_priority = StageLook.LAYER_SPARKS
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	var round_edge := Gradient.new()
	round_edge.offsets = PackedFloat32Array([0.0, 0.75, 1.0])
	round_edge.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	var dot := GradientTexture2D.new()
	dot.gradient = round_edge
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	paint.albedo_texture = dot
	return paint
