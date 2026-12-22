class_name SimPlayer
extends RefCounted
## 模擬玩家：每一格算出環該拖去哪裡。純計算，只給存活表和自動試玩用，不是真人，也沒有用真人校準過。
##
## 手穩的檔位照著打算走的路線走，一點誤差都沒有，用來證明路過得去、電夠用。
## 會抖的檔位只知道「剛才」偏了多少，慢半拍才修，而且走越快抖越大。

const PERFECT := &"perfect"
const NOVICE := &"novice"
const AVERAGE := &"average"
const EXPERT := &"expert"
const NO_SPARKS := &"no_sparks"
const SLOW := &"slow"
const BLIND := &"blind"
const BLIND_STEADY := &"blind_steady"

## speed：直線上每秒走幾公尺。greed：看到一顆光點會去撿的機會。
## wobble：手停著也有的抖動（每秒公尺）。wobble_per_speed：每秒每走 1 公尺再多抖多少。
## delay：看到偏了要幾秒才開始修。misread：看彎道會早轉或晚轉幾秒。
## 沒寫 wobble 的就是手完全不抖。
const HANDS: Dictionary[StringName, Dictionary] = {
	PERFECT: {"speed": 2.0, "greed": 1.0},
	NO_SPARKS: {"speed": 1.5, "greed": 0.0},
	SLOW: {"speed": 0.4, "greed": 1.0},
	BLIND_STEADY: {"speed": 1.5, "greed": 0.0},
	NOVICE:
	{
		"speed": 1.2,
		"greed": 0.7,
		"wobble": 0.022,
		"wobble_per_speed": 0.06,
		"delay": 0.3,
		"misread": 0.022
	},
	AVERAGE:
	{
		"speed": 1.5,
		"greed": 0.88,
		"wobble": 0.015,
		"wobble_per_speed": 0.038,
		"delay": 0.23,
		"misread": 0.014
	},
	EXPERT:
	{
		"speed": 1.8,
		"greed": 0.97,
		"wobble": 0.008,
		"wobble_per_speed": 0.02,
		"delay": 0.18,
		"misread": 0.008
	},
	# 手跟新手一樣，看得到鐵絲，但是完全不看光點
	BLIND:
	{
		"speed": 1.2,
		"greed": 0.0,
		"wobble": 0.022,
		"wobble_per_speed": 0.06,
		"delay": 0.3,
		"misread": 0.022
	},
}
## 不看光點的人每隔這麼多秒換一側
const BLIND_BEAT_SECONDS := 0.8
## 越大換側換得越快、停在兩側的時間越長
const BLIND_SWING := 1.8
## 手抖的方向大約維持這麼久才會變，抖動才是平滑的
const WOBBLE_LASTS_SECONDS := 0.25
## 看錯彎道的程度大約維持這麼久
const MISREAD_LASTS_SECONDS := 0.5
## 每秒把看到的偏差修掉幾倍。修太急加上慢半拍會左右晃。
const FIX_PER_SECOND := 3.5
## 前面這麼遠有彎就放慢，90 度的彎會放慢幾成
const BEND_AHEAD_METERS := 0.35
const BEND_SLOWDOWN := 0.35
## 電剩不到這麼多就開始趕，電快沒的時候快幾成
const RUSH_BELOW_POWER := 0.4
const RUSH_SPEEDUP := 0.35
## 離光點這麼近的時候已經偏好了，離這麼遠才開始偏
const SHIFT_HOLD_METERS := 0.12
const SHIFT_START_METERS := 0.32
## 看得到前面這麼遠的光點，這時候決定要不要撿
const SEE_AHEAD_METERS := 3.0
## 手穩的檔位打算走的位置最多比環超前這麼遠
const LONGEST_LEAD := 0.3
## 用這麼長一小段鐵絲算手該往哪個方向走
const HEADING_METERS := 0.03

var _hand: Dictionary
var _is_steady := true
var _is_blind := false
var _rng := RandomNumberGenerator.new()
var _seconds := 0.0
## 打算撿的光點。撿到之後還要留著，手才不會一撿到就突然彈回正中間。
var _wanted: Array[SparkField.Spark] = []
var _seen_until := 0.0
var _plan_meters := 0.0
var _wobble := Vector3.ZERO
var _misread := 0.0
var _seen_errors: Array[Vector3] = []


func _init(profile_name: StringName, noise_seed: int) -> void:
	if not HANDS.has(profile_name):
		push_error("SimPlayer：沒有 %s 這個檔位，改用 perfect" % profile_name)
		profile_name = PERFECT
	_hand = HANDS[profile_name]
	_is_steady = not _hand.has("wobble")
	_is_blind = profile_name == BLIND or profile_name == BLIND_STEADY
	_rng.seed = noise_seed


