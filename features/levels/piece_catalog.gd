class_name PieceCatalog
extends RefCounted
## 十種鐵絲造型。每一塊從左邊橫著進來、往右邊橫著出去，中間怎麼折每次都不一樣。
##
## 每一塊只待在自己那一段寬度裡，所以任兩塊都能接，不會撞到別塊。
## 改完要跑 track_test.gd，它會抽很多塊檢查環過不過得去。

const WAVES := &"waves"
const STAIRS := &"stairs"
const SAW := &"saw"
const COMB := &"comb"
const CAT := &"cat"
const SNAKE := &"snake"
const CROWN := &"crown"
const HEART := &"heart"
const SPIRAL := &"spiral"
const BIG_SPIRAL := &"big_spiral"
const KINDS: Array[StringName] = [
	WAVES, STAIRS, SAW, COMB, CAT, SNAKE, CROWN, HEART, SPIRAL, BIG_SPIRAL
]
## 走到這麼遠才會出現，跟 KINDS 一一對應
const UNLOCK_METERS: Array[float] = [0.0, 0.0, 0.0, 15.0, 15.0, 40.0, 40.0, 70.0, 70.0, 130.0]
## 這幾種有圖案，上下翻過來就認不出來了
const UPRIGHT_KINDS: Array[StringName] = [CAT, CROWN, HEART]
## 鐵絲最高和最低走到哪裡（公尺）
const LOW := 0.55
const HIGH := 4.45
const MIDDLE := 2.5
## 相鄰兩段平行的鐵絲隔多遠：最鬆和最密
const LOOSE_PITCH := 0.95
const TIGHT_PITCH := 0.6
const LOOSE_RADIUS := 0.45
const TIGHT_RADIUS := 0.27
## 進場的高度跟造型要的差不到這麼多，就照進場的高度畫，不另外折一下
const SAME_HEIGHT := 0.4


## 抽一塊。tightness 是 0 到 1，越大越密。回傳轉折點，第一點在 (0, entry_y)。
static func build(
	kind: StringName, rng: RandomNumberGenerator, tightness: float, entry_y: float
) -> PackedVector3Array:
	var is_flipped := not UPRIGHT_KINDS.has(kind) and rng.randf() < 0.5
	var pen := PiecePen.new(MIDDLE * 2.0 - entry_y if is_flipped else entry_y)
	if UPRIGHT_KINDS.has(kind):
		_draw_picture(kind, pen, rng, tightness)
	else:
		_draw_pattern(kind, pen, rng, tightness)
	if is_flipped:
		pen.flip(MIDDLE * 2.0)
	return pen.fitted_corners()


static func _draw_pattern(
	kind: StringName, pen: PiecePen, rng: RandomNumberGenerator, tightness: float
) -> void:
	match kind:
		STAIRS:
			_stairs(pen, rng, tightness)
		SAW:
			_saw(pen, rng, tightness)
		COMB:
			_comb(pen, rng, tightness)
		SNAKE:
			_snake(pen, rng, tightness)
		SPIRAL:
			_spiral(pen, rng, 2, lerpf(1.0, 0.65, tightness))
		BIG_SPIRAL:
			_spiral(pen, rng, 4, 0.56)
		_:
			_waves(pen, rng, tightness)


static func _draw_picture(
	kind: StringName, pen: PiecePen, rng: RandomNumberGenerator, tightness: float
) -> void:
	match kind:
		CROWN:
			_crown(pen, rng, tightness)
		HEART:
			_heart(pen, rng, tightness)
		_:
			_cat(pen, rng, tightness)


static func _pitch(tightness: float) -> float:
	return lerpf(LOOSE_PITCH, TIGHT_PITCH, tightness)


static func _radius(tightness: float) -> float:
	return lerpf(LOOSE_RADIUS, TIGHT_RADIUS, tightness)


## 從進場的高度折到 height，回傳折完站在哪個 x。高度差不多就直接走過去。
static func _approach(pen: PiecePen, height: float, pitch: float, radius: float) -> float:
	if absf(pen.last_height() - height) < SAME_HEIGHT:
		return pitch * 0.5
	pen.to(pitch, pen.last_height(), radius)
	pen.to(pitch, height, radius)
	return pitch


