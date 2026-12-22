shader_type spatial;
// 終點的黑白格子旗。旗子靠旗桿那一邊不動，越往外飄得越大。
// 鏡頭是正面平視，前後飄看不出來，所以讓旗面上下起伏，再用明暗做出布的皺褶。
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec2 checks = vec2(5.0, 4.0);
// 飄動的幅度（公尺）和快慢，過關的時候由程式調大
uniform float wave_height = 0.012;
uniform float wave_speed = 3.0;

const float WAVES_ALONG = 7.0;
const vec3 CLOTH_DARK = vec3(0.035, 0.035, 0.045);
const vec3 CLOTH_LIGHT = vec3(0.92, 0.93, 0.96);

void vertex() {
	float swing = sin(UV.x * WAVES_ALONG - TIME * wave_speed);
	VERTEX.y += swing * wave_height * UV.x;
}

void fragment() {
	vec2 square = floor(UV * checks);
	float is_light = mod(square.x + square.y, 2.0);
	float fold = cos(UV.x * WAVES_ALONG - TIME * wave_speed);
	float folds = 0.80 + 0.20 * fold * clamp(wave_height / 0.012, 0.0, 1.5) * UV.x;
	ALBEDO = mix(CLOTH_DARK, CLOTH_LIGHT, is_light) * folds;
}
