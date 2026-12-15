shader_type canvas_item;
// Fog of war drawn over the world (below feature overlays). One texel per tracked cell:
// 0 = unseen (opaque), ~0.5 = remembered (screen turned monochrome), 1 = visible (untouched).
// Hard cell edges on purpose: a soft edge would let concealed tiles bleed through.

uniform sampler2D state_tex : filter_nearest;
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

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 cell = floor((world_pos - grid_origin) / tile_size);
	float s = 0.0;
	if (cell.x >= 0.0 && cell.y >= 0.0 && cell.x < grid_size.x && cell.y < grid_size.y) {
		s = texelFetch(state_tex, ivec2(cell), 0).r;
	}
	if (debug_view) {
		if (s > 0.75) {
			COLOR = vec4(0.2, 1.0, 0.3, 0.18);
		} else if (s > 0.25) {
			COLOR = vec4(0.2, 0.4, 1.0, 0.3);
		} else {
			COLOR = vec4(1.0, 0.1, 0.1, 0.35);
		}
	} else if (s > 0.75) {
		discard;
	} else if (s > 0.25) {
		vec3 c = texture(screen_tex, SCREEN_UV).rgb;
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		vec3 grey = (vec3(l) * remembered_brightness + remembered_lift) * remembered_tint.rgb;
		COLOR = vec4(min(grey / max(ambient, vec3(0.05)), vec3(1.0)), 1.0);
	} else {
		COLOR = unseen_color;
	}
}
