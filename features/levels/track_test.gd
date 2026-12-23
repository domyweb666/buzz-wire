extends SceneTree
## 隨機鐵絲的自動測試：抽很多條，檢查環都過得去、不會自己打結、每次不一樣、同種子一樣。
## 跑法：godot --headless --path . --script res://features/levels/track_test.gd -- <抽幾條>

const DEFAULT_TRACKS := 40
## 每條接到這麼多公尺。模擬的高手也走不到這裡。
const TRACK_METERS := 700.0
const SAMPLE_METERS := 0.04
## 環套在鐵絲正中間走，兩端離鐵絲的任何一段，至少要有洞本身空隙的這麼多成。
## 用比例不用公尺：環越來越小，洞的空隙也越來越小。急彎的內側本來就會少一點，再低就是被旁邊那一段擠到了。
const ROOM_SHARE := 0.75
## 一塊的旁邊頂多是前後各一塊，檢查時只看這個範圍的鐵絲
const NEIGHBOR_METERS := 25.0
## 鐵絲離左右正中間最遠可以到這裡
const EDGE_X := 2.3

var _failures := 0
var _tightest: Dictionary[StringName, float] = {}
var _counts: Dictionary[StringName, int] = {}
var _lengths: Dictionary[StringName, float] = {}


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var tracks := int(arguments[0]) if arguments.size() > 0 else DEFAULT_TRACKS
	_test_same_seed_same_wire()
	_test_dropping_keeps_meters()
	for track_seed: int in range(tracks):
		_test_track(track_seed)
	for kind: StringName in _counts:
		print(
			(
				"%s：%d 塊、平均 %.1f 公尺、最少有洞的 %.2f 倍（至少要 %.2f）"
				% [kind, _counts[kind], _lengths[kind] / _counts[kind], _tightest[kind], ROOM_SHARE]
			)
		)
	print("track_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	if _failures <= 12:
		printerr("失敗：%s" % what)


func _grown(track_seed: int, meters: float) -> Track:
	var track := Track.new(track_seed)
	while track.path.end_meters() < meters:
		track.extend_to(track.top_y() + 0.1)
	return track


func _test_same_seed_same_wire() -> void:
	var first := _grown(7, 100.0)
	_check(first.path.points() == _grown(7, 100.0).path.points(), "同一個種子要做出同一條鐵絲")
	_check(first.path.points() != _grown(8, 100.0).path.points(), "不同種子要做出不同的鐵絲")


func _test_dropping_keeps_meters() -> void:
	var track := _grown(3, 80.0)
	var spot := track.path.point_at(70.0)
	var end_meters := track.path.end_meters()
	_check(track.drop_below(spot.y - 5.0) > 0, "下面的鐵絲收得掉")
	_check(track.path.point_at(70.0).is_equal_approx(spot), "收掉之後公尺數不能變")
	_check(is_equal_approx(track.path.end_meters(), end_meters), "收掉之後尾端不能變")
	_check(track.path.start_meters() <= track.pieces[0].start_meters, "留著的那幾塊要完整")


func _test_track(track_seed: int) -> void:
	var track := _grown(track_seed, TRACK_METERS)
	var before: StringName = &""
	for index: int in range(1, track.pieces.size()):
		var piece := track.pieces[index]
		_check(piece.kind != before, "種子 %d 連續兩塊都是 %s" % [track_seed, piece.kind])
		before = piece.kind
		var length := piece.end_meters - piece.start_meters
		_counts[piece.kind] = _counts.get(piece.kind, 0) + 1
		_lengths[piece.kind] = _lengths.get(piece.kind, 0.0) + length
		_test_piece(track, piece, track_seed)


func _test_piece(track: Track, piece: Track.Piece, track_seed: int) -> void:
	for point: Vector3 in piece.points:
		if absf(point.x) > EDGE_X:
			_check(false, "種子 %d 的 %s 跑出左右界：%s" % [track_seed, piece.kind, point])
			break
	var nearby := WirePath.new()
	var meters := maxf(piece.start_meters - NEIGHBOR_METERS, 0.0)
	for other: Track.Piece in track.pieces:
		if other.end_meters > meters and other.start_meters < piece.end_meters + NEIGHBOR_METERS:
			nearby.append_points(other.points)
	meters = piece.start_meters
	var smallest := INF
	var inner_radius := DifficultyCurve.ring_inner_radius(piece.start_meters)
	while meters < piece.end_meters:
		var ring_ends := WireCollision.ring_ends(
			track.path.point_at(meters),
			RingWalk.axis_at(track.path, meters),
			inner_radius,
			RingController.THICKNESS
		)
		for ring_end: Vector3 in ring_ends:
			var gap := WireCollision.distance_to_wire(nearby.points(), ring_end)
			smallest = minf(smallest, gap - RingController.THICKNESS - WirePath.RADIUS)
		meters += SAMPLE_METERS
	var share := smallest / (inner_radius - WirePath.RADIUS)
	_tightest[piece.kind] = minf(_tightest.get(piece.kind, INF), share)
	_check(
		share >= ROOM_SHARE,
		"種子 %d 第 %.0f 公尺的 %s 只有洞的 %.2f 倍" % [track_seed, piece.start_meters, piece.kind, share]
	)
