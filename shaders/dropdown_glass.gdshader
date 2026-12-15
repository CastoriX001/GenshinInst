shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 extent;

void fragment() {
	vec2 p = abs((UV - 0.5) * extent) - extent * 0.5 + 13.0;
	float d = length(max(p, vec2(0.0))) + min(max(p.x, p.y), 0.0) - 13.0;
	vec3 scene = textureLod(screen, SCREEN_UV, 3.15).rgb;
	vec3 tint = mix(vec3(0.16, 0.38, 0.44), vec3(0.24, 0.5, 0.51), 1.0 - UV.y);
	vec3 glass = mix(scene, tint, mix(0.58, 0.48, UV.x));
	glass = mix(glass, vec3(1.0, 0.98, 0.88), smoothstep(-2.0, -0.9, d) * 0.82);
	COLOR = vec4(glass, (1.0 - smoothstep(-0.8, 0.0, d)) * COLOR.a);
}
