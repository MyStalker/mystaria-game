shader_type canvas_item;
// Coal veins on exposed wall faces (CaveOreFaceView). One quad per coal face cell; every pixel
// works out where the row's seeded vein runs at its world x, so neighbouring cells share one
// path and nothing repeats on a stamp grid. The painted coal itself comes from Morrie's T06 band
// (ore_face_coal.png), laid along that path. The vein is kept inside the painted wall face
// (the host strip's own alpha, eroded upwards, so the uneven top edge and the cap stay clear),
// and it tapers to a point where the coal ends: against a plain wall face, or short of an
// exposed wall end (outer corner) so it never runs into the end piece.
// Constants come from cave_ore_face_view.gd, which computes the same path for tests.

uniform sampler2D cell_tex : filter_nearest;   // r: coal face, g: earth host, b: open floor
uniform vec2 grid_origin;                       // world px of texel (0, 0)
uniform vec2 grid_size;                         // texels
uniform float tile = 32.0;

uniform sampler2D seam_tex : filter_linear_mipmap, repeat_disable;
uniform vec2 seam_a = vec2(80.0, 126.0);        // band centre line in seam_tex pixels
uniform vec2 seam_b = vec2(305.0, 73.0);
uniform vec2 seam_px = vec2(384.0, 192.0);
uniform float seam_half_px = 13.0;              // source half thickness that maps to half_w

uniform sampler2D stone_strip : filter_linear, repeat_enable;
uniform sampler2D earth_strip : filter_linear, repeat_enable;
uniform vec2 strip_world = vec2(43.0, 32.33);

uniform vec3 stone_tint = vec3(1.0);
uniform vec3 earth_tint = vec3(1.0);

uniform float row_seed = 0.0;
uniform float band_y = 15.0;
uniform float wave_a = 3.0;
uniform float wave_b = 1.6;
uniform float wave_c = 0.7;
uniform float half_w = 5.0;
uniform float along_px = 3.25;                  // source px per world px along the vein
uniform float taper_len = 13.0;
uniform float wall_margin = 1.0;
uniform float end_margin = 8.0;
uniform float erode = 3.0;
uniform float blend_len = 8.0;
uniform float overlay_strength = 1.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec4 cell_at(vec2 c) {
	vec2 t = c - grid_origin / tile;
	if (t.x < 0.0 || t.y < 0.0 || t.x >= grid_size.x || t.y >= grid_size.y) {
		return vec4(0.0);
	}
	return texture(cell_tex, (t + 0.5) / grid_size);
}

float hash1(float n) {
	return fract(sin(n * 12.9898 + row_seed * 78.233) * 43758.5453);
}

// Keep in step with CaveOreFaceView.vein_centre() / vein_half_width().
float vein_offset(float row, float x) {
	float p1 = hash1(row * 3.1 + 1.0) * 6.2832;
	float p2 = hash1(row * 5.7 + 2.0) * 6.2832;
	float p3 = hash1(row * 7.3 + 3.0) * 6.2832;
	return wave_a * sin(x * 0.045 + p1) + wave_b * sin(x * 0.13 + p2) + wave_c * sin(x * 0.31 + p3);
}

float vein_width(float row, float x) {
	float p4 = hash1(row * 9.1 + 4.0) * 6.2832;
	float p5 = hash1(row * 11.3 + 5.0) * 6.2832;
	return half_w * (0.8 + 0.28 * sin(x * 0.07 + p4) + 0.12 * sin(x * 0.23 + p5));
}

// End taper for one side: 1 inside the run, falling to 0 at the vein's end.
float side_taper(vec4 nb, float dist) {
	if (nb.r > 0.5) {
		return 1.0;
	}
	float m = nb.b > 0.5 ? end_margin : wall_margin;
	return smoothstep(m, m + taper_len, dist);
}

float host_alpha(vec2 p, float bottom, float earth) {
	float u = p.x / strip_world.x;
	float v = (p.y - (bottom - strip_world.y)) / strip_world.y;
	if (v < 0.0 || v > 1.0) {
		return 0.0;
	}
	float s = texture(stone_strip, vec2(u, v)).a;
	float e = texture(earth_strip, vec2(u, v)).a;
	return mix(s, e, earth);
}

void fragment() {
	vec2 c = floor(world / tile);
	vec4 here = cell_at(c);
	if (here.r < 0.5) {
		discard;
	}
	vec4 left = cell_at(c + vec2(-1.0, 0.0));
	vec4 right = cell_at(c + vec2(1.0, 0.0));
	float lx = world.x - c.x * tile;
	float bottom = (c.y + 1.0) * tile;
	float row = c.y;

	float taper = side_taper(left, lx) * side_taper(right, tile - lx);
	float yc = bottom - band_y + vein_offset(row, world.x);
	float hw = vein_width(row, world.x) * pow(taper, 0.6);
	float q = (world.y - yc) / max(hw, 0.001);
	if (abs(q) > 1.25 || taper <= 0.0) {
		discard;
	}

	// Host material: earth weight, blended across a stone/earth boundary inside one vein.
	float earth = here.g;
	if (left.r > 0.5) {
		earth = mix(mix(left.g, here.g, 0.5), earth, smoothstep(0.0, blend_len, lx));
	}
	if (right.r > 0.5) {
		earth = mix(mix(right.g, here.g, 0.5), earth, smoothstep(0.0, blend_len, tile - lx));
	}

	// Fit to the painted face: the strip's alpha here and a little above (feathered top edge),
	// and never on the floor line.
	float fit = smoothstep(0.35, 0.95, host_alpha(world, bottom, earth))
			* smoothstep(0.35, 0.95, host_alpha(world - vec2(0.0, erode), bottom, earth))
			* (1.0 - smoothstep(bottom - 3.0, bottom - 0.5, world.y));

	// Painted coal from the T06 band, laid along the path (mirrored so the band never ends).
	float len_px = length(seam_b - seam_a);
	vec2 dir = (seam_b - seam_a) / len_px;
	vec2 nrm = vec2(-dir.y, dir.x);
	float s = (world.x + hash1(row * 13.7 + 6.0) * 400.0) * along_px / len_px;
	float m = mod(s, 2.0);
	float sm = m < 1.0 ? m : 2.0 - m;
	vec2 px = seam_a + dir * (sm * len_px) + nrm * (q * seam_half_px);
	vec4 coal = texture(seam_tex, px / seam_px);

	// Only the coal itself: the band's soft outer fringe carries the old sprite's painted host
	// rock, so it is faded out instead of laid over the new host.
	float core = 1.0 - smoothstep(0.8, 1.2, abs(q));
	float a = coal.a * core * fit * smoothstep(0.0, 0.2, taper) * overlay_strength;
	// The band carries flecks of the old sprite's warm host rock: keep the coal, drop the flecks
	// (warm, lighter pixels fade out; what stays is neutral coal grey).
	float lum = dot(coal.rgb, vec3(0.299, 0.587, 0.114));
	float warm = smoothstep(0.03, 0.08, coal.r - coal.b);
	a *= 1.0 - 0.85 * max(warm, smoothstep(0.31, 0.42, lum));
	vec3 tint = mix(stone_tint, earth_tint, earth);
	COLOR = vec4(mix(coal.rgb, vec3(lum), 0.7) * tint, a);
}
