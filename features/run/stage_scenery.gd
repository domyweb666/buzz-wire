class_name StageScenery
extends Node3D
## 所有只管好看的東西：洞洞板、鐵絲和它的影子、木棒、起點的底座、破紀錄線、火花。
##
## 鐵絲一塊一塊接上來，這裡就一塊一塊做、一塊一塊收。都不參與判定。
## 牆不會真的往上擺一長排：板子跟著鏡頭走，孔往下捲，每隔一格重複。桌面和底座只在起點有一座。

const WIRE_SHADER := preload("res://features/wire/copper_wire.gdshader")
## 鐵絲那條帶子的一半寬：鐵絲加描邊，再留一點給變淡的邊緣
const WIRE_HALF_WIDTH := WirePath.RADIUS + 0.035
## 孔的間隔。跟 pegboard.gdshader 的 PEG_GAP 一樣。
const PEG_GAP := 1.08
## 牆的板子每一邊比畫面多出這麼多，邊緣才不會露出來
const WALL_SPARE := 0.5
## 還沒有紀錄，不畫破紀錄線
const NO_RECORD_LINE := -1.0
## 進到畫面上緣外面這麼近還沒做好的，馬上做完，不再慢慢來
const READY_MARGIN := 1.5


## 一塊鐵絲的所有東西都掛在 holder 底下，收的時候一次收掉。
class Stretch:
	extends RefCounted
	var holder: Node3D
	var top_y: float = 0.0
	var hazards: Array[HazardLook] = []


## 還沒做的一件小事。一塊鐵絲拆成好幾件，一格做一件，接新的一塊才不會卡。
class Chore:
	extends RefCounted
	var bottom_y: float = 0.0
	var work: Callable


var _stretches: Array[Stretch] = []
var _chores: Array[Chore] = []
var _record_meters := NO_RECORD_LINE
var _view_size := StageLook.view_size(Vector2(720.0, 1280.0))
var _camera_y := 0.0
var _wall: MeshInstance3D
var _base: MachineBase
var _hit_sparks: HitSparks
## 每一塊共用同一份材質，才不用一直重新準備
var _wire_paint: ShaderMaterial
var _bracket_paint: ShaderMaterial


func _ready() -> void:
	_wall = MeshInstance3D.new()
	_wall.mesh = QuadMesh.new()
	_wall.material_override = StageLook.wall_paint()
	_wall.position.z = StageLook.WALL_DEPTH
	add_child(_wall)
	_base = MachineBase.new()
	add_child(_base)
	_wire_paint = new_wire_paint(StageLook.LAYER_WIRE)
	_bracket_paint = WireBrackets.new_paint()
	_hit_sparks = HitSparks.new()
	add_child(_hit_sparks)
	fit_view(_view_size)


func _process(_delta: float) -> void:
	if not _chores.is_empty():
		_do_next_chore()


static func new_wire_paint(layer: int) -> ShaderMaterial:
	var paint := StageLook.new_paint(WIRE_SHADER, layer)
	paint.set_shader_parameter("wire_radius", WirePath.RADIUS)
	return paint


## 視窗大小變了就叫。view_size 是鏡頭看得到多寬多高（公尺）。
func fit_view(view_size: Vector2) -> void:
	_view_size = view_size
	(_wall.mesh as QuadMesh).size = view_size + Vector2.ONE * WALL_SPARE
	StageLook.wall_paint().set_shader_parameter("view_size", view_size)
	follow(_camera_y)


## 新的一局開始前叫：上一局的東西全部收掉。record_meters 是破紀錄線在第幾公尺。
func start_run(record_meters: float) -> void:
	_record_meters = record_meters
	_chores.clear()
	for stretch: Stretch in _stretches:
		stretch.holder.queue_free()
	_stretches.clear()
	_hit_sparks.clear()
	_base.calm()


