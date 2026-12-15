shader_type canvas_item;
// Fog of war drawn over the world (below feature overlays). One texel per tracked cell:
//   R: 0 = unseen (opaque), ~0.5 = remembered (screen turned monochrome), 1 = visible (untouched)
//   G: 1 on visible cells (mask of the wide soft edge for sight, sampled bilinear)
//   B: 1 on explored cells (mask of the wide soft edge for memory, sampled bilinear)
// Soft, never square (Stalker, 2026-12-15), but no bleed: the narrow edge is exactly 0 inside any
// hidden cell, so nothing in a concealed tile ever shows. See fog_renderer.gd; its soft_sample()
// mirrors this shader for tests, keep the two in step.

const int MAX_LIGHTS = 64;

uniform sampler2D state_tex : filter_nearest;
uniform sampler2D mask_tex : filter_linear;   // the same texture, sampled smoothly
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 grid_origin;       // world position (px) of grid texel (0, 0)
uniform vec2 grid_size;         // texels
uniform float tile_size = 32.0;
uniform float remembered_brightness = 0.6;
uniform float remembered_lift = 0.08;   // added after greying so dark floors stay readable
uniform vec4 remembered_tint : source_color = vec4(1.0);
uniform vec4 unseen_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform bool debug_view = false; // F3: reveal everything, tint by state
// The world's CanvasModulate (cave ambient) also multiplies this layer; remembered greys are
// divided by it so memory reads as bright as it did before the ambient was dimmed.
uniform vec3 ambient = vec3(1.0);
// Narrow edge against every hidden cell (tiles), and the offset of the wide edge's blur taps.
uniform float edge_tiles = 0.3;
uniform float blur_tiles = 0.35;
// Sight needs light: only what the lights reach shows (each light: xy world px, z = distance it
// is fully seen, w = distance it is gone). `eye` is Rascal (own cell always seen), same layout.
uniform bool light_limits_sight = false;
uniform int light_count = 0;
uniform vec4 lights[MAX_LIGHTS];
uniform vec4 eye = vec4(0.0);

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float state_at(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x >= int(grid_size.x) || c.y >= int(grid_size.y)) {
		return 0.0;
	}
	return texelFetch(state_tex, c, 0).r;
}

void fragment() {
	vec2 g = (world_pos - grid_origin) / tile_size;
	ivec2 c = ivec2(floor(g));
	float s = state_at(c);
	if (debug_view) {
		if (s > 0.75) {
			COLOR = vec4(0.2, 1.0, 0.3, 0.18);
		} else if (s > 0.25) {
			COLOR = vec4(0.2, 0.4, 1.0, 0.3);
		} else {
			COLOR = vec4(1.0, 0.1, 0.1, 0.35);
		}
	} else {
		// Narrow edge: distance (tiles) to the nearest hidden / never-seen cell round this one.
		float dv = 2.0;
		float de = 2.0;
		for (int dy = -1; dy <= 1; dy++) {
			for (int dx = -1; dx <= 1; dx++) {
				ivec2 n = c + ivec2(dx, dy);
				float sn = state_at(n);
				vec2 lo = vec2(n);
				vec2 q = max(max(lo - g, g - lo - 1.0), vec2(0.0));
				float d = length(q);
				if (sn < 0.75) dv = min(dv, d);
				if (sn < 0.25) de = min(de, d);
			}
		}
		float h_vis = smoothstep(0.0, edge_tiles, dv);
		float h_exp = smoothstep(0.0, edge_tiles, de);
		// Wide edge: the open-floor masks, bilinear and blurred over four taps.
		vec2 b = vec2(0.0);
		b += texture(mask_tex, (g + vec2(-blur_tiles, -blur_tiles)) / grid_size).gb;
		b += texture(mask_tex, (g + vec2(blur_tiles, -blur_tiles)) / grid_size).gb;
		b += texture(mask_tex, (g + vec2(-blur_tiles, blur_tiles)) / grid_size).gb;
		b += texture(mask_tex, (g + vec2(blur_tiles, blur_tiles)) / grid_size).gb;
		b *= 0.25;
		float vis_amt = h_vis * smoothstep(0.5, 1.0, b.x);
		float exp_amt = h_exp * smoothstep(0.5, 1.0, b.y);
		float lit = 1.0;
		if (light_limits_sight) {
			float dark = 1.0;
			for (int i = 0; i < MAX_LIGHTS; i++) {
				if (i >= light_count) break;
				vec4 l = lights[i];
				dark *= smoothstep(l.z, l.w, distance(world_pos, l.xy));
			}
			lit = 1.0 - dark;
		}
		float seen = vis_amt * lit;
		if (eye.w > 0.0) {
			seen = max(seen, (1.0 - smoothstep(eye.z, eye.w, distance(world_pos, eye.xy))) * h_vis);
		}
		float fog = 1.0 - seen;
		if (fog < 0.004) {
			discard;
		}
		// What shows where the world does not: memory grey on cells out of sight, darkness (the
		// unseen colour) where a seen cell lies beyond the lights' reach.
		float mem = exp_amt * (1.0 - vis_amt);
		vec3 col = unseen_color.rgb;
		float alpha = unseen_color.a;
		if (mem > 0.0) {
			vec3 sc = texture(screen_tex, SCREEN_UV).rgb;
			float lum = dot(sc, vec3(0.299, 0.587, 0.114));
			vec3 grey = (vec3(lum) * remembered_brightness + remembered_lift) * remembered_tint.rgb;
			grey = min(grey / max(ambient, vec3(0.05)), vec3(1.0));
			col = mix(col, grey, mem);
			alpha = mix(alpha, 1.0, mem);
		}
		COLOR = vec4(col, alpha * fog);
	}
}
