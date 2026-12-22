class_name StudioSky
extends RefCounted
## 金屬表面反射的東西：一張程式畫的全景圖，像攝影棚裡圍著鐵絲擺的幾面柔光板。
##
## 這張圖不會直接出現在畫面上，只會映在鐵絲、環、柱子這些金屬上。
## 鏡頭是正面平視，所以管子的正中間映到鏡頭背後、上緣映到頭頂、下緣映到地面、最邊邊映到背景。
## 照這個對應擺：頭頂最亮（高光）、背後中等（管身不會暗掉）、地面是機台的紅光、背景那一面是暗的（管子的輪廓）。

const WIDTH := 256
const HEIGHT := 128
const DARK := Color(0.03, 0.03, 0.05)
## 鏡頭背後的補光，讓管子正中間有個底色
const BACK_FILL := Color(0.2, 0.23, 0.3)
const TOP_BOX := Color(1.7, 1.7, 1.75)
const LEFT_BOX := Color(0.8, 0.95, 1.15)
const RIGHT_BOX := Color(1.0, 0.6, 0.32)
const FLOOR_GLOW := Color(0.85, 0.26, 0.12)


static func build() -> Sky:
	var image := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBF)
	for row: int in range(HEIGHT):
		for column: int in range(WIDTH):
			image.set_pixel(column, row, _light_from(_direction(column, row)))
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = ImageTexture.create_from_image(image)
	var sky := Sky.new()
	sky.sky_material = panorama
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	return sky


## 全景圖的這一格對到哪個方向。圖的正中間是鏡頭看出去的方向（-Z）。
static func _direction(column: int, row: int) -> Vector3:
	var around := ((float(column) + 0.5) / float(WIDTH) - 0.5) * TAU
	var upward := (0.5 - (float(row) + 0.5) / float(HEIGHT)) * PI
	return Vector3(sin(around) * cos(upward), sin(upward), -cos(around) * cos(upward))


static func _light_from(direction: Vector3) -> Color:
	var light := DARK
	light += BACK_FILL * smoothstep(-0.2, 0.9, direction.z)
	light += TOP_BOX * smoothstep(0.45, 0.75, direction.y)
	light += LEFT_BOX * smoothstep(0.55, 0.85, -direction.x)
	light += RIGHT_BOX * smoothstep(0.6, 0.9, direction.x)
	light += FLOOR_GLOW * smoothstep(0.5, 0.9, -direction.y)
	return light
