shader_type canvas_item;

// TextEdit draws whole glyphs as wrapped lines enter its visible range.
// Fade the font atlas only, keeping the field and its focus ring intact.
uniform float height;
varying float local_y;

void vertex() {
	local_y = VERTEX.y;
}

void fragment() {
	float edge = min(local_y, height - local_y);
	if (TEXTURE_PIXEL_SIZE.x < 1.0) {
		COLOR.a *= smoothstep(0.0, 12.0, edge);
	}
}
