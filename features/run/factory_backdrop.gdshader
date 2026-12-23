shader_type spatial;
// 遠處的工廠牆面：牆板、管線、鋼樑、百葉窗、幾盞燈、鋼樑下的壁燈。全部用寬寬的漸層畫，
// 所以天生就是失焦的，而且整體壓得很暗，鐵絲疊在上面每一段都還是最亮的。
// 畫面兩側各有一根比較近的鋼柱，鐵絲的紅色短臂鎖在上面。
render_mode unshaded, shadows_disabled;

// 這片板子多寬多高（公尺），用來把貼圖座標換成公尺。左右的正中間是 x = 0。
uniform vec2 strip_size;
// 畫面正中間現在對到這幅畫的第幾公尺高。板子跟著鏡頭走，捲動的是畫的內容。
uniform float scroll;
// 每隔這麼高重複一次
uniform float period = 17.3;
// 鋼柱另外捲，跟鐵絲同速；柱子上的螺栓每隔 column_period 重複一次
uniform float column_scroll;
uniform float column_period = 1.6;
// 壁燈在這幅畫的哪裡，場景裡真的那盞燈也照這個數字擺
uniform vec2 lamp_at = vec2(1.15, 7.4);

const vec3 WALL_DARK = vec3(0.022, 0.023, 0.046);
const vec3 WALL_LIGHT = vec3(0.040, 0.038, 0.074);
const vec3 RED_LIGHT = vec3(1.0, 0.16, 0.12);
const vec3 WARM_LIGHT = vec3(1.0, 0.62, 0.30);
const vec3 LAMP_LIGHT = vec3(1.0, 0.74, 0.46);
const vec3 BEAM_STEEL = vec3(0.078, 0.080, 0.118);
const vec3 COLUMN_STEEL = vec3(0.165, 0.172, 0.240);
const float WALL_GAIN = 2.1;
// 壁燈的燈罩多高，鋼樑的下緣剛好壓在燈罩頂上
const float HOOD_HEIGHT = 0.42;
const float BEAM_HALF = 0.27;
// 鋼柱的內緣離正中間多遠。短臂的底板鎖在 WireBrackets.WALL_X，要在這個外面。
const float COLUMN_INNER = 3.24;
const float COLUMN_BOLT_X = 3.46;

// 離 center 多遠，上下繞一圈取近的那邊。每樣東西都用這個算距離，重複的接縫就不存在。
vec2 offset_from(vec2 point, vec2 center) {
	float rise = point.y - center.y;
	return vec2(point.x - center.x, rise - period * floor(rise / period + 0.5));
}

float soft_box(vec2 point, vec2 center, vec2 half_size, float blur) {
	vec2 away = abs(offset_from(point, center)) - half_size;
	return 1.0 - smoothstep(-blur, blur, max(away.x, away.y));
}

float soft_dot(vec2 point, vec2 center, float radius) {
	vec2 away = offset_from(point, center) / radius;
	return exp(-dot(away, away));
}

// 一盞失焦的燈：一個小亮點加一大圈淡淡的暈
float far_light(vec2 point, vec2 center, float radius) {
	return soft_dot(point, center, radius) + 0.2 * soft_dot(point, center, radius * 5.0);
}

// 一根圓管：across 是離管子中心線多遠，正的那一邊受光比較亮。
vec3 pipe(vec3 behind, float across, float half_width, vec3 tint) {
	float cover = 1.0 - smoothstep(half_width - 0.05, half_width + 0.05, abs(across));
	float side = across / half_width;
	float lit = 0.35 + 0.65 * smoothstep(-1.0, 0.7, side) - 0.45 * smoothstep(0.7, 1.0, side);
	return mix(behind, tint * lit, cover);
}

