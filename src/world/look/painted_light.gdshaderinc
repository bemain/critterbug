// The painted light: the paintings darken towards deep teal outside a few warm pools of dappled light, as in the
// approved prototype. The sun casts no shadows; it only tints. An area's PaintedLight sets these globals.

global uniform float painted_light_on;
// Multiplies colour outside the light: the dark teal shade.
global uniform vec3 painted_shade;
// Multiplies colour inside the light.
global uniform vec3 painted_warm;
// How much moving leaf shadows break up the light, 0 for none.
global uniform float painted_dapple;
// Pools strewn over the whole area: one per grid cell of this size, in a share of the cells (0 for none). Each has a
// radius and strength between the hand-placed pools' small and strong ones.
global uniform float painted_scatter;
global uniform float painted_scatter_cell;
// Up to sixteen pools: x, z, radius, strength. Radius 0 is no pool.
global uniform vec4 painted_pool_0;
global uniform vec4 painted_pool_1;
global uniform vec4 painted_pool_2;
global uniform vec4 painted_pool_3;
global uniform vec4 painted_pool_4;
global uniform vec4 painted_pool_5;
global uniform vec4 painted_pool_6;
global uniform vec4 painted_pool_7;
global uniform vec4 painted_pool_8;
global uniform vec4 painted_pool_9;
global uniform vec4 painted_pool_10;
global uniform vec4 painted_pool_11;
global uniform vec4 painted_pool_12;
global uniform vec4 painted_pool_13;
global uniform vec4 painted_pool_14;
global uniform vec4 painted_pool_15;
// 1 at dusk, 0 by day: the mist at the world's edge turns from pale teal to dusk blue.
global uniform float painted_dusk;
// How much the glowing mushrooms glow of themselves, on top of the light (0 by day).
global uniform float painted_glow;

// Dusk blue, sRGB 0.24/0.31/0.36 as the prototype gives it, in linear.
const vec3 DUSK_MIST = vec3(0.043, 0.076, 0.106);
const vec3 GLOW_COLOUR = vec3(1.0, 0.78, 0.45);
// The least light a creature gets at dusk: about half its day brightness on screen.
const float DUSK_CREATURE_FLOOR = 0.3;

// World size of the leaf-shadow dapple.
const float DAPPLE_SIZE = 1.4;

float pl_hash(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float pl_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(pl_hash(i), pl_hash(i + vec2(1, 0)), u.x), mix(pl_hash(i + vec2(0, 1)), pl_hash(i + vec2(1, 1)), u.x), u.y);
}

float pl_pool(vec4 p, vec2 at) {
	return p.z <= 0.0 ? 0.0 : p.w * (1.0 - smoothstep(p.z * 0.3, p.z, distance(at, p.xy)));
}

float pl_scattered(vec2 at) {
	if (painted_scatter <= 0.0) {
		return 0.0;
	}
	vec2 cell = floor(at / painted_scatter_cell);
	float sum = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			if (pl_hash(c + 0.31) >= painted_scatter) {
				continue;
			}
			vec2 centre = (c + 0.15 + 0.7 * vec2(pl_hash(c + 1.7), pl_hash(c + 4.3))) * painted_scatter_cell;
			sum += pl_pool(vec4(centre, mix(1.2, 2.6, pl_hash(c + 7.9)), mix(0.6, 1.0, pl_hash(c + 9.1))), at);
		}
	}
	return sum;
}

// How lit a point is: 0 in shade, about 1 in the middle of a pool, broken up by moving leaf shadows.
float pool_light(vec3 wp) {
	float sum = pl_pool(painted_pool_0, wp.xz) + pl_pool(painted_pool_1, wp.xz) + pl_pool(painted_pool_2, wp.xz)
			+ pl_pool(painted_pool_3, wp.xz) + pl_pool(painted_pool_4, wp.xz) + pl_pool(painted_pool_5, wp.xz)
			+ pl_pool(painted_pool_6, wp.xz) + pl_pool(painted_pool_7, wp.xz) + pl_pool(painted_pool_8, wp.xz)
			+ pl_pool(painted_pool_9, wp.xz) + pl_pool(painted_pool_10, wp.xz) + pl_pool(painted_pool_11, wp.xz)
			+ pl_pool(painted_pool_12, wp.xz) + pl_pool(painted_pool_13, wp.xz) + pl_pool(painted_pool_14, wp.xz)
			+ pl_pool(painted_pool_15, wp.xz) + pl_scattered(wp.xz);
	vec2 q = wp.xz / DAPPLE_SIZE + vec2(TIME * 0.03, TIME * 0.02);
	float n = pl_noise(q) * 0.65 + pl_noise(q * 2.7 + 5.0) * 0.35;
	return min(sum, 1.4) * mix(1.0, smoothstep(0.38, 0.62, n), painted_dapple);
}

// albedo in the painted light at world point wp. up: how much the surface faces the sky, 0 to 1 (the tops of cards
// and rocks catch more of the light).
vec3 painted_light(vec3 albedo, vec3 wp, float up) {
	if (painted_light_on <= 0.0) {
		return albedo;
	}
	float l = pool_light(wp) * mix(0.45, 1.0, up);
	vec3 lit = albedo * mix(painted_shade, painted_warm, min(l, 1.0)) + albedo * painted_warm * max(l - 1.0, 0.0) * 0.6;
	return mix(albedo, lit, painted_light_on);
}
