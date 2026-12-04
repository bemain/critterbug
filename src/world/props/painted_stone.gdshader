shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// The kit's path stones painted with stone tops seen from above: worn middles, mossy edges. Each stone takes one of
// the three tops in the atlas (painted_props.gd picks which), laid over it in its own space, so the painted edge
// follows the stone's edge however the stone is turned. Lit like the painted rocks.

#include "res://src/world/look/painted_light.gdshaderinc"

uniform sampler2D tops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The rock and moss textures the painted rocks use: the rock breaks up the tops' smooth middles, the moss lines
// every rim evenly.
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 2.5;
// How strongly the rock's light and dark break up the tops, and the rock's mean brightness that leaves them as is.
uniform float breakup = 0.8;
uniform float rock_mean = 0.27;
// How much of the painted orange lichen turns to moss: 1 leaves only moss.
uniform float lichen_to_moss = 0.85;
// Where the moss rim starts, as a share of the way out from the middle, and how much it darkens the edge.
uniform float rim_start = 0.78;
uniform float edge_dark = 0.5;
// Multiplies the painted stone, not its moss, so the stone sits at the painted ground's value.
uniform vec3 tint : source_color = vec3(0.9, 0.95, 0.93);
// How dark the faces turned away from the sun get.
uniform float turned_away = 0.7;

// The kit's path stones' half size across (x, z), in their own space.
const vec2 STONE_HALF_SIZE = vec2(0.56, 0.7);
const float TOPS = 3.0;
instance uniform float top_index = 0.0;

varying vec3 wp;
varying vec3 wn;
varying vec2 lp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lp = VERTEX.xz / STONE_HALF_SIZE;
}

float ps_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float ps_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(ps_hash(i), ps_hash(i + vec2(1, 0)), u.x), mix(ps_hash(i + vec2(0, 1)), ps_hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec2 uv = clamp(lp * 0.5 + 0.5, 0.004, 0.996);
	vec3 top = texture(tops, vec2((uv.x + top_index) / TOPS, uv.y)).rgb;
	vec3 moss_colour = texture(moss, wp.xz / tile).rgb;
	float lichen = smoothstep(0.1, 0.3, top.r - top.g);
	top = mix(top, moss_colour, lichen * lichen_to_moss);
	float grain = dot(texture(rock, wp.xz / tile).rgb, vec3(1.0 / 3.0)) / rock_mean;
	top *= mix(1.0, grain, breakup) * tint;
	float out_from_middle = length(lp) + (ps_noise(wp.xz * 3.0) - 0.5) * 0.3;
	float rim = smoothstep(rim_start, 1.0, out_from_middle);
	top = mix(top, moss_colour, smoothstep(0.15, 0.5, rim + (ps_noise(wp.xz * 6.0) - 0.5) * 0.3));
	top *= 1.0 - edge_dark * rim;
	ALBEDO = painted_light(top, wp, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 hue = LIGHT_COLOR / max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 1e-4));
		float facing = mix(turned_away, 1.0, clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0));
		DIFFUSE_LIGHT += hue * facing;
	}
}
