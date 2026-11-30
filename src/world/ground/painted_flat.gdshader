shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled, depth_draw_never;
// A painted piece lying flat on the ground (moss patch, path-edge strip, leaf, twig): blended, not cut, so its outline
// fades softly and raggedly into the ground instead of ending in a hard line. It writes no depth, so pieces lying on
// each other can't z-fight; painted_ground.gd sets render_priority so moss lies under strips, and leaves on top.
// Like the ground, it keeps its painted colour and only darkens in shadow.

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
// How far in from the card's border its outline fades, as a share of its half-size.
uniform float feather = 0.25;
// Moss patches: a round, lumpy outline in place of the card's square one.
uniform bool round_shape = false;
// Edge strips: the share of the image's lower part (its moss side, away from the path) that fades into the ground.
uniform float fade_low = 0.0;
uniform float shadow_floor = 0.55;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float fl_hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float fl_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(fl_hash(i), fl_hash(i + vec2(1, 0)), u.x), mix(fl_hash(i + vec2(0, 1)), fl_hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec4 c = texture(tex, UV);
	// The painted outline, softened by reading its alpha from a blurrier mip, and pulled in a little so the cut-out's
	// grey fringe stays hidden.
	float a = smoothstep(0.3, 0.9, texture(tex, UV, 2.0).a);
	// Broad lobes, then smaller ragged detail, so no stretch of the outline runs straight.
	float n = fl_noise(wp.xz * 2.5) * 0.5 + fl_noise(wp.xz * 7.0) * 0.3 + fl_noise(wp.xz * 19.0) * 0.2 - 0.5;
	vec2 e = min(UV, 1.0 - UV) * 2.0;
	float inside = round_shape ? 1.0 - length(UV - 0.5) * 2.0 : min(e.x, e.y);
	a *= smoothstep(0.0, feather, inside + n * feather * 1.6);
	if (fade_low > 0.0) {
		a *= 1.0 - smoothstep(1.0 - fade_low, 1.0, UV.y + n * 0.5);
	}
	ALBEDO = c.rgb;
	ALPHA = a;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// The sun's hue, not its strength, so the painting keeps its brightness and only warms.
		vec3 hue = LIGHT_COLOR / max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 1e-4));
		DIFFUSE_LIGHT += hue * mix(shadow_floor, 1.0, ATTENUATION);
	}
}
