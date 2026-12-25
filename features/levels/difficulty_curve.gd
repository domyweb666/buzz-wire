class_name DifficultyCurve
extends RefCounted
## 整個遊戲的難度表都在這一個檔：兩顆旋鈕在這幾個距離各訂一個數字，中間用直線連起來。
##
## 調法照 E:\無限難度研究\開局就難的難度調法.md 的三條規則：
## 開局就難不留暖身；點照倍數排，不等距；最後一點放在最會玩的人也到不了的地方。
## 每次改完要跑 features/run/survival_run.gd 看存活表。

const POINT_METERS: Array[float] = [0.0, 5.0, 15.0, 40.0, 80.0, 100.0, 250.0, 600.0, 1500.0]
## 環最小停在這裡：畫面上洞只剩 9 像素，再小手機上看不清楚。
const SMALLEST_RING := 0.135
## 環的洞有多大（半徑，公尺）。鐵絲半徑 0.065，剩下的就是手可以抖的空間。
## 前 5 公尺縮最多，因為一般玩家大多走不到 10 公尺，縮在後面他們感覺不到。
## 80 到 100 公尺再縮一次，後段才會比前面難。
const RING_INNER_AT_POINTS: Array[float] = [
	0.19, 0.16, 0.15, 0.145, 0.1433, SMALLEST_RING, SMALLEST_RING, SMALLEST_RING, SMALLEST_RING
]
## 機關動多快（0 到 1）：0 是最慢，1 是最快，實際幾秒在 HazardPlan
const TIGHTNESS_AT_POINTS: Array[float] = [0.1, 0.15, 0.25, 0.4, 0.7, 0.85, 0.9, 0.95, 1.0]
## 漩渦和圖案旁邊那一塊有機關的機會。整排的梳子一定有機關，不看這個。
const HAZARD_CHANCE_AT_POINTS: Array[float] = [0.6, 0.6, 0.6, 0.65, 0.85, 0.95, 1.0, 1.0, 1.0]
## 每一個漩渦和回字裡面平均有幾個推桿，雙漩渦左右分開算。
## 前 40 公尺是零，開局的感覺不變；越遠越多，後段才會越來越難。
const SWIRL_PUSHERS_AT_POINTS: Array[float] = [0.0, 0.0, 0.0, 0.0, 1.5, 2.0, 2.0, 2.0, 2.0]
## 漩渦旁邊那塊高的梳子，推桿從一個變成上下兩個的機會。只放一個的話，那裡比漩渦還好走。
const SIDE_PAIR_AT_POINTS: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.5, 0.8, 1.0, 1.0, 1.0]
## 每一種排法抽到的機會，近的和遠的各一份，中間照 LAYOUT_SHIFT_AT_POINTS 混。
## 開局那一層固定是有兩個機關的整排梳子，後面要是照近的抽，一半以上的路沒有機關，反而比開局安全。
## 沒機關的排法（tangle、snake，還有前 40 公尺的 twins）遠了也不能是零，九種造型才都走得到。
const NEAR_LAYOUTS: Dictionary[StringName, float] = {
	&"swirl": 3.0,
	&"box": 1.5,
	&"twins": 1.2,
	&"picture": 1.6,
	&"comb": 1.8,
	&"tangle": 1.6,
	&"snake": 0.7,
}
const FAR_LAYOUTS: Dictionary[StringName, float] = {
	&"swirl": 3.0,
	&"box": 2.0,
	&"twins": 0.6,
	&"picture": 2.5,
	&"comb": 6.0,
	&"tangle": 0.8,
	&"snake": 0.7,
}
## 0 是全照近的，1 是全照遠的。第二層大約從第 62 公尺開始，那裡就要跟得上開局那一層。
const LAYOUT_SHIFT_AT_POINTS: Array[float] = [0.0, 0.0, 0.0, 0.9, 0.97, 1.0, 1.0, 1.0, 1.0]
## 環一次縮這麼多，不是每一格都縮，畫面和判定才會永遠是同一個大小
const RING_STEP := 0.0025


static func ring_inner_radius(meters: float) -> float:
	return snappedf(_value_at(RING_INNER_AT_POINTS, meters), RING_STEP)


static func tightness(meters: float) -> float:
	return _value_at(TIGHTNESS_AT_POINTS, meters)


static func hazard_chance(meters: float) -> float:
	return _value_at(HAZARD_CHANCE_AT_POINTS, meters)


static func swirl_pushers(meters: float) -> float:
	return _value_at(SWIRL_PUSHERS_AT_POINTS, meters)


static func side_pair_chance(meters: float) -> float:
	return _value_at(SIDE_PAIR_AT_POINTS, meters)


## 第 meters 公尺開始的那一層，每一種排法抽到的機會。
static func layout_chances(meters: float) -> Dictionary[StringName, float]:
	var shift := _value_at(LAYOUT_SHIFT_AT_POINTS, meters)
	var chances: Dictionary[StringName, float] = {}
	for layout: StringName in NEAR_LAYOUTS:
		chances[layout] = lerpf(NEAR_LAYOUTS[layout], FAR_LAYOUTS[layout], shift)
	return chances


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
