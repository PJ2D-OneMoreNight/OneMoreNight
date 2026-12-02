shader_type canvas_item;

// Number of animated copies drawn on top of the original (capped at MAX_COPIES).
uniform int copies : hint_range(1, 32) = 6;
// Smallest size a copy reaches before it loops (relative to the original).
uniform float min_scale : hint_range(0.01, 0.99) = 0.1;
// Shrink cycles per second (negative = grow instead of shrink).
uniform float speed = 0.3;
// Point the copies shrink toward, in UV space (0.5, 0.5 = center).
uniform vec2 pivot = vec2(0.5, 0.5);
// Optional extra rotation, in radians, applied as copies shrink.
uniform float twist = 0.0;
// Tint applied progressively to smaller copies.
uniform vec4 depth_tint : source_color = vec4(1.0);
// Fade copies in/out at the ends of the loop to hide the seam.
uniform bool fade_edges = true;

const int MAX_COPIES = 32;

varying vec4 vertex_color;

void vertex() {
	vertex_color = COLOR; // keeps the node's modulate working
}

vec2 rotate(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

// Premultiplied "over" compositing.
vec4 blend_over(vec4 dst, vec4 src) {
	return vec4(src.rgb * src.a + dst.rgb * (1.0 - src.a),
	            src.a + dst.a * (1.0 - src.a));
}

void fragment() {
	// Original texture, always at full size.
	vec4 base = texture(TEXTURE, UV);
	vec4 acc = vec4(base.rgb * base.a, base.a);

	int n = min(copies, MAX_COPIES);
	float phase = fract(TIME * speed);

	// depth goes 0 (full size) -> 1 (min_scale). Copies are evenly spaced
	// in log-scale so the zoom looks uniform. k = 0 is the largest copy,
	// so smaller copies are drawn on top.
	for (int k = 0; k < MAX_COPIES; k++) {
		if (k >= n) break;

		float depth = (float(k) + phase) / float(n);
		float s = pow(min_scale, depth);

		vec2 local = (UV - pivot) / s;
		local = rotate(local, -twist * depth);
		local += pivot;

		if (any(lessThan(local, vec2(0.0))) || any(greaterThan(local, vec2(1.0)))) {
			continue;
		}

		vec4 c = texture(TEXTURE, local);
		c.rgb *= mix(vec3(1.0), depth_tint.rgb, depth);

		if (fade_edges) {
			if (k == 0)     c.a *= phase;        // emerges from the original
			if (k == n - 1) c.a *= 1.0 - phase;  // vanishes at min_scale
		}

		acc = blend_over(acc, vec4(c.rgb, c.a));
	}

	vec3 rgb = acc.a > 0.0 ? acc.rgb / acc.a : vec3(0.0);
	COLOR = vec4(rgb, acc.a) * vertex_color;
}