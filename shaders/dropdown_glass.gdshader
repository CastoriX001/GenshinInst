shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 extent;
uniform float shade = 0.0;
uniform float radius = 13.0;
uniform bool stacked = false;
uniform bool card = false;
varying vec2 point;

void vertex() {
	// A PanelContainer draws a StyleBox, whose texture coordinates can differ
	// from a ColorRect. Use the same local frame for both.
	point = VERTEX;
}

void fragment() {
	vec2 uv = clamp(point / max(extent, vec2(1.0)), 0.0, 1.0);
	vec2 p = abs(point - extent * 0.5) - extent * 0.5 + radius;
	float d = length(max(p, vec2(0.0))) + min(max(p.x, p.y), 0.0) - radius;
	vec3 scene = textureLod(screen, SCREEN_UV, stacked ? 4.1 : 3.15).rgb;
	vec3 tint = mix(vec3(0.16, 0.38, 0.44), vec3(0.24, 0.5, 0.51), 1.0 - uv.y);
	if (card) {
		// Preserve the scenery while keeping a mint base against dark skies.
		float light = dot(scene, vec3(0.2126, 0.7152, 0.0722));
		scene = mix(scene, vec3(light), 0.35);
		scene = mix(vec3(0.57, 0.76, 0.70), vec3(0.98, 1.0, 0.94), scene);
		tint = mix(vec3(0.63, 0.84, 0.80), vec3(0.46, 0.71, 0.68), uv.y);
		float sheen = 1.0 - smoothstep(0.0, 0.85, uv.y + uv.x * 0.40);
		tint = mix(tint, vec3(0.98, 1.0, 0.90), sheen * 0.38);
	}
	vec3 glass = mix(scene, tint, mix(0.58, 0.48, uv.x));
	glass = mix(glass, vec3(0.04, 0.16, 0.22), shade);
	if (radius > 0.0) {
		glass = mix(glass, vec3(1.0, 0.98, 0.88), smoothstep(-2.0, -0.9, d) * 0.82);
	}
	// Keep the shadow emitted outside the card by its StyleBoxFlat.
	if (!card || d < 0.0) {
		COLOR = vec4(glass, COLOR.a * (1.0 - smoothstep(-0.8, 0.0, d)));
	}
}
