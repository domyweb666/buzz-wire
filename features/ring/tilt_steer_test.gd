extends SceneTree
## 傾斜換算的自動測試：各種拿法都要往對的方向走，角度一樣速度就一樣。
## 跑法：godot --headless --path . --script res://features/ring/tilt_steer_test.gd

const EARTH := 9.8
## 立著、半躺、平放、躺著舉在臉上方（螢幕朝下）時，按下那一刻的重力
const HOLDS: Dictionary[String, Vector3] = {
	"立著": Vector3(0.0, -1.0, 0.0),
	"半躺": Vector3(0.0, -0.7071, -0.7071),
	"平放": Vector3(0.0, 0.0, -1.0),
	"躺著舉高": Vector3(0.0, -0.5, 0.866),
	"歪著拿": Vector3(0.4, -0.7, -0.59),
}
const DIRECTIONS := 16
const SIDEWAYS := Vector3(1.0, 0.0, 0.0)

var _failures := 0


func _init() -> void:
	for hold: String in HOLDS:
		_test_still(hold, HOLDS[hold] * EARTH)
		_test_directions(hold, HOLDS[hold] * EARTH)
	_test_real_turns()
	_test_speed_grows()
	_test_bad_sensor()
	_test_sideways()
	print("tilt_steer_test：%s" % ("全部通過" if _failures == 0 else "%d 項失敗" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(is_true: bool, what: String) -> void:
	if is_true:
		return
	_failures += 1
	printerr("失敗：%s" % what)


func _test_still(hold: String, neutral: Vector3) -> void:
	_check(TiltSteer.velocity(neutral, neutral) == Vector2.ZERO, "%s：沒有斜就不能動" % hold)
	var shaken := neutral.rotated(Vector3(0.6, 0.8, 0.0), deg_to_rad(TiltSteer.DEAD_DEGREES * 0.9))
	_check(TiltSteer.velocity(neutral, shaken) == Vector2.ZERO, "%s：輕輕晃不能動" % hold)


## 往十六個方向各斜一次，換算回來要是同一個方向、同一個速度。
func _test_directions(hold: String, neutral: Vector3) -> void:
	for index: int in range(DIRECTIONS):
		var wanted := Vector2.from_angle(TAU * float(index) / float(DIRECTIONS)) * 0.8
		var got := TiltSteer.velocity(neutral, TiltSteer.gravity_for(neutral, wanted))
		_check(got.distance_to(wanted) < 0.01, "%s：要 %s 結果 %s" % [hold, wanted, got])


## 不靠反算，用手機真的會轉的樣子來對：右邊往下是往右，上緣往前倒是往上。
func _test_real_turns() -> void:
	var angle := deg_to_rad(10.0)
	var upright := Vector3(0.0, -EARTH, 0.0)
	var flat := Vector3(0.0, 0.0, -EARTH)
	var right_upright := Vector3(sin(angle), -cos(angle), 0.0) * EARTH
	var right_flat := Vector3(sin(angle), 0.0, -cos(angle)) * EARTH
	var away_upright := Vector3(0.0, -cos(angle), -sin(angle)) * EARTH
	var away_flat := Vector3(0.0, sin(angle), -cos(angle)) * EARTH
	_check(_is_right(TiltSteer.velocity(upright, right_upright)), "立著，右邊往下要往右走")
	_check(_is_right(TiltSteer.velocity(flat, right_flat)), "平放，右邊往下要往右走")
	_check(_is_up(TiltSteer.velocity(upright, away_upright)), "立著，上緣往前倒要往上走")
	_check(_is_up(TiltSteer.velocity(flat, away_flat)), "平放，上緣往下要往上走")


func _is_right(speed: Vector2) -> bool:
	return speed.x > 0.1 and absf(speed.y) < 0.001


func _is_up(speed: Vector2) -> bool:
	return speed.y > 0.1 and absf(speed.x) < 0.001


func _test_speed_grows() -> void:
	var neutral: Vector3 = HOLDS["半躺"]
	var before := 0.0
	for degrees: float in [3.0, 6.0, 9.0, 12.0, TiltSteer.FULL_DEGREES]:
		var tilted := neutral.rotated(Vector3.RIGHT, deg_to_rad(degrees))
		var speed := TiltSteer.velocity(neutral, tilted).length()
		_check(speed > before, "斜 %.0f 度要比前面快" % degrees)
		before = speed
	var steep := neutral.rotated(Vector3.RIGHT, deg_to_rad(60.0))
	var fastest := TiltSteer.velocity(neutral, steep).length()
	_check(is_equal_approx(fastest, TiltSteer.TOP_SPEED), "斜再多也不能超過最快")


func _test_bad_sensor() -> void:
	var neutral: Vector3 = HOLDS["半躺"]
	_check(TiltSteer.velocity(Vector3.ZERO, neutral) == Vector2.ZERO, "還沒讀到就不能動")
	_check(TiltSteer.velocity(neutral, Vector3.ZERO) == Vector2.ZERO, "讀不到就不能動")


func _test_sideways() -> void:
	var speed := TiltSteer.velocity(SIDEWAYS, SIDEWAYS.rotated(Vector3.BACK, deg_to_rad(10.0)))
	_check(speed.is_finite() and speed.length() > 0.1, "側躺時算出來的速度要是正常的數字")
