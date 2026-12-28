shader_type canvas_item;
// Draws only a blinking outline around the opaque part of the texture, not the texture itself.

const int DIRECTIONS = 16;

uniform vec4 line_color : source_color = vec4(0.85, 0.8, 0.09, 1.0);
uniform float line_width = 6.0; // in pixels of the texture
uniform float blink_speed = 4.0;

void fragment() {
	float reach = 0.0;
	for (int i = 0; i < DIRECTIONS; i++) {
		float angle = TAU * float(i) / float(DIRECTIONS);
		vec2 offset = vec2(cos(angle), sin(angle)) * line_width * TEXTURE_PIXEL_SIZE;
		reach = max(reach, texture(TEXTURE, UV + offset).a);
	}
	float outline = reach * (1.0 - texture(TEXTURE, UV).a);
	float blink = 0.5 + 0.5 * sin(TIME * blink_speed);
	COLOR = vec4(line_color.rgb, outline * line_color.a * blink);
}
