class_name PieceCatalog
extends RefCounted
## 十種鐵絲造型。每一塊從左邊橫著進來、往右邊橫著出去，中間怎麼折每次都不一樣。
##
## 這個檔案裡的上下左右是造型自己的座標：x 是往前，y 是高度。
## Track 接上去的時候才整塊轉 90 度，畫面上的鐵絲是由下往上走的。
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
## 走到這麼遠才會出現，跟 KINDS 一一對應。環很小，多數人走不遠，太晚出現就看不到。
const UNLOCK_METERS: Array[float] = [0.0, 0.0, 0.0, 5.0, 5.0, 12.0, 12.0, 22.0, 22.0, 40.0]
## 這幾種有圖案，在畫面上永遠是正的，只會左右翻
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
## 圖案最鬆的時候多寬，最密的時候縮成幾倍
const PICTURE_WIDTH := 3.6
const PICTURE_TIGHT_SCALE := 0.8
## 描完圖案往上走的那條線，離圖案的邊多遠：最鬆和最密
const LOOSE_LANE := 0.75
const TIGHT_LANE := 0.6
## 圖案底下進去和出來的缺口多寬
const GATE_WIDTH := 0.5
## 耳朵、尖角這些要尖的地方的圓角。改小要重跑 track_test.gd。
const TIP_RADIUS := 0.28


## 抽一塊。tightness 是 0 到 1，越大越密。回傳轉折點，第一點在 (0, entry_y)。
static func build(
	kind: StringName, rng: RandomNumberGenerator, tightness: float, entry_y: float
) -> PackedVector3Array:
	# 有圖案的從靠近的那一側進去，其他的隨便翻
	var is_flipped := entry_y < MIDDLE if UPRIGHT_KINDS.has(kind) else rng.randf() < 0.5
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


## 貓頭：下巴、右臉頰、右耳尖、額頭、左耳尖、左臉頰，回到下巴。
static func _cat(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var brow := rng.randf_range(0.62, 0.7)
	var ear := rng.randf_range(0.02, 0.07)
	var outline: Array[Vector3] = [
		Vector3(0.75, 0.0, 0.7),
		Vector3(1.0, 0.36, 0.9),
		Vector3(1.0 - ear, 1.0, TIP_RADIUS),
		Vector3(0.68, brow, TIP_RADIUS),
		Vector3(0.32, brow, TIP_RADIUS),
		Vector3(ear, 1.0, TIP_RADIUS),
		Vector3(0.0, 0.36, 0.9),
		Vector3(0.25, 0.0, TIP_RADIUS),
	]
	_trace(pen, outline, rng.randf_range(3.0, 3.4), tightness)


## 皇冠：平的底、三個朝上的尖角。
static func _crown(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var side_tip := rng.randf_range(0.8, 0.9)
	var dip := rng.randf_range(0.34, 0.42)
	var outline: Array[Vector3] = [
		Vector3(0.88, 0.0, TIP_RADIUS),
		Vector3(1.0, side_tip, TIP_RADIUS),
		Vector3(0.7, dip, TIP_RADIUS),
		Vector3(0.5, 1.0, TIP_RADIUS),
		Vector3(0.3, dip, TIP_RADIUS),
		Vector3(0.0, side_tip, TIP_RADIUS),
		Vector3(0.12, 0.0, TIP_RADIUS),
	]
	_trace(pen, outline, rng.randf_range(2.7, 3.1), tightness)


## 愛心：尖端朝下，兩個圓頂朝上。
static func _heart(pen: PiecePen, rng: RandomNumberGenerator, tightness: float) -> void:
	var dip := rng.randf_range(0.6, 0.68)
	var outline: Array[Vector3] = [
		Vector3(1.0, 0.55, 0.8),
		Vector3(0.97, 1.0, 0.75),
		Vector3(0.6, 1.0, 0.6),
		Vector3(0.5, dip, TIP_RADIUS),
		Vector3(0.4, 1.0, 0.6),
		Vector3(0.03, 1.0, 0.75),
		Vector3(0.0, 0.55, 0.8),
		Vector3(0.44, 0.0, TIP_RADIUS),
	]
	_trace(pen, outline, rng.randf_range(3.1, 3.4), tightness)


## 從缺口的右邊進去，沿著 outline 逆時針描一圈，從缺口的左邊出來，再從圖案的左邊繞上去。
##
## outline 的 x 是離圖案左緣、y 是離圖案底部幾成（照畫面看，不是造型的座標），z 是圓角。
## 最後一點是缺口的左邊，缺口的右邊由這裡補上。圖案和左邊那條線合起來擺在正中間。
static func _trace(pen: PiecePen, outline: Array[Vector3], tall: float, tightness: float) -> void:
	var size := Vector2(PICTURE_WIDTH, tall) * lerpf(1.0, PICTURE_TIGHT_SCALE, tightness)
	var pitch := _pitch(tightness)
	var lane := lerpf(LOOSE_LANE, TIGHT_LANE, tightness)
	var lane_y := MIDDLE + (size.x + lane) * 0.5
	var left_y := lane_y - lane
	var gate := outline[outline.size() - 1]
	var stem_y := left_y - gate.x * size.x - GATE_WIDTH
	var bottom := pitch * 2.0
	if absf(pen.last_height() - stem_y) < SAME_HEIGHT:
		# 差一點點就斜著過去，折兩個彎會太擠
		pen.to(pitch * 0.5, pen.last_height(), TIGHT_RADIUS)
		pen.to(pitch * 1.2, stem_y, TIGHT_RADIUS)
	else:
		pen.to(pitch, pen.last_height(), _radius(tightness))
		pen.to(pitch, stem_y, _radius(tightness))
	pen.to(bottom, stem_y, TIP_RADIUS)
	for corner: Vector3 in outline:
		pen.to(bottom + corner.y * size.y, left_y - corner.x * size.x, corner.z)
	pen.to(bottom, lane_y, _radius(tightness))
	pen.to(bottom + size.y + pitch * 0.5, lane_y, 0.0)
