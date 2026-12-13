// Painted art lit by up to four point lights through a grayscale light-response map (the
// smelting furnace pack's smelt_furnace_light_mask.png is the first). Reusable for any painted
// layer whose pack ships a response map: furnaces, hearths, a shop's forge.
//
//   colour = albedo * ambient + albedo * response * sum(light_i) * gain
//
// light_i is a soft radial falloff (fx_firelight_soft.png's alpha, or a smooth curve when no
// texture is set) tinted and scaled at runtime. The response map is sampled in the MASTER
// canvas: draw each cropped layer at its master offset on a node scaled master px -> screen,
// and set master_size; the vertex position then is the master coordinate. Straight alpha is
// kept as painted (never multiplied twice).
shader_type canvas_item;

uniform sampler2D response : filter_linear, repeat_disable;
uniform sampler2D falloff_tex : filter_linear, repeat_disable;
uniform bool use_falloff_tex = true;
uniform vec2 master_size = vec2(1086.0, 1448.0);
uniform float ambient = 0.92;
uniform float gain = 1.0;
// Lights in master px: xy = centre, z = radius. Colour already multiplied by intensity.
uniform vec3 light_pos[4];
uniform vec3 light_colour[4];
uniform int light_count = 0;

varying vec2 master;

void vertex() {
	master = VERTEX;
}

float falloff(vec2 p, vec3 l) {
	vec2 q = (p - l.xy) / max(l.z, 1.0);  // -1..1 across the light
	if (use_falloff_tex) {
		vec2 uv = q * 0.5 + 0.5;
		if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
			return 0.0;
		}
		return texture(falloff_tex, uv).a;
	}
	float r = clamp(length(q), 0.0, 1.0);
	return pow(1.0 - r, 2.0);
}

void fragment() {
	vec4 albedo = texture(TEXTURE, UV) * COLOR;
	float resp = texture(response, master / master_size).r;
	vec3 lit = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		if (i >= light_count) {
			break;
		}
		lit += light_colour[i] * falloff(master, light_pos[i]);
	}
	vec3 rgb = albedo.rgb * ambient + albedo.rgb * resp * lit * gain;
	COLOR = vec4(rgb, albedo.a);
}
