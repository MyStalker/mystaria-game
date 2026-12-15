shader_type canvas_item;
// Soft cast shadow of an actor: its own sprite silhouette, laid on the ground away from a light
// by ActorShadowLayer. The silhouette is blurred more, and fades more, the further it gets from
// the feet (a real penumbra widens with distance from the contact point). Never pure black: the
// colour is a deep violet and the alpha stays well under 1.

uniform vec4 shadow_tint : source_color = vec4(0.06, 0.04, 0.10, 1.0);
// Texture v of the feet (where the shadow is sharpest).
uniform float foot_v = 0.92;
// Blur radius in texels at the feet and at the head.
uniform float blur_near = 1.0;
uniform float blur_far = 5.0;
// Alpha kept at the head end, relative to the feet.
uniform float far_fade = 0.35;

varying vec4 modulate;

void vertex() {
	modulate = COLOR;
}

void fragment() {
	float away = clamp((foot_v - UV.y) / max(foot_v, 0.001), 0.0, 1.0);
	vec2 px = TEXTURE_PIXEL_SIZE * mix(blur_near, blur_far, away);
	float a = 0.0;
	float w = 0.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			float k = 1.0 / (1.0 + float(x * x + y * y));
			a += texture(TEXTURE, UV + vec2(float(x), float(y)) * px).a * k;
			w += k;
		}
	}
	a /= w;
	COLOR = vec4(shadow_tint.rgb, a * modulate.a * mix(1.0, far_fade, away));
}
