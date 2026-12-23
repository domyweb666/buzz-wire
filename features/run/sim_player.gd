class_name SimPlayer
extends RefCounted
## 模擬玩家：每一格算出環該拖去哪裡。純計算，只給存活表和自動試玩用，不是真人，也沒有用真人校準過。
##
## 手穩的檔位照著鐵絲正中間走，一點誤差都沒有，用來證明路過得去。
## 會抖的檔位只知道「剛才」偏了多少，慢半拍才修，而且走越快抖越大。

const PERFECT := &"perfect"
const NOVICE := &"novice"
const AVERAGE := &"average"
const EXPERT := &"expert"

## speed：直線上每秒走幾公尺。
## wobble：手停著也有的抖動（每秒公尺）。wobble_per_speed：每秒每走 1 公尺再多抖多少。
## delay：看到偏了要幾秒才開始修。misread：看彎道會早轉或晚轉幾秒。
## 沒寫 wobble 的就是手完全不抖。
const HANDS: Dictionary[StringName, Dictionary] = {
	PERFECT: {"speed": 2.0},
	NOVICE:
	{"speed": 1.2, "wobble": 0.022, "wobble_per_speed": 0.06, "delay": 0.3, "misread": 0.022},
	AVERAGE:
	{"speed": 1.5, "wobble": 0.015, "wobble_per_speed": 0.038, "delay": 0.23, "misread": 0.014},
	EXPERT:
	{"speed": 1.8, "wobble": 0.008, "wobble_per_speed": 0.02, "delay": 0.18, "misread": 0.008},
}
## 手抖的方向大約維持這麼久才會變，抖動才是平滑的
const WOBBLE_LASTS_SECONDS := 0.25
## 看錯彎道的程度大約維持這麼久
const MISREAD_LASTS_SECONDS := 0.5
## 每秒把看到的偏差修掉幾倍。修太急加上慢半拍會左右晃。
const FIX_PER_SECOND := 3.5
## 前面這麼遠有彎就放慢，90 度的彎會放慢幾成
const BEND_AHEAD_METERS := 0.35
const BEND_SLOWDOWN := 0.35
## 手穩的檔位打算走的位置最多比環超前這麼遠
const LONGEST_LEAD := 0.3
## 用這麼長一小段鐵絲算手該往哪個方向走
const HEADING_METERS := 0.03

var _hand: Dictionary
var _is_steady := true
var _rng := RandomNumberGenerator.new()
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
	_rng.seed = noise_seed


func next_target(rules: RunRules, delta: float) -> Vector3:
	if _is_steady:
		return _steady_target(rules, delta)
	return _shaky_target(rules, delta)


func _steady_target(rules: RunRules, delta: float) -> Vector3:
	_plan_meters = minf(
		maxf(_plan_meters, rules.ring.meters) + float(_hand["speed"]) * delta,
		rules.ring.meters + LONGEST_LEAD
	)
	return rules.track.path.point_at(_plan_meters)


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
	var path := rules.track.path
	var believed := rules.ring.meters + _misread * speed
	var ahead := path.point_at(believed + HEADING_METERS)
	var along := (ahead - path.point_at(believed)) / HEADING_METERS
	var error := path.point_at(rules.ring.meters) - rules.ring.center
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
	return float(_hand["speed"]) * (1.0 - BEND_SLOWDOWN * bend)
