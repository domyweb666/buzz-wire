shader_type spatial;
// 畫面下方的金屬機台，整座畫在一片板子上：桌面、長條機身、警示斜條紋、中間的控制台、
// 發紅光的閃電面板、兩條紅燈、螺絲。鏡頭是正面平視，所以立體感靠明暗畫出來：
// 機台一路往右延伸，每隔一段重複一座控制台，兩座中間的接板縫就是重複的接縫。
// 頂面亮、正面由上往下變暗、斜邊一邊亮一邊暗。機台輪廓以外的地方不畫，露出後面的背景。
render_mode unshaded, shadows_disabled;

// 這片板子的下緣在世界的哪個高度、多寬多高（公尺）
uniform float strip_bottom;
uniform vec2 strip_size;
// 畫面正中間離控制台的正中間多遠。板子跟著鏡頭走，捲動的是畫的內容。
uniform float scroll;
// 每隔這麼寬重複一次
uniform float period = 14.4;
// 背景的吊燈離畫面正中間多遠、每隔多遠一盞
uniform float lamp_offset = 0.0;
uniform float lamp_period = 17.3;
// 閃電面板和紅燈有多亮，1 是平常；碰到的時候由程式調高調低做出閃爍
uniform float panel_power = 1.0;
// 碰到的時候整座機台泛紅的程度，0 到 1
uniform float alarm = 0.0;

const float TABLE_TOP = -1.08;
const float SLAB_TOP = -0.22;
const float SLAB_LIP = -0.34;
const float STRIPE_LOW = -1.02;
const float STRIPE_HIGH = -0.82;
// 斜條紋和髮絲紋在一個重複裡各有幾格，要是整數，接縫兩邊才對得起來
const float STRIPES_PER_PERIOD = 33.0;
const float BRUSH_CELLS = 24.0;
const float WEAR_CELLS = 130.0;
// 接板縫的一半寬、縫兩旁的螺絲離縫多遠
const float JOINT_HALF = 0.014;
const float JOINT_SCREW = 0.30;
const float CONSOLE_TOP = -0.20;
const float CONSOLE_LIP = -0.32;
const float CONSOLE_BOTTOM = -1.20;
const float CONSOLE_HALF_TOP = 1.92;
const float CONSOLE_HALF_BOTTOM = 2.26;
const vec2 PANEL_AT = vec2(0.0, -0.76);
const vec3 STEEL_DARK = vec3(0.105, 0.110, 0.155);
const vec3 STEEL_FACE = vec3(0.160, 0.168, 0.225);
const vec3 STEEL_TOP = vec3(0.330, 0.340, 0.430);
const vec3 WARM = vec3(1.0, 0.74, 0.46);
const vec3 RED = vec3(1.0, 0.16, 0.10);
const vec3 HOT = vec3(1.0, 0.50, 0.26);
const vec3 YELLOW = vec3(0.95, 0.70, 0.06);
// 畫面上大約一個像素寬（公尺），邊緣用它柔化
const float PIXEL = 0.01;
const int BOLT_CORNERS = 7;
const vec2 BOLT[7] = {
	vec2(-0.05, 1.0), vec2(-0.52, -0.10), vec2(-0.04, -0.10), vec2(-0.24, -1.0),
	vec2(0.52, 0.20), vec2(0.04, 0.20), vec2(0.44, 1.0)
};

// 這一點離背景的吊燈多遠
varying float from_lamp;

float wrapped(float across, float span) {
	return across - span * floor(across / span + 0.5);
}

float inside(float distance_out) {
	return 1.0 - smoothstep(-PIXEL * 0.5, PIXEL * 0.5, distance_out);
}

float round_box(vec2 point, vec2 half_size, float corner) {
	vec2 away = abs(point) - half_size + corner;
	return length(max(away, vec2(0.0))) + min(max(away.x, away.y), 0.0) - corner;
}

float chamfer_box(vec2 point, vec2 half_size, float chamfer) {
	vec2 away = abs(point) - half_size;
	return max(max(away.x, away.y), (away.x + away.y + chamfer) * 0.7071);
}

float bolt_distance(vec2 point) {
	float nearest = dot(point - BOLT[0], point - BOLT[0]);
	float side = 1.0;
	int last = BOLT_CORNERS - 1;
	for (int corner = 0; corner < BOLT_CORNERS; corner++) {
		vec2 edge = BOLT[last] - BOLT[corner];
		vec2 from_corner = point - BOLT[corner];
		vec2 off_edge = from_corner - edge * clamp(dot(from_corner, edge) / dot(edge, edge), 0.0, 1.0);
		nearest = min(nearest, dot(off_edge, off_edge));
		bool above = point.y >= BOLT[corner].y;
		bool below = point.y < BOLT[last].y;
		bool left_of = edge.x * from_corner.y > edge.y * from_corner.x;
		if ((above && below && left_of) || (!above && !below && !left_of)) {
			side = -side;
		}
		last = corner;
	}
	return side * sqrt(nearest);
}

