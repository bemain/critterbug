shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// The kit's path stones painted with stone tops seen from above: worn middles, mossy edges. Each kit mesh holds
// several stones; painted_props.gd gives every vertex its stone's middle and half size (CUSTOM0) and which of the
// atlas's three tops it takes (UV2.x), so each stone gets its own top, fitted to its own outline. Lit like the
// painted rocks.

#include "res://src/world/look/painted_light.gdshaderinc"

uniform sampler2D tops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The rock texture the painted rocks use: it breaks up each painted top, in that stone's own space so the pattern
// doesn't run on across its neighbours, and it paints the stone's sides, as on the boulders.
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 2.5;
// How much of the stone's own width one tile of the rock's grain spans.
uniform float grain_tile = 0.6;
uniform vec3 side_tint : source_color = vec3(1.0, 1.0, 1.0);
// How strongly the rock's light and dark break up the tops, and the rock's mean brightness that leaves them as is.
uniform float breakup = 0.3;
uniform float rock_mean = 0.27;
// The tops keep their painted light and dark but take this hue, the ground's teal-grey, by this much.
uniform vec3 stone_hue : source_color = vec3(0.86, 1.0, 0.94);
uniform float recolour = 1.0;
// Multiplies the painted tops, so they sit at the painted ground's value.
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
// How much of the painted top the stone shows, out from its middle: below 1 keeps the painted moss ring past the
// stone's edge, so only the worn middle shows.
uniform float fit = 1.0;
// Dark moss creeping in from the stone's edge, ragged by the rock's grain, so the edge sinks into the ground instead
// of ending in a ring; past the flat top it covers the bevels. How far in it reaches (share of the flat top's half
// width), how ragged, and how thick at the edge.
uniform vec3 moss_color : source_color = vec3(0.13, 0.19, 0.13);
uniform float moss_width = 0.45;
uniform float moss_rough = 0.25;
uniform float moss_amount = 0.85;
// How dark the faces turned away from the sun get.
uniform float turned_away = 0.7;

// The atlas's tops; STONE_TOPS in painted_props.gd must match.
const float TOPS = 3.0;

varying vec3 wp;
varying vec3 wn;
varying vec2 lp;
varying flat vec2 grain_offset;
varying flat float top_index;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lp = (VERTEX.xz - CUSTOM0.xy) / CUSTOM0.zw;
	grain_offset = fract((MODEL_MATRIX[3].xz + CUSTOM0.xy * 7.0) * vec2(0.173, 0.291));
	top_index = UV2.x;
}

vec3 triplanar(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

void fragment() {
	vec2 uv = clamp(lp * fit * 0.5 + 0.5, 0.004, 0.996);
	vec3 top = texture(tops, vec2((uv.x + top_index) / TOPS, uv.y)).rgb;
	float grain = dot(texture(rock, lp * grain_tile + grain_offset).rgb, vec3(1.0 / 3.0)) / rock_mean;
	top *= mix(1.0, grain, breakup);
	const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
	top = mix(top, dot(top, LUMA) * stone_hue / dot(stone_hue, LUMA), recolour) * tint;
	vec3 w = pow(abs(wn), vec3(4.0));
	vec3 side = triplanar(rock, wp / tile, w / (w.x + w.y + w.z)) * side_tint;
	// Faces turned away from up are the stone's bare rock side.
	top = mix(top, side, 1.0 - smoothstep(0.55, 0.8, wn.y));
	float ragged = dot(texture(rock, lp * 1.7 + grain_offset.yx).rgb, vec3(1.0 / 3.0)) / rock_mean - 1.0;
	top = mix(top, moss_color, smoothstep(1.0 - moss_width, 1.0, length(lp) + ragged * moss_rough) * moss_amount);
	ALBEDO = painted_light(top, wp, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 hue = LIGHT_COLOR / max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 1e-4));
		float facing = mix(turned_away, 1.0, clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0));
		DIFFUSE_LIGHT += hue * facing;
	}
}
