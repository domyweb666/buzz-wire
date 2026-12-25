shader_type spatial;
// 伸縮推桿：牆邊的黃銅座、木桿、紅白斜紋的頭、虛線行程、影子。part 決定這片板子畫哪一個。
// 全部用設計稿的像素算，+x 是往畫面裡伸的方向，右邊牆上的整片左右翻過來。
// 座子和行程的原點在牆上；頭和影子的原點在頭的前緣，頭的大小就是判定用的大小。
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform int part = 0;
// 設計稿的 1 像素在畫面上是幾公尺，下面的大小都已經換成像素
uniform float screen_pixel = 0.0276923;
// 頭收起來和伸到底的時候，前緣離牆多遠
uniform float home = 39.7;
uniform float reach = 120.0;
uniform float head_depth = 19.9;
uniform float head_half = 22.4;

// 順序跟 hazard_look.gd 的 PusherPart 一樣
const int SHADE = 0;
const int TRACK = 1;
const int HEAD = 2;

const vec3 RED = vec3(0.824, 0.286, 0.231);
const vec3 RED_DARK = vec3(0.478, 0.118, 0.090);
const vec3 CREAM = vec3(1.0, 0.945, 0.839);
const vec3 DARK_WOOD = vec3(0.369, 0.204, 0.075);
const vec3 WOOD_TOP = vec3(0.827, 0.663, 0.455);
const vec3 WOOD_MIDDLE = vec3(0.690, 0.494, 0.282);
const vec3 WOOD_BOTTOM = vec3(0.486, 0.318, 0.153);
const vec3 BRASS_DARK = vec3(0.541, 0.361, 0.094);
const vec3 BRASS_LIGHT = vec3(0.953, 0.831, 0.541);
const vec3 SHADOW = vec3(0.055, 0.165, 0.188);
// 引擎混色跟設計稿的算法不同，這兩個是調到看起來一樣濃的數字
const float SHADOW_STRENGTH = 0.55;
const float TRACK_STRENGTH = 0.37;
const float SHADOW_BLUR = 3.0;
const float DOT_GAP = 12.0;
const float ROD_HALF = 6.0;
// 判定的方塊是直角。角磨得比設計稿小，才不會差一截沒碰到就算碰到。
const float HEAD_CORNER = 3.5;
const float RED_INSET = 1.4;
// 斜紋每隔 14 一條，每往前 2 就往上 1，0.894 是換成垂直距離
const float STRIPE_GAP = 14.0;
const float STRIPE_HALF = 2.25;
const float STRIPE_SLOPE = 0.5;
const float STRIPE_UPRIGHT = 0.894;

varying vec2 spot;

vec3 to_linear(vec3 seen) {
	return mix(seen / 12.92, pow((seen + 0.055) / 1.055, vec3(2.4)), step(0.04045, seen));
}

float inside(float edge, float pixel) {
	return clamp(0.5 - edge / pixel, 0.0, 1.0);
}

// 在 paint 上面再疊一層
void lay(inout vec4 paint, vec3 tint, float cover) {
	float seen = cover + paint.a * (1.0 - cover);
	paint = vec4(mix(paint.rgb, tint, cover / max(seen, 0.0001)), seen);
}

// 離一個圓角方塊的邊多遠。左右從 near 到 far，上下各 tall。
float box_edge(vec2 point, float near, float far, float tall, float bend) {
	vec2 half_size = vec2((far - near) * 0.5, tall);
	vec2 away = abs(point - vec2((near + far) * 0.5, 0.0)) - half_size + bend;
	return length(max(away, 0.0)) + min(max(away.x, away.y), 0.0) - bend;
}

vec3 brass(float across) {
	float shine = across < 0.35 ? across / 0.35 : (1.0 - across) / 0.65;
	return mix(BRASS_DARK, BRASS_LIGHT, clamp(shine, 0.0, 1.0));
}

vec4 shade() {
	float rod = max(abs(spot.y) - ROD_HALF - 1.0, spot.x + head_depth * 0.5);
	float edge = min(rod, box_edge(spot, -head_depth, 0.0, head_half, HEAD_CORNER));
	return vec4(SHADOW, SHADOW_STRENGTH * (0.5 - 0.5 * tanh(edge / SHADOW_BLUR * 0.85)));
}

vec4 track(float pixel) {
	float first = home + DOT_GAP;
	float last = floor((reach - first) / DOT_GAP);
	float nearest = first + clamp(round((spot.x - first) / DOT_GAP), 0.0, last) * DOT_GAP;
	float edge = length(spot - vec2(nearest, 0.0)) - 2.0;
	return vec4(CREAM, TRACK_STRENGTH * inside(edge, pixel));
}

vec4 head(float pixel) {
	float down = 0.5 - spot.y / (ROD_HALF * 2.0);
	vec3 wood = mix(WOOD_TOP, WOOD_MIDDLE, clamp(down * 2.0, 0.0, 1.0));
	wood = mix(wood, WOOD_BOTTOM, clamp(down * 2.0 - 1.0, 0.0, 1.0));
	// 桿子往牆外一路畫到板子的盡頭，再寬的螢幕也看不到斷頭
	float rod = max(abs(spot.y) - ROD_HALF, spot.x + head_depth * 0.5);
	vec4 paint = vec4(wood, inside(rod, pixel));
	float collar = box_edge(spot, -head_depth - 6.0, -head_depth + 3.0, 10.0, 2.0);
	lay(paint, DARK_WOOD, inside(collar, pixel));
	lay(paint, RED_DARK, inside(box_edge(spot, -head_depth, 0.0, head_half, HEAD_CORNER), pixel));
	float climb = spot.y - (spot.x + 1.0) * STRIPE_SLOPE;
	float stripe = abs(mod(climb + STRIPE_GAP * 0.5, STRIPE_GAP) - STRIPE_GAP * 0.5);
	vec3 seen = mix(RED, CREAM, inside(stripe * STRIPE_UPRIGHT - STRIPE_HALF, pixel));
	float face = box_edge(
		spot, RED_INSET - head_depth, -RED_INSET, head_half - RED_INSET, HEAD_CORNER - 1.0
	);
	lay(paint, seen, inside(face, pixel));
	return paint;
}

vec4 socket(float pixel) {
	vec4 paint = vec4(DARK_WOOD, inside(box_edge(spot, -8.0, 24.0, 17.0, 5.0), pixel));
	lay(paint, brass((spot.x + 6.0) / 28.0), inside(box_edge(spot, -6.0, 22.0, 15.0, 4.0), pixel));
	lay(paint, DARK_WOOD, inside(length(spot - vec2(8.0, 0.0)) - 3.0, pixel));
	return paint;
}

void vertex() {
	spot = VERTEX.xy / screen_pixel;
}

void fragment() {
	float pixel = length(vec2(dFdx(spot.x), dFdy(spot.x)));
	vec4 paint;
	if (part == SHADE) {
		paint = shade();
	} else if (part == TRACK) {
		paint = track(pixel);
	} else if (part == HEAD) {
		paint = head(pixel);
	} else {
		paint = socket(pixel);
	}
	ALBEDO = to_linear(paint.rgb);
	ALPHA = paint.a;
}
