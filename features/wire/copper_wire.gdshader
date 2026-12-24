shader_type spatial;
// 平塗的鐵絲：深色描邊、一整條底色、左上一道亮線。UV.x 是離中心線多遠（公尺，有正負）。
// 底色的粗細就是判定用的粗細，描邊畫在外面。邊緣自己算平滑，不靠引擎的反鋸齒。
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform float wire_radius = 0.065;
uniform vec3 line_color : source_color = vec3(0.290, 0.141, 0.063);
uniform vec3 body_color : source_color = vec3(0.914, 0.635, 0.486);
uniform vec3 light_color : source_color = vec3(1.0, 0.863, 0.776);

const float LINE_WIDTH = 0.0148;
const float LIGHT_HALF = 0.0222;
// 亮線往畫面左上偏這麼多，所以鐵絲往哪個方向走，亮的都是同一側
const vec2 LIGHT_SHIFT = vec2(-0.0148, 0.0148);

varying vec2 across_way;

void vertex() {
	across_way = NORMAL.xy;
}

float inside(float half_width, float away, float pixel) {
	return clamp((half_width - away) / pixel + 0.5, 0.0, 1.0);
}

void fragment() {
	float pixel = length(vec2(dFdx(UV.x), dFdy(UV.x)));
	float from_light = abs(UV.x - dot(LIGHT_SHIFT, normalize(across_way)));
	vec3 paint = mix(line_color, body_color, inside(wire_radius, abs(UV.x), pixel));
	ALBEDO = mix(paint, light_color, inside(LIGHT_HALF, from_light, pixel));
	ALPHA = inside(wire_radius + LINE_WIDTH, abs(UV.x), pixel);
}
