class_name TiltSteer
extends RefCounted
## 手機斜向哪邊、斜多少，換算成環每秒往哪邊走幾公尺。純計算，不讀感應器。
##
## 重力的方向照 iPhone 直拿時的寫法：x 朝畫面右邊，y 朝畫面上緣，z 從畫面朝向人。
## 立著拿是 (0, -1, 0)，螢幕朝上平放是 (0, 0, -1)。
## 比的是「跟按下那一刻差幾度」，不是差多少重力：立著拿時前後斜，重力的 y 幾乎不變，會感覺不到。

## 斜不到這個角度不動。手本來就會晃，按下去的那一下也會讓手機歪一點。
const DEAD_DEGREES := 2.0
## 斜到這個角度就是最快，再斜也不會更快
const FULL_DEGREES := 16.0
const TOP_SPEED := 2.0
## 大於 1：剛開始斜的時候走得特別慢，才有辦法微調
const CURVE := 1.4
## 手機側躺到畫面的左右幾乎跟重力同方向時，「右邊」不可靠，改從「上面」推
const SIDEWAYS_LIMIT := 0.3


## 環每秒走幾公尺，x 是往右，y 是往上。neutral 是按下那一刻的重力，gravity 是現在的。
static func velocity(neutral: Vector3, gravity: Vector3) -> Vector2:
	if neutral.is_zero_approx() or gravity.is_zero_approx():
		return Vector2.ZERO
	var rest := neutral.normalized()
	var now := gravity.normalized()
	var degrees := rad_to_deg(rest.angle_to(now))
	if degrees <= DEAD_DEGREES:
		return Vector2.ZERO
	var used := clampf((degrees - DEAD_DEGREES) / (FULL_DEGREES - DEAD_DEGREES), 0.0, 1.0)
	var right := _right_of(rest)
	var direction := Vector2(now.dot(right), now.dot(right.cross(rest)))
	return direction.normalized() * TOP_SPEED * pow(used, CURVE)


## 反過來算：從 neutral 出發，要斜成怎樣才會用這個速度走。自動試玩用它假裝有人在斜手機。
static func gravity_for(neutral: Vector3, wanted: Vector2) -> Vector3:
	if wanted.is_zero_approx():
		return neutral
	var rest := neutral.normalized()
	var used := pow(clampf(wanted.length() / TOP_SPEED, 0.0, 1.0), 1.0 / CURVE)
	var angle := deg_to_rad(lerpf(DEAD_DEGREES, FULL_DEGREES, used))
	var right := _right_of(rest)
	var direction := wanted.normalized()
	var toward := right * direction.x + right.cross(rest) * direction.y
	return (rest * cos(angle) + toward * sin(angle)) * neutral.length()


## 右邊斜下去的時候，重力會往哪個方向偏。長度是 1，跟 rest 垂直。
static func _right_of(rest: Vector3) -> Vector3:
	var right := Vector3.RIGHT.slide(rest)
	if right.length() < SIDEWAYS_LIMIT:
		right = rest.cross(Vector3.UP.slide(rest))
	return right.normalized()
