shader_type canvas_item;

// Draws a square outline inside every tile of a TileMapLayer.
// The position inside each tile is derived from the tile's own atlas
// coordinates, so it does not depend on the tile's position on the map.
// Assign as the layer's material and set tile_size to your TileSet tile size.

uniform float tile_size = 16.0;       // tile size in atlas pixels
uniform float atlas_margin = 0.0;     // TileSet atlas "Margins" (assumes same x and y)
uniform float atlas_separation = 0.0; // TileSet atlas "Separation" (assumes same x and y)
uniform float inset = 1.0;            // gap between the tile edge and the square, in atlas pixels
uniform float line_width = 1.0;       // outline thickness, in atlas pixels
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.8);
uniform vec4 fill_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform bool show_tile_art = true;    // false: draw only the squares

void fragment() {
	vec4 base = show_tile_art ? COLOR * texture(TEXTURE, UV) : vec4(0.0);

	// Atlas pixel coordinate of this fragment, folded into 0..tile_size within its tile.
	vec2 atlas_px = UV / TEXTURE_PIXEL_SIZE - vec2(atlas_margin);
	vec2 local = mod(atlas_px, vec2(tile_size + atlas_separation));

	// Distance from the square's outer edge, measured inward from the inset.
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
		result = mix(result, fill_color, fill_color.a);
	}
	if (on_line) {
		result = mix(result, line_color, line_color.a);
		result.a = max(result.a, line_color.a);
	}
	COLOR = result;
}