shader_type spatial;
// 握著握把的卡通手，整隻在一片方形板子上算出來：每個像素往畫面裡找第一個碰到的形狀。
// 形狀全是球、橢球、膠囊。一個像素只算一次顏色、只透明一次，手指疊手掌的地方才不會一塊深一塊淺。
//
// 座標是「握把的座標」，單位公尺：原點在拳頭中心、握把沿著 y、往上是環、z 朝鏡頭。
// 指節在左邊，手掌根和手腕在右下。
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 skin_light : source_color;
uniform vec3 skin_middle : source_color;
uniform vec3 skin_dark : source_color;
uniform vec3 cuff_light : source_color;
uniform vec3 cuff_middle : source_color;
uniform vec3 cuff_dark : source_color;
uniform vec3 line_color : source_color;
uniform float opacity;

// 光固定從畫面的左上前方來，手轉到哪裡亮面都在左上
const vec3 LIGHT_FROM = vec3(-0.5, 0.68, 0.54);
// 亮面、中間、暗面的分界，和分界線的柔邊
const float LIGHT_ABOVE = 0.68;
const float DARK_BELOW = 0.2;
const float TONE_SOFTNESS = 0.05;

const int FINGER_COUNT = 4;
// 由上往下是食指、中指、無名指、小指：高度、粗細、指節和指尖在左右哪裡
const float FINGER_Y[4] = { 0.165, 0.055, -0.056, -0.156 };
const float FINGER_RADIUS[4] = { 0.06, 0.063, 0.06, 0.051 };
const float KNUCKLE_X[4] = { -0.125, -0.145, -0.135, -0.108 };
const float FINGER_BEND_Z = 0.075;
const float FINGERTIP_Z = 0.09;
const float FINGER_BACK_Z = -0.08;
// 食指比較短，指尖才會整個藏在拇指後面
const float FINGERTIP_X[4] = { 0.03, 0.085, 0.085, 0.07 };
const float FINGERTIP_DROP = 0.018;

const vec3 PALM_CENTER = vec3(0.045, -0.005, -0.07);
const vec3 PALM_SIZE = vec3(0.175, 0.205, 0.09);
// 拇指根部那塊肉
const vec3 THUMB_PAD_CENTER = vec3(0.145, -0.02, 0.02);
const vec3 THUMB_PAD_SIZE = vec3(0.085, 0.145, 0.095);
const vec3 THUMB_ROOT = vec3(0.165, 0.03, 0.08);
const vec3 THUMB_JOINT = vec3(0.14, 0.115, 0.17);
const vec3 THUMB_TIP = vec3(-0.01, 0.1, 0.2);
const float THUMB_ROOT_RADIUS = 0.068;
const float THUMB_RADIUS = 0.058;
const vec3 WRIST_TOP = vec3(0.11, -0.12, -0.05);
const vec3 WRIST_BOTTOM = vec3(0.19, -0.25, -0.05);
const float WRIST_RADIUS = 0.102;
const vec3 CUFF_TOP = vec3(0.2, -0.27, -0.05);
const vec3 CUFF_BOTTOM = vec3(0.265, -0.375, -0.05);
const float CUFF_RADIUS = 0.142;
const float CUFF_ROUNDING = 0.05;
// 手掌、拇指、手腕連成一塊，接縫揉平這麼寬
const float MELT = 0.045;

const int MARCH_STEPS = 40;
const float MARCH_FROM_Z = 0.3;
const float MARCH_TO_Z = -0.2;
const float HIT_WITHIN = 0.0012;
const float NORMAL_REACH = 0.002;
// 外框線和手指之間的線多粗。畫面上 1 公尺是 100 像素。
const float OUTLINE = 0.019;
const float CREASE = 0.013;
const float EDGE_SOFTNESS = 0.006;

varying vec2 spot;
varying vec3 light_here;

void vertex() {
	spot = VERTEX.xy;
	// 板子跟著握把轉，所以把畫面上固定的光換算成握把座標裡的方向
	light_here = normalize(transpose(mat3(MODEL_MATRIX)) * LIGHT_FROM);
}

float capsule(vec3 point, vec3 from, vec3 to, float radius_from, float radius_to) {
	vec3 along = to - from;
	float ratio = clamp(dot(point - from, along) / dot(along, along), 0.0, 1.0);
	return length(point - from - along * ratio) - mix(radius_from, radius_to, ratio);
}

float ellipsoid(vec3 point, vec3 center, vec3 size) {
	vec3 offset = point - center;
	float scaled = length(offset / size);
	float slope = length(offset / (size * size));
	return scaled * (scaled - 1.0) / max(slope, 0.0001);
}

// 邊角磨圓的圓柱
float round_barrel(vec3 point, vec3 from, vec3 to, float radius, float rounding) {
	vec3 middle = (from + to) * 0.5;
	vec3 along = normalize(to - from);
	float along_axis = dot(point - middle, along);
	float off_axis = length(point - middle - along * along_axis);
	vec2 outside = vec2(off_axis - radius, abs(along_axis) - length(to - from) * 0.5) + rounding;
	return min(max(outside.x, outside.y), 0.0) + length(max(outside, 0.0)) - rounding;
}

float melt(float first, float second) {
	float overlap = max(MELT - abs(first - second), 0.0) / MELT;
	return min(first, second) - overlap * overlap * MELT * 0.25;
}

