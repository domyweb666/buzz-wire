shader_type spatial;
// 套在一根比較粗的管子上，畫成一圈光暈：正對鏡頭的中間最亮，往邊緣淡到沒有。
// 只加亮、不寫深度，所以看起來是光，不會讓鐵絲或環顯得更粗。
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 glow_color : source_color = vec3(1.0, 0.55, 0.22);
uniform float strength = 0.2;
// 數字越大，光越貼著中間、邊緣淡得越快
uniform float falloff = 5.0;

void fragment() {
	// 鏡頭是正面平視，表面有多正對鏡頭直接看法線朝前的分量。
	// 不用 VIEW：它在畫面兩側會歪掉，光暈會變成只有一邊。
	float facing = clamp(normalize(NORMAL).z, 0.0, 1.0);
	ALBEDO = glow_color * strength * pow(facing, falloff);
}