float cell_shade(vec2 cell, float cells_across) {
	return fract(sin(dot(vec2(mod(cell.x, cells_across), cell.y), vec2(12.9898, 78.233))) * 43758.5453);
}

// 橫向每 cells_across 格就重複的雜訊
float value_noise(vec2 point, float cells_across) {
	vec2 cell = floor(point);
	vec2 blend = fract(point);
	blend = blend * blend * (3.0 - 2.0 * blend);
	float low = mix(cell_shade(cell, cells_across), cell_shade(cell + vec2(1.0, 0.0), cells_across), blend.x);
	float high = mix(cell_shade(cell + vec2(0.0, 1.0), cells_across), cell_shade(cell + vec2(1.0, 1.0), cells_across), blend.x);
	return mix(low, high, blend.y);
}

// 金屬表面橫向的髮絲紋，讓大片的平面不會像塑膠
float brushed(vec2 point) {
	return 0.93 + 0.14 * value_noise(vec2(point.x * BRUSH_CELLS / period, point.y * 95.0), BRUSH_CELLS);
}

// 吊燈照下來，離燈越近越亮
float lamp_reach() {
	float away = wrapped(from_lamp, lamp_period) / 3.6;
	return exp(-away * away);
}

vec3 screw(vec3 under, vec2 point, vec2 center) {
	vec2 offset = point - center;
	float away = length(offset);
	const float RADIUS = 0.055;
	vec3 shade = under * (1.0 - 0.5 * inside(away - RADIUS - 0.018));
	float dome = 0.72 + 0.42 * (offset.y * 0.8 - offset.x * 0.5) / RADIUS;
	vec3 head = vec3(0.40, 0.41, 0.50) * dome;
	head *= 1.0 - 0.75 * inside(abs(offset.x * 0.6 + offset.y * 0.8) - 0.010);
	return mix(shade, head, inside(away - RADIUS));
}

vec3 table(vec2 point) {
	vec3 shade = vec3(0.026, 0.024, 0.042);
	float near_machine = smoothstep(-1.32, TABLE_TOP, point.y);
	float under_console = exp(-pow(point.x / 1.5, 2.0));
	// 桌面是亮面的，映出面板的紅光和吊燈的暖光
	shade += RED * 0.20 * panel_power * under_console * near_machine;
	shade += WARM * 0.035 * lamp_reach() * near_machine;
	return shade;
}

vec3 slab(vec2 point) {
	if (point.y > SLAB_LIP) {
		vec3 top = STEEL_TOP * (0.62 + 0.55 * lamp_reach()) + WARM * 0.10 * lamp_reach();
		// 頂面靠前緣那一線最亮，是倒角在反光
		top += vec3(0.22) * smoothstep(SLAB_LIP + 0.030, SLAB_LIP, point.y);
		return top * brushed(point);
	}
	float height = (point.y - TABLE_TOP) / (SLAB_LIP - TABLE_TOP);
	vec3 face = STEEL_DARK * mix(0.60, 1.25, height) * brushed(point);
	// 頂面壓在正面上緣的陰影
	face *= 1.0 - 0.40 * smoothstep(0.07, 0.0, SLAB_LIP - point.y);
	// 一道橫向的溝，下緣帶一線反光
	face *= 1.0 - 0.55 * inside(abs(point.y + 0.60) - 0.012);
	face += vec3(0.07) * inside(abs(point.y + 0.625) - 0.006);
	if (point.y > STRIPE_LOW && point.y < STRIPE_HIGH) {
		float band = fract((point.x + point.y) * STRIPES_PER_PERIOD / period);
		float is_yellow = smoothstep(0.0, 0.04, band) - smoothstep(0.5, 0.54, band);
		float rise = (point.y - STRIPE_LOW) / (STRIPE_HIGH - STRIPE_LOW);
		vec3 stripes = mix(vec3(0.035, 0.035, 0.045), YELLOW, is_yellow);
		face = stripes * mix(0.70, 1.05, rise) * (0.80 + 0.20 * value_noise(point * WEAR_CELLS / period, WEAR_CELLS));
	}
	// 兩塊鋼板接在一起的縫：縫是黑的，右邊那塊的邊受光
	float to_joint = period * 0.5 - abs(point.x);
	face *= 1.0 - 0.75 * inside(to_joint - JOINT_HALF);
	face += vec3(0.08) * inside(abs(to_joint - JOINT_HALF - 0.012) - 0.008) * step(point.x, 0.0);
	face = screw(face, point, vec2(period * 0.5 - JOINT_SCREW, -0.47));
	face = screw(face, point, vec2(JOINT_SCREW - period * 0.5, -0.47));
	return face;
}

