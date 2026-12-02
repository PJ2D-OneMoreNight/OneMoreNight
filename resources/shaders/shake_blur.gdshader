shader_type canvas_item;

// Full-screen blur used while the camera shakes. `blur_radius` is in pixels; 0 disables it.
// `grayscale_amount` desaturates the result (0 = full color, 1 = fully grayscale).
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_radius : hint_range(0.0, 16.0) = 0.0;
uniform float grayscale_amount : hint_range(0.0, 1.0) = 0.0;

const int RINGS = 2;
const int SAMPLES_PER_RING = 8;

void fragment() {
	if (blur_radius <= 0.0) {
		COLOR = texture(screen_texture, SCREEN_UV);
	} else {
		vec2 step_uv = SCREEN_PIXEL_SIZE * blur_radius;
		// A little mipmap blur smooths out the gaps between taps on bigger radii.
		float lod = log2(max(blur_radius * 0.5, 1.0));
		vec4 sum = textureLod(screen_texture, SCREEN_UV, lod);
		float total = 1.0;
		for (int ring = 1; ring <= RINGS; ring++) {
			float dist = float(ring) / float(RINGS);
			float weight = 1.0 - dist * 0.5;
			for (int i = 0; i < SAMPLES_PER_RING; i++) {
				float angle = TAU * (float(i) + 0.5 * float(ring)) / float(SAMPLES_PER_RING);
				vec2 offset = vec2(cos(angle), sin(angle)) * step_uv * dist;
				sum += textureLod(screen_texture, SCREEN_UV + offset, lod) * weight;
				total += weight;
			}
		}
		COLOR = sum / total;
	}
	float luminance = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(luminance), grayscale_amount);
}
