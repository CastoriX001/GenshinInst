shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 viewport;
uniform float dim = 1.0;
uniform vec4 copy_area;
uniform vec4 focus_a;
uniform vec4 focus_b;

float distance_to_slot(vec2 p, vec4 box) {
	if (box.z < 1.0) { return 10000.0; }
	vec2 half_size = box.zw * 0.5;
	float r = min(18.0, min(half_size.x, half_size.y));
	vec2 d = abs(p - box.xy - half_size) - half_size + r;
	return length(max(d,vec2(0.0))) + min(max(d.x,d.y),0.0) - r;
}

void fragment() {
	vec2 point = UV * viewport;
	float edge = min(distance_to_slot(point,focus_a), distance_to_slot(point,focus_b));
	float mask = smoothstep(0.0, 5.0, edge);
	// A feathered wash keeps the text legible over light pads and custom photos.
	vec2 relative = (point - copy_area.xy) / max(copy_area.zw, vec2(1.0));
	float wash = 1.0 - smoothstep(0.55, 1.85, length(relative));
	float strength = mask * mix(0.54 * dim, 0.49 + 0.32 * dim, wash);
	vec3 scene = textureLod(screen, SCREEN_UV, 5.4 * strength).rgb;
	vec3 shade = mix(scene, vec3(0.025,0.095,0.16), strength);
	float glow = (1.0 - smoothstep(0.6, 2.2, abs(edge))) * 0.8
		+ (1.0 - smoothstep(0.0, 12.0, abs(edge))) * (0.13 + 0.07 * sin(TIME*3.0));
	COLOR = vec4(mix(shade,vec3(1.0,0.87,0.58),glow),COLOR.a);
}
