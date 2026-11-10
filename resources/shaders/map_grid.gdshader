shader_type canvas_item;

// Draws a square outline inside every tile of a TileMapLayer.
// Tiles in the right half of the atlas texture are "bad" and use different colors.

uniform float tile_size = 16.0;
uniform float atlas_margin = 0.0;
uniform float atlas_separation = 0.0;
uniform float inset = 1.0;
uniform float line_width = 1.0;
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.8);
uniform vec4 fill_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 bad_line_color : source_color = vec4(1.0, 0.0, 0.0, 0.6);
uniform vec4 bad_fill_color : source_color = vec4(1.0, 0.0, 0.0, 0.6);
uniform bool show_tile_art = true;

// Tiles at or beyond this fraction of the atlas width are bad (0.5 = right half).
const float bad_split = 0.5;

void fragment() {
	vec4 base = show_tile_art ? COLOR * texture(TEXTURE, UV) : vec4(0.0);

	vec2 atlas_px = UV / TEXTURE_PIXEL_SIZE - vec2(atlas_margin);
	vec2 local = mod(atlas_px, vec2(tile_size + atlas_separation));

	bool bad = UV.x >= bad_split;
	vec4 l_color = bad ? bad_line_color : line_color;
	vec4 f_color = bad ? bad_fill_color : fill_color;

	vec2 from_start = local - vec2(inset);
	vec2 from_end = vec2(tile_size - inset) - local;

	bool inside_outer = from_start.x >= 0.0 && from_start.y >= 0.0
		&& from_end.x >= 0.0 && from_end.y >= 0.0;
	bool on_line = inside_outer && (
		from_start.x < line_width || from_start.y < line_width
		|| from_end.x < line_width || from_end.y < line_width);
	bool in_fill = inside_outer && !on_line;

	vec4 result = base;
	if (in_fill) {
		result = mix(result, f_color, f_color.a);
	}
	if (on_line) {
		result = mix(result, l_color, l_color.a);
		result.a = max(result.a, l_color.a);
	}
	COLOR = result;
}