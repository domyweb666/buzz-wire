class_name Game
extends Node3D
## 一關的規則：環沿著鐵絲走到終點就過關，碰到一次這一關就重來，計時。
##
## 一關一個畫面，鏡頭固定不動。三關都過了顯示全部過關，再從第一關開始。

enum State { PLAYING, FAILED, CLEARED, ALL_CLEARED }

## 失敗或過關之後，要等這麼久點一下才有反應，免得手還在拖就不小心點掉
const NEXT_DELAY_SECONDS := 0.6

## false 就是這一局不寫玩家的最佳紀錄。自動試玩工具會關掉，真人玩的時候一直是 true。
var saves_records := true

var _state: State = State.PLAYING
var _level_number := 1
var _path: WirePath
var _camera: Camera3D
var _ring: RingController
var _hud: Hud
var _wire: MeshInstance3D
var _scenery: StageScenery
## 環現在套在鐵絲的第幾公尺（可以往回走）
var _ring_meters := 0.0
## 每一關的最佳時間，第幾格就是第幾關，BestStore.NO_RECORD 是還沒有紀錄
var _best_seconds: PackedFloat64Array
var _run_seconds := 0.0
## 按住環開始走了才開始計時
var _is_clock_running := false
## 失敗或過關的畫面出現多久了
var _waited_seconds := 0.0


func _ready() -> void:
	_build_stage()
	_best_seconds = BestStore.load_times(LevelCatalog.count())
	start_level(1)


func _process(delta: float) -> void:
	if _state != State.PLAYING:
		_waited_seconds += delta
		return
	if _is_clock_running:
		_run_seconds += delta
	_move_and_judge()
	_hud.show_run(_level_number, _run_seconds, _best_seconds[_level_number - 1])


## 從頭開始第 level_number 關。失敗重來、進下一關、自動試玩工具指定關卡都走這裡。
func start_level(level_number: int) -> void:
	var points := LevelCatalog.wire_points(level_number)
	if points.size() < 2:
		push_error("Game.start_level：第 %d 關沒有鐵絲，留在原本這一關" % level_number)
		return
	_level_number = level_number
	_path = WirePath.new()
	_path.append_points(points)
	# 畫出來的管子用的就是判定的那一串點
	_wire.mesh = WireMesh.build(_path.points(), WirePath.RADIUS)
	_scenery.dress(_path)
	_ring_meters = 0.0
	_run_seconds = 0.0
	_is_clock_running = false
	_state = State.PLAYING
	_ring.place(_path.point_at(0.0), RingWalk.axis_at(_path, 0.0))
	_ring.show_hurt(false)
	_hud.hide_over()
	_hud.show_hint(true)
	_hud.show_run(_level_number, _run_seconds, _best_seconds[_level_number - 1])


func state() -> State:
	return _state


func level_number() -> int:
	return _level_number


func run_seconds() -> float:
	return _run_seconds


func best_seconds(level_number: int) -> float:
	return _best_seconds[level_number - 1]


func ring_meters() -> float:
	return _ring_meters


func ring_screen_point() -> Vector2:
	return _camera.unproject_position(_ring.center())


## 鐵絲第 meters 公尺那一點在螢幕上的位置。自動試玩工具用它來帶環走。
func wire_screen_point(meters: float) -> Vector2:
	return _camera.unproject_position(_path.point_at(meters))


func _build_stage() -> void:
	StageLook.add_backdrop(self)
	_camera = StageLook.add_camera(self)
	_wire = MeshInstance3D.new()
	_wire.material_override = StageLook.chrome_wire()
	add_child(_wire)
	_scenery = StageScenery.new()
	add_child(_scenery)
	_ring = RingController.new()
	add_child(_ring)
	_ring.pressed.connect(_on_ring_pressed)
	_hud = Hud.new()
	add_child(_hud)


## 手指這一格拖到哪裡，環就沿著鐵絲走到哪裡。切小步和判定都在 RingWalk。
func _move_and_judge() -> void:
	var drag_pixels := _ring.take_drag_pixels()
	if drag_pixels == Vector2.ZERO:
		return
	_hud.show_hint(false)
	_is_clock_running = true
	var target := _point_on_wire_plane(ring_screen_point() + drag_pixels)
	var spot := RingWalk.sweep(_path, _ring_meters, _ring.center(), target)
	_ring_meters = spot.meters
	_ring.place(spot.center, spot.axis)
	if spot.is_touching:
		_fail(spot.contact)
	elif spot.is_at_end:
		_clear()


## 螢幕上的一個點，對到鐵絲所在平面上的哪裡。
func _point_on_wire_plane(screen_point: Vector2) -> Vector3:
	var wire_plane := Plane(Vector3.BACK, 0.0)
	var hit: Variant = wire_plane.intersects_ray(
		_camera.project_ray_origin(screen_point), _camera.project_ray_normal(screen_point)
	)
	if hit == null:
		push_error("Game：鏡頭看不到鐵絲的平面，環留在原地")
		return _ring.center()
	return hit as Vector3


func _fail(contact: Vector3) -> void:
	_state = State.FAILED
	_waited_seconds = 0.0
	_ring.release()
	_ring.show_hurt(true)
	_scenery.show_hit(contact)
	_hud.flash_hit()
	_hud.show_failed()


func _clear() -> void:
	_waited_seconds = 0.0
	_ring.release()
	var best := _best_seconds[_level_number - 1]
	# 不合理的時間（超過一天）不能記，記了之後別關的紀錄也會跟著存不了
	var is_new_record := (
		BestStore.is_believable(_run_seconds)
		and (best == BestStore.NO_RECORD or _run_seconds < best)
	)
	var is_saved := true
	if is_new_record:
		_best_seconds[_level_number - 1] = _run_seconds
		best = _run_seconds
		if saves_records:
			is_saved = BestStore.save_times(_best_seconds)
	_hud.show_run(_level_number, _run_seconds, best)
	_scenery.show_cleared()
	if _level_number >= LevelCatalog.count():
		_state = State.ALL_CLEARED
		_hud.show_all_cleared(_run_seconds, best, is_new_record, is_saved)
		return
	_state = State.CLEARED
	_hud.show_cleared(_level_number, _run_seconds, best, is_new_record, is_saved)


func _on_ring_pressed() -> void:
	if _state == State.PLAYING:
		_hud.show_hint(false)
		return
	if _waited_seconds < NEXT_DELAY_SECONDS:
		return
	match _state:
		State.FAILED:
			start_level(_level_number)
		State.CLEARED:
			start_level(_level_number + 1)
		State.ALL_CLEARED:
			start_level(1)