// 一根橫的工字鋼樑：上下兩條邊比較亮，中間凹進去比較暗，下面的牆上有它的影子
vec3 beam(vec3 behind, vec2 point, float middle_y) {
	float rise = offset_from(point, vec2(0.0, middle_y)).y;
	vec3 shade = behind * (1.0 - 0.45 * smoothstep(-BEAM_HALF - 0.45, -BEAM_HALF, rise) * step(rise, 0.0));
	float cover = 1.0 - smoothstep(BEAM_HALF - 0.04, BEAM_HALF + 0.04, abs(rise));
	float flange = smoothstep(BEAM_HALF - 0.11, BEAM_HALF - 0.05, abs(rise));
	float lit = mix(0.55, rise > 0.0 ? 1.35 : 0.85, flange);
	return mix(shade, BEAM_STEEL * lit, cover);
}

// 兩側的鋼柱：靠畫面中間的那一條邊受光，柱身上每隔一段有一對螺栓
vec3 column(vec3 behind, vec2 spot) {
	float inward = abs(spot.x) - COLUMN_INNER;
	float cover = smoothstep(-0.01, 0.01, inward);
	vec3 shade = behind * (1.0 - 0.5 * smoothstep(-0.30, 0.0, inward));
	float edge = 1.0 - smoothstep(0.050, 0.070, inward);
	vec3 steel = COLUMN_STEEL * mix(0.62, 1.7, edge);
	steel *= 1.0 - 0.45 * (1.0 - smoothstep(0.055, 0.070, inward)) * smoothstep(0.045, 0.055, inward);
	float rise = mod(column_scroll + spot.y, column_period) - column_period * 0.5;
	// 兩段鋼柱的接縫
	steel *= 1.0 - 0.6 * (1.0 - smoothstep(0.008, 0.020, abs(rise)));
	vec2 from_bolt = vec2(abs(spot.x) - COLUMN_BOLT_X, abs(rise) - 0.17);
	float bolt = length(from_bolt);
	steel *= 1.0 - 0.45 * (1.0 - smoothstep(0.055, 0.080, bolt));
	float dome = 1.15 + 6.0 * from_bolt.y * sign(rise);
	steel = mix(steel, COLUMN_STEEL * dome, 1.0 - smoothstep(0.045, 0.058, bolt));
	return mix(shade, steel, cover);
}

