shader_type canvas_item;
// Draws horizontal section lines for a bottom-to-top progress bar.
// Meant to be the material of the TextureProgressBar itself: the lines are blended over
// every texture the bar draws (progress and over), restricted to the mask's shape.
// Use an opaque line_color (alpha 1): the lines get painted once per drawn texture,
// so a translucent color would stack up and look darker than set.

/** Texture whose alpha says where lines may be drawn (e.g. the bar's empty texture). */
uniform sampler2D mask : source_color, filter_nearest;
/** Alpha above which a mask pixel counts as part of the bar. */
uniform float mask_alpha_threshold : hint_range(0.0, 1.0) = 0.5;

/** Where each line is, as a ratio of the fill: 0.0 = start of fill (bottom), 1.0 = end (top). */
uniform float sections[16];
/** How many entries of `sections` are used. */
uniform int section_count : hint_range(0, 16) = 0;

/** Mask pixels at the bottom/top of the texture that are border, not fill. */
uniform float fill_bottom_px = 0.0;
uniform float fill_top_px = 0.0;

uniform vec4 line_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
/** Line thickness in mask pixels. */
uniform float line_width = 3.0;

void fragment() {
	vec2 mask_size = vec2(textureSize(mask, 0));

	// Position of this fragment in mask pixels, y measured from the bottom.
	float y_from_bottom = (1.0 - UV.y) * mask_size.y;
	float fill_height = mask_size.y - fill_bottom_px - fill_top_px;

	float line = 0.0;
	for (int i = 0; i < section_count; i++) {
		float line_y = fill_bottom_px + clamp(sections[i], 0.0, 1.0) * fill_height;
		float dist = abs(y_from_bottom - line_y);
		// 1 px soft edge to avoid aliasing
		line = max(line, 1.0 - smoothstep(line_width * 0.5 - 0.5, line_width * 0.5 + 0.5, dist));
	}

	float inside = step(mask_alpha_threshold, texture(mask, UV).a);
	float line_alpha = line_color.a * line * inside;
	// COLOR already holds the sampled texture; blend the line over it
	COLOR = vec4(mix(COLOR.rgb, line_color.rgb, line_alpha), max(COLOR.a, line_alpha));
}