static func _leave(pen: PiecePen, across: float, height: float, pitch: float) -> void:
	pen.to(across, height, 0.0)
	pen.to(across + pitch * 0.5, height, 0.0)


## 上下的波浪，每個浪頭高低不一樣。
static func _waves(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var radius := _radius(tightness) + 0.1
	var across := _pitch(tightness)
	pen.to(across, pen.last_height(), radius)
	var is_going_up := pen.last_height() < MIDDLE
	for count: int in range(rng.randi_range(2, 4)):
		across += lerpf(1.35, 0.95, tightness) * rng.randf_range(0.9, 1.25)
		var height := rng.randf_range(3.2, HIGH) if is_going_up else rng.randf_range(LOW, 1.8)
		pen.to(across, height, radius)
		is_going_up = not is_going_up
	across += rng.randf_range(1.0, 1.3)
	var exit_y := rng.randf_range(1.6, 3.4)
	pen.to(across, exit_y, radius)
	pen.to(across + _pitch(tightness) * 0.5, exit_y, 0.0)


## 一階一階的方折，有時上有時下。
static func _stairs(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var radius := _radius(tightness) * 0.8
	var across := _pitch(tightness)
	for count: int in range(rng.randi_range(3, 5)):
		var here := pen.last_height()
		var rise := rng.randf_range(0.9, 2.2)
		var is_going_up := here < LOW + rise or (here + rise < HIGH and rng.randf() < 0.5)
		pen.to(across, here, radius)
		pen.to(across, clampf(here + (rise if is_going_up else -rise), LOW, HIGH), radius)
		across += _pitch(tightness) * rng.randf_range(1.0, 1.5)
	pen.to(across, pen.last_height(), 0.0)


## 左右來回往上爬的尖鋸齒。
static func _saw(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var pitch := _pitch(tightness)
	var radius := maxf(_radius(tightness) * 0.8, 0.23)
	var strokes := 5 if rng.randf() < tightness * 0.6 else 3
	var start := _approach(pen, LOW, pitch, radius)
	var rise := (HIGH - pen.last_height()) / float(strokes) * rng.randf_range(0.88, 1.0)
	var height := pen.last_height()
	if start < pitch:
		start = pitch
		pen.to(start, height, radius)
	var left := start + pitch
	var right := left + rng.randf_range(2.0, 2.8)
	for stroke: int in range(strokes - 1):
		height += rise
		pen.to(right if stroke % 2 == 0 else left, height, radius)
	height += rise
	var exit_x := right + pitch
	pen.to(exit_x, height, radius)
	pen.to(exit_x + pitch * 0.5, height, 0.0)


## 直的一上一下，長短不一。
static func _comb(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var pitch := _pitch(tightness)
	var across := pitch
	var is_going_up := pen.last_height() < MIDDLE
	for count: int in range(rng.randi_range(3, 4 + roundi(tightness * 3.0))):
		pen.to(across, pen.last_height(), pitch * 0.5)
		var height := rng.randf_range(3.2, HIGH) if is_going_up else rng.randf_range(LOW, 1.8)
		pen.to(across, height, pitch * 0.5)
		is_going_up = not is_going_up
		across += pitch * rng.randf_range(1.0, 1.3)
	pen.to(across, pen.last_height(), 0.0)


## 橫的一來一回往上疊。
static func _snake(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var pitch := _pitch(tightness)
	_approach(pen, LOW, pitch, _radius(tightness))
	var left := pitch * 2.0
	var right := left + rng.randf_range(1.8, 3.0)
	var height := pen.last_height()
	for turn: int in range(4 if rng.randf() < tightness else 2):
		var side := right if turn % 2 == 0 else left
		pen.to(side, height, pitch * 0.5)
		height += pitch * rng.randf_range(1.0, 1.15)
		pen.to(side, height, pitch * 0.5)
	pen.to(right + pitch, height, 0.0)


## 繞進去、在正中間反轉、再繞出來。turns 是一邊繞幾個半圈（要是偶數），pitch 是一圈隔多遠。
static func _spiral(pen: PiecePen, rng: RandomNumberGenerator, turns: int, pitch: float) -> void:
	var widest := (float(turns) - 0.5) * pitch
	# 要從螺旋的上半部進來才繞得下去
	if pen.last_height() < MIDDLE + pitch:
		_approach(pen, minf(MIDDLE + widest, HIGH), pitch, TIGHT_RADIUS)
	var center_x := pitch * 2.0 + widest
	pen.to(center_x - widest, pen.last_height(), TIGHT_RADIUS)
	var across := -widest
	var is_bottom := true
	var arcs: Array[float] = []
	for turn: int in range(turns):
		arcs.append((float(turns - turn) - 0.5) * pitch)
	for turn: int in range(turns):
		arcs.append((float(turn) + 0.5) * pitch)
	for index: int in range(arcs.size()):
		var half := arcs[index]
		var side := MIDDLE - half if is_bottom else MIDDLE + half
		var toward := 1.0 if (index < turns) == is_bottom else -1.0
		pen.to(center_x + across, side, half)
		across += toward * half * 2.0
		pen.to(center_x + across, side, half)
		is_bottom = not is_bottom
	var exit_y := rng.randf_range(LOW, MIDDLE - pitch)
	pen.to(center_x + across, exit_y, TIGHT_RADIUS)
	pen.to(center_x + across + pitch, exit_y, 0.0)


## 貓頭：左下巴、左臉頰、左耳尖、額頭、右耳尖、右臉頰、右下巴。
static func _cat(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var radius := maxf(_radius(tightness) * 0.8, 0.25)
	var base := LOW + 0.1
	var left := _approach(pen, base, _pitch(tightness), radius) + 0.8
	base = pen.last_height()
	var ear := rng.randf_range(4.3, 4.75)
	var brow := rng.randf_range(2.9, 3.4)
	var wide := rng.randf_range(0.0, 0.7)
	pen.to(left + 0.4, base, radius)
	pen.to(left, 2.7, radius)
	pen.to(left + 0.15, ear, radius)
	pen.to(left + 1.0, brow, radius)
	pen.to(left + 2.4 + wide, brow, radius)
	pen.to(left + 3.25 + wide, ear, radius)
	pen.to(left + 3.4 + wide, 2.7, radius)
	pen.to(left + 3.0 + wide, base, radius)
	_leave(pen, left + 4.2 + wide, base, _pitch(tightness))


## 皇冠：三個尖角。
static func _crown(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var radius := maxf(_radius(tightness) * 0.8, 0.25)
	var base := LOW + 0.1
	var left := _approach(pen, base, _pitch(tightness), radius) + 0.8
	base = pen.last_height()
	var side_tip := rng.randf_range(3.6, 4.1)
	var middle_tip := rng.randf_range(4.2, 4.75)
	var dip := rng.randf_range(1.8, 2.3)
	pen.to(left + 0.5, base, radius)
	pen.to(left, side_tip, radius)
	pen.to(left + 1.1, dip, radius)
	pen.to(left + 1.95, middle_tip, radius)
	pen.to(left + 2.8, dip, radius)
	pen.to(left + 3.9, side_tip, radius)
	pen.to(left + 3.4, base, radius)
	_leave(pen, left + 4.6, base, _pitch(tightness))


## 愛心，尖端朝下。
static func _heart(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var radius := maxf(_radius(tightness) * 0.8, 0.25)
	var base := LOW + 0.1
	var left := _approach(pen, base, _pitch(tightness), radius) + 0.6
	base = pen.last_height()
	var half := rng.randf_range(1.7, 2.0)
	var middle := left + half
	var dip := rng.randf_range(2.9, 3.3)
	pen.to(middle - 0.35, base, radius)
	pen.to(middle - half, 2.9, 0.6)
	pen.to(middle - half + 0.25, HIGH, 0.6)
	pen.to(middle - 0.5, HIGH, 0.45)
	pen.to(middle, dip, radius)
	pen.to(middle + 0.5, HIGH, 0.45)
	pen.to(middle + half - 0.25, HIGH, 0.6)
	pen.to(middle + half, 2.9, 0.6)
	pen.to(middle + 0.35, base, radius)
	_leave(pen, middle + half + 0.6, base, _pitch(tightness))
