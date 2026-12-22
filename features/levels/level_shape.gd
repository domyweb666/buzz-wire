class_name LevelShape
extends RefCounted
## 把關卡的轉折點變成一串密的點，交給 WirePath。純計算：同樣的轉折點一定得到同樣的點。
##
## 一個轉折點是一個 Vector3：x、y 是位置（公尺，原點在遊玩區左下角），
## z 是這個轉角的圓角半徑。頭尾兩點沒有轉角，半徑不用。
## 鐵絲整條在同一個平面上，所以做出來的點 z 都是 0。

## 遊玩區。鐵絲和環都待在這裡面，上方留給介面的字，下方留給底座。
const PLAY_AREA := Rect2(0.0, 0.0, 11.8, 5.0)
## 圓角切成直線之後，直線離真正的圓弧最多差這麼多。0.002 公尺在畫面上不到一個像素。
const ARC_TOLERANCE := 0.002
## 再小的圓角一步也不轉超過這個角度，不然看得出是折線
const LARGEST_ARC_STEP := PI / 12.0
## 轉不到這個角度就當成直的
const STRAIGHT_ANGLE := 0.001
## 兩個圓角剛好把一段直線用完是合法的（半圓就是這樣拼的），比長度時留一點小數誤差
const FIT_SLACK := 0.0001


## 回傳空的代表轉折點有問題（已經印出錯誤）。
static func build(corners: PackedVector3Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	if corners.size() < 2:
		push_error("LevelShape.build：至少要有起點和終點")
		return points
	points.append(_on_plane(corners[0]))
	# 上一個圓角已經用掉這段直線多長
	var used_length := 0.0
	for index: int in range(1, corners.size() - 1):
		var into := _on_plane(corners[index]) - _on_plane(corners[index - 1])
		var cut_length := _cut_length(corners, index)
		if used_length + cut_length > into.length() + FIT_SLACK:
			push_error("LevelShape.build：第 %d 個轉折點的圓角太大，前面那段直線不夠長" % index)
			return PackedVector3Array()
		_append_corner(points, corners, index, cut_length)
		used_length = cut_length
	var last := corners.size() - 1
	var final_run := _on_plane(corners[last]) - _on_plane(corners[last - 1])
	if used_length > final_run.length() + FIT_SLACK:
		push_error("LevelShape.build：最後一個圓角太大，到終點的直線不夠長")
		return PackedVector3Array()
	points.append(_on_plane(corners[last]))
	return points


static func _on_plane(corner: Vector3) -> Vector3:
	return Vector3(corner.x, corner.y, 0.0)


## 這個轉角往哪邊轉、轉多少。正的是逆時針。
static func _turn_angle(corners: PackedVector3Array, index: int) -> float:
	var here := _on_plane(corners[index])
	var into := here - _on_plane(corners[index - 1])
	var out_of := _on_plane(corners[index + 1]) - here
	return into.signed_angle_to(out_of, Vector3.BACK)


## 圓角要從轉折點往兩邊各吃掉多長的直線。
static func _cut_length(corners: PackedVector3Array, index: int) -> float:
	var turn := absf(_turn_angle(corners, index))
	if turn < STRAIGHT_ANGLE:
		return 0.0
	return corners[index].z * tan(turn * 0.5)


static func _append_corner(
	points: PackedVector3Array, corners: PackedVector3Array, index: int, cut_length: float
) -> void:
	var here := _on_plane(corners[index])
	var radius := corners[index].z
	if cut_length <= 0.0 or radius <= ARC_TOLERANCE:
		points.append(here)
		return
	var turn := _turn_angle(corners, index)
	var heading := (here - _on_plane(corners[index - 1])).normalized()
	var arc_start := here - heading * cut_length
	# 圓心在行進方向的左邊（逆時針轉）或右邊（順時針轉），離直線剛好一個半徑
	var toward_center := Vector3(-heading.y, heading.x, 0.0) * signf(turn)
	var arc_center := arc_start + toward_center * radius
	var step_angle := minf(2.0 * acos(1.0 - ARC_TOLERANCE / radius), LARGEST_ARC_STEP)
	var steps := maxi(ceili(absf(turn) / step_angle), 1)
	for count: int in range(steps + 1):
		var swept := turn * float(count) / float(steps)
		points.append(arc_center + (arc_start - arc_center).rotated(Vector3.BACK, swept))
