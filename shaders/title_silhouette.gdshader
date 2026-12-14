shader_type canvas_item;

void fragment() {
	// Preserve linework as variations in the opacity of white ink.
	float light = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(1.0), COLOR.a * (0.025 + 0.22 * smoothstep(0.1, 0.95, light)));
}
