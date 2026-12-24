class_name RunResult
extends RefCounted
## 一局結束時交給結束畫面的成績。只裝資料，數字都由 RunRules 和 Achievements 算好填進來。


## 一個還沒拿到的成就走到哪裡了
class Goal:
	extends RefCounted
	var id: StringName = &""
	var now: int = 0
	var goal: int = 0


var meters: int = 0
## 用了幾個十分之一秒
var tenths: int = 0
var score: int = 0
## 這一局之前的最佳分數，0 是還沒有紀錄
var old_best_score: int = 0
var is_record: bool = false
## 有沒有存成功。由 game.gd 存完再填，自動試玩不存檔，所以預設當成功。
var is_saved: bool = true
## 這一局走完的圖案，照走完的順序，可以重複
var pictures: Array[StringName] = []
var near_misses: int = 0
## 在哪個造型碰到。起點那段是 start。
var hit_kind: StringName = &""
## 這一局新拿到的成就
var got: Array[StringName] = []
## 到現在一共拿到幾個成就，包含這一局的
var got_total: int = 0
## 下一個成就，最多兩個，完成比例高的在前
var goals: Array[Goal] = []
