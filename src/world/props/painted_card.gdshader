shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// A painted card standing upright (grass, tufts, mushrooms, boulders, small stones): it turns about the vertical to
// face the camera and is cut at half alpha, so it sorts against the band by depth. Where the painting runs off the
// card's side, the cut wanders instead of running straight down. It fades out with a dither right in front of the
// camera. Like the painted ground, the sun only tints it; the painted light (painted_light.gdshaderinc) lights it.

#include "res://src/world/look/painted_light.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.88, 0.94, 0.94);
// The share of the width in which the side cut turns ragged.
uniform float side_rag = 0.14;
// Distance from the camera over which a card fades in.
uniform float fade_min = 3.5;
uniform float fade_max = 4.0;
// The share of the card's height, from its bottom, over which it dithers away, so a painted foot that ends in a broad
// edge melts into the ground instead of being cut along it. 0: no fade.
uniform float foot_fade = 0.0;
// 1 for the glowing mushrooms, which glow at dusk.
uniform float glows = 0.0;

void vertex() {
	// Face the camera about the vertical axis, keeping the instance's scale (a negative x scale mirrors the card).
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 back = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	float sx = length(MODEL_MATRIX[0].xyz) * sign(dot(MODEL_MATRIX[0].xyz, cross(MODEL_MATRIX[1].xyz, MODEL_MATRIX[2].xyz)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right * sx, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(back * length(MODEL_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

float pc_hash(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

// Smooth noise down the card, so the side cut wanders.
float pc_noise(float p) {
	float i = floor(p);
	float f = fract(p);
	return mix(pc_hash(i), pc_hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	const vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);
	float dither = fract(magic.z * fract(dot(FRAGCOORD.xy, magic.xy)));
	float fade = smoothstep(fade_min, fade_max, length(VERTEX));
	if (foot_fade > 0.0) {
		fade *= smoothstep(0.0, foot_fade, 1.0 - UV.y);
	}
	if (fade < 0.001 || fade < dither) {
		discard;
	}
	vec4 c = texture(tex, UV);
	ALBEDO = painted_light(c.rgb * tint, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, 1.0 - UV.y)
			+ c.rgb * tint * GLOW_COLOUR * painted_glow * glows;
	float edge = min(UV.x, 1.0 - UV.x) / max(side_rag, 1e-4);
	float wobble = pc_noise(UV.y * 11.0 + step(0.5, UV.x) * 31.0) * 0.7 + pc_noise(UV.y * 37.0) * 0.3;
	ALPHA = c.a * step(wobble, edge);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// The sun's hue, not its strength, so the painting keeps its brightness and only warms.
		vec3 hue = LIGHT_COLOR / max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 1e-4));
		DIFFUSE_LIGHT += hue;
	}
}
