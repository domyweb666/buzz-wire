shader_type spatial;
// 一顆光點，畫在一片正對鏡頭的方片上：實心的藍白核心、外面一圈光暈。
// 核心是蓋上去的（在亮白的鐵絲上才看得出藍色），光暈是加亮的。
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled;

// 核心的半徑（公尺），跟撿不撿得到用的是同一個數字
uniform float core_radius = 0.07;

// 顏色超過 1，後製才會把它暈開
const vec3 HOT = vec3(1.25, 1.75, 2.0);
const vec3 ELECTRIC = vec3(0.06, 0.72, 2.00);
const vec3 GLOW = vec3(0.02, 0.30, 1.00);
const vec3 DEAD = vec3(0.05, 0.08, 0.14);
const vec3 OUTLINE = vec3(0.0, 0.012, 0.06);
// 畫面上大約一個像素寬（公尺），邊緣用它柔化
const float PIXEL = 0.01;
// 光暈到這麼遠要剛好淡到沒有，不能超過方片的一半寬（0.35）
const float GLOW_END = 0.34;
const float BREATHS_PER_SECOND = 0.55;
// 串在鐵絲上的，外面多套一圈細環，像珠子的邊
const float COLLAR_RADIUS = 0.135;
const float COLLAR_HALF = 0.012;
// 撿到時小火星散到多遠、有幾顆、一開始多大
const float SCATTER_END = 0.56;
const float SCATTER_COUNT = 9.0;
const float SCATTER_SIZE = 0.042;

// 離光點中心多遠（公尺）
varying vec2 spot;
// 撿到、漏掉各演到哪裡，0 到 1
varying flat vec2 progress;
// 是不是串在鐵絲上、光暈幾倍亮、呼吸的先後
varying flat vec3 trait;

float band(float away, float radius, float half_width) {
	return 1.0 - smoothstep(half_width - PIXEL * 0.5, half_width + PIXEL, abs(away - radius));
}

void vertex() {
	spot = VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	progress = INSTANCE_CUSTOM.xy;
	trait = COLOR.rgb;
}

void fragment() {
	float away = length(spot);
	float taken = progress.x;
	float missed = progress.y;
	float breath = 0.5 + 0.5 * sin((TIME * BREATHS_PER_SECOND + trait.z) * TAU);
	float alive = (1.0 - missed) * (1.0 - missed);

	// 核心大小不跟著呼吸變，畫的永遠跟判的一樣大
	float core = 1.0 - smoothstep(core_radius - PIXEL, core_radius, away);
	vec3 body = mix(HOT, ELECTRIC, smoothstep(0.30, 0.85, away / core_radius));
	body *= mix(0.85, 1.1, breath);
	body = mix(body, DEAD, smoothstep(0.0, 0.35, missed));
	float core_cover = core * (1.0 - missed) * (1.0 - smoothstep(0.0, 0.35, taken));

	float edge = 1.0 - smoothstep(GLOW_END * 0.45, GLOW_END, away);
	float glow = exp(-max(away - core_radius, 0.0) / 0.07) * edge;
	glow *= mix(0.30, 0.60, breath) * trait.y * alive * (1.0 - taken);

	// 深色的邊把核心跟亮白的鐵絲隔開
	float collar = trait.x * band(away, COLLAR_RADIUS, COLLAR_HALF) * alive * (1.0 - taken);
	float gap = trait.x * (1.0 - smoothstep(COLLAR_RADIUS - PIXEL, COLLAR_RADIUS, away));
	gap *= 0.85 * (1.0 - missed) * (1.0 - smoothstep(0.0, 0.3, taken));

	vec3 shade = OUTLINE * gap * (1.0 - core_cover);
	shade += body * core_cover + (GLOW * glow + ELECTRIC * collar) * (1.0 - core_cover);

	// 撿到：中間閃一下，一圈小火星往外散、越散越小，後面跟著一團淡掉的光
	float is_taken = step(0.0001, taken);
	float eased = 1.0 - (1.0 - taken) * (1.0 - taken);
	float left = (1.0 - taken) * is_taken;
	float reach = mix(core_radius, SCATTER_END, eased);
	float turn = atan(spot.y, spot.x) / TAU + trait.z;
	float which = floor(turn * SCATTER_COUNT);
	// 每顆飛的遠近不一樣，才不像鐘面
	float own_reach = reach * (0.68 + 0.32 * fract(sin(mod(which, SCATTER_COUNT) * 12.9898) * 437.58));
	float beside = (fract(turn * SCATTER_COUNT) - 0.5) * TAU / SCATTER_COUNT * away;
	// 沿著飛的方向拉長一點，像火星
	vec2 from_mote = vec2(beside, (away - own_reach) * 0.55) / (SCATTER_SIZE * (0.35 + 0.65 * left));
	float mote = exp(-dot(from_mote, from_mote));
	shade += (ELECTRIC * 1.3 + HOT * 0.7 * mote) * mote * sqrt(left);
	float puff = away / (reach * 0.9);
	shade += GLOW * 0.9 * exp(-puff * puff * 2.0) * left * left;
	shade += HOT * 1.2 * exp(-away * away / 0.022) * left * left * left;

	ALBEDO = shade;
	ALPHA = clamp(max(core_cover, gap), 0.0, 1.0);
}
