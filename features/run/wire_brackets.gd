class_name WireBrackets
extends RefCounted
## 從牆外伸進來撐住鐵絲的木棒：找出這一塊鐵絲往左右凸得最出去的幾個地方，各伸一支。
##
## 純裝飾，不參與判定。木棒畫在鐵絲和環的後面，環會從它前面滑過去。怎麼畫寫在 dowel.gdshader。

const SHADER := preload("res://features/run/dowel.gdshader")
## 沿著鐵絲每隔這麼遠看一個點
const SAMPLE_METERS := 0.04
## 一個點要不比前後這麼多個取樣點更裡面，才算凸出去的地方
const BULGE_WINDOW := 8
const SAME_PLACE := 0.0001
## 離正中間不到這麼遠的不伸木棒：太長會搶戲
const NEAREST_TO_MIDDLE := 1.4
## 木棒上下這麼寬的範圍內，往外到牆外之間不能有別段鐵絲，不然木棒會從那段鐵絲後面穿過去
const CLEAR_HALF_HEIGHT := 0.22
const CLEAR_OUTSIDE := 0.1
## 離這一塊的頭尾、同一側的上一支木棒這麼近就不伸。每一塊只待在自己那段高度裡，
## 頭尾都空這麼遠，就不會跟隔壁塊的木棒擠在一起，也不會插到隔壁塊的鐵絲。
const KEEP_APART := 0.7
## 木棒那片板子的一半高，要比套頭高
const HALF_HEIGHT := 0.18
## 木棒的影子落在它下面多遠
const SHADOW_DROP := 9.5 * StageLook.DESIGN_PIXEL


static func new_paint() -> ShaderMaterial:
	return StageLook.new_paint(SHADER, StageLook.LAYER_BRACKET)


## path 只有這一塊鐵絲。paint 用 new_paint() 做一份，每一塊共用。
static func build(path: WirePath, paint: Material) -> Node3D:
	var holder := Node3D.new()
	var area := Rect2(0.0, -HALF_HEIGHT, StageLook.WIDEST_VIEW, HALF_HEIGHT * 2.0)
	for side: float in [-1.0, 1.0]:
		for bulge: Vector3 in _find_bulges(path, side):
			var dowel := StageLook.new_board(area, paint)
			dowel.position = bulge
			dowel.scale.x = side
			holder.add_child(dowel)
			var far_end := bulge + Vector3(StageLook.WIDEST_VIEW * side, 0.0, 0.0)
			var shadow := StageLook.new_shadow(PackedVector3Array([bulge, far_end]))
			# 木棒是橫的，影子只往下掉，頭才會收在鐵絲後面
			shadow.position.x = 0.0
			shadow.position.y = -SHADOW_DROP
			holder.add_child(shadow)
	return holder


## 鐵絲往某一側凸出去、要伸木棒的地方，由起點往終點排。side 是 -1（左）或 1（右）。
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
