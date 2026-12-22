class_name StageScenery
extends Node3D
## 所有只管好看的東西：鐵絲的管子和光暈、支架、起點柱、光點、背景、機台、火花。
##
## 鐵絲一塊一塊接上來，這裡就一塊一塊做、一塊一塊收。都不參與判定。
## 背景和機台不會真的往右擺一長排：板子跟著鏡頭走，畫的內容往左捲，每隔一段重複。

const BACKDROP_SHADER := preload("res://features/run/factory_backdrop.gdshader")
const GLOW_SHADER := preload("res://features/wire/glow_tube.gdshader")
## 背景放在所有東西的最後面
const BACKDROP_DEPTH := -4.0
## 鏡頭走 1 公尺，背景只捲這麼多公尺，看起來才遠
const BACKDROP_PARALLAX := 0.5
## 背景每隔這麼寬重複一次。跟畫面寬（12.8）和機台的重複（14.4）都不一樣，才不會看出規律。
const BACKDROP_PERIOD := 17.3
## 背景的吊燈畫在第幾公尺，真的燈也擺在那裡
const LAMP_X := 6.2
const LAMP_LIGHT_COLOR := Color(1.0, 0.8, 0.55)
const LAMP_LIGHT_Y := 6.4
const LAMP_LIGHT_DEPTH := 2.5
const LAMP_LIGHT_ENERGY := 1.2
const LAMP_LIGHT_RANGE := 14.0
## 離鏡頭這麼遠開始變暗，到兩盞吊燈的正中間剛好全暗，換成下一盞的時候才看不到跳
const LAMP_FADE_FROM := 4.0
## 鐵絲外面那一圈暖色光暈伸到離中心線多遠。光暈是另外疊的一層，只發光、不參與判定。
const HALO_RADIUS := 0.17
## 光暈整圈退到鐵絲後面：它只從鐵絲的兩側露出來，不會疊在鐵絲上把鍍鉻的反光蓋成一片白。
## 要退得比「光暈半徑的平方減鐵絲半徑的平方」開根號（0.157）還多。
const HALO_DEPTH := -0.16
## 進到畫面右邊外面這麼近還沒做好的，馬上做完，不再慢慢來
const READY_MARGIN := 1.5


## 一塊鐵絲的所有東西都掛在 holder 底下，收的時候一次收掉。
class Stretch:
	extends RefCounted
	var holder: Node3D
	var right_x: float = 0.0


## 還沒做的一件小事。一塊鐵絲拆成好幾件，一格做一件，接新的一塊才不會卡。
class Chore:
	extends RefCounted
	var left_x: float = 0.0
	var work: Callable


var _stretches: Array[Stretch] = []
var _chores: Array[Chore] = []
var _sight_right := 0.0
var _backdrop: MeshInstance3D
var _backdrop_material: ShaderMaterial
var _lamp_light: OmniLight3D
var _base: MachineBase
var _spark_look: SparkLook
var _hit_sparks: HitSparks
## 每一塊共用同一份材質，才不用一直重新準備
var _wire_material: StandardMaterial3D
var _halo_material: ShaderMaterial
var _bracket_paint: StandardMaterial3D


func _ready() -> void:
	_backdrop = StageLook.new_painted_strip(BACKDROP_SHADER, 0.0, StageLook.VIEW_HEIGHT)
	_backdrop.position.z = BACKDROP_DEPTH
	_backdrop_material = _backdrop.material_override as ShaderMaterial
	_backdrop_material.set_shader_parameter("period", BACKDROP_PERIOD)
	_backdrop_material.set_shader_parameter("lamp_x", LAMP_X)
	add_child(_backdrop)
	_lamp_light = OmniLight3D.new()
	_lamp_light.light_color = LAMP_LIGHT_COLOR
	_lamp_light.omni_range = LAMP_LIGHT_RANGE
	add_child(_lamp_light)
	_base = MachineBase.new()
	add_child(_base)
	_wire_material = StageLook.chrome_wire()
	_halo_material = ShaderMaterial.new()
	_halo_material.shader = GLOW_SHADER
	_bracket_paint = WireBrackets.new_paint()
	_spark_look = SparkLook.new()
	add_child(_spark_look)
	_hit_sparks = HitSparks.new()
	add_child(_hit_sparks)
	follow(StageLook.view_rect().get_center().x)


func _process(_delta: float) -> void:
	if not _chores.is_empty():
		_do_next_chore()


## 新的一局開始前叫：上一局的東西全部收掉。
func start_run() -> void:
	_chores.clear()
	for stretch: Stretch in _stretches:
		stretch.holder.queue_free()
	_stretches.clear()
	_spark_look.clear()
	_hit_sparks.clear()
	_base.calm()


