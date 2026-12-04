shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// The kit's path stones painted with stone tops seen from above: worn middles, mossy edges. Each stone takes one of
// the three tops in the atlas (painted_props.gd picks which), laid over it in its own space, so the painted edge
// follows the stone's edge however the stone is turned. Lit like the painted rocks.

#include "res://src/world/look/painted_light.gdshaderinc"

uniform sampler2D tops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The rock texture the painted rocks use, breaking up the painted tops so the same top doesn't repeat stone to stone.
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 2.5;
// How strongly the rock's light and dark break up the tops, and the rock's mean brightness that leaves them as is.
uniform float breakup = 0.3;
uniform float rock_mean = 0.27;
// Multiplies the painted tops, so they sit at the painted ground's value.
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
// How far the painted top reaches past the stone's middle: above 1 pulls the painted rim in from the bevels onto
// the flat top.
uniform float fit = 1.0;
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

void fragment() {
	vec2 uv = clamp(lp * fit * 0.5 + 0.5, 0.004, 0.996);
	vec3 top = texture(tops, vec2((uv.x + top_index) / TOPS, uv.y)).rgb;
	float grain = dot(texture(rock, wp.xz / tile).rgb, vec3(1.0 / 3.0)) / rock_mean;
	top *= mix(1.0, grain, breakup) * tint;
	ALBEDO = painted_light(top, wp, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 hue = LIGHT_COLOR / max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 1e-4));
		float facing = mix(turned_away, 1.0, clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0));
		DIFFUSE_LIGHT += hue * facing;
	}
}
