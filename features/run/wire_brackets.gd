class_name WireBrackets
extends RefCounted
## 從兩側的鋼柱伸出來、夾住鐵絲的紅色短臂：找出這一塊鐵絲往左右凸得最出去的幾個地方，各伸一支。
##
## 純裝飾，不參與判定。短臂放在鐵絲後面、不反光、比鐵絲暗又細，環會從它前面滑過去。

## 沿著鐵絲每隔這麼遠看一個點
const SAMPLE_METERS := 0.04
## 一個點要不比前後這麼多個取樣點更裡面，才算凸出去的地方
const BULGE_WINDOW := 8
const SAME_PLACE := 0.0001
## 離正中間不到這麼遠的不伸短臂：太長會搶戲
const NEAREST_TO_MIDDLE := 1.4
## 短臂上下這麼寬的範圍內，往外到鋼柱之間不能有別段鐵絲，不然短臂會從那段鐵絲後面穿過去
const CLEAR_HALF_HEIGHT := 0.22
const CLEAR_OUTSIDE := 0.1
## 離這一塊的頭尾、同一側的上一支短臂這麼近就不伸。每一塊只待在自己那段高度裡，
## 頭尾都空這麼遠，就不會跟隔壁塊的短臂擠在一起，也不會插到隔壁塊的鐵絲。
const KEEP_APART := 0.7
## 短臂鎖在離正中間這麼遠的鋼柱上。鋼柱畫在 factory_backdrop.gdshader，內緣是 3.24。
const WALL_X := 3.3
## 在鐵絲的平面後面，而且比環的後半圈（最遠不超過 -0.31）和握把都後面，環滑過去時整圈都在短臂前面
const DEPTH := -0.4
const ARM_WIDTH := 0.07
const ARM_THICKNESS := 0.035
## 夾住鐵絲的那一塊，要比鐵絲的直徑（0.13）大一圈才看得到
const CLAMP_SIZE := Vector3(0.2, 0.24, 0.05)
## 短臂鎖在鋼柱上的底板
const PLATE_SIZE := Vector3(0.1, 0.34, 0.1)
const PAINT_COLOR := Color(0.42, 0.07, 0.06)
const PAINT_ROUGHNESS := 0.8


static func new_paint() -> StandardMaterial3D:
	return StageLook.matte(PAINT_COLOR, PAINT_ROUGHNESS)


## path 只有這一塊鐵絲。paint 用 new_paint() 做一份，每一塊共用。
static func build(path: WirePath, paint: Material) -> Node3D:
	var holder := Node3D.new()
	for side: float in [-1.0, 1.0]:
		for bulge: Vector3 in _find_bulges(path, side):
			var wall_x := WALL_X * side
			var arm_size := Vector3(absf(wall_x - bulge.x), ARM_WIDTH, ARM_THICKNESS)
			var arm_center := Vector3((bulge.x + wall_x) * 0.5, bulge.y, DEPTH)
			holder.add_child(_new_box(arm_size, arm_center, paint))
			holder.add_child(_new_box(CLAMP_SIZE, Vector3(bulge.x, bulge.y, DEPTH), paint))
			holder.add_child(_new_box(PLATE_SIZE, Vector3(wall_x, bulge.y, DEPTH), paint))
	return holder


## 鐵絲往某一側凸出去、要伸短臂的地方，由起點往終點排。side 是 -1（左）或 1（右）。
static func _find_bulges(path: WirePath, side: float) -> PackedVector3Array:
	var bulges := PackedVector3Array()
	var samples := _samples(path)
	var run_start := -1
	for index: int in range(samples.size()):
		var is_outermost := _is_bulge(samples, index, side)
		if is_outermost and run_start < 0:
			run_start = index
		elif not is_outermost and run_start >= 0:
			# 一整段直的只在正中間伸一支；連著這一塊頭尾的不算，隔壁塊可能還更外面
			if run_start > 0:
				_consider(bulges, samples, samples[(run_start + index - 1) / 2], side)
			run_start = -1
	return bulges


static func _samples(path: WirePath) -> PackedVector3Array:
	var samples := PackedVector3Array()
	var count := ceili(path.end_meters() / SAMPLE_METERS) + 1
	for index: int in range(count):
		samples.append(path.point_at(float(index) * SAMPLE_METERS))
	return samples


static func _is_bulge(samples: PackedVector3Array, index: int, side: float) -> bool:
	var first := maxi(index - BULGE_WINDOW, 0)
	var last := mini(index + BULGE_WINDOW, samples.size() - 1)
	for other: int in range(first, last + 1):
		if samples[other].x * side > samples[index].x * side + SAME_PLACE:
			return false
	return true


static func _consider(
	bulges: PackedVector3Array, samples: PackedVector3Array, spot: Vector3, side: float
) -> void:
	if spot.x * side < NEAREST_TO_MIDDLE:
		return
	var ends: Array[Vector3] = [samples[0], samples[samples.size() - 1]]
	if not bulges.is_empty():
		ends.append(bulges[bulges.size() - 1])
	for taken: Vector3 in ends:
		if absf(spot.y - taken.y) < KEEP_APART:
			return
	for sample: Vector3 in samples:
		var is_same_height := absf(sample.y - spot.y) < CLEAR_HALF_HEIGHT
		if is_same_height and sample.x * side > spot.x * side + CLEAR_OUTSIDE:
			return
	bulges.append(spot)


static func _new_box(size: Vector3, center: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var block := MeshInstance3D.new()
	block.mesh = box
	block.material_override = material
	block.position = center
	return block