## 接上新的幾塊鐵絲。畫面看得到的馬上做好，還在畫面外的接下來幾格慢慢做。
func add_pieces(pieces: Array[Track.Piece]) -> void:
	for piece: Track.Piece in pieces:
		var stretch := Stretch.new()
		stretch.holder = Node3D.new()
		stretch.right_x = piece.right_x
		_stretches.append(stretch)
		add_child(stretch.holder)
		# 走一次 WirePath 把重複的點濾掉，跟判定用的一樣；重複的點會在光暈上留一道細痕
		var path := WirePath.new()
		path.append_points(piece.points)
		var left_x := piece.points[0].x
		_add_chore(left_x, _add_wire.bind(stretch.holder, path))
		_add_chore(left_x, _add_halo.bind(stretch.holder, path))
		_add_chore(left_x, _add_supports.bind(stretch.holder, path, piece.kind))
	_finish_visible_chores()


## 整塊都在 across 左邊的收掉。
func drop_left_of(across: float) -> void:
	while not _stretches.is_empty() and _stretches[0].right_x < across:
		var stretch: Stretch = _stretches.pop_front()
		stretch.holder.queue_free()
	_spark_look.drop_left_of(across)


func add_sparks(sparks: Array[SparkField.Spark]) -> void:
	for spark: SparkField.Spark in sparks:
		_spark_look.add(spark)


## 撿到的時候叫。
func take_spark(spark: SparkField.Spark) -> void:
	_spark_look.take(spark)


## 漏掉的時候叫。
func miss_spark(spark: SparkField.Spark) -> void:
	_spark_look.miss(spark)


## 每一格叫，camera_x 是鏡頭現在的 x。
func follow(camera_x: float) -> void:
	_sight_right = camera_x + StageLook.view_rect().size.x * 0.5
	var home_x := StageLook.view_rect().get_center().x
	# 走很遠之後數字會大到 shader 算不準，先在這裡繞回一個重複以內
	var scroll := fposmod(home_x + (camera_x - home_x) * BACKDROP_PARALLAX, BACKDROP_PERIOD)
	_backdrop.position.x = camera_x
	_backdrop_material.set_shader_parameter("scroll", scroll)
	var half_period := BACKDROP_PERIOD * 0.5
	var lamp_offset := wrapf(LAMP_X - scroll, -half_period, half_period)
	_lamp_light.position = Vector3(camera_x + lamp_offset, LAMP_LIGHT_Y, LAMP_LIGHT_DEPTH)
	_lamp_light.light_energy = (
		LAMP_LIGHT_ENERGY * (1.0 - smoothstep(LAMP_FADE_FROM, half_period, absf(lamp_offset)))
	)
	_base.follow(camera_x, lamp_offset, BACKDROP_PERIOD)
	_finish_visible_chores()


## 碰到的時候叫。火花爆在環碰到鐵絲的那一點。
func show_hit(contact: Vector3) -> void:
	_hit_sparks.burst_hit(contact)
	_base.flicker()


## 破紀錄的時候叫：從 at（環的位置）往上噴金色的火星。
func show_record(at: Vector3) -> void:
	_hit_sparks.burst_cheer(at)


func _add_chore(left_x: float, work: Callable) -> void:
	var chore := Chore.new()
	chore.left_x = left_x
	chore.work = work
	_chores.append(chore)


func _do_next_chore() -> void:
	var chore: Chore = _chores.pop_front()
	chore.work.call()


func _finish_visible_chores() -> void:
	while not _chores.is_empty() and _chores[0].left_x < _sight_right + READY_MARGIN:
		_do_next_chore()


## 畫出來的管子用的就是判定的那一串點。每一塊的頭尾都是水平的，兩塊的管口剛好對在一起。
func _add_wire(holder: Node3D, path: WirePath) -> void:
	var wire := MeshInstance3D.new()
	wire.mesh = WireMesh.build(path.points(), WirePath.RADIUS)
	wire.material_override = _wire_material
	holder.add_child(wire)


func _add_halo(holder: Node3D, path: WirePath) -> void:
	var halo := MeshInstance3D.new()
	halo.mesh = WireMesh.build(path.points(), HALO_RADIUS)
	halo.material_override = _halo_material
	halo.position.z = HALO_DEPTH
	holder.add_child(halo)


func _add_supports(holder: Node3D, path: WirePath, kind: StringName) -> void:
	holder.add_child(WireBrackets.build(path, _bracket_paint))
	if kind == &"start":
		holder.add_child(EndPosts.build_start(path.point_at(0.0)))
