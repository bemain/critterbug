shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// The kit's rocks and cliffs painted with two painted textures: stone on the sides, moss on the tops, projected from
// the world axes (triplanar), so any kit rock takes them without UVs. The sun tints them and shapes them softly; like
// the painted ground, they are lit by the painted light (painted_light.gdshaderinc).

#include "res://src/world/look/painted_light.gdshaderinc"

uniform sampler2D side : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D top : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 2.5;
uniform vec3 tint : source_color = vec3(0.92, 0.95, 0.95);
// How much of a rock's upward faces is moss: 1 for boulders and cliffs, 0 for stones underfoot.
uniform float moss_amount = 1.0;
// How much a flat stone's outer edge darkens and gathers moss, so it reads as a stone bedded in the ground: 1 for
// stones underfoot, 0 for boulders and cliffs.
uniform float rim = 0.0;
// How dark the faces turned away from the sun get.
uniform float turned_away = 0.7;

// The kit's path stones' half size across (x, z), in their own space.
const vec2 STONE_HALF_SIZE = vec2(0.56, 0.7);

varying vec3 wp;
varying vec3 wn;
varying vec2 lp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lp = VERTEX.xz / STONE_HALF_SIZE;
}

float pr_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float pr_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(pr_hash(i), pr_hash(i + vec2(1, 0)), u.x), mix(pr_hash(i + vec2(0, 1)), pr_hash(i + vec2(1, 1)), u.x), u.y);
}

vec3 triplanar(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

void fragment() {
	vec3 p = wp / tile;
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 stone = triplanar(side, p, w);
	vec3 moss = texture(top, wp.xz / tile).rgb;
	// Patches on the upward faces, not a whole sheet, so the moss never ends in a face's hard straight edges.
	float patches = smoothstep(0.3, 0.6, pr_noise(wp.xz * 1.3 + wp.y * 0.7));
	float m = patches * smoothstep(0.45, 0.7, wn.y + (pr_noise(wp.xz * 2.0 + wp.y) - 0.5) * 0.5) * moss_amount;
	float edge = smoothstep(0.5, 0.95, length(lp) + (pr_noise(wp.xz * 4.0) - 0.5) * 0.25) * rim;
	m = max(m, edge * smoothstep(0.25, 0.55, pr_noise(wp.xz * 3.0 + wp.y * 2.0)));
	vec3 albedo = mix(stone, moss, m) * tint * (1.0 - 0.55 * edge);
	ALBEDO = painted_light(albedo, wp, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 hue = LIGHT_COLOR / max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 1e-4));
		float facing = mix(turned_away, 1.0, clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0));
		DIFFUSE_LIGHT += hue * facing;
	}
}
