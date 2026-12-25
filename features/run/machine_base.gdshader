shader_type spatial;
// 起點的木桌面、木頭底座、紅色和藍綠色按鈕、閃電、黃銅套管。
// 全部用設計稿的座標畫（寬 390，左右正中間是 195，桌面上緣是 734，數字越大越下面）。
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled;

// 設計稿的 1 像素在畫面上是幾公尺
uniform float screen_pixel = 0.0276923;
// 桌面的上緣在場景裡多高（公尺），設計稿的座標從這裡對過來
uniform float table_top_y = -0.854;
// 閃電亮多少：0 是平常的深棕色，1 是最亮
uniform float bolt_power = 0.0;

const vec3 TABLE = vec3(0.612, 0.424, 0.235);
const vec3 TABLE_EDGE = vec3(0.780, 0.604, 0.400);
const vec3 BASE = vec3(0.745, 0.549, 0.337);
const vec3 BASE_EDGE = vec3(0.867, 0.710, 0.522);
const vec3 BASE_SIDE = vec3(0.478, 0.306, 0.149);
const vec3 GRAIN = vec3(0.431, 0.263, 0.106);
const float GRAIN_STRENGTH = 0.32;
const vec3 DARK_WOOD = vec3(0.369, 0.204, 0.075);
const vec3 BRASS_DARK = vec3(0.541, 0.361, 0.094);
const vec3 BRASS_LIGHT = vec3(0.953, 0.831, 0.541);
const vec3 RED = vec3(0.824, 0.286, 0.231);
const vec3 TEAL = vec3(0.173, 0.502, 0.525);
const vec3 BOLT = vec3(0.290, 0.165, 0.047);
const vec3 BOLT_LIT = vec3(1.0, 0.890, 0.480);
const float TABLE_TOP = 734.0;
const vec2 BOLT_AT = vec2(187.4, 696.175);
const float BOLT_SCALE = 0.95;
const vec2 BOLT_POINTS[7] = vec2[7](
	vec2(9.0, 0.0), vec2(0.0, 15.0), vec2(7.0, 15.0), vec2(4.0, 27.0),
	vec2(16.0, 10.0), vec2(9.0, 10.0), vec2(13.0, 0.0)
);

varying vec2 spot;

vec3 to_linear(vec3 seen) {
	return mix(seen / 12.92, pow((seen + 0.055) / 1.055, vec3(2.4)), step(0.04045, seen));
}

// 圓角方塊的邊離這一點多遠，裡面是負的。corner 是左上角。
float box_edge(vec2 point, vec2 corner, vec2 size, float bend) {
	vec2 away = abs(point - corner - size * 0.5) - size * 0.5 + bend;
	return length(max(away, 0.0)) + min(max(away.x, away.y), 0.0) - bend;
}

float inside(float edge, float pixel) {
	return clamp(0.5 - edge / pixel, 0.0, 1.0);
}

// 三條彎彎的木紋，往下每 26、往旁邊每 390 重複一次
float grain(vec2 point, float pixel) {
	float turn = point.x * 6.2831853 / 390.0;
	float row = mod(point.y, 26.0);
	vec3 lines = vec3(
		5.0 - 0.9 * sin(turn) + 1.6 * sin(turn * 2.0 + 2.6),
		14.3 + 1.3 * sin(turn * 2.0 + 0.4),
		22.0 - 1.1 * sin(turn * 2.0 - 0.3)
	);
	vec3 away = abs(vec3(row) - lines);
	return inside(min(away.x, min(away.y, away.z)) - 0.5, pixel) * GRAIN_STRENGTH;
}

vec4 button(vec2 point, vec2 center, vec3 tint, float pixel) {
	vec3 seen = mix(DARK_WOOD, tint, inside(length(point - center) - 10.0, pixel));
	float shine = inside(length(point - center + vec2(3.0, 4.0)) - 3.0, pixel);
	seen = mix(seen, vec3(1.0), 0.5 * shine);
	float rim = length(point - center - vec2(0.0, 2.0)) - 11.0;
	return vec4(seen, max(inside(rim, pixel), inside(length(point - center) - 10.0, pixel)));
}

float bolt_edge(vec2 point) {
	float nearest = 1e6;
	float side = 1.0;
	for (int index = 0; index < 7; index++) {
		vec2 here = BOLT_POINTS[index];
		vec2 before = BOLT_POINTS[(index + 6) % 7];
		vec2 span = before - here;
		vec2 away = point - here;
		vec2 gap = away - span * clamp(dot(away, span) / dot(span, span), 0.0, 1.0);
		nearest = min(nearest, dot(gap, gap));
		bvec3 cross_over = bvec3(point.y >= here.y, point.y < before.y, span.x * away.y > span.y * away.x);
		if (all(cross_over) || all(not(cross_over))) {
			side = -side;
		}
	}
	return side * sqrt(nearest);
}

void vertex() {
	vec2 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xy;
	spot = vec2(195.0, TABLE_TOP) + vec2(place.x, table_top_y - place.y) / screen_pixel;
}

void fragment() {
	float pixel = fwidth(spot.y);
	float streaks = grain(spot, pixel);
	// 由後往前一層一層疊：桌面、底座的側面、底座、上面的零件
	vec3 seen = mix(TABLE, GRAIN, streaks);
	seen = mix(seen, TABLE_EDGE, inside(spot.y - TABLE_TOP - 4.0, pixel));
	float cover = inside(TABLE_TOP - spot.y, pixel);
	float side_face = inside(box_edge(spot, vec2(96.0, 686.0), vec2(198.0, 54.0), 10.0), pixel);
	seen = mix(seen, BASE_SIDE, side_face);
	float face = inside(box_edge(spot, vec2(96.0, 680.0), vec2(198.0, 54.0), 10.0), pixel);
	seen = mix(seen, mix(BASE, GRAIN, streaks), face);
	float lip = inside(box_edge(spot, vec2(98.0, 681.0), vec2(194.0, 3.0), 1.5), pixel);
	seen = mix(seen, BASE_EDGE, lip * face);
	cover = max(cover, max(side_face, face));

	vec2 from_hole = (spot - vec2(195.0, 682.0)) / vec2(13.0, 5.0);
	float hole = inside((length(from_hole) - 1.0) * 5.0, pixel);
	seen = mix(seen, DARK_WOOD, hole);
	float collar = inside(box_edge(spot, vec2(186.0, 668.0), vec2(18.0, 14.0), 3.0), pixel);
	float around = (spot.x - 186.0) / 18.0;
	float shine = around < 0.35 ? around / 0.35 : (1.0 - around) / 0.65;
	seen = mix(seen, mix(BRASS_DARK, BRASS_LIGHT, clamp(shine, 0.0, 1.0)), collar);
	cover = max(cover, max(hole, collar));

	vec4 red = button(spot, vec2(130.0, 707.0), RED, pixel);
	vec4 teal = button(spot, vec2(260.0, 707.0), TEAL, pixel);
	seen = mix(mix(seen, red.rgb, red.a), teal.rgb, teal.a);
	vec2 on_bolt = (spot - BOLT_AT) / BOLT_SCALE;
	if (abs(on_bolt.x - 8.0) < 10.0 && abs(on_bolt.y - 13.5) < 16.0) {
		float bolt = inside(bolt_edge(on_bolt), pixel);
		seen = mix(seen, mix(BOLT, BOLT_LIT, bolt_power), bolt);
	}
	ALBEDO = to_linear(seen);
	ALPHA = cover;
}
