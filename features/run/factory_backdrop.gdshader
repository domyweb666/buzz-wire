shader_type spatial;
// 遠處的工廠：牆板、管線、幾盞燈、上方的吊燈。全部用寬寬的漸層畫，所以天生就是失焦的，
// 而且整體壓得很暗，鐵絲疊在上面每一段都還是最亮的。
render_mode unshaded, shadows_disabled;

// 這片板子的下緣在世界的哪個高度、多寬多高（公尺），用來把貼圖座標換成公尺
uniform float strip_bottom;
uniform vec2 strip_size;
// 畫面正中間現在對到這幅畫的第幾公尺。板子跟著鏡頭走，捲動的是畫的內容。
uniform float scroll;
// 每隔這麼寬重複一次
uniform float period = 17.3;
// 吊燈在這幅畫的第幾公尺，場景裡真的那盞燈也照這個數字擺
uniform float lamp_x = 6.2;

const vec3 WALL_LOW = vec3(0.020, 0.022, 0.045);
const vec3 WALL_HIGH = vec3(0.045, 0.042, 0.080);
const vec3 RED_LIGHT = vec3(1.0, 0.16, 0.12);
const vec3 WARM_LIGHT = vec3(1.0, 0.62, 0.30);
const vec3 LAMP_LIGHT = vec3(1.0, 0.74, 0.46);
const float WALL_GAIN = 2.1;
const float LAMP_Y = 5.48;

// 離 center 多遠，左右繞一圈取近的那邊。每樣東西都用這個算距離，重複的接縫就不存在。
vec2 offset_from(vec2 point, vec2 center) {
	float across = point.x - center.x;
	return vec2(across - period * floor(across / period + 0.5), point.y - center.y);
}

float soft_box(vec2 point, vec2 center, vec2 half_size, float blur) {
	vec2 away = abs(offset_from(point, center)) - half_size;
	return 1.0 - smoothstep(-blur, blur, max(away.x, away.y));
}

float soft_dot(vec2 point, vec2 center, float radius) {
	vec2 away = offset_from(point, center) / radius;
	return exp(-dot(away, away));
}

