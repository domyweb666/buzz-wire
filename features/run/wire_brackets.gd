class_name WireBrackets
extends RefCounted
## 把鐵絲撐在機台上的紅色支架：找出這一塊鐵絲最低的幾個谷底，各立一根。
##
## 純裝飾，不參與判定。支架放在鐵絲後面、不反光、比鐵絲暗又細，環會從它前面滑過去。

## 沿著鐵絲每隔這麼遠看一個點
const SAMPLE_METERS := 0.04
## 一個點要不比前後這麼多個取樣點高，才算谷底
const VALLEY_WINDOW := 8
const SAME_HEIGHT := 0.0001
## 太高的谷底不立支架：支架太長會搶戲
const TALLEST := 1.5
## 支架正下方這麼寬的範圍內不能有別段鐵絲，不然支架會從那段鐵絲後面穿過去
const CLEAR_HALF_WIDTH := 0.22
const CLEAR_BELOW := 0.1
## 離這一塊的頭尾、上一根支架這麼近就不立。每一塊只待在自己那段寬度裡，
## 頭尾都空這麼遠，就不會跟隔壁塊的支架擠在一起，也不會插到隔壁塊的鐵絲。
const KEEP_APART := 0.7
## 支架的腳踩在機台頂面
const FOOT_Y := -0.28
## 在鐵絲的平面後面，而且比環的後半圈（最遠不超過 -0.31）和握把都後面，環滑過去時整圈都在支架前面
const DEPTH := -0.4
const STEM_WIDTH := 0.07
const STEM_THICKNESS := 0.035
## 夾住鐵絲的那一塊，要比鐵絲的直徑（0.13）大一圈才看得到
const CLAMP_SIZE := Vector3(0.24, 0.2, 0.05)
const FOOT_SIZE := Vector3(0.22, 0.07, 0.1)
const PAINT_COLOR := Color(0.42, 0.07, 0.06)
const PAINT_ROUGHNESS := 0.8


static func new_paint() -> StandardMaterial3D:
	return StageLook.matte(PAINT_COLOR, PAINT_ROUGHNESS)


## path 只有這一塊鐵絲。paint 用 new_paint() 做一份，每一塊共用。
static func build(path: WirePath, paint: Material) -> Node3D:
	var holder := Node3D.new()
	for valley: Vector3 in find_valleys(path):
		var stem_height := valley.y - FOOT_Y
		var stem_size := Vector3(STEM_WIDTH, stem_height, STEM_THICKNESS)
		var stem_center := Vector3(valley.x, FOOT_Y + stem_height * 0.5, DEPTH)
		holder.add_child(_new_box(stem_size, stem_center, paint))
		holder.add_child(_new_box(CLAMP_SIZE, Vector3(valley.x, valley.y, DEPTH), paint))
		var foot_center := Vector3(valley.x, FOOT_Y + FOOT_SIZE.y * 0.5, DEPTH)
		holder.add_child(_new_box(FOOT_SIZE, foot_center, paint))
	return holder


## 鐵絲上要立支架的谷底，由起點往終點排。
static func find_valleys(path: WirePath) -> PackedVector3Array:
	var valleys := PackedVector3Array()
	var samples := _samples(path)
	var run_start := -1
	for index: int in range(samples.size()):
		var is_low := _is_valley(samples, index)
		if is_low and run_start < 0:
			run_start = index
		elif not is_low and run_start >= 0:
			# 一整段平的谷底只在正中間立一根；連著這一塊頭尾的不算，隔壁塊可能還往下
			if run_start > 0:
				_consider(valleys, samples, samples[(run_start + index - 1) / 2])
			run_start = -1
	return valleys


static func _samples(path: WirePath) -> PackedVector3Array:
	var samples := PackedVector3Array()
	var count := ceili(path.end_meters() / SAMPLE_METERS) + 1
	for index: int in range(count):
		samples.append(path.point_at(float(index) * SAMPLE_METERS))
	return samples


static func _is_valley(samples: PackedVector3Array, index: int) -> bool:
	var first := maxi(index - VALLEY_WINDOW, 0)
	var last := mini(index + VALLEY_WINDOW, samples.size() - 1)
	for other: int in range(first, last + 1):
		if samples[other].y < samples[index].y - SAME_HEIGHT:
			return false
	return true


static func _consider(
	valleys: PackedVector3Array, samples: PackedVector3Array, spot: Vector3
) -> void:
	if spot.y > TALLEST:
		return
	var ends: Array[Vector3] = [samples[0], samples[samples.size() - 1]]
	if not valleys.is_empty():
		ends.append(valleys[valleys.size() - 1])
	for taken: Vector3 in ends:
		if absf(spot.x - taken.x) < KEEP_APART:
			return
	for sample: Vector3 in samples:
		if absf(sample.x - spot.x) < CLEAR_HALF_WIDTH and sample.y < spot.y - CLEAR_BELOW:
			return
	valleys.append(spot)


static func _new_box(size: Vector3, center: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var block := MeshInstance3D.new()
	block.mesh = box
	block.material_override = material
	block.position = center
	return block
