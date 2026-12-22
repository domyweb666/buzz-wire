class_name WireMesh
extends RefCounted
## 把一串中心點變成一根 3D 管子。點就是判定用的那一串，不另外算。

## 管子一圈切成幾片。鍍鉻的反光要夠圓才不會看出稜角。
const SIDES := 16


static func build(points: PackedVector3Array, radius: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if points.size() < 2:
		return mesh
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var side := Vector3.ZERO
	for index: int in range(points.size()):
		var before := points[maxi(index - 1, 0)]
		var after := points[mini(index + 1, points.size() - 1)]
		var along := (after - before).normalized()
		# 沿用上一圈的切面方向，鐵絲轉到哪裡管子都不會突然翻面裂開
		side -= along * side.dot(along)
		if side.length() < 0.01:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		_append_ring(vertices, normals, points[index], along, side, radius)
	for index: int in range(points.size() - 1):
		_append_band(indices, index)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _append_ring(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	center: Vector3,
	along: Vector3,
	side: Vector3,
	radius: float
) -> void:
	var other_side := along.cross(side)
	for count: int in range(SIDES):
		var angle := TAU * float(count) / float(SIDES)
		var outward := side * cos(angle) + other_side * sin(angle)
		vertices.append(center + outward * radius)
		normals.append(outward)


static func _append_band(indices: PackedInt32Array, index: int) -> void:
	for side: int in range(SIDES):
		var next_side := (side + 1) % SIDES
		var near_first := index * SIDES + side
		var near_second := index * SIDES + next_side
		var far_first := (index + 1) * SIDES + side
		var far_second := (index + 1) * SIDES + next_side
		indices.append_array([near_first, far_first, near_second])
		indices.append_array([near_second, far_first, far_second])
