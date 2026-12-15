shader_type canvas_item;
// Painted cave ground and rock tops for one map. One quad over the whole map; the per-cell
// state lives in a small texture (see cave_ground_view.gd):
//   R = cell class (0 open floor, 1 earth rock, 2 stone, 3 hard rock, 4 bedrock, 5 ore in stone,
//       6 tile art kept: rubble, roots), G = how earthy the floor is (0 slate .. 1 compacted earth),
//   B = 255 on open cells (smoothed: contact shade at wall feet and rims on rock tops).

uniform sampler2D cell_tex : filter_nearest;
uniform vec2 grid_origin;
uniform vec2 grid_size;
uniform float tile_size = 32.0;
uniform sampler2D earth_tex : filter_linear, repeat_enable;
uniform sampler2D stone_tex : filter_linear, repeat_enable;
uniform float tex_span = 256.0;
uniform float wall_foot_shade = 0.24;
uniform vec3 earth_cap_tint = vec3(0.55, 0.47, 0.42);
uniform vec3 stone_cap_tint = vec3(0.50, 0.47, 0.52);

varying vec2 world_pos;

void vertex() {
	world_pos = VERTEX;
}

vec2 mirrored(vec2 t) {
	vec2 m = mod(t, 2.0);
	return 1.0 - abs(m - 1.0);
}

vec4 cell_at(ivec2 c) {
	return texelFetch(cell_tex, clamp(c, ivec2(0), ivec2(grid_size) - 1), 0);
}

// Bilinear blend of G (earth) and B (open) between cell centres.
vec2 smooth_gb(vec2 g) {
	vec2 gc = g - 0.5;
	ivec2 c0 = ivec2(floor(gc));
	vec2 f = fract(gc);
	vec2 a = cell_at(c0).gb;
	vec2 b = cell_at(c0 + ivec2(1, 0)).gb;
	vec2 c = cell_at(c0 + ivec2(0, 1)).gb;
	vec2 d = cell_at(c0 + ivec2(1, 1)).gb;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 g = (world_pos - grid_origin) / tile_size;
	vec4 here = cell_at(ivec2(floor(g)));
	int cls = int(here.r * 255.0 + 0.5);
	vec2 gb = smooth_gb(g);
	vec2 uv = mirrored(world_pos / tex_span);
	vec2 uv2 = mirrored(world_pos / (tex_span * 1.37) + vec2(0.31, 0.17));
	vec3 earth = texture(earth_tex, uv).rgb;
	vec3 stone = texture(stone_tex, uv2).rgb;
	vec3 col;
	if (cls == 0) {
		float e = smoothstep(0.25, 0.75, gb.x);
		col = mix(stone, earth, e);
		// Soft contact shade where the floor meets rock; stronger at the foot of a far wall.
		float open_amt = smoothstep(0.45, 1.0, gb.y);
		col *= 1.0 - wall_foot_shade * (1.0 - open_amt);
	} else {
		vec3 cap = cls == 1 ? earth * earth_cap_tint * 1.35 : stone * stone_cap_tint * 1.4;
		if (cls == 3) cap *= 0.78;
		if (cls == 4) cap *= 0.55;
		// Rock tops lighten towards an open edge (a crest) and darken into the mass.
		float edge = smoothstep(0.0, 0.5, gb.y);
		cap *= mix(0.72, 1.12, edge);
		col = cap;
	}
	COLOR = vec4(col, 1.0);
}
