shader_type spatial;
// 藍綠色洞洞板，還有落在板子上的影子。整面牆和每一條影子帶子都用這一份材質。
// 影子帶子不是半透明疊上去的，它自己把那裡的牆畫一次再壓暗，而且越靠中心線越靠近鏡頭：
// 轉彎的內側、兩條影子交叉的地方會留下最靠近中心的那一層，不會疊成兩倍黑。
render_mode unshaded, shadows_disabled, cull_disabled;

// 鏡頭看得到多寬多高（公尺）
uniform vec2 view_size = vec2(10.8, 19.2);
// 孔每隔 PEG_GAP 重複，程式已經先把捲動繞回一個間隔以內
uniform float scroll;
// 桌面在畫面正中間上面多遠（公尺，平常是負的）
uniform float table_rise = -100.0;

const float PEG_GAP = 1.08;
const float PEG_RADIUS = 0.0942;
const float RIM_HALF = 0.0138;
const vec3 WALL_LIGHT = vec3(0.298, 0.490, 0.502);
const vec3 WALL_DARK = vec3(0.184, 0.349, 0.376);
const vec3 PEG_HOLE = vec3(0.141, 0.290, 0.318);
const vec3 PEG_RIM = vec3(0.431, 0.612, 0.616);
const vec3 SUN = vec3(1.0, 0.886, 0.659);
const float SUN_STRENGTH = 0.22;
const vec3 SHADOW = vec3(0.055, 0.165, 0.188);
const float SHADOW_STRENGTH = 0.5;
// 鐵絲的影子跟著鐵絲的粗細走。沒暈開之前的一半寬，和暈開的程度（公尺）
const float SHADOW_HALF = 0.065;
const float SHADOW_BLUR = 0.0554;
// 桌子在牆上的影子從桌面上面多遠開始，暈開多少
const float TABLE_SHADOW_RISE = 0.222;
const float TABLE_SHADOW_BLUR = 0.222;

// 上面的顏色是螢幕上看到的顏色，引擎最後會再換算一次，所以先換算回去
vec3 to_linear(vec3 seen) {
	return mix(seen / 12.92, pow((seen + 0.055) / 1.055, vec3(2.4)), step(0.04045, seen));
}

// 一條硬邊暈開之後，離邊緣 away 的地方剩幾成（正的是影子裡面）
float blurred_edge(float away, float blur) {
	float side = abs(away) / (blur * 1.4142);
	float tail = 1.0 + side * (0.278393 + side * (0.230389 + side * (0.000972 + side * 0.078108)));
	tail *= tail;
	return 0.5 + 0.5 * sign(away) * (1.0 - 1.0 / (tail * tail));
}

void fragment() {
	// 鏡頭是正面平視，VERTEX 就是離畫面正中間多遠（公尺）
	vec2 spot = VERTEX.xy;
	vec2 part = vec2(spot.x / view_size.x + 0.5, 0.5 - spot.y / view_size.y);
	vec3 seen = mix(WALL_LIGHT, WALL_DARK, clamp((part.x + part.y) * 0.5, 0.0, 1.0));

	vec2 from_peg = mod(vec2(spot.x, spot.y + scroll), PEG_GAP) - PEG_GAP * 0.5;
	float away = length(from_peg);
	float pixel = fwidth(spot.x);
	seen = mix(seen, PEG_HOLE, clamp((PEG_RADIUS - away) / pixel + 0.5, 0.0, 1.0));
	float rim = clamp((RIM_HALF - abs(away - PEG_RADIUS)) / pixel + 0.5, 0.0, 1.0);
	seen = mix(seen, PEG_RIM, rim * clamp(0.5 - from_peg.y / pixel, 0.0, 1.0));

	float from_sun = length(part - vec2(0.15, 0.05)) / 0.66;
	seen = mix(seen, SUN, SUN_STRENGTH * max(1.0 - from_sun, 0.0));

	float table = blurred_edge(table_rise + TABLE_SHADOW_RISE - spot.y, TABLE_SHADOW_BLUR);
	seen = mix(seen, SHADOW, SHADOW_STRENGTH * table);
	// 牆的板子沒有給 UV2，所以是 0；影子帶子是 1
	float across = abs(UV.x);
	float cast = blurred_edge(SHADOW_HALF - across, SHADOW_BLUR)
		+ blurred_edge(SHADOW_HALF + across, SHADOW_BLUR) - 1.0;
	seen = mix(seen, SHADOW, SHADOW_STRENGTH * cast * step(0.5, UV2.x));
	ALBEDO = to_linear(seen);
}
