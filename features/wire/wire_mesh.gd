class_name WireMesh
extends RefCounted
## 把一串中心點變成一條正對鏡頭的帶子。點就是判定用的那一串，不另外算。
##
## 每個點放三個頂點：左邊緣、中心線、右邊緣。UV.x 是離中心線多遠（公尺，左邊是正的），
## 粗細、描邊、暈開都由 shader 照這個距離畫，所以邊緣永遠是平滑的。

## 轉角再尖，邊緣也最多往外拉這麼多倍，不然會刺出去一長條
const LONGEST_MITER := 2.0


## 畫鐵絲用的平的帶子。half_width 要比畫出來的粗一點，邊緣才有地方變淡。
static func build(points: PackedVector3Array, half_width: float) -> ArrayMesh:
	return _build_band(points, half_width, 0.0, 0.0)


## 影子用的帶子：中心線比兩邊高 ridge，讓靠近中心的蓋住靠近邊緣的（見 pegboard.gdshader）。
static func build_shadow(points: PackedVector3Array, half_width: float, ridge: float) -> ArrayMesh:
	return _build_band(points, half_width, ridge, 1.0)


static func _build_band(
	points: PackedVector3Array, half_width: float, ridge: float, shadow_mark: float
) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if points.size() < 2:
		return mesh
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var offsets := PackedVector2Array()
	var marks := PackedVector2Array()
	var indices := PackedInt32Array()
	for index: int in range(points.size()):
		var into := (points[index] - points[maxi(index - 1, 0)]).normalized()
		var out_of := (points[mini(index + 1, points.size() - 1)] - points[index]).normalized()
		var along := (into + out_of).normalized()
		var left := Vector3(-along.y, along.x, 0.0)
		# 轉角的地方要往外拉長一點，帶子才不會變窄
		var straight := along.dot(out_of if into.is_zero_approx() else into)
		var reach := left * half_width * minf(1.0 / maxf(straight, 0.01), LONGEST_MITER)
		vertices.append(points[index] + reach)
		vertices.append(points[index] + Vector3(0.0, 0.0, ridge))
		vertices.append(points[index] - reach)
		offsets.append(Vector2(half_width, 0.0))
		offsets.append(Vector2.ZERO)
		offsets.append(Vector2(-half_width, 0.0))
		for count: int in range(3):
			normals.append(left)
			marks.append(Vector2(shadow_mark, 0.0))
	for index: int in range(points.size() - 1):
		_append_quad(indices, index * 3)
		_append_quad(indices, index * 3 + 1)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = offsets
	arrays[Mesh.ARRAY_TEX_UV2] = marks
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## first 是這一排靠左的頂點，下一排的同一個位置剛好多 3。
static func _append_quad(indices: PackedInt32Array, first: int) -> void:
	for corner: int in [0, 3, 1, 1, 3, 4]:
		indices.append(first + corner)
