shader_type spatial;
// 轉動撥片：深色的圓軌道、小黃銅釘、兩片紅弧加奶油色點、影子。part 決定這片板子畫哪一個。
// 全部用設計稿的像素算，原點是圓心，沒轉的時候兩片弧的正中間朝左右。
// 紅弧連深色的邊剛好是判定用的粗細，兩頭是圓的，跟 hazard.gd 的 _gate_gap 同一個算法。
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform int part = 0;
// 設計稿的 1 像素在畫面上是幾公尺，下面的大小都已經換成像素（half_arc 是弧度）
uniform float screen_pixel = 0.0276923;
uniform float reach = 48.0;
uniform float half_arc = 0.8;
uniform float half_band = 7.9;

// 順序跟 hazard_look.gd 的 GatePart 一樣
const int SHADE = 0;
const int GROOVE = 1;

const float HALF_TURN = 3.14159265;
const vec3 RED = vec3(0.824, 0.286, 0.231);
const vec3 RED_DARK = vec3(0.478, 0.118, 0.090);
const vec3 CREAM = vec3(1.0, 0.945, 0.839);
const vec3 GROOVE_DARK = vec3(0.090, 0.227, 0.251);
const vec3 GROOVE_LIGHT = vec3(0.431, 0.612, 0.616);
const vec3 DARK_WOOD = vec3(0.369, 0.204, 0.075);
const vec3 BRASS_DARK = vec3(0.541, 0.361, 0.094);
const vec3 BRASS_LIGHT = vec3(0.953, 0.831, 0.541);
const vec3 SHADOW = vec3(0.055, 0.165, 0.188);
// 引擎混色跟設計稿的算法不同，這兩個是調到看起來一樣濃的數字
const float SHADOW_STRENGTH = 0.55;
const float GROOVE_STRENGTH = 0.82;
const float SHADOW_BLUR = 3.0;
const float DOT_GAP = 13.1;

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

// 離最近那片弧的正中間轉了多少，有正負。兩片對稱，轉到同一片上算。
float turned_off(vec2 point) {
	return mod(atan(point.y, point.x) + HALF_TURN * 0.5, HALF_TURN) - HALF_TURN * 0.5;
}

// 離弧的中心線多遠
float arc_edge(vec2 point) {
	float off = abs(turned_off(point));
	float away = length(point);
	if (off <= half_arc) {
		return abs(away - reach);
	}
	return distance(vec2(cos(off), sin(off)) * away, vec2(cos(half_arc), sin(half_arc)) * reach);
}

vec4 shade() {
	float edge = arc_edge(spot) - half_band;
	return vec4(SHADOW, SHADOW_STRENGTH * (0.5 - 0.5 * tanh(edge / SHADOW_BLUR * 0.85)));
}

vec4 groove(float pixel) {
	float from_line = abs(length(spot) - reach);
	vec4 paint = vec4(GROOVE_DARK, GROOVE_STRENGTH * inside(from_line - 4.5, pixel));
	lay(paint, GROOVE_LIGHT, 0.5 * inside(from_line - 0.5, pixel));
	// 四顆釘子在斜的 30 度上，左右上下對稱，折到右上角畫一顆就好
	vec2 from_bolt = abs(spot) - vec2(0.866, 0.5) * reach;
	lay(paint, DARK_WOOD, inside(length(from_bolt) - 5.0, pixel));
	float across = from_bolt.x * sign(spot.x) / 7.2 + 0.5;
	float shine = across < 0.35 ? across / 0.35 : (1.0 - across) / 0.65;
	vec3 brass = mix(BRASS_DARK, BRASS_LIGHT, clamp(shine, 0.0, 1.0));
	lay(paint, brass, inside(length(from_bolt) - 3.6, pixel));
	return paint;
}

vec4 arcs(float pixel) {
	float edge = arc_edge(spot);
	vec4 paint = vec4(RED_DARK, inside(edge - half_band, pixel));
	lay(paint, RED, inside(edge - half_band + 1.5, pixel));
	// 點從弧的一頭平均排到另一頭
	float count = max(round(half_arc * 2.0 * reach / DOT_GAP), 1.0);
	float between = half_arc * 2.0 / count;
	float off = turned_off(spot);
	float nearest = clamp(round((off + half_arc) / between), 0.0, count) * between - half_arc;
	vec2 here = vec2(cos(off), sin(off)) * length(spot);
	float dot_edge = distance(here, vec2(cos(nearest), sin(nearest)) * reach) - 2.5;
	lay(paint, CREAM, inside(dot_edge, pixel));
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
	} else if (part == GROOVE) {
		paint = groove(pixel);
	} else {
		paint = arcs(pixel);
	}
	ALBEDO = to_linear(paint.rgb);
	ALPHA = paint.a;
}
