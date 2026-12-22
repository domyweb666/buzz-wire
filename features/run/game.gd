class_name Game
extends Node3D
## 主場景：把手指的拖動交給 RunRules 算，再把結果畫出來、發出聲音。
##
## 規則全部在 RunRules，這裡不判定任何事。鏡頭正面平視，只跟著環左右平移。

## 結束之後，要等這麼久點一下才有反應，免得手還在拖就不小心點掉
const NEXT_DELAY_SECONDS := 0.6
## 環平常在畫面中間偏左這麼遠（公尺），右邊才看得到接下來的鐵絲
const CAMERA_LEAD := 2.4
## 環往回走不到這麼遠，鏡頭就不動。鐵絲常常折回來，鏡頭跟著來回晃會頭暈。
const CAMERA_BACK_SLACK := 2.0
## 鏡頭每秒追上環的快慢，越大跟得越緊
const CAMERA_CATCH_UP := 4.0

## false 就是這一局不寫玩家的最佳紀錄。自動試玩工具會關掉，真人玩的時候一直是 true。
var saves_records := true

var _rules: RunRules
var _camera: Camera3D
var _ring: RingController
var _hud: Hud
var _scenery: StageScenery
var _sounds: RunSounds
var _best_score := BestStore.NO_RECORD
## 鏡頭跟的是這個位置，不是直接跟環
var _anchor_x := 0.0
## 這一局已經慶祝過破紀錄了
var _has_cheered := false
var _is_over := false
## 結束的畫面出現多久了
var _waited_seconds := 0.0


func _ready() -> void:
	_build_stage()
	_best_score = BestStore.load_score()
	start_run(randi())


func _process(delta: float) -> void:
	if _is_over:
		_waited_seconds += delta
	else:
		_play(delta)
	_follow(delta)


## 重新開始一局。同一個 run_seed 永遠是同一條鐵絲，自動試玩工具用它指定。
func start_run(run_seed: int) -> void:
	_rules = RunRules.new(run_seed)
	_is_over = false
	_has_cheered = false
	_anchor_x = _rules.ring.center.x
	_camera.position.x = _anchor_x + CAMERA_LEAD
	_scenery.start_run()
	_add_fresh()
	_ring.show_hurt(false)
	_sounds.quiet()
	_hud.hide_over()
	_hud.show_hint(true)
	_place_ring()
	_follow(0.0)
	_show_numbers()


func rules() -> RunRules:
	return _rules


func is_over() -> bool:
	return _is_over


func best_score() -> int:
	return _best_score


## 鐵絲平面上的一點在螢幕上的哪裡。
func screen_point(point: Vector3) -> Vector2:
	return _camera.unproject_position(point)


func _build_stage() -> void:
	StageLook.add_backdrop(self)
	_camera = StageLook.add_camera(self)
	_scenery = StageScenery.new()
	add_child(_scenery)
	_ring = RingController.new()
	add_child(_ring)
	_ring.pressed.connect(_on_ring_pressed)
	_hud = Hud.new()
	add_child(_hud)
	_sounds = RunSounds.new()
	add_child(_sounds)


func _play(delta: float) -> void:
	var drag_pixels := _ring.take_drag_pixels()
	if drag_pixels != Vector2.ZERO:
		_hud.show_hint(false)
		var target := _point_on_wire_plane(screen_point(_rules.ring.center) + drag_pixels)
		_show_step(_rules.drag_to(target))
		_add_fresh()
		_place_ring()
	_rules.tick(delta, _ring.is_held())
	_sounds.set_closeness(_rules.closeness() if _ring.is_held() else 0.0)
	_cheer_new_record()
	_show_numbers()
	if _rules.ending != RunRules.Ending.NONE:
		_finish()


func _show_step(step: RunRules.Step) -> void:
	for spark: SparkField.Spark in step.missed:
		_scenery.miss_spark(spark)
	if step.broken_chain > 0:
		_hud.break_chain(step.broken_chain)
		_sounds.break_chain()
	for spark: SparkField.Spark in step.picked:
		_scenery.take_spark(spark)
	if not step.picked.is_empty():
		_hud.pop_pick()
		_sounds.pick(_rules.chain)


func _add_fresh() -> void:
	_scenery.add_pieces(_rules.take_fresh_pieces())
	_scenery.add_sparks(_rules.take_fresh_sparks())


func _place_ring() -> void:
	_ring.resize(_rules.inner_radius())
	_ring.place(_rules.ring.center, _rules.ring.axis)


func _follow(delta: float) -> void:
	var ring_x := _rules.ring.center.x
	_anchor_x = clampf(_anchor_x, ring_x, ring_x + CAMERA_BACK_SLACK)
	var catch_up := 1.0 - exp(-CAMERA_CATCH_UP * delta)
	_camera.position.x = lerpf(_camera.position.x, _anchor_x + CAMERA_LEAD, catch_up)
	_scenery.follow(_camera.position.x)
	# 規則收掉哪一塊，畫面才收哪一塊。自己另外算的話，往回走會碰到看不見的鐵絲。
	_scenery.drop_left_of(_rules.track.pieces[0].right_x)
	_hud.follow_ring(screen_point(_rules.ring.center))


func _show_numbers() -> void:
	_hud.show_run(
		_rules.score(),
		_rules.furthest_meters,
		_rules.power,
		_rules.multiplier(),
		_rules.chain,
		_best_score
	)


## 第一次玩沒有紀錄可以破，不慶祝。
func _cheer_new_record() -> void:
	if _has_cheered or _best_score == BestStore.NO_RECORD or _rules.score() <= _best_score:
		return
	_has_cheered = true
	_scenery.show_record(_rules.ring.center)
	_sounds.record()


func _finish() -> void:
	_is_over = true
	_waited_seconds = 0.0
	_ring.release()
	_sounds.quiet()
	var is_touched := _rules.ending == RunRules.Ending.TOUCHED
	if is_touched:
		_ring.show_hurt(true)
		_scenery.show_hit(_rules.ring.contact)
		_hud.flash_hit()
		_sounds.hit()
	else:
		_sounds.run_out()
	var score := _rules.score()
	var is_new_record := BestStore.is_believable(score) and score > _best_score
	var is_saved := true
	if is_new_record:
		_best_score = score
		if saves_records:
			is_saved = BestStore.save_score(score)
	_show_numbers()
	_hud.show_over(
		is_touched,
		score,
		_rules.furthest_meters,
		_rules.longest_chain,
		_best_score,
		is_new_record,
		is_saved
	)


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
	elif _waited_seconds >= NEXT_DELAY_SECONDS:
		start_run(randi())
