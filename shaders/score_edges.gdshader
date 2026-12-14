shader_type canvas_item;

// TextEdit draws whole glyphs as wrapped lines enter its visible range.
// Soften only the text at the clip edges, keeping the dark field intact.
uniform float height;
varying float local_y;
varying float is_text;

void vertex() {
	local_y = VERTEX.y;
	is_text = step(0.65, COLOR.r);
}

void fragment() {
	float edge = min(local_y, height - local_y);
	COLOR.a *= mix(1.0, smoothstep(0.0, 12.0, edge), is_text);
}
