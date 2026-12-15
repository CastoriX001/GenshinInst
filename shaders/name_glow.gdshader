shader_type canvas_item;
uniform vec4 accent : source_color;
uniform float clock = 0.0;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

float rising_light(vec2 pos) {
	// Stagger the lights and vary their horizontal position on each ascent.
	float lane = floor(pos.x / 13.0);
	float seed = fract(lane * 0.618034);
	float cycle = clock * mix(0.32, 0.49, seed) + fract(seed * 7.3);
	float age = fract(cycle);
	float jitter = fract(seed * 13.7 + floor(cycle) * 0.4142);
	float x = mod(pos.x, 13.0) - mix(3.0, 10.0, jitter);
	float y = pos.y - mix(52.0, 8.0, age);
	float head = 1.0 - smoothstep(0.4, 1.9, length(vec2(x, y * 0.84)));
	float tail = clamp(y / mix(7.0, 14.0, seed), 0.0, 1.0);
	float width = mix(1.45, 0.3, tail);
	float trail = (1.0 - smoothstep(0.0, width, abs(x))) * (1.0 - tail);
	trail *= smoothstep(-1.0, 0.0, y);
	float fade = smoothstep(0.0, 0.14, age) * (1.0 - smoothstep(0.55, 1.0, age));
	return max(head, trail * 0.83) * fade;
}

void fragment() {
	vec3 ivory = vec3(1.0, 0.99, 0.95);
	vec3 ink = mix(ivory, accent.rgb, 0.62 * smoothstep(23.0, 48.0, point.y));
	COLOR.rgb *= mix(ink, vec3(1.0), rising_light(point));
}
