class_name Game
extends Node3D
## 主場景：把傾斜或拖動交給 RunRules 算，再把結果畫出來、發出聲音。
##
## 規則全部在 RunRules，這裡不判定任何事。鏡頭正面平視，只跟著環上下平移。

## 結束之後，按鈕要等這麼久才收，免得手還在拖就不小心點掉。ResultPage 照這個數字鎖按鈕。
const NEXT_DELAY_SECONDS := 0.6
## 環平常比畫面正中間低這麼多（公尺），大約在畫面下面三分之一的地方，上面才看得到接下來的鐵絲
const CAMERA_LEAD := 2.1
## 環往回走不到這麼遠，鏡頭就不動。鐵絲常常折回來，鏡頭跟著上下晃會頭暈。
const CAMERA_BACK_SLACK := 2.0
## 鏡頭每秒追上環的快慢，越大跟得越緊
const CAMERA_CATCH_UP := 4.0

## 斜手機走的時候，畫面卡一下最多當成這麼久，環才不會自己衝一大段
const LONGEST_TILT_SECONDS := 1.0 / 30.0
## 斜著走過這麼遠就算學會了，之後開局不再播示範
const LEARNED_METERS := 10

## false 就是不讀也不寫玩家的紀錄和進度。自動試玩工具會在開始前關掉，真人玩的時候一直是 true。
var saves_records := true

var _rules: RunRules
var _camera: Camera3D
var _ring: RingController
var _hud: Hud
var _scenery: StageScenery
var _sounds: RunSounds
var _best := BestStore.Record.new()
var _progress := ProgressStore.Progress.new()
## 鏡頭跟的是這個位置，不是直接跟環
var _anchor_y := 0.0
## 這一局已經慶祝過破紀錄了
var _has_cheered := false
var _is_over := false


func _ready() -> void:
	_build_stage()
	steer_by_tilt(OS.has_feature("mobile"))
	if saves_records:
		_best = BestStore.load_record()
		_progress = ProgressStore.load_progress()
		Achievements.backfill(_progress, _best.meters)
	start_run(randi())


func _process(delta: float) -> void:
	if not _is_over:
		_play(delta)
	_follow(delta)


## 重新開始一局。同一個 run_seed 永遠是同一條鐵絲，自動試玩工具用它指定。
func start_run(run_seed: int) -> void:
	_rules = RunRules.new(run_seed)
	_is_over = false
	_has_cheered = false
	_anchor_y = _rules.ring.center.y
	_camera.position.y = _camera_target_y()
	_scenery.start_run(_record_line_meters())
	_scenery.add_pieces(_rules.take_fresh_pieces())
	_ring.release()
	_ring.show_hurt(false)
	_sounds.quiet()
	_hud.hide_over()
	_hud.set_lesson(_needs_lesson())
	_hud.show_hint(true)
	_place_ring()
	_follow(0.0)
	_show_numbers()


## 手機用斜的，電腦沒有感應器就用滑鼠拖。自動試玩工具也用它換操作方式。
func steer_by_tilt(is_tilt: bool) -> void:
	_ring.uses_tilt = is_tilt
	_hud.set_hint_for_tilt(is_tilt)


func rules() -> RunRules:
	return _rules


func is_over() -> bool:
	return _is_over


## 鐵絲平面上的一點在螢幕上的哪裡。
func screen_point(point: Vector3) -> Vector2:
	return _camera.unproject_position(point)


func _build_stage() -> void:
	StageLook.add_backdrop(self)
	_camera = StageLook.add_camera(self)
	_scenery = StageScenery.new()
	add_child(_scenery)
	_fit_view()
	get_viewport().size_changed.connect(_fit_view)
	_ring = RingController.new()
	add_child(_ring)
	_ring.pressed.connect(_on_ring_pressed)
	_hud = Hud.new()
	add_child(_hud)
	_hud.retry_pressed.connect(_on_retry_pressed)
	_hud.badges_pressed.connect(_on_badges_pressed)
	_sounds = RunSounds.new()
	add_child(_sounds)


func _play(delta: float) -> void:
	_rules.pass_time(delta)
	var target := _wanted_center(delta)
	if target != _rules.ring.center:
		_hud.show_hint(false)
		_rules.drag_to(target)
		_scenery.add_pieces(_rules.take_fresh_pieces())
		_place_ring()
	if _ring.is_tilt_missing():
		_hud.show_tilt_missing()
	_sounds.set_closeness(_rules.closeness() if _ring.is_held() else 0.0)
	_repeat_lesson()
	_cheer_new_record()
	_show_numbers()
	if _rules.is_over:
		_finish()


func _needs_lesson() -> bool:
	return _ring.uses_tilt and not _progress.has_learned_tilt


## 按了又放開、環還沒走滿 1 公尺，多半是還不知道要斜，所以再播一次。
func _repeat_lesson() -> void:
	if not _needs_lesson() or _ring.is_held() or _ring.is_tilt_missing():
		return
	if _rules.whole_meters() == 0:
		_hud.show_hint(true)


