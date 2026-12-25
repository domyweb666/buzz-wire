class_name PushRows
extends RefCounted
## 亂折上面的推桿放在第幾列過得去。由 push_rows_tool.gd 試出來的，不要手改。

const NONE := -1
## 寬、高、MazeBook 裡的第幾條：可以放的列
const ROWS: Dictionary[Vector3i, Array] = {
	Vector3i(8, 7, 0): [3, 4],
	Vector3i(8, 7, 1): [2, 4],
	Vector3i(8, 7, 2): [3, 4],
	Vector3i(8, 7, 4): [2, 4],
	Vector3i(8, 7, 5): [2, 4],
	Vector3i(8, 7, 6): [3],
	Vector3i(8, 7, 8): [3],
	Vector3i(8, 7, 10): [4],
	Vector3i(8, 7, 12): [4],
	Vector3i(8, 7, 14): [3, 4],
	Vector3i(8, 7, 15): [3],
	Vector3i(8, 7, 16): [4],
	Vector3i(8, 7, 19): [2, 3],
	Vector3i(6, 9, 0): [3, 4],
	Vector3i(6, 9, 2): [6],
	Vector3i(6, 9, 3): [5],
	Vector3i(6, 9, 4): [5],
	Vector3i(6, 9, 5): [3, 4, 5],
	Vector3i(6, 9, 6): [3, 4, 5],
	Vector3i(6, 9, 7): [3, 4],
	Vector3i(6, 9, 8): [3, 4],
	Vector3i(6, 9, 9): [3, 4, 6],
	Vector3i(6, 9, 10): [2, 3, 5],
	Vector3i(6, 9, 11): [2, 3, 4],
	Vector3i(6, 9, 13): [2, 3, 4, 5],
	Vector3i(6, 9, 14): [3, 4, 5, 6],
	Vector3i(6, 9, 15): [2, 3, 4],
	Vector3i(6, 9, 17): [5],
	Vector3i(6, 9, 19): [3, 4, 5],
	Vector3i(6, 8, 0): [3, 4],
	Vector3i(6, 8, 1): [2, 3, 4, 5],
	Vector3i(6, 8, 2): [3],
	Vector3i(6, 8, 4): [2, 3],
	Vector3i(6, 8, 6): [2, 3, 4, 5],
	Vector3i(6, 8, 7): [2, 3, 4],
	Vector3i(6, 8, 10): [3, 4, 5],
	Vector3i(6, 8, 11): [2, 3],
	Vector3i(6, 8, 12): [2, 3, 4],
	Vector3i(6, 8, 13): [2, 3, 4, 5],
	Vector3i(6, 8, 14): [5],
	Vector3i(6, 8, 15): [2, 3, 4, 5],
	Vector3i(6, 8, 16): [3, 5],
	Vector3i(6, 8, 17): [2, 3],
	Vector3i(6, 8, 19): [3, 4],
	Vector3i(4, 11, 0): [3, 4, 5, 6, 7],
	Vector3i(4, 11, 1): [3, 4, 5, 6],
	Vector3i(4, 11, 2): [3, 4, 5, 6, 7],
	Vector3i(4, 11, 3): [2, 4, 5, 6, 7],
	Vector3i(4, 11, 5): [3, 4, 5, 6, 8],
	Vector3i(4, 11, 6): [2, 4, 6, 7, 8],
	Vector3i(4, 11, 7): [6, 7, 8],
	Vector3i(4, 11, 8): [5, 6, 8],
	Vector3i(4, 11, 9): [2, 3, 4, 5, 6, 7, 8],
	Vector3i(4, 11, 10): [2, 3, 4, 5, 6, 7, 8],
	Vector3i(4, 11, 11): [2, 4, 7],
}


static func pick(book_spot: Vector3i, rng: RandomNumberGenerator) -> int:
	var rows: Array = ROWS.get(book_spot, [])
	if rows.is_empty():
		return NONE
	return rows[rng.randi_range(0, rows.size() - 1)]