// 一根圓管：across 是離管子中心線多遠。上緣（或左緣）受光比較亮。
vec3 pipe(vec3 behind, float across, float half_width, vec3 tint) {
	float cover = 1.0 - smoothstep(half_width - 0.05, half_width + 0.05, abs(across));
	float side = across / half_width;
	float lit = 0.35 + 0.65 * smoothstep(-1.0, 0.7, side) - 0.45 * smoothstep(0.7, 1.0, side);
	return mix(behind, tint * lit, cover);
}

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 point = vec2(scroll + (UV.x - 0.5) * strip_size.x, strip_bottom + (1.0 - UV.y) * strip_size.y);
	vec2 lamp_at = vec2(lamp_x, LAMP_Y);
	vec2 from_lamp = offset_from(point, lamp_at);
	vec3 shade = mix(WALL_LOW, WALL_HIGH, smoothstep(-1.0, 6.0, point.y));

	// 牆板和一個更暗的門洞，讓牆面不是一整片平的
	shade += vec3(0.020, 0.022, 0.034) * soft_box(point, vec2(2.7, 2.7), vec2(1.6, 2.3), 0.22);
	shade += vec3(0.016, 0.016, 0.028) * soft_box(point, vec2(9.3, 3.0), vec2(1.7, 2.0), 0.22);
	shade *= 1.0 - 0.45 * soft_box(point, vec2(6.1, 1.6), vec2(1.0, 2.6), 0.35);
	shade += vec3(0.018, 0.017, 0.030) * soft_box(point, vec2(14.6, 2.4), vec2(1.0, 2.1), 0.22);
	// 右邊的貨架橫板
	for (int shelf = 0; shelf < 4; shelf++) {
		vec2 board = vec2(11.7, 0.9 + float(shelf) * 1.15);
		shade += vec3(0.030, 0.026, 0.034) * soft_box(point, board, vec2(0.75, 0.07), 0.07);
	}

	// 管線：都比鐵絲粗好幾倍、暗很多，不會被看成鐵絲
	shade = pipe(shade, point.y - 5.42, 0.24, vec3(0.085, 0.088, 0.130));
	shade = pipe(shade, point.y - 4.92, 0.11, vec3(0.120, 0.050, 0.055));
	shade = pipe(shade, -offset_from(point, vec2(0.05, 0.0)).x, 0.27, vec3(0.075, 0.078, 0.115));
	shade = pipe(shade, -offset_from(point, vec2(1.30, 0.0)).x, 0.13, vec3(0.060, 0.062, 0.095));
	shade = pipe(shade, -offset_from(point, vec2(10.55, 0.0)).x, 0.19, vec3(0.070, 0.072, 0.108));
	shade = pipe(shade, -offset_from(point, vec2(15.15, 0.0)).x, 0.15, vec3(0.062, 0.064, 0.098));
	// 管子的接頭
	shade += vec3(0.030, 0.030, 0.045) * soft_box(point, vec2(0.05, 3.3), vec2(0.33, 0.10), 0.05);
	shade += vec3(0.030, 0.030, 0.045) * soft_box(point, vec2(10.55, 1.9), vec2(0.25, 0.09), 0.05);

	// 牆和管線整體的亮度：太暗會變成一片黑、看不出層次，太亮會搶鐵絲的對比
	shade *= WALL_GAIN;

	// 幾盞失焦的燈：一個小亮點加一大圈淡淡的暈
	shade += RED_LIGHT * (0.50 * soft_dot(point, vec2(-0.25, 4.35), 0.30) + 0.10 * soft_dot(point, vec2(-0.25, 4.35), 1.5));
	shade += RED_LIGHT * (0.30 * soft_dot(point, vec2(9.75, 5.55), 0.20) + 0.06 * soft_dot(point, vec2(9.75, 5.55), 1.1));
	shade += WARM_LIGHT * (0.38 * soft_dot(point, vec2(12.15, 3.75), 0.26) + 0.08 * soft_dot(point, vec2(12.15, 3.75), 1.4));
	shade += WARM_LIGHT * 0.16 * soft_dot(point, vec2(3.4, 5.7), 0.16);
	shade += RED_LIGHT * 0.14 * soft_dot(point, vec2(11.3, 0.25), 0.22);
	shade += WARM_LIGHT * (0.20 * soft_dot(point, vec2(14.3, 1.5), 0.20) + 0.05 * soft_dot(point, vec2(14.3, 1.5), 1.2));
	// 左邊牆上一條紅色燈條
	shade += RED_LIGHT * 0.22 * soft_box(point, vec2(-0.42, 2.2), vec2(0.03, 0.5), 0.10);

	// 上方的吊燈：往下一個暖色的光錐，越往下越淡
	float below = -from_lamp.y;
	float cone_half = 0.75 + max(below, 0.0) * 0.62;
	float cone = (1.0 - smoothstep(cone_half * 0.35, cone_half, abs(from_lamp.x)))
		* smoothstep(-0.05, 0.25, below) * exp(-max(below, 0.0) * 0.42);
	shade += LAMP_LIGHT * 0.075 * cone;
	shade += LAMP_LIGHT * 0.07 * soft_dot(point, lamp_at, 2.4);
	// 燈罩是一個上窄下寬的黑影，底下露出發亮的燈口
	float shade_rise = clamp((from_lamp.y) / 0.5, 0.0, 1.0);
	float cover_half = mix(0.92, 0.42, shade_rise);
	float cover = (1.0 - smoothstep(cover_half - 0.06, cover_half + 0.06, abs(from_lamp.x)))
		* smoothstep(-0.04, 0.04, from_lamp.y);
	shade = mix(shade, vec3(0.030, 0.026, 0.036) + LAMP_LIGHT * 0.05 * (1.0 - shade_rise), cover);
	vec2 mouth = (from_lamp + vec2(0.0, 0.02)) / vec2(0.78, 0.085);
	shade += LAMP_LIGHT * 0.95 * exp(-dot(mouth, mouth) * 1.6);

	// 四角壓暗，視線留在中間
	vec2 off_center = (UV - 0.5) * vec2(1.0, 0.85);
	shade *= mix(1.0, 0.30, smoothstep(0.30, 0.72, length(off_center)));
	// 很淡的雜點，暗的漸層才不會出現一圈一圈的色階。雜點釘在畫面上，不跟著捲。
	shade += (grain(UV * strip_size * 37.0) - 0.5) * 0.006;
	// 上面的顏色是照螢幕上看到的深淺調的，交給引擎之前要換算回去，不然整片會泛白
	ALBEDO = pow(max(shade, vec3(0.0)), vec3(2.2));
}
