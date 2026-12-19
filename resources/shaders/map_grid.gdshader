shader_type canvas_item;

// Draws a grid over every tile of a TileMapLayer.
// The atlas texture is split into thirds by width:
//   first third  -> "good" tiles (line_color / fill_color)
//   second third -> "bad" tiles  (bad_line_color / bad_fill_color)
//   final third  -> no grid drawn (tile art only)
//
// Every grid line is line_width wide, and every edge shared by two gridded
// tiles is drawn by only one of them, so lines never double up. Edges facing a
// cell without a grid are always drawn, so tiles on the border get all 4 sides.
//
// To know its neighbours the shader reads cell_mask: one pixel per cell of the
// layer's used rect (0 = no grid, 0.5 = good, 1 = bad), starting at cell
// mask_origin. map.gd builds it and also passes the global -> layer-local
// transform (map_inv_*). Without a mask every tile draws
// all 4 edges. Where good and bad tiles meet, the good tile draws the edge.

uniform float tile_size = 32.0;
uniform float line_width = 1.0;
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.8);
uniform vec4 fill_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 bad_line_color : source_color = vec4(1.0, 0.0, 0.0, 0.6);
uniform vec4 bad_fill_color : source_color = vec4(1.0, 0.0, 0.0, 0.6);
uniform bool show_tile_art = true;

uniform sampler2D cell_mask : filter_nearest, repeat_disable;
uniform ivec2 mask_origin = ivec2(0);
uniform bool has_mask = false;

// Global (canvas) -> layer-local transform, set by map.gd.
uniform vec2 map_inv_x = vec2(1.0, 0.0);
uniform vec2 map_inv_y = vec2(0.0, 1.0);
uniform vec2 map_inv_origin = vec2(0.0);

// Fractions of the atlas width where each region starts.
const float bad_start = 1.0 / 3.0;      // second third: bad tiles
const float no_grid_start = 2.0 / 3.0;  // final third: no grid

const int CELL_NONE = 0;
const int CELL_GOOD = 1;
const int CELL_BAD = 2;

varying vec2 map_pos;

void vertex() {
	vec2 world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	map_pos = map_inv_x * world.x + map_inv_y * world.y + map_inv_origin;
}

int cell_type(ivec2 cell) {
	if (!has_mask) {
		return CELL_NONE;
	}
	ivec2 p = cell - mask_origin;
	ivec2 size = textureSize(cell_mask, 0);
	if (p.x < 0 || p.y < 0 || p.x >= size.x || p.y >= size.y) {
		return CELL_NONE;
	}
	return int(round(texelFetch(cell_mask, p, 0).r * 2.0));
}

// Left/top edge: drawn by this tile unless this is bad and the neighbour is
// good (the good tile draws it, so good squares keep a full outline even next
// to red bad tiles, where a red line would vanish into the red fill).
bool owns_start_edge(int self_type, int neighbour) {
	return !(self_type == CELL_BAD && neighbour == CELL_GOOD);
}

// Right/bottom edge: drawn only when nobody else will draw it.
bool owns_end_edge(int self_type, int neighbour) {
	return neighbour == CELL_NONE || (self_type == CELL_GOOD && neighbour == CELL_BAD);
}

void fragment() {
	vec4 base = show_tile_art ? COLOR * texture(TEXTURE, UV) : vec4(0.0);

	// Final third of the atlas: no grid, just the tile art.
	if (UV.x >= no_grid_start) {
		COLOR = base;
	} else {
		bool bad = UV.x >= bad_start;
		int self_type = bad ? CELL_BAD : CELL_GOOD;
		vec4 l_color = bad ? bad_line_color : line_color;
		vec4 f_color = bad ? bad_fill_color : fill_color;

		// Cell and pixel position inside it, from the layer-local position.
		vec2 cell_f = floor(map_pos / tile_size);
		ivec2 cell = ivec2(cell_f);
		vec2 local = map_pos - cell_f * tile_size;

		bool on_line =
			(local.x < line_width && owns_start_edge(self_type, cell_type(cell + ivec2(-1, 0))))
			|| (local.y < line_width && owns_start_edge(self_type, cell_type(cell + ivec2(0, -1))))
			|| (local.x >= tile_size - line_width && owns_end_edge(self_type, cell_type(cell + ivec2(1, 0))))
			|| (local.y >= tile_size - line_width && owns_end_edge(self_type, cell_type(cell + ivec2(0, 1))));

		vec4 result = base;
		if (on_line) {
			result = mix(result, l_color, l_color.a);
			result.a = max(result.a, l_color.a);
		} else {
			result = mix(result, f_color, f_color.a);
		}
		COLOR = result;
	}
}
