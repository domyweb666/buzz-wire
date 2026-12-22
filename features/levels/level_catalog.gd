class_name LevelCatalog
extends RefCounted
## 三個關卡的鐵絲造型，由易到難。只有資料：每一列是一個轉折點，格式見 LevelShape。
##
## 改造型就改這裡的數字，改完跑 level_shape_test.gd，它會檢查環過不過得去。

## 第 1 關：大弧度的波浪，接幾個寬鬆的方折。
const WAVES_AND_STEPS: Array[Vector3] = [
	Vector3(0.4, 0.6, 0.0),
	Vector3(1.0, 0.6, 0.4),
	# 波浪的轉折點故意放在遊玩區外面：圓角很大，真正的浪頂會落在遊玩區裡
	Vector3(1.9, 6.4, 0.6),
	Vector3(3.73, -0.92, 0.6),
	Vector3(5.56, 5.92, 0.6),
	Vector3(7.3, 0.9, 0.4),
	Vector3(8.9, 0.9, 0.4),
	Vector3(8.9, 4.2, 0.4),
	Vector3(10.3, 4.2, 0.4),
	Vector3(10.3, 2.4, 0.4),
	Vector3(11.3, 2.4, 0.0),
]

## 第 2 關：鋸齒，中間折出一個貓頭（兩個尖耳朵），最後是梳子狀來回。
const SAWTEETH_CAT_AND_COMB: Array[Vector3] = [
	# 鋸齒：左右來回往上爬，三個尖角
	Vector3(0.4, 0.5, 0.0),
	Vector3(3.2, 1.7, 0.21),
	Vector3(0.3, 2.9, 0.21),
	Vector3(3.7, 4.35, 0.21),
	Vector3(3.7, 0.7, 0.25),
	# 貓頭：左下巴、左臉頰、左耳尖、兩耳之間的額頭、右耳尖、右臉頰、右下巴
	Vector3(4.6, 0.7, 0.3),
	Vector3(4.2, 2.8, 0.3),
	Vector3(4.35, 4.95, 0.21),
	Vector3(5.2, 3.3, 0.25),
	Vector3(6.6, 3.3, 0.25),
	Vector3(7.45, 4.95, 0.21),
	Vector3(7.6, 2.8, 0.3),
	Vector3(7.2, 0.7, 0.3),
	# 梳子
	Vector3(8.6, 0.7, 0.32),
	Vector3(8.6, 4.4, 0.32),
	Vector3(9.25, 4.4, 0.32),
	Vector3(9.25, 1.0, 0.32),
	Vector3(9.9, 1.0, 0.32),
	Vector3(9.9, 4.4, 0.32),
	Vector3(10.55, 4.4, 0.32),
	Vector3(10.55, 1.0, 0.32),
	Vector3(11.2, 1.0, 0.32),
	Vector3(11.2, 3.0, 0.0),
]

## 第 3 關：密的方折迷宮，繞進去再繞出來的雙螺旋，最後是尖鋸齒。
const MAZE_SPIRAL_AND_TEETH: Array[Vector3] = [
	# 方折迷宮，每一格 0.5 公尺
	Vector3(0.4, 0.4, 0.0),
	Vector3(0.4, 4.4, 0.12),
	Vector3(1.4, 4.4, 0.12),
	Vector3(1.4, 3.4, 0.12),
	Vector3(0.9, 3.4, 0.12),
	Vector3(0.9, 0.9, 0.12),
	Vector3(1.9, 0.9, 0.12),
	Vector3(1.9, 1.9, 0.12),
	Vector3(1.4, 1.9, 0.12),
	Vector3(1.4, 2.9, 0.12),
	Vector3(1.9, 2.9, 0.12),
	Vector3(1.9, 4.4, 0.12),
	Vector3(2.9, 4.4, 0.12),
	Vector3(2.9, 3.4, 0.12),
	Vector3(2.4, 3.4, 0.12),
	Vector3(2.4, 0.4, 0.12),
	Vector3(3.4, 0.4, 0.12),
	Vector3(3.4, 1.4, 0.12),
	Vector3(2.9, 1.4, 0.12),
	Vector3(2.9, 2.9, 0.12),
	Vector3(3.4, 2.9, 0.12),
	Vector3(3.4, 4.4, 0.12),
	Vector3(3.9, 4.4, 0.12),
	# 雙螺旋：每兩個點拼成一個半圓。先順時針繞進去（半徑 1.75、1.25、0.75、0.25）
	Vector3(3.9, 0.65, 1.75),
	Vector3(7.4, 0.65, 1.75),
	Vector3(7.4, 3.65, 1.25),
	Vector3(4.9, 3.65, 1.25),
	Vector3(4.9, 1.65, 0.75),
	Vector3(6.4, 1.65, 0.75),
	Vector3(6.4, 2.65, 0.25),
	Vector3(5.9, 2.65, 0.25),
	# 在正中間反轉，走進來那幾圈的空隙逆時針繞出去
	Vector3(5.9, 2.15, 0.25),
	Vector3(5.4, 2.15, 0.25),
	Vector3(5.4, 3.15, 0.75),
	Vector3(6.9, 3.15, 0.75),
	Vector3(6.9, 1.15, 1.25),
	Vector3(4.4, 1.15, 1.25),
	Vector3(4.4, 4.15, 1.75),
	Vector3(7.9, 4.15, 1.75),
	# 尖鋸齒：左右來回往上爬，四個尖角
	Vector3(7.9, 0.4, 0.23),
	Vector3(8.5, 0.4, 0.13),
	Vector3(11.45, 1.2, 0.23),
	Vector3(8.35, 2.0, 0.23),
	Vector3(11.45, 2.8, 0.23),
	Vector3(8.35, 3.6, 0.23),
	Vector3(11.3, 4.4, 0.0),
]

const LEVELS: Array[Array] = [WAVES_AND_STEPS, SAWTEETH_CAT_AND_COMB, MAZE_SPIRAL_AND_TEETH]


static func count() -> int:
	return LEVELS.size()


## 第 level_number 關（從 1 算起）的鐵絲，一串密的點。關卡不存在就回傳空的。
static func wire_points(level_number: int) -> PackedVector3Array:
	if level_number < 1 or level_number > LEVELS.size():
		push_error("LevelCatalog.wire_points：沒有第 %d 關" % level_number)
		return PackedVector3Array()
	return LevelShape.build(PackedVector3Array(LEVELS[level_number - 1]))
