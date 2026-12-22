class_name RunSounds
extends Node
## 一局裡的聲音：貼近鐵絲的滋滋聲、撿到、斷連段、碰到、沒電、破紀錄。波形由 SoundMaker 算出來。

## 各種聲音放多大聲，1 是原本的音量
const BUZZ_VOLUME := 0.22
const PICK_VOLUME := 0.2
const BREAK_VOLUME := 0.25
const HIT_VOLUME := 0.5
const RUN_OUT_VOLUME := 0.35
const RECORD_VOLUME := 0.3
## 滋滋聲在剛靠近和快碰到時的音高倍率
const BUZZ_LOW_PITCH := 0.8
const BUZZ_HIGH_PITCH := 1.9
## 滋滋聲追上目前距離的速度，越大越快。直接跳過去會有爆音。
const BUZZ_CHASE := 18.0
## 小到這個程度就聽不見，可以停掉
const BUZZ_SILENCE := 0.002
## 同時最多幾個撿到的聲音。輪流用，連撿很快也不會把前一聲切斷。
const PICK_VOICES := 8
## 第一顆的音高（G4）
const PICK_HERTZ := 392.0
## 五聲音階一個八度裡的五個音，單位是半音
const SCALE_SEMITONES: Array[int] = [0, 2, 4, 7, 9]
const OCTAVE_SEMITONES := 12
## 每個八度各做一份聲音。只做一份再硬拉高，高音會變得太短。
const PICK_OCTAVES := 3
## 最高音是第幾階（從 0 算），剛好高三個八度
const TOP_STEP := 15

var _buzz: AudioStreamPlayer
var _pick_streams: Array[AudioStreamWAV] = []
var _pick_players: Array[AudioStreamPlayer] = []
var _next_pick := 0
var _break: AudioStreamPlayer
var _hit: AudioStreamPlayer
var _run_out: AudioStreamPlayer
var _record: AudioStreamPlayer
var _wanted_closeness := 0.0
var _heard_closeness := 0.0


func _ready() -> void:
	_buzz = _add_player(SoundMaker.buzz(), 0.0)
	for octave: int in range(PICK_OCTAVES):
		_pick_streams.append(SoundMaker.pick(PICK_HERTZ * pow(2.0, octave)))
	for index: int in range(PICK_VOICES):
		_pick_players.append(_add_player(_pick_streams[0], PICK_VOLUME))
	_break = _add_player(SoundMaker.break_chain(), BREAK_VOLUME)
	_hit = _add_player(SoundMaker.hit(), HIT_VOLUME)
	_run_out = _add_player(SoundMaker.run_out(), RUN_OUT_VOLUME)
	_record = _add_player(SoundMaker.record(), RECORD_VOLUME)


func _process(delta: float) -> void:
	_heard_closeness = lerpf(_heard_closeness, _wanted_closeness, 1.0 - exp(-BUZZ_CHASE * delta))
	if _heard_closeness < BUZZ_SILENCE and _wanted_closeness <= 0.0:
		_heard_closeness = 0.0
		_buzz.stop()
		return
	# 平方讓遠的時候很小聲，真的快碰到才明顯
	_buzz.volume_linear = _heard_closeness * _heard_closeness * BUZZ_VOLUME
	_buzz.pitch_scale = lerpf(BUZZ_LOW_PITCH, BUZZ_HIGH_PITCH, _heard_closeness)
	if not _buzz.playing:
		_buzz.play()


## 每一格告訴它貼得多近：0 是無聲，1 是快碰到了。
func set_closeness(amount: float) -> void:
	_wanted_closeness = clampf(amount, 0.0, 1.0)


## 撿到第 chain 顆。連段越高音越高，到頂就停在頂。
func pick(chain: int) -> void:
	var step := clampi(chain - 1, 0, TOP_STEP)
	var notes := SCALE_SEMITONES.size()
	var semitones := step / notes * OCTAVE_SEMITONES + SCALE_SEMITONES[step % notes]
	var octave := mini(step / notes, PICK_OCTAVES - 1)
	var player := _pick_players[_next_pick]
	_next_pick = (_next_pick + 1) % PICK_VOICES
	player.stream = _pick_streams[octave]
	player.pitch_scale = pow(2.0, float(semitones) / OCTAVE_SEMITONES - octave)
	player.play()


func break_chain() -> void:
	_break.play()


func hit() -> void:
	quiet()
	_hit.play()


func run_out() -> void:
	quiet()
	_run_out.play()


func record() -> void:
	_record.play()


## 停掉滋滋聲。用很快的淡出，直接切斷會有喀聲。
func quiet() -> void:
	_wanted_closeness = 0.0


func _add_player(stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_linear = volume
	add_child(player)
	return player
