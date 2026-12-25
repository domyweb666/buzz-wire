class_name PiecePen
extends RefCounted
## 畫一塊鐵絲用的筆：一個一個記下轉折點，最後把圓角縮到放得下，交給 LevelShape。
##
## 轉折點的格式見 LevelShape：x、y 是位置，z 是圓角半徑。

## 轉不到這個角度就當成直的，不用圓角
const STRAIGHT_ANGLE := 0.001

var _corners := PackedVector3Array()


## 跟上一點同一個位置的不記，不然會有一段長度是零。
func to(corner: Vector3) -> void:
	if not _corners.is_empty():
		var last := _corners[_corners.size() - 1]
		if Vector2(last.x, last.y).is_equal_approx(Vector2(corner.x, corner.y)):
			return
	_corners.append(corner)


## 圓角太大、那段直線放不下的，兩頭按比例一起縮小。
func fitted_corners() -> PackedVector3Array:
	var cuts := PackedFloat32Array()
	cuts.resize(_corners.size())
	for index: int in range(1, _corners.size() - 1):
		cuts[index] = _corners[index].z * tan(_turn(index) * 0.5)
	for index: int in range(_corners.size() - 1):
		var wanted := cuts[index] + cuts[index + 1]
		var room := _flat(index).distance_to(_flat(index + 1))
		if wanted > room:
			cuts[index] *= room / wanted
			cuts[index + 1] *= room / wanted
	var fitted := _corners.duplicate()
	for index: int in range(1, _corners.size() - 1):
		var turn := _turn(index)
		fitted[index].z = cuts[index] / tan(turn * 0.5) if turn > STRAIGHT_ANGLE else 0.0
	return fitted


func _flat(index: int) -> Vector2:
	return Vector2(_corners[index].x, _corners[index].y)


func _turn(index: int) -> float:
	var into := _flat(index) - _flat(index - 1)
	var out_of := _flat(index + 1) - _flat(index)
	return absf(into.angle_to(out_of))
