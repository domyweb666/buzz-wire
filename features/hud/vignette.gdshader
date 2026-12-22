shader_type canvas_item;
// 蓋在整個畫面上的四角壓暗，視線留在中間的鐵絲。中間完全透明。

uniform float strength = 0.5;

void fragment() {
	vec2 off_center = (UV - 0.5) * vec2(1.0, 0.82);
	COLOR = vec4(0.0, 0.0, 0.0, strength * smoothstep(0.42, 0.74, length(off_center)));
}
