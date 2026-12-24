shader_type spatial;
// 碰到那一下的星形爆點：外面暖橘黃、裡面白的，尖角長短不一。
render_mode unshaded, shadows_disabled, depth_draw_never, depth_test_disabled;

// 每次碰到換一個數字，尖角的長短就不一樣
uniform float roll = 0.0;
uniform float fade = 1.0;
uniform vec3 outer_color : source_color = vec3(1.0, 0.675, 0.220);
uniform vec3 inner_color : source_color = vec3(1.0, 0.992, 0.945);

const float SPIKES = 9.0;
const float VALLEY = 0.40;
const float SHORTEST = 0.70;
const float INNER_SIZE = 0.60;

varying vec2 spot;

float random(float seed) {
	return fract(sin(seed * 12.9898 + roll * 78.233) * 43758.5453);
}

// 離星形的邊多遠，裡面是負的。size 是最長的尖角多長。
float star_edge(vec2 point, float size, float shift) {
	float slice = 6.2831853 / SPIKES;
	float turned = atan(point.y, point.x) / slice + roll + SPIKES * 2.0;
	float number = mod(floor(turned), SPIKES);
	float from_middle = abs(fract(turned) - 0.5) * slice;
	float tip = size * mix(SHORTEST, 1.0, random(number + shift));
	vec2 here = length(point) * vec2(cos(from_middle), sin(from_middle));
	vec2 valley = size * VALLEY * vec2(cos(slice * 0.5), sin(slice * 0.5));
	vec2 span = valley - vec2(tip, 0.0);
	vec2 away = here - vec2(tip, 0.0);
	return (span.y * away.x - span.x * away.y) / length(span);
}

void vertex() {
	spot = VERTEX.xy;
}

void fragment() {
	float pixel = fwidth(spot.x);
	float outer = clamp(0.5 - star_edge(spot, 0.5, 0.0) / pixel, 0.0, 1.0);
	float inner = clamp(0.5 - star_edge(spot, 0.5 * INNER_SIZE, 20.0) / pixel, 0.0, 1.0);
	ALBEDO = mix(outer_color, inner_color, inner);
	ALPHA = outer * fade;
}
