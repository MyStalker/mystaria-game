// Cursor-reactive glow for illustrated interiors (InteriorView). Drawn as one rect laid exactly
// over the background art, added on top of it, below the HUD.
//
// The glow surrounds the lit object's outline: a thin rim plus a soft halo outside, read from
// the object's signed distance map, then multiplied by a soft spotlight centred on the cursor so
// the edge nearest the cursor is brightest and the far side fades. The object itself only gets a
// subtle warm wash. Two slots (a, b) let the old object fade out while the new one fades in.
//
// Three looks (Stalker, 2026-12-15): near an object the light leans toward the cursor (the
// spotlight); with the cursor on the object the light runs evenly all round it, like a button
// (`even`); a click pulses it: the light swells and falls once while a ring of light runs
// outward from the outline (`pulse`, 0..1 through the beat; 0 = none).
//
// Distance maps: 8-bit, 128 = outline, positive inside, +-sdf_range source px over 127 levels,
// linear data (never sRGB-decoded). All widths here are logical pixels.
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform sampler2D sdf_a : filter_linear, repeat_disable;
uniform sampler2D sdf_b : filter_linear, repeat_disable;
uniform float amount_a = 0.0;
uniform float amount_b = 0.0;
// Spotlight centre (source px) and radius (logical px) for each slot.
uniform vec2 cursor_a = vec2(-10000.0);
uniform vec2 cursor_b = vec2(-10000.0);
uniform float falloff_a = 140.0;
uniform float falloff_b = 140.0;
// 0..1: the whole silhouette lit evenly (click flare, keyboard focus blends towards it).
uniform float flare_a = 0.0;
uniform float flare_b = 0.0;
// 0..1: the cursor is on the object (or keyboard focus): an even, round glow all the way round.
uniform float even_a = 0.0;
uniform float even_b = 0.0;
// 0..1: where the click pulse is in its beat (0 = no pulse).
uniform float pulse_a = 0.0;
uniform float pulse_b = 0.0;
// How far (logical px) the click pulse's ring runs out from the outline, and its width.
uniform float pulse_ring_px = 34.0;
uniform float pulse_ring_width_px = 7.0;
uniform float pulse_ring_strength = 0.7;

uniform vec2 source_size = vec2(1670.0, 942.0);
uniform float sdf_range = 64.0;
// Logical pixels per source pixel (the art's on-screen scale).
uniform float px_per_src = 1.0;
uniform float rim_px = 2.5;
uniform float glow_px = 18.0;
// Minimum softness (Gaussian sigma, logical px) of the rim's profile.
uniform float rim_softness_px = 1.25;
uniform float rim_strength = 0.9;
uniform float glow_strength = 0.7;
// The summed light rolls off smoothly towards this (was a hard clamp at 1.5).
uniform float soft_limit = 1.4;
uniform float wash_strength = 0.07;
uniform float flare_boost = 0.9;
uniform vec4 glow_colour : source_color = vec4(1.0, 0.84, 0.48, 1.0);
// Reduced effects: a static thin outline, no spotlight, no halo, no wash.
uniform bool reduced = false;
uniform float reduced_rim_strength = 0.75;
// Reduced effects: the flare only brightens the thin rim by this much (no silhouette, no halo).
uniform float reduced_flare_boost = 0.5;

float decode(sampler2D t, vec2 uv) {
	return (texture(t, uv).r * 255.0 - 128.0) * sdf_range / 127.0;
}

// d: signed distance in logical px (+ inside).
float slot(float p_d, vec2 p_src, vec2 p_cursor, float p_falloff, float p_flare, float p_even, float p_pulse) {
	// Rim: a soft band centred just outside the outline. A Gaussian profile (sigma at least
	// rim_softness_px) instead of a hard-edged band, so the line never shows pixel steps even
	// where the art is scaled up (R3 glow, Stalker: "jagged").
	float half_rim = rim_px * 0.5;
	float sigma = max(half_rim, rim_softness_px);
	float rim_x = (p_d + half_rim) / sigma;
	float rim = exp(-0.5 * rim_x * rim_x);
	// Halo: outside, easing out over glow_px, faded in across the outline (no hard step at 0).
	float out_d = max(-p_d, 0.0);
	float halo = pow(1.0 - clamp(out_d / glow_px, 0.0, 1.0), 2.0) * (1.0 - smoothstep(-1.0, 1.0, p_d));
	// Warm wash: inside, ramping in over a few pixels so it never reads as a flat fill.
	float wash = smoothstep(0.0, 6.0, p_d) * wash_strength;
	// Spotlight around the cursor (or the object's centre under keyboard focus).
	float r = distance(p_src, p_cursor) * px_per_src;
	float spot = pow(1.0 - clamp(r / max(p_falloff, 1.0), 0.0, 1.0), 1.2);
	// On the object (or flaring): the same light all round, no lean toward the cursor.
	spot = mix(spot, 1.0, max(p_flare, p_even));
	// The pulse: one swell and fall of the whole light over the beat.
	float beat = p_pulse > 0.0 ? sin(3.14159265 * clamp(p_pulse, 0.0, 1.0)) : 0.0;
	float boost = 1.0 + max(p_flare * 0.35, beat) * flare_boost;
	float full = (rim * rim_strength + halo * glow_strength + wash) * spot * boost;
	// ...and a ring of light running outward from the outline, fading as it goes.
	if (p_pulse > 0.0) {
		float ring_at = clamp(p_pulse, 0.0, 1.0) * pulse_ring_px;
		float ring = 1.0 - smoothstep(0.0, pulse_ring_width_px, abs(out_d - ring_at));
		full += (p_d < 0.0 ? ring : 0.0) * pulse_ring_strength * (1.0 - clamp(p_pulse, 0.0, 1.0));
	}
	return reduced ? rim * reduced_rim_strength * (1.0 + p_flare * reduced_flare_boost) : full;
}

void fragment() {
	vec2 src = UV * source_size;
	float a = 0.0;
	float b = 0.0;
	if (amount_a > 0.001) {
		a = slot(decode(sdf_a, UV) * px_per_src, src, cursor_a, falloff_a, flare_a, even_a, pulse_a) * amount_a;
	}
	if (amount_b > 0.001) {
		b = slot(decode(sdf_b, UV) * px_per_src, src, cursor_b, falloff_b, flare_b, even_b, pulse_b) * amount_b;
	}
	// Soft limit instead of a hard clamp: light passes unchanged up to a knee (60% of the limit,
	// so the faint proximity glow keeps its strength), then rolls off smoothly towards
	// soft_limit rather than flattening into a plateau with a visible edge.
	float knee = soft_limit * 0.6;
	float sum = max(a + b, 0.0);
	float light = sum <= knee ? sum : knee + (soft_limit - knee) * (1.0 - exp(-(sum - knee) / (soft_limit - knee)));
	COLOR = vec4(glow_colour.rgb * light, 1.0);
}
