shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// A painted card standing upright (grass, tufts, mushrooms, boulders, small stones): it turns about the vertical to
// face the camera and is cut at half alpha, so it sorts against the band by depth. Where the painting runs off the
// card's side, the cut wanders instead of running straight down. Where it stands between the camera and a band
// member it dissolves with a dither, so it never hides the band; elsewhere it stays whole, however near the camera. Like the painted ground, the sun only tints it; the painted light (painted_light.gdshaderinc) lights it.

#include "res://src/world/look/painted_light.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.88, 0.94, 0.94);
// The share of the width in which the side cut turns ragged.
uniform float side_rag = 0.14;
// The band members (band.gd): xyz the feet, w the height, 0 for an empty slot.
global uniform vec4 band_member_0;
global uniform vec4 band_member_1;
global uniform vec4 band_member_2;
global uniform vec4 band_member_3;
// A card that stands nearer the camera than a member dissolves within clear_core of the line from the member's feet to
// its head, as the camera sees it, and stays whole past clear_edge, dithered between. What stands beside or behind a
// member stays.
uniform float clear_core = 0.55;
uniform float clear_edge = 0.9;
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

// How much of a card at world point p blocks the camera's view of member m: 1 inside the core, 0 clear of it. The
// camera's ray through p passes nearest the member's upright axis at some height; p blocks if it is nearer the camera
// than that point of the axis and the ray passes close to it.
float pc_blocks(vec3 p, vec3 cam, vec4 m) {
	if (m.w <= 0.0) {
		return 0.0;
	}
	float reach = length(p - cam);
	vec3 dir = (p - cam) / reach;
	vec3 w0 = cam - m.xyz;
	float d = dot(dir, w0);
	float height = clamp((w0.y - dir.y * d) / max(1.0 - dir.y * dir.y, 1e-4), 0.0, m.w);
	vec3 axis = m.xyz + vec3(0.0, height, 0.0);
	float along = dot(axis - cam, dir);
	if (reach >= along) {
		return 0.0;
	}
	return 1.0 - smoothstep(clear_core, clear_edge, length(cam + dir * along - axis));
}

void fragment() {
	const vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);
	float dither = fract(magic.z * fract(dot(FRAGCOORD.xy, magic.xy)));
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float fade = 1.0 - max(max(pc_blocks(world, cam, band_member_0), pc_blocks(world, cam, band_member_1)),
			max(pc_blocks(world, cam, band_member_2), pc_blocks(world, cam, band_member_3)));
	if (foot_fade > 0.0) {
		fade *= smoothstep(0.0, foot_fade, 1.0 - UV.y);
	}
	if (fade < 0.001 || fade < dither) {
		discard;
	}
	vec4 c = texture(tex, UV);
	ALBEDO = painted_light(c.rgb * tint, world, 1.0 - UV.y)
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
