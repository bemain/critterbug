shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// The glowing back layer. back_layer.gd keeps it ahead of the camera, but it's drawn at the far plane, like a sky, so
// it shows only where the world has nothing (past the ground's edge) and never hides what stands in front of it. Its
// foot fades into the mist colour the painted ground fades to at its edge, so the world's end meets it without a
// line.

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.9, 0.95, 0.95);
uniform vec3 mist : source_color = vec3(0.58, 0.69, 0.67);
// The share of the card's height below the ground, and how far above that it takes to fade in.
// 1 at dusk: the back layer darkens and its foot takes the dusk mist (painted_light.gdshaderinc).
global uniform float painted_dusk;

uniform float foot = 0.15;
uniform float fade = 0.14;

void vertex() {
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// Reversed depth: 0 is the far plane.
	POSITION.z = POSITION.w * 0.000001;
}

void fragment() {
	vec3 m = mix(mist, vec3(0.24, 0.31, 0.36), painted_dusk);
	vec3 t = mix(tint, vec3(0.3, 0.36, 0.42), painted_dusk);
	ALBEDO = mix(m, texture(tex, UV).rgb * t, smoothstep(foot, foot + fade, 1.0 - UV.y));
	// Drawn with the transparent pieces, after the sky, so the sky doesn't cover it.
	ALPHA = 1.0;
}
