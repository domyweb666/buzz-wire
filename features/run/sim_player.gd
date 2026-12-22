class_name SimPlayer
extends RefCounted
## 模擬玩家：算出手指這一格該往畫面上的哪裡拖。只給自動試玩工具用，不是真人。
##
## 環只看手指拖了多少，所以這裡算的是「環該往哪個方向移幾個像素」。

## 眼睛盯著環前面這麼遠的鐵絲。太遠會在急彎抄進去碰到鐵絲。
const LOOK_AHEAD_METERS := 0.1
## 手指每秒拖幾個像素
const SPEED_PIXELS := 260.0
## 畫面卡一下的時候，一格最多當成這麼久，手才不會一次拖太遠
const LONGEST_FRAME_SECONDS := 1.0 / 30.0


## 沿著鐵絲往終點拖。
static func follow_move(game: Game, delta: float) -> Vector2:
	return _toward_wire_ahead(game).limit_length(_reach_pixels(delta))


## 故意往鐵絲的旁邊拉，用來測「碰到」。
static func pull_away_move(game: Game, delta: float) -> Vector2:
	var sideways := _toward_wire_ahead(game).orthogonal()
	if sideways == Vector2.ZERO:
		sideways = Vector2.UP
	return sideways.normalized() * _reach_pixels(delta)


static func _toward_wire_ahead(game: Game) -> Vector2:
	var ahead := game.wire_screen_point(game.ring_meters() + LOOK_AHEAD_METERS)
	return ahead - game.ring_screen_point()


static func _reach_pixels(delta: float) -> float:
	return SPEED_PIXELS * minf(delta, LONGEST_FRAME_SECONDS)
