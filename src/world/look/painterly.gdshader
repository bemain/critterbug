shader_type canvas_item;
// The painterly filter over the 3D frame, aimed at the oil look of the W1-W3 references: a generalized Kuwahara filter
// (Kyprianidis et al., polynomial sector weights). Each pixel takes the mean colour of whichever of eight surrounding
// sectors varies least, which flattens texture detail into paint dabs while keeping the edges between them; a faint
// stroke grain runs along the edges, as brushwork.

uniform sampler2D screen: hint_screen_texture, filter_linear;
// Radius in pixels at 1080 lines; scaled with the screen height.
uniform float radius = 5.0;
// How strongly the calmest sector wins over the rest.
uniform float hardness = 8.0;
uniform float sharpness = 8.0;
// How much the stroke grain lightens and darkens, 0 for none.
uniform float brush = 0.07;
// Read every stride-th pixel: the same dab size for 1/stride^2 of the reads.
uniform int stride = 1;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float luma(vec3 c) {
	return dot(c, vec3(0.3, 0.59, 0.11));
}

// Streaks about 14 px long and 3 px wide, running across the local brightness gradient (along edges).
float strokes(vec2 uv, vec2 px, float scale) {
	float dx = luma(textureLod(screen, uv + vec2(px.x, 0), 0.0).rgb) - luma(textureLod(screen, uv - vec2(px.x, 0), 0.0).rgb);
	float dy = luma(textureLod(screen, uv + vec2(0, px.y), 0.0).rgb) - luma(textureLod(screen, uv - vec2(0, px.y), 0.0).rgb);
	vec2 g = vec2(dx, dy);
	vec2 along = length(g) > 0.01 ? normalize(vec2(-g.y, g.x)) : normalize(vec2(1.0, 0.35));
	vec2 p = uv / px / scale;
	vec2 q = vec2(dot(p, along) / 14.0, dot(p, vec2(-along.y, along.x)) / 3.0);
	return noise(q) * 0.65 + noise(q * 2.3 + 7.0) * 0.35 - 0.5;
}

void fragment() {
	vec2 size = vec2(textureSize(screen, 0));
	int r = max(1, int(round(radius * size.y / 1080.0 / float(stride))));
	vec2 px = SCREEN_PIXEL_SIZE;
	{
		float zeta = 2.0 / float(r);
		float zero_cross = 0.58;
		float s0 = sin(zero_cross);
		float eta = (zeta + cos(zero_cross)) / (s0 * s0);
		vec4 m[8];
		vec3 s[8];
		for (int k = 0; k < 8; k++) {
			m[k] = vec4(0.0);
			s[k] = vec3(0.0);
		}
		for (int y = -r; y <= r; y++) {
			for (int x = -r; x <= r; x++) {
				vec2 v = vec2(float(x), float(y)) / float(r);
				if (dot(v, v) > 1.0) {
					continue;
				}
				vec3 c = clamp(textureLod(screen, SCREEN_UV + vec2(float(x), float(y)) * px * float(stride), 0.0).rgb, 0.0, 1.0);
				float w[8];
				float sum = 0.0;
				float vxx = zeta - eta * v.x * v.x;
				float vyy = zeta - eta * v.y * v.y;
				float z = max(0.0, v.y + vxx); w[0] = z * z;
				z = max(0.0, -v.x + vyy); w[2] = z * z;
				z = max(0.0, -v.y + vxx); w[4] = z * z;
				z = max(0.0, v.x + vyy); w[6] = z * z;
				vec2 d = 0.70710678 * vec2(v.x - v.y, v.x + v.y);
				vxx = zeta - eta * d.x * d.x;
				vyy = zeta - eta * d.y * d.y;
				z = max(0.0, d.y + vxx); w[1] = z * z;
				z = max(0.0, -d.x + vyy); w[3] = z * z;
				z = max(0.0, -d.y + vxx); w[5] = z * z;
				z = max(0.0, d.x + vyy); w[7] = z * z;
				for (int k = 0; k < 8; k++) {
					sum += w[k];
				}
				float g = exp(-3.125 * dot(v, v)) / max(sum, 1e-5);
				for (int k = 0; k < 8; k++) {
					float wk = w[k] * g;
					m[k] += vec4(c * wk, wk);
					s[k] += c * c * wk;
				}
			}
		}
		vec4 result = vec4(0.0);
		vec3 calmest = vec3(0.0);
		float least = 1e9;
		for (int k = 0; k < 8; k++) {
			if (m[k].w <= 0.0) {
				continue;
			}
			vec3 mean = m[k].rgb / m[k].w;
			vec3 var = abs(s[k] / m[k].w - mean * mean);
			float sigma2 = var.r + var.g + var.b;
			if (sigma2 < least) {
				least = sigma2;
				calmest = mean;
			}
			float w = 1.0 / (1.0 + pow(hardness * 1000.0 * sigma2, 0.5 * sharpness));
			result += vec4(mean * w, w);
		}
		// Where every sector is busy the weights underflow; the calmest sector alone is then the answer.
		vec3 c = result.w > 1e-20 ? result.rgb / result.w : calmest;
		c *= 1.0 + brush * 2.0 * strokes(SCREEN_UV, px, size.y / 1080.0);
		COLOR = vec4(c, 1.0);
	}
}
