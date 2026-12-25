class_name HazardTouch
extends RefCounted
## 環有沒有碰到機關。純計算：真人玩、假玩家、事先檢查過不過得去，用的都是這一份。

## 環是一圈橢圓，沿著它取這麼多個點去比
const RIM_POINTS := 10
## 短軸是長軸的幾成，跟畫出來的一樣（RingLook.SQUASH）
const SQUASH := 9.03 / 16.7


class Touch:
	extends RefCounted
	var hazard: Hazard
	## 環的哪裡碰到的
	var contact := Vector3.ZERO


## 環現在那一圈上的點。axis 是長軸方向，inner_radius 是洞的半徑。
static func rim(center: Vector3, axis: Vector3, inner_radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var middle := Vector2(center.x, center.y)
	var long_way := Vector2(axis.x, axis.y) * (inner_radius + RingController.THICKNESS * 2.0)
	var short_way := long_way.orthogonal() * SQUASH
	for index: int in range(RIM_POINTS):
		var angle := TAU * float(index) / float(RIM_POINTS)
		points.append(middle + long_way * cos(angle) + short_way * sin(angle))
	return points


## 第 seconds 秒，這一圈離這個機關最近多遠，負的就是碰到了。
static func gap(hazard: Hazard, rim_points: PackedVector2Array, seconds: float) -> float:
	var closest := INF
	for point: Vector2 in rim_points:
		closest = minf(closest, hazard.gap(point, seconds))
	return closest


## 環的中心離這個機關掃得到的範圍夠遠，就不用細算。
static func is_far(hazard: Hazard, center: Vector3, reach: float) -> bool:
	return not hazard.area().grow(reach).has_point(Vector2(center.x, center.y))


## 碰到哪一個機關的哪裡。都沒碰到就回傳 null。
static func find(
	hazards: Array[Hazard], spot: RingWalk.Spot, inner_radius: float, seconds: float
) -> Touch:
	var reach := inner_radius + RingController.THICKNESS * 2.0
	for hazard: Hazard in hazards:
		if is_far(hazard, spot.center, reach):
			continue
		for point: Vector2 in rim(spot.center, spot.axis, inner_radius):
			if hazard.gap(point, seconds) < 0.0:
				var touch := Touch.new()
				touch.hazard = hazard
				touch.contact = Vector3(point.x, point.y, 0.0)
				return touch
	return null
