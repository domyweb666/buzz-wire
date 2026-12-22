extends SceneTree
## 讓模擬玩家玩很多局，每局印一行，用來整理存活表。不開畫面，每秒固定 60 格。
## 跑法：godot --headless --path . --script res://features/run/survival_run.gd --
##       <檔位> <起始種子> <幾局> <上限秒數>
##
## 每行：run 檔位 種子 存活秒數 公尺 分數 最長連段 死因（touched、empty、alive）
## 最後一行：cost 檔位 格數 規則平均每格毫秒 最慢一格毫秒

const FRAMES_PER_SECOND := 60
const DEFAULT_RUNS := 20
const DEFAULT_CAP_SECONDS := 300
## 手抖的亂數跟鐵絲的亂數錯開，兩邊才不會有關聯
const NOISE_SEED_OFFSET := 1000003
const ENDING_NAMES: Dictionary[RunRules.Ending, String] = {
	RunRules.Ending.NONE: "alive",
	RunRules.Ending.TOUCHED: "touched",
	RunRules.Ending.EMPTY: "empty",
}

var _frames := 0
var _rules_usec := 0
var _slowest_usec := 0


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var profile := StringName(arguments[0]) if arguments.size() > 0 else SimPlayer.PERFECT
	var first := int(arguments[1]) if arguments.size() > 1 else 0
	var runs := int(arguments[2]) if arguments.size() > 2 else DEFAULT_RUNS
	var cap_seconds := int(arguments[3]) if arguments.size() > 3 else DEFAULT_CAP_SECONDS
	if not SimPlayer.HANDS.has(profile):
		printerr("沒有 %s 這個檔位" % profile)
		quit(1)
		return
	for run_seed: int in range(first, first + runs):
		_play(profile, run_seed, cap_seconds * FRAMES_PER_SECOND)
	var average := _rules_usec / 1000.0 / maxi(_frames, 1)
	print("cost %s %d %.4f %.2f" % [profile, _frames, average, _slowest_usec / 1000.0])
	quit()


func _play(profile: StringName, run_seed: int, cap_frames: int) -> void:
	var rules := RunRules.new(run_seed)
	var player := SimPlayer.new(profile, run_seed + NOISE_SEED_OFFSET)
	var delta := 1.0 / FRAMES_PER_SECOND
	var frames := 0
	while frames < cap_frames and rules.ending == RunRules.Ending.NONE:
		var target := player.next_target(rules, delta)
		var before := Time.get_ticks_usec()
		rules.drag_to(target)
		rules.tick(delta, true)
		var spent := Time.get_ticks_usec() - before
		_rules_usec += spent
		_slowest_usec = maxi(_slowest_usec, spent)
		frames += 1
	_frames += frames
	print(
		(
			"run %s %d %.3f %.1f %d %d %s"
			% [
				profile,
				run_seed,
				float(frames) / FRAMES_PER_SECOND,
				rules.furthest_meters,
				rules.score(),
				rules.longest_chain,
				ENDING_NAMES[rules.ending]
			]
		)
	)
