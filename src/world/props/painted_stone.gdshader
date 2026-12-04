shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_disabled;
// The kit's path stones painted with stone tops seen from above: worn middles, mossy edges. Each stone takes one of
// the three tops in the atlas (painted_props.gd picks which), laid over it in its own space, so the painted edge
// follows the stone's edge however the stone is turned. Lit like the painted rocks.

#include "res://src/world/look/painted_light.gdshaderinc"

uniform sampler2D tops : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The rock texture the painted rocks use: it breaks up each painted top, in that stone's own space so the pattern
// doesn't run on across its neighbours, and it paints the stone's sides, as on the boulders.
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 2.5;
// How much of the stone's own width one tile of the rock's grain spans.
uniform float grain_tile = 0.6;
uniform vec3 side_tint : source_color = vec3(1.0, 1.0, 1.0);
// Where the painted moss rim ends, out from the middle (the painted outline is at 1): past it, the stone is its rock
// side, because the cut-out's edge is spread colour, not painting.
uniform float rim_end = 0.93;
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
varying flat vec2 grain_offset;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lp = VERTEX.xz / STONE_HALF_SIZE;
	grain_offset = fract(MODEL_MATRIX[3].xz * vec2(0.173, 0.291));
}

vec3 triplanar(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy).rgb * w.x + texture(t, p.xz).rgb * w.y + texture(t, p.xy).rgb * w.z;
}

void fragment() {
	vec2 uv = clamp(lp * fit * 0.5 + 0.5, 0.004, 0.996);
	vec3 top = texture(tops, vec2((uv.x + top_index) / TOPS, uv.y)).rgb;
	float grain = dot(texture(rock, lp * grain_tile + grain_offset).rgb, vec3(1.0 / 3.0)) / rock_mean;
	top *= mix(1.0, grain, breakup) * tint;
	vec3 w = pow(abs(wn), vec3(4.0));
	vec3 side = triplanar(rock, wp / tile, w / (w.x + w.y + w.z)) * side_tint;
	// Past the painted outline, and on faces turned away from up, the stone is its bare rock side.
	float on_side = max(1.0 - smoothstep(0.55, 0.8, wn.y), smoothstep(rim_end, rim_end + 0.06, length(lp * fit)));
	top = mix(top, side, on_side);
	ALBEDO = painted_light(top, wp, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 hue = LIGHT_COLOR / max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 1e-4));
		float facing = mix(turned_away, 1.0, clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0));
		DIFFUSE_LIGHT += hue * facing;
	}
}
