shader_type canvas_item;
// Darkens the screen except for the highlighted areas, which get a pulsing outline.

const int MAX_HOLES = 8; // Must match MAX_HIGHLIGHTS in tutorial_coach.gd

uniform vec2 screen_size = vec2(1280.0, 720.0);
uniform vec4 holes[MAX_HOLES]; // x, y, width, height in pixels of the canvas
uniform int hole_count = 0;
uniform int outlined_count = 0; // the holes after these ones get no outline
uniform vec4 dim_color : source_color = vec4(0.03, 0.0, 0.0, 1.0);
uniform vec4 line_color : source_color = vec4(0.86, 0.82, 0.76, 1.0);
uniform float corner_radius = 3.0;
uniform float line_width = 2.5;
instance uniform float dim_alpha = 0.0;

float rounded_box(vec2 point, vec4 rect) {
	vec2 half_size = rect.zw * 0.5;
	float radius = min(corner_radius, min(half_size.x, half_size.y));
	vec2 q = abs(point - rect.xy - half_size) - half_size + radius;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

void fragment() {
	vec2 point = UV * screen_size;
	float dist = 100000.0;
	float outlined_dist = 100000.0;
	for (int i = 0; i < hole_count; i++) {
		float hole_dist = rounded_box(point, holes[i]);
		dist = min(dist, hole_dist);
		if (i < outlined_count) {
			outlined_dist = min(outlined_dist, hole_dist);
		}
	}
	float outside = smoothstep(-0.75, 0.75, dist);
	float line = 1.0 - smoothstep(line_width * 0.5 - 0.75, line_width * 0.5 + 0.75, abs(outlined_dist));
	line *= 0.8 + 0.2 * sin(TIME * 4.0);
	float dim = outside * dim_alpha;
	COLOR = vec4(mix(dim_color.rgb, line_color.rgb, line), max(dim, line * line_color.a));
}
