shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// An area's painted floor: moss and cobble tiles in world space, a cobbled path along the area's GroundPath, and a
// fade into mist past the walkable edge, where it ends and meets the area's back layer (BackLayer) without a line.
// painted_ground.gd sets the path and the edge. The painting keeps its brightness: the sun only tints it and darkens
// it where something casts a shadow.

uniform sampler2D moss : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cobbles : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 moss_size = vec2(4.5, 4.5);
uniform vec2 cobble_size = vec2(5.0, 2.73);
uniform float path_width = 0.75;
uniform vec3 edge_dark = vec3(0.55, 0.62, 0.62);
uniform float patch_low = 0.8;
uniform vec3 mist : source_color = vec3(0.58, 0.69, 0.67);
// The walkable rectangle (min x, min z, max x, max z); the mist starts a little inside it and is solid fade_out
// units beyond it.
uniform vec4 walkable = vec4(-12.0, -12.0, 12.0, 12.0);
uniform float fade_out = 5.0;
// How dark a shadow makes the painting.
uniform float shadow_floor = 0.55;

// Each point's distance from the path's middle line, over the rectangle path_map_rect (x, z, width, depth).
uniform sampler2D path_map : filter_linear, repeat_disable;
uniform vec4 path_map_rect = vec4(-14.0, -14.0, 28.0, 28.0);
uniform bool has_path = false;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), u.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), u.x), u.y);
}

// The tile repeated as given, with a second copy shifted half a tile laid over its seams. The switch between the
// two follows a noisy line close to each seam, so neither copy's seam shows and no area is mirrored.
vec3 tiled(sampler2D t, vec2 p, vec2 size) {
	vec2 u = p / size;
	vec3 a = texture(t, u).rgb;
	vec3 b = texture(t, u + 0.5).rgb;
	vec2 e = min(fract(u), 1.0 - fract(u));
	float edge = min(e.x * size.x, e.y * size.y);
	float w = smoothstep(0.0, 0.12, edge - 0.25 + (vnoise(p * 3.0) - 0.5) * 0.3);
	return mix(b, a, w);
}

// Past the map's edge the sampler clamps, so a path that leaves the map carries straight on into the mist.
float path_distance(vec2 p) {
	return texture(path_map, (p - path_map_rect.xy) / path_map_rect.zw).r;
}

void fragment() {
	vec2 p = wp.xz;
	vec3 m = tiled(moss, p, moss_size);
	// Broad light and dark patches, so the repeat of the moss clumps reads less as a carpet.
	m *= mix(patch_low, 1.12, smoothstep(0.25, 0.75, vnoise(p * 0.28) * 0.7 + vnoise(p * 0.9) * 0.3));
	vec3 col = m;
	if (has_path) {
		vec3 c = tiled(cobbles, p, cobble_size);
		// Broad wander, then ragged detail, then a fine break-up, so the edge never runs straight; the blend is wide
		// enough to read as a soft painted edge without the prototype's painterly filter.
		float d = path_distance(p) + (vnoise(p * 2.5) - 0.5) * 0.35 + (vnoise(p * 0.7) - 0.5) * 0.3
				+ (vnoise(p * 7.0) - 0.5) * 0.22;
		float path = 1.0 - smoothstep(path_width - 0.35, path_width + 0.2, d);
		col = mix(m, c, path);
		// A darker rim where the moss meets the path, as in a painted edge.
		float rim = smoothstep(0.25, 0.0, abs(d - path_width - 0.06));
		col *= mix(vec3(1.0), edge_dark, rim * 0.4);
	}
	vec2 outside = max(walkable.xy - p, p - walkable.zw);
	float out_by = max(outside.x, outside.y) + (vnoise(p * 0.8) - 0.5) * 1.2;
	// Where the mist is solid the ground ends, and the area's back layer, drawn at the far plane, shows beyond.
	if (out_by > fade_out + 0.6) {
		discard;
	}
	ALBEDO = mix(col, mist, smoothstep(-1.0, fade_out, out_by));
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		// The sun's hue, not its strength, so the painting keeps its brightness and only warms.
		vec3 hue = LIGHT_COLOR / max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), max(LIGHT_COLOR.b, 1e-4));
		DIFFUSE_LIGHT += hue * mix(shadow_floor, 1.0, ATTENUATION);
	}
}
