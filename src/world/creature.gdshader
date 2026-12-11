shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// A painted creature: a card that turns about the vertical to face the camera, cut at half alpha so it sorts against
// the props by depth. On a player's creature, the part its mask marks is repainted in the player's colour at the
// painting's own brightness, so the shading stays. Like the painted cards, the sun only tints it; the painted light (painted_light.gdshaderinc)
// lights it.

#include "res://src/world/look/painted_light.gdshaderinc"

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
// Multiplies the painting's colours.
uniform vec3 tint : source_color = vec3(1.0);
// Whether it is a player's creature rather than a critter.
uniform bool is_players = false;
// 1 where the creature is painted in its own colour, which takes the player's colour.
uniform sampler2D mask : hint_default_black, filter_linear_mipmap_anisotropic;
// The player's colour. Godot hands it over in linear, and the recolour below converts it once more, as the
// prototype did. That darkens and saturates it: P1's bellows are crimson rather than brick red. This is on purpose,
// don't fix it: benjamin chose these richer colours over the literal COLORS values (2026-12-02).
uniform vec3 player : source_color = vec3(1.0);
// The masked part's mean sRGB brightness (assets/painted/band.json).
uniform float ref_luma = 0.5;
// Mirrors the view, for the camera's other side.
uniform bool flip = false;

void vertex() {
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 back = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(back * length(MODEL_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 uv = flip ? vec2(1.0 - UV.x, UV.y) : UV;
	vec4 c = texture(tex, uv);
	float m = texture(mask, uv).r;
	vec3 srgb = pow(c.rgb, vec3(1.0 / 2.2));
	float k = dot(srgb, vec3(0.3, 0.59, 0.11)) / ref_luma;
	vec3 albedo = mix(c.rgb, pow(clamp(player * k, 0.0, 1.0), vec3(2.2)), m);
	albedo *= tint;
	vec3 lit = painted_light_unmisted(albedo, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, 1.0 - UV.y);
	// At dusk the band stays the brightest thing outside a pool, so players and their colours stay easy to find.
	ALBEDO = is_players ? mix(lit, max(lit, albedo * DUSK_CREATURE_FLOOR), painted_dusk) : lit;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 hue = LIGHT_COLOR / max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 1e-4));
		DIFFUSE_LIGHT += hue;
	}
}