float thumb(vec3 point) {
	return min(
		capsule(point, THUMB_ROOT, THUMB_JOINT, THUMB_ROOT_RADIUS, THUMB_RADIUS),
		capsule(point, THUMB_JOINT, THUMB_TIP, THUMB_RADIUS, THUMB_RADIUS)
	);
}

float hand_body(vec3 point) {
	float palm = ellipsoid(point, PALM_CENTER, PALM_SIZE);
	palm = melt(palm, ellipsoid(point, THUMB_PAD_CENTER, THUMB_PAD_SIZE));
	palm = melt(palm, capsule(point, WRIST_TOP, WRIST_BOTTOM, WRIST_RADIUS, WRIST_RADIUS));
	return melt(palm, thumb(point));
}

float finger(vec3 point, int index) {
	float height = FINGER_Y[index];
	float radius = FINGER_RADIUS[index];
	vec3 bend = vec3(KNUCKLE_X[index], height, FINGER_BEND_Z);
	vec3 tip = vec3(FINGERTIP_X[index], height - FINGERTIP_DROP, FINGERTIP_Z);
	vec3 back = vec3(KNUCKLE_X[index] + 0.03, height, FINGER_BACK_Z);
	return min(
		capsule(point, back, bend, radius, radius), capsule(point, bend, tip, radius, radius)
	);
}

// x 是最近那個形狀的距離，y 是第二近的（兩個一樣近的地方就是接縫），z 是 1 代表最近的是袖口
vec3 nearest_parts(vec3 point) {
	float body = hand_body(point);
	float cuff = round_barrel(point, CUFF_TOP, CUFF_BOTTOM, CUFF_RADIUS, CUFF_ROUNDING);
	vec3 found = cuff < body ? vec3(cuff, body, 1.0) : vec3(body, cuff, 0.0);
	for (int index = 0; index < FINGER_COUNT; index++) {
		float reach = finger(point, index);
		if (reach < found.x) {
			found = vec3(reach, found.x, 0.0);
		} else {
			found.y = min(found.y, reach);
		}
	}
	return found;
}

// 拇指浮在手指前面，兩個沒有真的碰在一起，所以拇指的輪廓線另外算：視線擦過拇指旁邊的地方就畫線
float thumb_edge(vec3 hit_point) {
	vec3 flat_offset = vec3(hit_point.xy, 0.0) - vec3(THUMB_JOINT.xy, 0.0);
	vec2 along = THUMB_TIP.xy - THUMB_JOINT.xy;
	float ratio = clamp(dot(flat_offset.xy, along) / dot(along, along), 0.0, 1.0);
	float beside = length(flat_offset.xy - along * ratio) - THUMB_RADIUS;
	// 手掌那一側的拇指是和手掌連在一起的，那邊不畫
	bool is_on_finger = thumb(hit_point) > CREASE && hit_point.x < THUMB_JOINT.x;
	return is_on_finger ? 1.0 - smoothstep(CREASE, CREASE + EDGE_SOFTNESS * 2.0, beside) : 0.0;
}

vec3 surface_normal(vec3 point) {
	vec2 nudge = vec2(1.0, -1.0) * NORMAL_REACH;
	return normalize(
		nudge.xyy * nearest_parts(point + nudge.xyy).x
		+ nudge.yyx * nearest_parts(point + nudge.yyx).x
		+ nudge.yxy * nearest_parts(point + nudge.yxy).x
		+ nudge.xxx * nearest_parts(point + nudge.xxx).x
	);
}

vec3 three_tones(float lit, vec3 dark, vec3 middle, vec3 bright) {
	vec3 tone = mix(dark, middle, smoothstep(DARK_BELOW - TONE_SOFTNESS, DARK_BELOW + TONE_SOFTNESS, lit));
	return mix(tone, bright, smoothstep(LIGHT_ABOVE - TONE_SOFTNESS, LIGHT_ABOVE + TONE_SOFTNESS, lit));
}

void fragment() {
	vec3 point = vec3(spot, MARCH_FROM_Z);
	vec3 parts = vec3(1.0);
	float closest = 1.0;
	bool is_hit = false;
	for (int count = 0; count < MARCH_STEPS; count++) {
		parts = nearest_parts(point);
		closest = min(closest, parts.x);
		is_hit = parts.x < HIT_WITHIN;
		if (is_hit || point.z < MARCH_TO_Z) {
			break;
		}
		point.z -= parts.x;
	}
	vec3 color = line_color;
	float coverage = 1.0;
	if (is_hit) {
		float lit = dot(surface_normal(point), light_here);
		vec3 skin = three_tones(lit, skin_dark, skin_middle, skin_light);
		vec3 cloth = three_tones(lit, cuff_dark, cuff_middle, cuff_light);
		color = mix(skin, cloth, parts.z);
		float crease = 1.0 - smoothstep(CREASE - EDGE_SOFTNESS, CREASE + EDGE_SOFTNESS, parts.y);
		color = mix(color, line_color, max(crease, thumb_edge(point)));
	} else {
		coverage = 1.0 - smoothstep(OUTLINE - EDGE_SOFTNESS, OUTLINE + EDGE_SOFTNESS, closest);
	}
	ALBEDO = color;
	ALPHA = opacity * coverage;
}
