extends SceneTree
## 機關的自動測試：位置每一輪都一樣、碰得到的範圍跟算出來的一樣、隨機排出來的每一個都過得去。
## 跑法：godot --headless --path . --script res://features/hazards/hazard_test.gd -- <抽幾條>

const DEFAULT_TRACKS := 12
const TRACK_METERS := 900.0
## 用這麼快走也要過得去。斜手機最快是 TiltSteer.TOP_SPEED，不能逼人全速衝。
const SPEED := 1.4
## 上下各看這麼多塊，一層最多兩塊，所以隔壁兩層的機關一定看得到
const NEAR_PIECES := 4
const KINDS: Array[StringName] = [Hazard.WHEEL, Hazard.PUSHER, Hazard.GATE]

var _failures := 0
var _counts: Dictionary[StringName, int] = {}


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var tracks := int(arguments[0]) if arguments.size() > 0 else DEFAULT_TRACKS
	for kind: StringName in KINDS:
		_test_repeats(kind)
		_test_area_holds_red(kind)
	_test_gap_signs()
	_test_same_seed_same_hazards()
	_test_check_can_say_no()
	for track_seed: int in range(tracks):
		_test_track(track_seed)
	print("機關數量：%s" % _counts)
	print("hazard_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	if _failures <= 12:
		printerr("失敗：%s" % what)


static func _sample(kind: StringName) -> Hazard:
	var hazard := Hazard.new()
	hazard.kind = kind
	hazard.spot = Vector2(0.0, 5.0)
	hazard.period = 3.0
	hazard.reach = 3.3 if kind == Hazard.PUSHER else 2.0
	hazard.spread = 0.8
	return hazard


func _test_repeats(kind: StringName) -> void:
	var hazard := _sample(kind)
	var probe := Vector2(0.4, 3.2)
	for step: int in range(30):
		var seconds := float(step) * 0.1
		var later := hazard.gap(probe, seconds + hazard.period * 5.0)
		_check(is_equal_approx(hazard.gap(probe, seconds), later), "%s 每一輪要一樣" % kind)


## 範圍外面的點，任何時候都不能碰得到。不然省略不算的時候會漏掉。
func _test_area_holds_red(kind: StringName) -> void:
	var hazard := _sample(kind)
	var area := hazard.area()
	for column: int in range(-30, 31):
		for row: int in range(0, 50):
			var probe := Vector2(float(column) * 0.2, float(row) * 0.2)
			if area.has_point(probe):
				continue
			for step: int in range(12):
				var is_clear := hazard.gap(probe, float(step) * 0.25) >= -0.001
				_check(is_clear, "%s 在範圍外面 %s 碰得到" % [kind, probe])


func _test_gap_signs() -> void:
	var wheel := _sample(Hazard.WHEEL)
	_check(wheel.gap(wheel.wheel_center(0.3), 0.3) < 0.0, "滾輪正中間要碰得到")
	_check(wheel.gap(wheel.spot, 0.0) > 0.0, "吊點碰不到")
	var pusher := _sample(Hazard.PUSHER)
	var held := pusher.period * 0.7
	_check(is_equal_approx(pusher.head_x(held), Hazard.WALL_X - 3.3), "伸到底要到 reach")
	_check(pusher.gap(Vector2(pusher.head_x(held) + 0.2, 5.0), held) < 0.0, "推桿的頭要碰得到")
	_check(pusher.gap(Vector2(Hazard.WALL_X - 0.2, 5.0), held) > 0.0, "後面的桿子碰不到")
	var gate := _sample(Hazard.GATE)
	_check(gate.gap(gate.spot, 0.0) > 0.0, "撥片裡面是安全的")
	_check(gate.gap(gate.spot + Vector2(2.0, 0.0), 0.0) < 0.0, "弧的正中間要碰得到")
	_check(gate.gap(gate.spot + Vector2(0.0, 2.0), 0.0) > 0.0, "缺口的正中間碰不到")


## 推桿順著一條橫的鐵絲從頭掃到尾，環沒地方躲，檢查要說過不去。不然下面全部通過也沒有意義。
func _test_check_can_say_no() -> void:
	var pusher := _sample(Hazard.PUSHER)
	pusher.reach = Hazard.WALL_X * 2.0
	var path := WirePath.new()
	path.append_points(PackedVector3Array([Vector3(6.0, 5.0, 0.0), Vector3(-8.0, 5.0, 0.0)]))
	var hazards: Array[Hazard] = [pusher]
	var whole := Vector2(0.0, 13.0)
	var reached := PassageCheck.walk_on(path, whole, hazards, 0.15, SPEED)
	_check(reached == PassageCheck.STUCK, "順著掃的推桿要檢查得出來過不去")
	pusher.spot.y = 9.0
	reached = PassageCheck.walk_on(path, whole, hazards, 0.15, SPEED)
	_check(reached >= whole.y, "掃不到鐵絲的推桿要過得去")


func _test_same_seed_same_hazards() -> void:
	var first := _listed(5)
	_check(first == _listed(5), "同一個種子要放一樣的機關")
	_check(first != _listed(6), "不同種子要放不一樣的機關")


## 把一條鐵絲上的機關全部寫成字，方便比是不是一模一樣。
static func _listed(track_seed: int) -> PackedStringArray:
	var track := _grown(track_seed)
	var listed := PackedStringArray()
	for piece: Track.Piece in track.pieces:
		for hazard: Hazard in piece.hazards:
			var numbers := [hazard.reach, hazard.side, hazard.period, hazard.phase]
			listed.append("%s %s %s" % [hazard.kind, hazard.spot, numbers])
	return listed


static func _grown(track_seed: int) -> Track:
	var track := Track.new(track_seed)
	while track.path.end_meters() < TRACK_METERS:
		track.extend_to(track.top_y() + 0.1)
	return track


func _test_track(track_seed: int) -> void:
	var track := _grown(track_seed)
	_check(track.pieces[1].hazards.size() == 2, "種子 %d 開局那一層要有兩個機關" % track_seed)
	for index: int in range(track.pieces.size()):
		var piece := track.pieces[index]
		for hazard: Hazard in piece.hazards:
			_test_passable(track, index, hazard, track_seed)
	_test_passable_together(track, track_seed)


## 一層一層往上走，把上下相鄰的機關全部一起算。機關在同一層、在隔壁層都會互相影響，單獨過得去不夠。
func _test_passable_together(track: Track, track_seed: int) -> void:
	var at := track.path.start_meters()
	# 最後幾塊的上面還沒接，機關不齊，不用看
	for index: int in range(track.pieces.size() - NEAR_PIECES):
		var piece := track.pieces[index]
		if piece.end_meters <= at:
			continue
		var nearby: Array[Hazard] = []
		var first := maxi(index - NEAR_PIECES, 0)
		for near: Track.Piece in track.pieces.slice(first, index + NEAR_PIECES + 1):
			nearby.append_array(near.hazards)
		var inner := DifficultyCurve.ring_inner_radius(at)
		var stretch := Vector2(at, piece.end_meters)
		var reached := PassageCheck.walk_on(track.path, stretch, nearby, inner, SPEED)
		if reached == PassageCheck.STUCK:
			_check(false, "種子 %d 從第 %.0f 公尺起，幾個機關一起擋就過不去" % [track_seed, at])
			return
		at = reached


func _test_passable(track: Track, index: int, hazard: Hazard, track_seed: int) -> void:
	_counts[hazard.kind] = _counts.get(hazard.kind, 0) + 1
	# 機關可能掃到上下兩層，前後多看幾塊
	var first := track.pieces[maxi(index - 3, 0)]
	var last := track.pieces[mini(index + 5, track.pieces.size() - 1)]
	var within := Vector2(first.start_meters, last.end_meters)
	var stretch := PassageCheck.stretch_near(track.path, hazard, within)
	var inner := DifficultyCurve.ring_inner_radius(track.pieces[index].start_meters)
	var is_fine := PassageCheck.is_passable(track.path, stretch, hazard, inner, SPEED)
	var where := [track_seed, stretch.x, hazard.kind, track.pieces[index].kind]
	_check(is_fine, "種子 %d 第 %.0f 公尺的 %s 過不去（那一層從 %s 開始）" % where)
