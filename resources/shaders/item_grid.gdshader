shader_type canvas_item;

uniform sampler2D grid_data : filter_nearest, repeat_disable; // 1 pixel per cell (R channel: 0 or 1)
uniform ivec2 grid_size = ivec2(2, 2);                        // columns, rows
uniform float cell_size = 32.0;                               // size of each cell in pixels
uniform float line_width = 1.0;
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.5);
uniform vec4 fill_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);

bool is_on(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x >= grid_size.x || c.y >= grid_size.y) {
		return false;
	}
	return texelFetch(grid_data, c, 0).r > 0.5;
}

void fragment() {
	vec2 pixel = UV * vec2(grid_size) * cell_size;
	ivec2 cell = clamp(ivec2(floor(pixel / cell_size)), ivec2(0), grid_size - 1);

	if (!is_on(cell)) {
		COLOR = vec4(0.0);
	} else {
		vec2 local = pixel - vec2(cell) * cell_size;

		// Left/top edges always drawn; right/bottom only if the neighbor is off,
		// so shared edges between two active cells aren't double-thick.
		bool on_line = local.x < line_width
			|| local.y < line_width
			|| (local.x > cell_size - line_width && !is_on(cell + ivec2(1, 0)))
			|| (local.y > cell_size - line_width && !is_on(cell + ivec2(0, 1)));

		COLOR = on_line ? line_color : fill_color;
	}
}