float grain(vec2 point) {
	return fract(sin(dot(point, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// 離畫面正中間多遠（公尺）
	vec2 spot = vec2(UV.x - 0.5, 0.5 - UV.y) * strip_size;
	vec2 point = vec2(spot.x, scroll + spot.y);
	vec2 from_lamp = offset_from(point, lamp_at);
	// 牆的深淺跟著重複的高度走一圈，頭尾才接得起來
	vec3 shade = mix(WALL_DARK, WALL_LIGHT, 0.5 + 0.5 * cos(from_lamp.y / period * TAU));

	// 牆板和更暗的門洞，讓牆面不是一整片平的
	shade += vec3(0.020, 0.022, 0.034) * soft_box(point, vec2(-1.0, 4.2), vec2(1.05, 2.5), 0.22);
	shade += vec3(0.016, 0.016, 0.028) * soft_box(point, vec2(1.3, 12.3), vec2(1.0, 1.9), 0.22);
	shade += vec3(0.018, 0.017, 0.030) * soft_box(point, vec2(-0.9, 16.4), vec2(1.2, 1.7), 0.22);
	shade *= 1.0 - 0.45 * soft_box(point, vec2(1.2, 3.0), vec2(0.8, 2.2), 0.35);
	shade *= 1.0 - 0.40 * soft_box(point, vec2(-0.9, 10.9), vec2(0.9, 1.5), 0.35);
	// 百葉窗的橫葉片
	for (int slat = 0; slat < 5; slat++) {
		vec2 board = vec2(-0.9, 10.0 + float(slat) * 0.45);
		shade += vec3(0.026, 0.024, 0.034) * soft_box(point, board, vec2(0.72, 0.06), 0.07);
	}

	// 管線和鋼樑：都比鐵絲粗好幾倍、暗很多，不會被看成鐵絲
	shade = pipe(shade, -point.x - 2.62, 0.25, vec3(0.085, 0.088, 0.130));
	shade = pipe(shade, -point.x - 2.10, 0.11, vec3(0.110, 0.046, 0.052));
	shade = pipe(shade, -point.x + 2.62, 0.17, vec3(0.070, 0.072, 0.108));
	shade = pipe(shade, offset_from(point, vec2(0.0, 14.05)).y, 0.13, vec3(0.062, 0.064, 0.098));
	// 管子的接頭
	shade += vec3(0.030, 0.030, 0.045) * soft_box(point, vec2(-2.62, 3.3), vec2(0.31, 0.10), 0.05);
	shade += vec3(0.030, 0.030, 0.045) * soft_box(point, vec2(-2.62, 12.6), vec2(0.31, 0.10), 0.05);
	shade += vec3(0.030, 0.030, 0.045) * soft_box(point, vec2(2.62, 5.4), vec2(0.23, 0.09), 0.05);
	shade += vec3(0.030, 0.030, 0.045) * soft_box(point, vec2(2.62, 14.05), vec2(0.25, 0.20), 0.05);
	shade = beam(shade, point, lamp_at.y + HOOD_HEIGHT + BEAM_HALF);
	shade = beam(shade, point, 0.35);

	// 牆和管線整體的亮度：太暗會變成一片黑、看不出層次，太亮會搶鐵絲的對比
	shade *= WALL_GAIN;

	// 幾盞失焦的燈
	shade += RED_LIGHT * 0.42 * far_light(point, vec2(-2.35, 6.1), 0.28);
	shade += RED_LIGHT * 0.26 * far_light(point, vec2(2.35, 10.9), 0.20);
	shade += WARM_LIGHT * 0.32 * far_light(point, vec2(1.9, 15.2), 0.25);
	shade += WARM_LIGHT * 0.18 * far_light(point, vec2(-1.7, 13.3), 0.18);
	shade += RED_LIGHT * 0.16 * far_light(point, vec2(1.7, 1.6), 0.20);
	// 牆上一條紅色燈條
	shade += RED_LIGHT * 0.20 * soft_box(point, vec2(-2.95, 16.2), vec2(0.03, 0.6), 0.10);

	// 壁燈：往下一個暖色的光錐，越往下越淡
	float below = -from_lamp.y;
	float cone_half = 0.55 + max(below, 0.0) * 0.50;
	float cone = (1.0 - smoothstep(cone_half * 0.35, cone_half, abs(from_lamp.x)))
		* smoothstep(-0.05, 0.25, below) * exp(-max(below, 0.0) * 0.42);
	shade += LAMP_LIGHT * 0.085 * cone;
	shade += LAMP_LIGHT * 0.06 * soft_dot(point, lamp_at, 2.0);
	// 燈罩鎖在鋼樑底下，是一個上窄下寬的黑影，底下露出發亮的燈口
	float hood_rise = clamp(from_lamp.y / HOOD_HEIGHT, 0.0, 1.0);
	float hood_half = mix(0.62, 0.24, hood_rise);
	float hood = (1.0 - smoothstep(hood_half - 0.05, hood_half + 0.05, abs(from_lamp.x)))
		* smoothstep(-0.04, 0.04, from_lamp.y)
		* (1.0 - smoothstep(HOOD_HEIGHT - 0.02, HOOD_HEIGHT + 0.04, from_lamp.y));
	shade = mix(shade, vec3(0.030, 0.026, 0.036) + LAMP_LIGHT * 0.05 * (1.0 - hood_rise), hood);
	vec2 mouth = (from_lamp + vec2(0.0, 0.02)) / vec2(0.52, 0.075);
	shade += LAMP_LIGHT * 0.90 * exp(-dot(mouth, mouth) * 1.6);

	shade = column(shade, spot);

	// 四角壓暗，視線留在中間
	vec2 off_center = (UV - 0.5) * vec2(0.85, 1.0);
	shade *= mix(1.0, 0.30, smoothstep(0.30, 0.72, length(off_center)));
	// 很淡的雜點，暗的漸層才不會出現一圈一圈的色階。雜點釘在畫面上，不跟著捲。
	shade += (grain(UV * strip_size * 37.0) - 0.5) * 0.006;
	// 上面的顏色是照螢幕上看到的深淺調的，交給引擎之前要換算回去，不然整片會泛白
	ALBEDO = pow(max(shade, vec3(0.0)), vec3(2.2));
}