vec3 light_panel(vec3 under, vec2 point) {
	vec2 offset = point - PANEL_AT;
	float frame = chamfer_box(offset, vec2(0.56, 0.30), 0.11);
	float glass = chamfer_box(offset, vec2(0.52, 0.26), 0.10);
	vec3 shade = mix(under, vec3(0.30, 0.31, 0.39) * (0.75 + 0.9 * (offset.y + 0.3)), inside(frame));
	vec3 lit = vec3(0.13, 0.012, 0.012) + RED * 0.42 * panel_power * exp(-dot(offset, offset) * 9.0);
	float bolt = bolt_distance(offset / 0.20) * 0.20;
	lit += RED * 1.1 * panel_power * exp(-max(bolt, 0.0) / 0.045);
	lit = mix(lit, mix(RED, HOT, 0.75) * 1.9 * panel_power, inside(bolt));
	// 玻璃上緣一道斜斜的反光
	lit += vec3(0.05) * smoothstep(0.10, 0.26, offset.y);
	return mix(shade, lit, inside(glass));
}

vec3 light_bar(vec3 under, vec2 point, float center_x) {
	float bar = round_box(point - vec2(center_x, PANEL_AT.y), vec2(0.27, 0.058), 0.058);
	vec3 shade = under * (1.0 - 0.6 * inside(bar - 0.022));
	shade += RED * 0.55 * panel_power * exp(-max(bar, 0.0) / 0.05);
	return mix(shade, mix(RED, HOT, 0.45) * 1.7 * panel_power, inside(bar));
}

vec3 console(vec2 point, float half_width) {
	float across = point.x;
	if (point.y > CONSOLE_LIP) {
		vec3 top = STEEL_TOP * (0.70 + 0.60 * lamp_reach()) + WARM * 0.12 * lamp_reach();
		top += vec3(0.25) * smoothstep(CONSOLE_LIP + 0.030, CONSOLE_LIP, point.y);
		return top * brushed(point);
	}
	float height = (point.y - CONSOLE_BOTTOM) / (CONSOLE_LIP - CONSOLE_BOTTOM);
	vec3 face = STEEL_FACE * mix(0.62, 1.22, height) * brushed(point);
	face *= 1.0 - 0.40 * smoothstep(0.07, 0.0, CONSOLE_LIP - point.y);
	// 兩邊的斜面：左邊朝著光比較亮，右邊背光比較暗
	float to_side = half_width - abs(across);
	float bevel = 1.0 - smoothstep(0.075, 0.085, to_side);
	face = mix(face, face * (across < 0.0 ? 1.75 : 0.55), bevel);
	// 中間凹下去的一塊深色面板，上緣有陰影、下緣有一線反光
	vec2 from_plate = point - PANEL_AT;
	float plate = round_box(from_plate, vec2(1.52, 0.36), 0.07);
	vec3 sunk = STEEL_DARK * (0.62 + 0.30 * height) * brushed(point);
	sunk *= 1.0 - 0.5 * smoothstep(0.30, 0.36, from_plate.y);
	face = mix(face, sunk, inside(plate));
	face += vec3(0.10) * inside(abs(plate) - 0.007) * smoothstep(0.0, -0.3, from_plate.y);
	face = light_bar(face, point, -1.06);
	face = light_bar(face, point, 1.06);
	face = light_panel(face, point);
	face = screw(face, point, vec2(-1.74, -0.47));
	face = screw(face, point, vec2(1.74, -0.47));
	face = screw(face, point, vec2(-1.92, -1.05));
	face = screw(face, point, vec2(1.92, -1.05));
	return face;
}

void vertex() {
	from_lamp = (UV.x - 0.5) * strip_size.x - lamp_offset;
}

void fragment() {
	float across = scroll + (UV.x - 0.5) * strip_size.x;
	vec2 point = vec2(wrapped(across, period), strip_bottom + (1.0 - UV.y) * strip_size.y);
	float console_rise = clamp((point.y - CONSOLE_BOTTOM) / (CONSOLE_TOP - CONSOLE_BOTTOM), 0.0, 1.0);
	float half_width = mix(CONSOLE_HALF_BOTTOM, CONSOLE_HALF_TOP, console_rise);
	bool in_console = abs(point.x) < half_width
		&& point.y > CONSOLE_BOTTOM && point.y < CONSOLE_TOP;
	bool in_slab = point.y > TABLE_TOP && point.y < SLAB_TOP;
	vec3 shade;
	if (in_console) {
		shade = console(point, half_width);
	} else if (in_slab) {
		shade = slab(point);
		// 控制台凸出來，在兩旁的機身上留一點影子
		float beside = abs(point.x) - half_width;
		shade *= 1.0 - 0.45 * smoothstep(0.22, 0.0, beside);
	} else if (point.y <= TABLE_TOP) {
		shade = table(point);
		// 機台壓在桌面上的影子
		shade *= 1.0 - 0.6 * smoothstep(0.10, 0.0, TABLE_TOP - point.y);
	} else {
		discard;
	}
	shade += RED * 0.10 * alarm;
	// 上面的顏色是照螢幕上看到的深淺調的，交給引擎之前要換算回去，不然整片會泛白
	ALBEDO = pow(max(shade, vec3(0.0)), vec3(2.2));
}
