class_name PiecePen
extends RefCounted
## 畫一塊造型用的筆：一個一個記下轉折點，最後把圓角縮到放得下，交給 LevelShape。
##
## 轉折點的格式見 LevelShape：x、y 是位置，z 是圓角半徑。

## 轉不到這個角度就當成直的，不用圓角
const STRAIGHT_ANGLE := 0.001

var _corners := PackedVector3Array()


func _init(start_y: float) -> void:
	_corners.append(Vector3(0.0, start_y, 0.0))


func to(across: float, height: float, radius: float) -> void:
	_corners.append(Vector3(across, height, radius))


func last_height() -> float:
	return _corners[_corners.size() - 1].y


## 上下翻過來：第 height 公尺的線當鏡子兩邊的總高。
func flip(height: float) -> void:
	for index: int in range(_corners.size()):
		_corners[index].y = height - _corners[index].y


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