## 接上新的幾塊鐵絲。畫面看得到的馬上做好，還在畫面外的接下來幾格慢慢做。
func add_pieces(pieces: Array[Track.Piece]) -> void:
	for piece: Track.Piece in pieces:
		var stretch := Stretch.new()
		stretch.holder = Node3D.new()
		stretch.top_y = piece.top_y
		_stretches.append(stretch)
		add_child(stretch.holder)
		# 走一次 WirePath 把重複的點濾掉，跟判定用的一樣；重複的點沒有方向，帶子會裂開
		var path := WirePath.new()
		path.append_points(piece.points)
		# 同一層的零件一起進畫面，環可能從上面走進去，所以不能只看頭在哪裡
		var bottom_y := piece.bottom_y
		_add_chore(bottom_y, _add_wire.bind(stretch.holder, path))
		_add_chore(bottom_y, _add_shadow.bind(stretch.holder, path))
		_add_chore(bottom_y, _add_supports.bind(stretch.holder, path))
		if not piece.hazards.is_empty():
			_add_chore(bottom_y, _add_hazards.bind(stretch, piece.hazards))
		if piece.start_meters <= _record_meters and _record_meters < piece.end_meters:
			var mark_meters := _record_meters - piece.start_meters
			_add_chore(bottom_y, _add_record_mark.bind(stretch.holder, path, mark_meters))
	_finish_visible_chores()


## 整塊都在 height 下面的收掉。
func drop_below(height: float) -> void:
	while not _stretches.is_empty() and _stretches[0].top_y < height:
		var stretch: Stretch = _stretches.pop_front()
		stretch.holder.queue_free()


## 每一格叫，camera_y 是鏡頭現在的高度。
func follow(camera_y: float) -> void:
	_camera_y = camera_y
	_wall.position.y = camera_y
	var paint := StageLook.wall_paint()
	# 走很遠之後數字會大到 shader 算不準，先在這裡繞回一個重複以內
	paint.set_shader_parameter("scroll", fposmod(camera_y, PEG_GAP))
	paint.set_shader_parameter("table_rise", MachineBase.TABLE_TOP_Y - camera_y)
	_finish_visible_chores()


## 每一格叫，機關都擺到第 seconds 秒的樣子。
func move_hazards(seconds: float) -> void:
	for stretch: Stretch in _stretches:
		for look: HazardLook in stretch.hazards:
			look.show_at(seconds)


## 碰到的時候叫。火花爆在環碰到鐵絲的那一點。
func show_hit(contact: Vector3) -> void:
	_hit_sparks.burst_hit(contact)
	_base.flicker()


## 破紀錄的時候叫：從 at（環的位置）往上噴金色的火星。
func show_record(at: Vector3) -> void:
	_hit_sparks.burst_cheer(at)


func _add_chore(bottom_y: float, work: Callable) -> void:
	var chore := Chore.new()
	chore.bottom_y = bottom_y
	chore.work = work
	_chores.append(chore)


func _do_next_chore() -> void:
	var chore: Chore = _chores.pop_front()
	chore.work.call()


func _finish_visible_chores() -> void:
	while not _chores.is_empty() and _chores[0].bottom_y < _sight_top() + READY_MARGIN:
		_do_next_chore()


## 畫面上緣現在多高。
func _sight_top() -> float:
	return _camera_y + _view_size.y * 0.5


## 畫出來的鐵絲用的就是判定的那一串點。每一塊的頭尾都是直的，兩塊的頭尾剛好對在一起。
func _add_wire(holder: Node3D, path: WirePath) -> void:
	var wire := MeshInstance3D.new()
	wire.mesh = WireMesh.build(path.points(), WIRE_HALF_WIDTH)
	wire.material_override = _wire_paint
	holder.add_child(wire)


func _add_shadow(holder: Node3D, path: WirePath) -> void:
	holder.add_child(StageLook.new_shadow(path.points()))


func _add_supports(holder: Node3D, path: WirePath) -> void:
	holder.add_child(WireBrackets.build(path, _bracket_paint))


func _add_hazards(stretch: Stretch, hazards: Array[Hazard]) -> void:
	for hazard: Hazard in hazards:
		var look := HazardLook.new(hazard)
		stretch.holder.add_child(look)
		stretch.hazards.append(look)


func _add_record_mark(holder: Node3D, path: WirePath, mark_meters: float) -> void:
	holder.add_child(RecordMark.build(path, mark_meters))
