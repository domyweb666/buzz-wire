class_name PieceCatalog
extends RefCounted
## 鐵絲造型的名字，還有三種圖案（貓、皇冠、愛心）長什麼樣子。
##
## 怎麼排成格子在 MazeModules，怎麼一層一層疊起來在 MazeBand。

const COMB := &"comb"
const SNAKE := &"snake"
const TANGLE := &"tangle"
const BOX := &"box"
const SPIRAL := &"spiral"
const BIG_SPIRAL := &"big_spiral"
const CAT := &"cat"
const CROWN := &"crown"
const HEART := &"heart"
const KINDS: Array[StringName] = [COMB, SNAKE, TANGLE, BOX, SPIRAL, BIG_SPIRAL, CAT, CROWN, HEART]
## 這幾種有圖案，走完有加分
const UPRIGHT_KINDS: Array[StringName] = [CAT, CROWN, HEART]
## 耳朵、尖角這些要尖的地方的圓角（公尺）。改小要重跑 track_test.gd。
const TIP_RADIUS := 0.28


## 圖案的轉折點，從底部缺口的右邊進去、逆時針描一圈、從缺口的左邊出來。
## x 是離左緣、y 是離底部幾成，z 是圓角（公尺）。最後一點是缺口的左邊，右邊由 MazeModules 補。
static func outline(kind: StringName, rng: RandomNumberGenerator) -> Array[Vector3]:
	match kind:
		CROWN:
			return _crown(rng)
		HEART:
			return _heart(rng)
		_:
			return _cat(rng)


## 貓頭：下巴、右臉頰、右耳尖、額頭、左耳尖、左臉頰，回到下巴。
static func _cat(rng: RandomNumberGenerator) -> Array[Vector3]:
	var brow := rng.randf_range(0.62, 0.7)
	var ear := rng.randf_range(0.02, 0.07)
	return [
		Vector3(0.75, 0.0, 0.7),
		Vector3(1.0, 0.36, 0.9),
		Vector3(1.0 - ear, 1.0, TIP_RADIUS),
		Vector3(0.68, brow, TIP_RADIUS),
		Vector3(0.32, brow, TIP_RADIUS),
		Vector3(ear, 1.0, TIP_RADIUS),
		Vector3(0.0, 0.36, 0.9),
		Vector3(0.25, 0.0, TIP_RADIUS),
	]


## 皇冠：平的底、三個朝上的尖角。
static func _crown(rng: RandomNumberGenerator) -> Array[Vector3]:
	var side_tip := rng.randf_range(0.8, 0.9)
	var dip := rng.randf_range(0.34, 0.42)
	return [
		Vector3(0.88, 0.0, TIP_RADIUS),
		Vector3(1.0, side_tip, TIP_RADIUS),
		Vector3(0.7, dip, TIP_RADIUS),
		Vector3(0.5, 1.0, TIP_RADIUS),
		Vector3(0.3, dip, TIP_RADIUS),
		Vector3(0.0, side_tip, TIP_RADIUS),
		Vector3(0.12, 0.0, TIP_RADIUS),
	]


## 愛心：尖端朝下，兩個圓頂朝上。
static func _heart(rng: RandomNumberGenerator) -> Array[Vector3]:
	var dip := rng.randf_range(0.6, 0.68)
	return [
		Vector3(1.0, 0.55, 0.8),
		Vector3(0.97, 1.0, 0.75),
		Vector3(0.6, 1.0, 0.6),
		Vector3(0.5, dip, TIP_RADIUS),
		Vector3(0.4, 1.0, 0.6),
		Vector3(0.03, 1.0, 0.75),
		Vector3(0.0, 0.55, 0.8),
		Vector3(0.44, 0.0, TIP_RADIUS),
	]
