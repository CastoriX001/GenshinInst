shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	vec3 background = textureLod(screen, SCREEN_UV, 3.3).rgb;
	COLOR = vec4(mix(background, vec3(0.03, 0.14, 0.22), 0.25), COLOR.a);
}
