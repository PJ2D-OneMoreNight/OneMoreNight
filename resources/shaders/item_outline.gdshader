shader_type canvas_item;

uniform vec2 rect_size = vec2(64.0, 64.0);   // size of the node in pixels
uniform float cell_size = 32.0;              // size of each grid cell in pixels
uniform float line_width = 1.0;              // line thickness in pixels
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.5);
uniform vec4 fill_color : source_color = vec4(0.0, 0.0, 0.0, 0.0);

void fragment() {
	vec2 pixel = UV * rect_size;
	vec2 cell_pos = mod(pixel, cell_size);

	bool on_line = cell_pos.x < line_width
		|| cell_pos.y < line_width
		|| pixel.x > rect_size.x - line_width   // closes the right edge
		|| pixel.y > rect_size.y - line_width;  // closes the bottom edge

	COLOR = on_line ? line_color : fill_color;
}