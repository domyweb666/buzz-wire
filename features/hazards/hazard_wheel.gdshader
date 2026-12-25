shader_type spatial;
// 搖擺滾輪：木吊臂、黃銅軸、紅邊白點的木輪、奶油色虛線軌跡、影子。part 決定這片板子畫哪一個。
// 全部用設計稿的像素算，原點是吊著的地方；畫輪子的那一片，原點是輪子的正中間。
// 沒轉的時候吊臂朝正下方。輪子的外緣就是判定用的大小，深色的邊也算在裡面。
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform int part = 0;
// 設計稿的 1 像素在畫面上是幾公尺，下面三個大小都已經換成像素（spread 是弧度）
uniform float screen_pixel = 0.0276923;
uniform float reach = 110.0;
uniform float spread = 0.8;
uniform float radius = 18.8;

// 順序跟 hazard_look.gd 的 WheelPart 一樣
const int SHADE = 0;
const int TRACK = 1;
const int ARM = 2;
const int PIVOT = 3;

const vec3 RED = vec3(0.824, 0.286, 0.231);
const vec3 RED_DARK = vec3(0.478, 0.118, 0.090);
const vec3 CREAM = vec3(1.0, 0.945, 0.839);
const vec3 DARK_WOOD = vec3(0.369, 0.204, 0.075);
const vec3 ARM_EDGE = vec3(0.290, 0.165, 0.047);
const vec3 ARM_WOOD = vec3(0.690, 0.494, 0.282);
const vec3 ARM_LIGHT = vec3(0.867, 0.710, 0.522);
const vec3 WHEEL_WOOD = vec3(0.851, 0.675, 0.455);
const vec3 SPOKE = vec3(0.478, 0.306, 0.149);
const vec3 BRASS_DARK = vec3(0.541, 0.361, 0.094);
const vec3 BRASS_LIGHT = vec3(0.953, 0.831, 0.541);
const vec3 SHADOW = vec3(0.055, 0.165, 0.188);
// 引擎混色跟設計稿的算法不同，這兩個是調到看起來一樣濃的數字
const float SHADOW_STRENGTH = 0.55;
const float TRACK_STRENGTH = 0.37;
const float SHADOW_BLUR = 3.0;
const float DOT_GAP = 12.0;
// 吊臂過了軸再往上多長
const float ARM_ABOVE = 14.0;

varying vec2 spot;
// 沒跟著轉的方向，黃銅的反光才會一直在同一側
varying vec2 upright;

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

// 離一條直的線段多遠，線段在 x = 0 上，從 low 到 high
float stick_edge(vec2 point, float low, float high) {
	return length(vec2(point.x, point.y - clamp(point.y, low, high)));
}

vec3 brass(float across) {
	float shine = across < 0.35 ? across / 0.35 : (1.0 - across) / 0.65;
	return mix(BRASS_DARK, BRASS_LIGHT, clamp(shine, 0.0, 1.0));
}

vec4 shade() {
	float arm = stick_edge(spot, -reach, ARM_ABOVE) - 5.5;
	float edge = min(arm, length(spot + vec2(0.0, reach)) - radius);
	return vec4(SHADOW, SHADOW_STRENGTH * (0.5 - 0.5 * tanh(edge / SHADOW_BLUR * 0.85)));
}

vec4 track(float pixel) {
	float along = atan(spot.x, -spot.y) * reach;
	float last = floor(spread * reach / DOT_GAP);
	float nearest = clamp(round(along / DOT_GAP), -last, last) * DOT_GAP / reach;
	float edge = length(spot - vec2(sin(nearest), -cos(nearest)) * reach) - 2.0;
	return vec4(CREAM, TRACK_STRENGTH * inside(edge, pixel));
}

vec4 arm(float pixel) {
	float edge = stick_edge(spot, -reach, ARM_ABOVE);
	vec4 paint = vec4(ARM_EDGE, inside(edge - 6.5, pixel));
	lay(paint, ARM_WOOD, inside(edge - 5.0, pixel));
	float light = stick_edge(spot + vec2(2.5, 0.0), 20.0 - reach, ARM_ABOVE - 2.0) - 1.0;
	lay(paint, ARM_LIGHT, inside(light, pixel));
	return paint;
}

vec4 pivot(float pixel) {
	vec4 paint = vec4(DARK_WOOD, inside(length(spot) - 10.0, pixel));
	lay(paint, brass(spot.x / 16.0 + 0.5), inside(length(spot) - 8.0, pixel));
	lay(paint, DARK_WOOD, inside(stick_edge(spot.yx, -4.0, 4.0) - 1.0, pixel));
	return paint;
}

// 把這一點轉到最近的那一根輻條（或那一顆白點）的方向上，朝 +y。一圈有 count 根。
vec2 to_nearest(vec2 point, float count) {
	float slice = 6.2831853 / count;
	float off = mod(atan(point.x, point.y) + slice * 0.5, slice) - slice * 0.5;
	return length(point) * vec2(sin(off), cos(off));
}

vec4 tyre(float pixel) {
	float away = length(spot);
	vec4 paint = vec4(RED_DARK, inside(away - radius, pixel));
	lay(paint, RED, inside(away - radius + 1.4, pixel));
	lay(paint, RED_DARK, inside(away - radius + 6.4, pixel));
	lay(paint, WHEEL_WOOD, inside(away - radius + 7.4, pixel));
	float spoke = stick_edge(to_nearest(spot, 6.0), 0.0, radius - 8.9) - 1.5;
	lay(paint, SPOKE, inside(spoke, pixel));
	float dot_edge = length(to_nearest(spot, 8.0) - vec2(0.0, radius - 3.7)) - 1.9;
	lay(paint, CREAM, inside(dot_edge, pixel));
	lay(paint, DARK_WOOD, inside(away - 6.5, pixel));
	lay(paint, brass(upright.x / 10.0 + 0.5), inside(away - 5.0, pixel));
	return paint;
}

void vertex() {
	spot = VERTEX.xy / screen_pixel;
	upright = (mat3(MODEL_MATRIX) * VERTEX).xy / screen_pixel;
}

void fragment() {
	float pixel = length(vec2(dFdx(spot.x), dFdy(spot.x)));
	vec4 paint;
	if (part == SHADE) {
		paint = shade();
	} else if (part == TRACK) {
		paint = track(pixel);
	} else if (part == ARM) {
		paint = arm(pixel);
	} else if (part == PIVOT) {
		paint = pivot(pixel);
	} else {
		paint = tyre(pixel);
	}
	ALBEDO = to_linear(paint.rgb);
	ALPHA = paint.a;
}
