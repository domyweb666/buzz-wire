class_name WireBrackets
extends RefCounted
## 從牆外伸進來撐住鐵絲的木棒：鐵絲貼著迷宮最左、最右那一直條走的地方，隔一大段伸一支。
##
## 純裝飾，不參與判定。木棒畫在鐵絲和環的後面，環會從它前面滑過去。怎麼畫寫在 dowel.gdshader。

const SHADER := preload("res://features/run/dowel.gdshader")
## 沿著鐵絲每隔這麼遠看一個點。一塊鐵絲可能有 100 公尺長，看太細會卡一下。
const SAMPLE_METERS := 0.15
## 迷宮最外面那一直條在 x = 4.62。離正中間不到這麼遠的不伸木棒：外面還有別段鐵絲，
## 木棒會從它後面穿過去。
const NEAREST_TO_MIDDLE := 4.5
## 離這一塊的頭尾這麼近就不伸，才不會跟隔壁塊的木棒擠在一起
const KEEP_FROM_ENDS := 0.7
## 同一側的兩支木棒、左右兩側的木棒，高度至少差這麼多。迷宮已經很滿，木棒一多就搶戲。
const KEEP_APART := 10.0
const KEEP_FROM_OTHER_SIDE := 3.0
## 木棒那片板子的一半高，要比套頭高
const HALF_HEIGHT := 0.27
## 木棒的影子落在它下面多遠
const SHADOW_DROP := 9.5 * StageLook.SCREEN_PIXEL


static func new_paint() -> ShaderMaterial:
	return StageLook.new_paint(SHADER, StageLook.LAYER_BRACKET)


## path 只有這一塊鐵絲。paint 用 new_paint() 做一份，每一塊共用。
static func build(path: WirePath, paint: Material) -> Node3D:
	var holder := Node3D.new()
	var area := Rect2(0.0, -HALF_HEIGHT, StageLook.WIDEST_VIEW, HALF_HEIGHT * 2.0)
	var samples := _samples(path)
	var lefts := _find_spots(samples, -1.0, PackedVector3Array())
	var rights := _find_spots(samples, 1.0, lefts)
	for spot: Vector3 in lefts + rights:
		_add_dowel(holder, spot, signf(spot.x), area, paint)
	return holder


static func _add_dowel(
	holder: Node3D, spot: Vector3, side: float, area: Rect2, paint: Material
) -> void:
	var dowel := StageLook.new_board(area, paint)
	dowel.position = spot
	dowel.scale.x = side
	holder.add_child(dowel)
	var far_end := spot + Vector3(StageLook.WIDEST_VIEW * side, 0.0, 0.0)
	var shadow := StageLook.new_shadow(PackedVector3Array([spot, far_end]))
	# 木棒是橫的，影子只往下掉，頭才會收在鐵絲後面
	shadow.position.x = 0.0
	shadow.position.y = -SHADOW_DROP
	holder.add_child(shadow)


static func _samples(path: WirePath) -> PackedVector3Array:
	var samples := PackedVector3Array()
	var count := ceili(path.end_meters() / SAMPLE_METERS) + 1
	for index: int in range(count):
		samples.append(path.point_at(float(index) * SAMPLE_METERS))
	return samples


## 某一側要伸木棒的地方，由起點往終點排。side 是 -1（左）或 1（右），
## across 是另一側已經有的木棒。
static func _find_spots(
	samples: PackedVector3Array, side: float, across: PackedVector3Array
) -> PackedVector3Array:
	var spots := PackedVector3Array()
	var run_start := -1
	for index: int in range(samples.size()):
		var is_outermost := samples[index].x * side >= NEAREST_TO_MIDDLE
		if is_outermost and run_start < 0:
			run_start = index
		elif not is_outermost and run_start >= 0:
			# 一整段貼著邊走的只在正中間伸一支
			var spot := samples[(run_start + index - 1) / 2]
			if _has_room(samples, spots, across, spot):
				spots.append(spot)
			run_start = -1
	return spots


static func _has_room(
	samples: PackedVector3Array,
	spots: PackedVector3Array,
	across: PackedVector3Array,
	spot: Vector3
) -> bool:
	var ends := PackedVector3Array([samples[0], samples[samples.size() - 1]])
	return (
		_is_apart(ends, spot, KEEP_FROM_ENDS)
		and _is_apart(spots, spot, KEEP_APART)
		and _is_apart(across, spot, KEEP_FROM_OTHER_SIDE)
	)


## spot 的高度跟 others 每一個都差 gap 以上。
static func _is_apart(others: PackedVector3Array, spot: Vector3, gap: float) -> bool:
	for other: Vector3 in others:
		if absf(spot.y - other.y) < gap:
			return false
	return true
