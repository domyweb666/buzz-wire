shader_type spatial;
// 從牆外伸進來撐住鐵絲的木棒，靠鐵絲那一頭有深棕色套頭。
// 板子的原點在鐵絲的中心線上，往 +x 是往牆外；左邊的木棒整片左右翻過來。
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

// 設計稿的 1 像素在畫面上是幾公尺，下面的大小都是設計稿的像素
uniform float screen_pixel = 0.0276923;

const vec3 WOOD_TOP = vec3(0.827, 0.663, 0.455);
const vec3 WOOD_MIDDLE = vec3(0.690, 0.494, 0.282);
const vec3 WOOD_BOTTOM = vec3(0.486, 0.318, 0.153);
const vec3 SLEEVE = vec3(0.369, 0.204, 0.075);
const vec3 SHADOW = vec3(0.055, 0.165, 0.188);
const float NEAR_END = 3.0;
const float ROD_HALF = 5.0;
const vec2 SLEEVE_HALF = vec2(2.5, 7.0);
const float SLEEVE_CORNER = 2.0;
// 鐵絲的影子往右偏多少、暈開多少。鐵絲縮成三分之二，影子也跟著縮。
const float WIRE_SHADOW_SHIFT = 4.67;
const float WIRE_SHADOW_BLUR = 3.07;

varying vec2 spot;
varying float outward;

vec3 to_linear(vec3 seen) {
	return mix(seen / 12.92, pow((seen + 0.055) / 1.055, vec3(2.4)), step(0.04045, seen));
}

void vertex() {
	spot = VERTEX.xy / screen_pixel;
	outward = sign(MODEL_MATRIX[0][0]);
}

void fragment() {
	float pixel = fwidth(spot.y);
	float down = 0.5 - spot.y / (ROD_HALF * 2.0);
	vec3 seen = mix(WOOD_TOP, WOOD_MIDDLE, clamp(down * 2.0, 0.0, 1.0));
	seen = mix(seen, WOOD_BOTTOM, clamp(down * 2.0 - 1.0, 0.0, 1.0));
	float rod = clamp((ROD_HALF - abs(spot.y)) / pixel + 0.5, 0.0, 1.0)
		* clamp((spot.x - NEAR_END) / pixel + 0.5, 0.0, 1.0);
	vec2 corner = abs(spot - vec2(NEAR_END + SLEEVE_HALF.x, 0.0)) - SLEEVE_HALF + SLEEVE_CORNER;
	float edge = length(max(corner, 0.0)) + min(max(corner.x, corner.y), 0.0) - SLEEVE_CORNER;
	float sleeve = clamp(0.5 - edge / pixel, 0.0, 1.0);
	seen = mix(seen, SLEEVE, sleeve);
	// 鐵絲在這裡是直的，影子往右偏：右邊的木棒靠近套頭的地方會暗一點
	float from_shadow = (spot.x * outward - WIRE_SHADOW_SHIFT) / WIRE_SHADOW_BLUR;
	seen = mix(seen, SHADOW, 0.38 * exp(-from_shadow * from_shadow));
	ALBEDO = to_linear(seen);
	ALPHA = max(rod, sleeve);
}
