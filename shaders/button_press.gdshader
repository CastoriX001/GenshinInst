shader_type canvas_item;
uniform float pressed_mix = 0.0;
void fragment() {
	vec3 paper = vec3(0.28, 0.62, 0.59);
	float light = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	vec3 ink = mix(vec3(1.0, 0.99, 0.95), paper, smoothstep(0.71, 0.9, light));
	COLOR.rgb = mix(COLOR.rgb, ink, pressed_mix);
}
