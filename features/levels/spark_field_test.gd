extends SceneTree
## 光點的自動測試：走正中間撿不到、偏到剛好的位置撿得到而且不會碰到鐵絲、同種子一樣、不會太久沒有光點。
## 跑法：godot --headless --path . --script res://features/levels/spark_field_test.gd -- <從第幾個種子> <幾個>

const DEFAULT_SEEDS := 6
const TRACK_METERS := 700.0
## 兩顆光點之間最多隔這麼遠（公尺）
const LONGEST_GAP := 4.0

var _failures := 0
var _gaps := PackedFloat32Array()
var _threaded := 0


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var first := int(arguments[0]) if arguments.size() > 0 else 0
	var seeds := int(arguments[1]) if arguments.size() > 1 else DEFAULT_SEEDS
	for run_seed: int in range(first, first + seeds):
		_test_seed(run_seed)
	_gaps.sort()
	if not _gaps.is_empty():
		print(
			(
				"光點 %d 顆（串在鐵絲上 %d 顆），間隔中位 %.2f、九成五 %.2f、最長 %.2f 公尺"
				% [
					_gaps.size(),
					_threaded,
					_gaps[_gaps.size() / 2],
					_gaps[_gaps.size() * 95 / 100],
					_gaps[_gaps.size() - 1]
				]
			)
		)
	print("spark_field_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	if _failures <= 12:
		printerr("失敗：%s" % what)


func _test_seed(run_seed: int) -> void:
	var track := Track.new(run_seed)
	var field := SparkField.new(run_seed)
	var sparks: Array[SparkField.Spark] = []
	while track.path.end_meters() < TRACK_METERS:
		track.extend_to(track.right_x() + 0.1)
		sparks.append_array(field.extend_along(track))
	# 一次接完再排，要跟邊接邊排一模一樣
	var again := SparkField.new(run_seed).extend_along(track)
	_check(again.size() == sparks.size(), "種子 %d：同一條鐵絲要排出同樣的光點" % run_seed)
	var before := 0.0
	for index: int in range(sparks.size()):
		var spark := sparks[index]
		if index < again.size():
			_check(again[index].position == spark.position, "種子 %d：光點位置要一樣" % run_seed)
		_gaps.append(spark.meters - before)
		_check(
			spark.meters - before <= LONGEST_GAP,
			"種子 %d 第 %.0f 公尺前面 %.1f 公尺沒有光點" % [run_seed, spark.meters, spark.meters - before]
		)
		before = spark.meters
		if spark.side == 0.0:
			_threaded += 1
		else:
			_test_reach(track.path, spark, run_seed)


## 走正中間掃不到。偏到「剛好撿得到」跟「碰到」的正中間，掃得到而且環沒有碰到鐵絲。
func _test_reach(path: WirePath, spark: SparkField.Spark, run_seed: int) -> void:
	var where := "種子 %d 第 %.1f 公尺" % [run_seed, spark.meters]
	var inner := DifficultyCurve.ring_inner_radius(spark.meters)
	var outer := inner + RingController.THICKNESS * 2.0
	var axis := RingWalk.axis_at(path, spark.meters) * spark.side
	var on_wire := path.point_at(spark.meters)
	var from_middle := spark.position.distance_to(on_wire + axis * outer)
	_check(from_middle > SparkField.RADIUS, "%s：走正中間不應該撿得到" % where)
	var shift := (SparkField.needed_shift(spark.meters) + inner - WirePath.RADIUS) * 0.5
	var center := on_wire + axis * shift
	_check(
		spark.position.distance_to(center + axis * outer) <= SparkField.RADIUS,
		"%s：偏過去應該撿得到" % where
	)
	var spot := RingWalk.sweep(path, spark.meters, on_wire, center, inner)
	_check(not spot.is_touching, "%s：偏過去撿不應該碰到鐵絲" % where)
