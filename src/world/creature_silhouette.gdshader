shader_type spatial;
render_mode unshaded, depth_test_inverted, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// A creature's next pass: where grass or a rock is in front of it, its shape shows through, soft and in its player's
// colour, so every player can find themselves. Turns to the camera like creature.gdshader.

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform bool flip = false;
uniform vec4 colour : source_color = vec4(1.0, 1.0, 1.0, 0.5);

void vertex() {
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz));
	vec3 back = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(right * length(MODEL_MATRIX[0].xyz), 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(back * length(MODEL_MATRIX[2].xyz), 0.0),
		MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = flip ? vec2(1.0 - UV.x, UV.y) : UV;
	float a = smoothstep(0.3, 0.7, texture(tex, uv).a);
	// A paler middle and a stronger rim read as a soft outline rather than a flat sticker.
	float rim = 1.0 - smoothstep(0.7, 1.0, textureLod(tex, uv, 3.0).a);
	ALBEDO = colour.rgb;
	ALPHA = a * colour.a * mix(0.55, 1.0, rim);
}
