class_name DifficultyCurve
extends RefCounted
## 整個遊戲的難度表都在這一個檔：兩顆旋鈕在這幾個距離各訂一個數字，中間用直線連起來。
##
## 調法照 E:\無限難度研究\開局就難的難度調法.md 的三條規則：
## 開局就難不留暖身；點照倍數排，不等距；最後一點放在最會玩的人也到不了的地方。
## 每次改完要跑 features/run/survival_run.gd 看存活表。

const POINT_METERS: Array[float] = [0.0, 15.0, 40.0, 100.0, 250.0, 600.0, 1500.0]
## 環的洞有多大（半徑，公尺）。鐵絲半徑 0.065，剩下的就是手可以抖的空間。
const RING_INNER_AT_POINTS: Array[float] = [0.13, 0.12, 0.1125, 0.1075, 0.1025, 0.0975, 0.095]
## 造型有多密（0 到 1）：鐵絲來回的間距、圓角、一塊裡折幾次
const TIGHTNESS_AT_POINTS: Array[float] = [0.1, 0.25, 0.4, 0.55, 0.7, 0.85, 1.0]
## 環一次縮這麼多，不是每一格都縮，畫面和判定才會永遠是同一個大小
const RING_STEP := 0.0025


static func ring_inner_radius(meters: float) -> float:
	return snappedf(_value_at(RING_INNER_AT_POINTS, meters), RING_STEP)


static func tightness(meters: float) -> float:
	return _value_at(TIGHTNESS_AT_POINTS, meters)


static func last_point_meters() -> float:
	return POINT_METERS[POINT_METERS.size() - 1]


## values 要跟 POINT_METERS 一樣多。
static func _value_at(values: Array[float], meters: float) -> float:
	if meters <= POINT_METERS[0]:
		return values[0]
	for index: int in range(1, POINT_METERS.size()):
		if meters <= POINT_METERS[index]:
			var span := POINT_METERS[index] - POINT_METERS[index - 1]
			var ratio := (meters - POINT_METERS[index - 1]) / span
			return lerpf(values[index - 1], values[index], ratio)
	return values[values.size() - 1]