func next_target(rules: RunRules, delta: float) -> Vector3:
	_seconds += delta
	_look_ahead(rules)
	if _is_steady:
		return _steady_target(rules, delta)
	return _shaky_target(rules, delta)


func _look_ahead(rules: RunRules) -> void:
	for spark: SparkField.Spark in rules.sparks:
		if spark.meters > rules.ring.meters + SEE_AHEAD_METERS:
			break
		if spark.meters <= _seen_until:
			continue
		_seen_until = spark.meters
		if _rng.randf() < float(_hand["greed"]):
			_wanted.append(spark)
	while not _wanted.is_empty() and _wanted[0].meters < rules.ring.meters - 1.0:
		_wanted.pop_front()


func _steady_target(rules: RunRules, delta: float) -> Vector3:
	_plan_meters = minf(
		maxf(_plan_meters, rules.ring.meters) + float(_hand["speed"]) * delta,
		rules.ring.meters + LONGEST_LEAD
	)
	return _planned_spot(rules, _plan_meters, _seconds)


func _shaky_target(rules: RunRules, delta: float) -> Vector3:
	var speed := _speed_now(rules)
	var strength := float(_hand["wobble"]) + float(_hand["wobble_per_speed"]) * speed
	var kept := exp(-delta / WOBBLE_LASTS_SECONDS)
	var fresh := strength * sqrt(1.0 - kept * kept)
	_wobble = _wobble * kept + Vector3(_rng.randfn(), _rng.randfn(), 0.0) * fresh
	kept = exp(-delta / MISREAD_LASTS_SECONDS)
	fresh = float(_hand["misread"]) * sqrt(1.0 - kept * kept)
	_misread = _misread * kept + _rng.randfn() * fresh
	# 手往哪個方向走是照「以為自己在的地方」決定的，彎道就會早轉或晚轉
	var believed := rules.ring.meters + _misread * speed
	var later := _seconds + HEADING_METERS / speed
	var ahead := _planned_spot(rules, believed + HEADING_METERS, later)
	var along := (ahead - _planned_spot(rules, believed, _seconds)) / HEADING_METERS
	var error := _planned_spot(rules, rules.ring.meters, _seconds) - rules.ring.center
	var fixing := _error_seen(error, delta) * FIX_PER_SECOND
	return rules.ring.center + (along * speed + fixing + _wobble) * delta


## 回傳 delay 秒以前偏了多少，還沒看到就是零。
func _error_seen(error: Vector3, delta: float) -> Vector3:
	_seen_errors.append(error)
	if _seen_errors.size() <= roundi(float(_hand["delay"]) / delta):
		return Vector3.ZERO
	return _seen_errors.pop_front()


func _speed_now(rules: RunRules) -> float:
	var here := RingWalk.axis_at(rules.track.path, rules.ring.meters)
	var ahead := RingWalk.axis_at(rules.track.path, rules.ring.meters + BEND_AHEAD_METERS)
	var bend := clampf(here.angle_to(ahead) / (PI * 0.5), 0.0, 1.0)
	var rush := clampf(1.0 - rules.power / RUSH_BELOW_POWER, 0.0, 1.0)
	return float(_hand["speed"]) * (1.0 - BEND_SLOWDOWN * bend) * (1.0 + RUSH_SPEEDUP * rush)


## 打算在第 meters 公尺、第 seconds 秒的時候把環心放在哪裡。
func _planned_spot(rules: RunRules, meters: float, seconds: float) -> Vector3:
	var path := rules.track.path
	var shift := _planned_shift(rules, meters, seconds)
	return path.point_at(meters) + RingWalk.axis_at(path, meters) * shift


func _planned_shift(rules: RunRules, meters: float, seconds: float) -> float:
	# 剛好撿得到跟碰到鐵絲的正中間，兩邊留的空間一樣多
	var slack := rules.inner_radius() - WirePath.RADIUS
	var reach := (SparkField.needed_shift(meters) + slack) * 0.5
	if _is_blind:
		return reach * _blind_side(seconds)
	var side := 0.0
	var nearest := SHIFT_START_METERS
	for spark: SparkField.Spark in _wanted:
		var away := absf(spark.meters - meters)
		if away < nearest:
			nearest = away
			side = spark.side
	return reach * side * (1.0 - smoothstep(SHIFT_HOLD_METERS, SHIFT_START_METERS, nearest))


## 1 是整個偏到一側，-1 是另一側。換側的時候慢慢移過去，不是一格跳過去。
static func _blind_side(seconds: float) -> float:
	return clampf(sin(seconds * PI / BLIND_BEAT_SECONDS) * BLIND_SWING, -1.0, 1.0)
