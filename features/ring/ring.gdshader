shader_type spatial;
// 厚黃銅圈，畫成一個粗細不變的橢圓：深色外框、黃銅底色、靠內側一條亮黃線。
// 同一份 shader 畫兩片：後半圈（連光暈）在鐵絲後面，前半圈在鐵絲前面。
// 節點的 +y 是環的長軸、+x 是往前走的那一邊。長軸兩端的內緣就是判定用的洞。
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform float inner_radius = 0.24;
// 環那一圈多寬，全部加在洞的外面（公尺）
uniform float band = 0.1477;
// 短軸是長軸的幾成
uniform float squash = 0.5407;
uniform bool is_front = false;
uniform float glow_strength = 0.0;
uniform vec3 line_color : source_color;
uniform vec3 body_color : source_color;
uniform vec3 light_color : source_color;
uniform vec3 glow_color : source_color;

const float LINE_WIDTH = 0.0148;
const float LIGHT_INWARD = 0.0222;
const float LIGHT_HALF = 0.0166;
const float GLOW_HALF = 0.08;
const float GLOW_BLUR = 0.05;

varying vec2 spot;

// 離橢圓線多遠，外面是正的。橢圓沒有現成的公式，從 45 度開始修正四次就準到看不出來。
float ellipse_edge(vec2 point, vec2 half_size) {
	vec2 near = abs(point);
	vec2 turn = vec2(0.7071);
	float squeeze = half_size.x * half_size.x - half_size.y * half_size.y;
	for (int count = 0; count < 4; count++) {
		vec2 bend = vec2(squeeze, -squeeze) * turn * turn * turn / half_size;
		vec2 arm = near - bend;
		float reach = length(half_size * turn - bend) / max(length(arm), 0.0001);
		turn = normalize(clamp((arm * reach + bend) / half_size, 0.0001, 1.0));
	}
	vec2 scaled = point / half_size;
	return length(near - half_size * turn) * (dot(scaled, scaled) < 1.0 ? -1.0 : 1.0);
}

float inside(float half_width, float away, float pixel) {
	return clamp((half_width - away) / pixel + 0.5, 0.0, 1.0);
}

float blurred_edge(float away) {
	return 0.5 + 0.5 * tanh(away / GLOW_BLUR * 0.85);
}

void vertex() {
	spot = VERTEX.xy;
}

void fragment() {
	float pixel = length(vec2(dFdx(spot.x), dFdy(spot.x)));
	float long_half = inner_radius + band * 0.5;
	float edge = ellipse_edge(spot, vec2(long_half * squash, long_half));
	float is_mine = is_front ? step(0.0, spot.x) : 1.0 - step(0.0, spot.x);
	float cover = inside(band * 0.5, abs(edge), pixel) * is_mine;
	vec3 paint = mix(line_color, body_color, inside(band * 0.5 - LINE_WIDTH, abs(edge), pixel));
	paint = mix(paint, light_color, inside(LIGHT_HALF, abs(edge + LIGHT_INWARD), pixel));
	float glow = blurred_edge(GLOW_HALF - abs(edge)) + blurred_edge(GLOW_HALF + abs(edge)) - 1.0;
	glow *= is_front ? 0.0 : glow_strength;
	float seen = cover + glow * (1.0 - cover);
	ALBEDO = mix(glow_color, paint, cover / max(seen, 0.0001));
	ALPHA = seen;
}