## 玩家這一格想把環帶到哪裡。沒有要動就是原地。
func _wanted_center(delta: float) -> Vector3:
	var center := _rules.ring.center
	if _ring.uses_tilt:
		var step := _ring.tilt_velocity() * minf(delta, LONGEST_TILT_SECONDS)
		return center + Vector3(step.x, step.y, 0.0)
	var drag_pixels := _ring.take_drag_pixels()
	if drag_pixels == Vector2.ZERO:
		return center
	return _point_on_wire_plane(screen_point(center) + drag_pixels)


func _place_ring() -> void:
	_ring.resize(_rules.inner_radius())
	_ring.place(_rules.ring.center, _rules.ring.axis)


func _follow(delta: float) -> void:
	var ring_y := _rules.ring.center.y
	_anchor_y = clampf(_anchor_y, ring_y, ring_y + CAMERA_BACK_SLACK)
	var catch_up := 1.0 - exp(-CAMERA_CATCH_UP * delta)
	_camera.position.y = lerpf(_camera.position.y, _camera_target_y(), catch_up)
	_scenery.follow(_camera.position.y)
	# 規則收掉哪一塊，畫面才收哪一塊。自己另外算的話，往回走會碰到看不見的鐵絲。
	_scenery.drop_below(_rules.track.pieces[0].top_y)


## 視窗大小變了就重算鏡頭：1 公尺永遠一樣大，螢幕高就多看上下，寬就多看左右的牆。
func _fit_view() -> void:
	var view_size := StageLook.view_size(get_viewport().get_visible_rect().size)
	_camera.size = view_size.y
	_camera.position.y = _camera_target_y()
	_scenery.fit_view(view_size)
	_scenery.follow(_camera.position.y)


## 鏡頭想去的高度。開局時停在木桌面剛好貼著畫面下緣的地方，環走高了才跟上去。
func _camera_target_y() -> float:
	return maxf(_anchor_y + CAMERA_LEAD, StageLook.VIEW_BOTTOM_Y + _camera.size * 0.5)


func _show_numbers() -> void:
	_hud.show_run(_rules.whole_meters(), _best.meters)


## 破紀錄線畫在第幾公尺。還沒有紀錄就不畫。
func _record_line_meters() -> float:
	if _best.meters == BestStore.NO_RECORD:
		return StageScenery.NO_RECORD_LINE
	return RunRules.record_line_meters(_best.meters)


## 第一次玩沒有紀錄可以破，不慶祝。
func _cheer_new_record() -> void:
	if _has_cheered or _best.meters == BestStore.NO_RECORD:
		return
	if _rules.whole_meters() <= _best.meters:
		return
	_has_cheered = true
	_scenery.show_record(_rules.ring.center)
	_sounds.record()


func _finish() -> void:
	_is_over = true
	_ring.release()
	_ring.show_hurt(true)
	_scenery.show_hit(_rules.ring.contact)
	_hud.flash_hit()
	_sounds.hit()
	if _ring.uses_tilt and _rules.whole_meters() >= LEARNED_METERS:
		_progress.has_learned_tilt = true
	# 成就要跟這一局之前的最佳比，所以要在 _best 換成新紀錄之前算
	var result := Achievements.finish_run(_rules, _progress, _best.meters)
	result.is_saved = _keep_records()
	_show_numbers()
	_hud.show_over(result)


## 把這一局的最佳公尺和累計進度存起來。回傳有沒有全部存成功，不用存也算成功。
func _keep_records() -> bool:
	var record := BestStore.Record.new()
	record.meters = _rules.whole_meters()
	record.tenths = _rules.whole_tenths()
	var is_furthest := BestStore.is_believable(record) and _rules.beats(_best.meters, _best.tenths)
	if is_furthest:
		_best = record
	if not saves_records:
		return true
	# 兩個檔都要試著存，一個失敗不能害另一個沒存
	var is_progress_saved := ProgressStore.save_progress(_progress)
	var is_best_saved := not is_furthest or BestStore.save_record(record)
	return is_progress_saved and is_best_saved


## 螢幕上的一個點，對到鐵絲所在平面上的哪裡。
func _point_on_wire_plane(on_screen: Vector2) -> Vector3:
	var wire_plane := Plane(Vector3.BACK, 0.0)
	var hit: Variant = wire_plane.intersects_ray(
		_camera.project_ray_origin(on_screen), _camera.project_ray_normal(on_screen)
	)
	if hit == null:
		push_error("Game：鏡頭看不到鐵絲的平面，環留在原地")
		return _rules.ring.center
	return hit as Vector3


func _on_ring_pressed() -> void:
	if not _is_over:
		_hud.show_hint(false)


func _on_retry_pressed() -> void:
	start_run(randi())


func _on_badges_pressed() -> void:
	_hud.show_badges(_progress.got)
