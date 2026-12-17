// The painted quench head (Morrie's crescent pick head layers, Dec 17, 2026).
//
// TEXTURE is the cold layer; its alpha is the head's outline. Each part's state comes from a
// small state texture, one texel per block cell, read with linear filtering so heat and hardness
// blend smoothly across the head:
//   R: glow strength from the part's temperature (0 = no glow, 1 = yellow-white)
//   G: how hardened it is (0 = cold layer, 1 = quenched layer)
// The glow mask is white with its strength in alpha; it is tinted dull red, then orange, then
// yellow-white by the heat. Cracks show only when the quench cracked.
shader_type canvas_item;

uniform sampler2D quenched_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D glow_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D cracks_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D state_tex : filter_linear, repeat_disable;
// Art UV to state UV (the art covers this share of the state grid from its top-left cell).
uniform vec2 state_scale = vec2(1.0);
uniform float cracked = 0.0;
uniform float glow_gain = 1.25;

vec3 heat_tint(float h) {
	vec3 dull = vec3(0.55, 0.07, 0.03);
	vec3 orange = vec3(1.0, 0.42, 0.07);
	vec3 white = vec3(1.0, 0.88, 0.62);
	return h < 0.6 ? mix(dull, orange, h / 0.6) : mix(orange, white, (h - 0.6) / 0.4);
}

void fragment() {
	vec4 cold = texture(TEXTURE, UV);
	vec4 quenched = texture(quenched_tex, UV);
	vec4 st = texture(state_tex, UV * state_scale);
	// Crossfade colour only, and keep the cold layer's alpha, so the antialiased edge is never
	// drawn twice.
	vec3 rgb = mix(cold.rgb, quenched.rgb, st.g * quenched.a);
	float glow = texture(glow_tex, UV).a * st.r;
	rgb += heat_tint(st.r) * glow * glow_gain;
	vec4 crack = texture(cracks_tex, UV);
	rgb = mix(rgb, crack.rgb, crack.a * cracked);
	COLOR = vec4(rgb, cold.a) * COLOR;
}
