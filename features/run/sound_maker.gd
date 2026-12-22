class_name SoundMaker
extends RefCounted
## 用算的做出每一種聲音，不用任何外部素材。只產生波形，什麼時候放由 RunSounds 決定。
##
## 單次的聲音頭尾都收到 0，循環的聲音尾巴接得回開頭，播放時才不會有喀聲。

const MIX_RATE := 22050
const SAMPLE_BYTES := 2
const LOUDEST_SAMPLE := 32767.0
## 每種聲音的最高點，留一點空間不破音
const PEAK := 0.8
## 聲音開頭花這麼久從 0 變大、結尾花這麼久收回 0
const ATTACK_SECONDS := 0.002
const RELEASE_SECONDS := 0.02
## 雜訊的種子固定，每次開遊戲聽起來都一樣
const NOISE_SEED := 7

const BUZZ_SECONDS := 0.5
## 市電變壓器那種嗡聲。乘上循環長度要是整數圈，頭尾才接得起來。
const BUZZ_HERTZ := 120.0
const BUZZ_BLEND_SECONDS := 0.03
const BUZZ_NOISE := 0.45

const PICK_SECONDS := 0.28
const PICK_DECAY := 16.0
const BREAK_SECONDS := 0.2
const HIT_SECONDS := 0.55
const HIT_DECAY := 8.0
const HIT_HERTZ := 70.0
## 爆電的劈啪聲一秒跳幾下
const HIT_CRACKLES := 38.0
const RUN_OUT_SECONDS := 0.9
const RECORD_NOTE_SECONDS := 0.11
const RECORD_LAST_SECONDS := 0.5
## 破紀錄的旋律：C5 E5 G5 C6
const RECORD_HERTZ: Array[float] = [523.25, 659.26, 783.99, 1046.5]


## 靠近鐵絲的滋滋聲，可以一直循環。
static func buzz() -> AudioStreamWAV:
	var loop_count := int(BUZZ_SECONDS * MIX_RATE)
	var blend_count := int(BUZZ_BLEND_SECONDS * MIX_RATE)
	var random := _noise_source()
	var raw := PackedFloat32Array()
	raw.resize(loop_count + blend_count)
	var phase_step := BUZZ_HERTZ / MIX_RATE
	var hiss := 0.0
	for index: int in range(raw.size()):
		var saw := fposmod(index * phase_step, 1.0)
		hiss = lerpf(hiss, random.randf_range(-1.0, 1.0), 0.7)
		# 雜訊跟著嗡聲一圈一圈變大變小，聽起來是電在跳，不是風聲
		var hum := sin(saw * TAU) * 0.4 + sin(saw * TAU * 3.0) * 0.3 + sin(saw * TAU * 7.0) * 0.2
		raw[index] = hum + hiss * (1.0 - saw) * BUZZ_NOISE
	# 多做的一小段是結尾的延續，疊回開頭，循環一圈回來時剛好接上
	var samples := raw.slice(0, loop_count)
	for index: int in range(blend_count):
		samples[index] = lerpf(raw[loop_count + index], raw[index], float(index) / blend_count)
	var stream := _to_stream(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = loop_count
	return stream


## 撿到光點的清脆短音，hertz 是音高。
static func pick(hertz: float) -> AudioStreamWAV:
	return _finish(_bell(hertz, PICK_SECONDS, PICK_DECAY))


## 連段斷掉的短短低落音。
static func break_chain() -> AudioStreamWAV:
	return _finish(_falling_tone(BREAK_SECONDS, 300.0, 130.0, 0.15))


## 碰到鐵絲的爆電聲：一大團雜訊加低頻，後面拖著劈啪。
static func hit() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(HIT_SECONDS * MIX_RATE))
	var random := _noise_source()
	var crackle := 1.0
	var crackle_length := int(MIX_RATE / HIT_CRACKLES)
	for index: int in range(samples.size()):
		var seconds := float(index) / MIX_RATE
		if index % crackle_length == 0:
			crackle = random.randf_range(0.25, 1.0)
		var saw := fposmod(seconds * HIT_HERTZ, 1.0) * 2.0 - 1.0
		var noise := random.randf_range(-1.0, 1.0)
		samples[index] = (noise * 0.7 * crackle + saw * 0.5) * exp(-HIT_DECAY * seconds)
	return _finish(samples)


## 沒電：音高和音量一起往下掉。
static func run_out() -> AudioStreamWAV:
	return _finish(_falling_tone(RUN_OUT_SECONDS, 420.0, 45.0, 0.5))


## 破紀錄的短旋律。
static func record() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var last := RECORD_HERTZ.size() - 1
	for index: int in range(RECORD_HERTZ.size()):
		var seconds := RECORD_LAST_SECONDS if index == last else RECORD_NOTE_SECONDS
		var note := _bell(RECORD_HERTZ[index], seconds, 6.0)
		# 每個音各自收尾，音和音中間才不會喀
		_soften_ends(note)
		samples.append_array(note)
	return _finish(samples)


static func _bell(hertz: float, seconds: float, decay: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * MIX_RATE))
	var turn := TAU * hertz / MIX_RATE
	for index: int in range(samples.size()):
		var fade := exp(-decay * index / MIX_RATE)
		# 高八度的泛音消失得比較快，敲下去那一瞬間才亮
		samples[index] = (sin(index * turn) + sin(index * turn * 2.0) * 0.4 * fade) * fade
	return samples


static func _falling_tone(
	seconds: float, from_hertz: float, to_hertz: float, edge: float
) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * MIX_RATE))
	var phase := 0.0
	for index: int in range(samples.size()):
		var ratio := float(index) / samples.size()
		phase += lerpf(from_hertz, to_hertz, sqrt(ratio)) / MIX_RATE
		var tone := sin(phase * TAU) + sin(phase * TAU * 3.0) * edge
		samples[index] = tone * (1.0 - ratio)
	return samples


static func _noise_source() -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = NOISE_SEED
	return random


static func _finish(samples: PackedFloat32Array) -> AudioStreamWAV:
	_soften_ends(samples)
	return _to_stream(samples)


static func _soften_ends(samples: PackedFloat32Array) -> void:
	var attack_count := int(ATTACK_SECONDS * MIX_RATE)
	for index: int in range(attack_count):
		samples[index] *= float(index) / attack_count
	var release_count := int(RELEASE_SECONDS * MIX_RATE)
	for index: int in range(release_count):
		samples[samples.size() - 1 - index] *= float(index) / release_count


## 把最高點調到 PEAK，轉成 Godot 能播的 16 位元聲音。
static func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var loudest := 0.0
	for sample: float in samples:
		loudest = maxf(loudest, absf(sample))
	var gain := PEAK * LOUDEST_SAMPLE / maxf(loudest, 0.001)
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * SAMPLE_BYTES)
	for index: int in range(samples.size()):
		bytes.encode_s16(index * SAMPLE_BYTES, int(samples[index] * gain))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = bytes
	return stream
