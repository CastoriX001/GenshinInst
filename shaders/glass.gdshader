shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	float x = UV.x;
	float edge = 1.0 - smoothstep(0.87, 1.0, x);
	vec3 scene = textureLod(screen, SCREEN_UV, 3.6).rgb;
	vec3 tint = mix(vec3(0.13, 0.34, 0.40), vec3(0.19, 0.45, 0.48), 1.0 - UV.y);
	float density = mix(0.57, 0.39, x);
	COLOR = vec4(mix(scene, tint, density), edge * COLOR.a);
}
