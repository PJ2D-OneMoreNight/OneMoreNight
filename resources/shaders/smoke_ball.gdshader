shader_type canvas_item;

uniform float edge_softness : hint_range(0.0, 1.0) = 0.6;
uniform float density : hint_range(0.0, 3.0) = 1.5;
uniform float threshold : hint_range(0.0, 1.0) = 0.2;
uniform vec2 scroll = vec2(0.03, -0.05);

varying vec4 particle_color;

void vertex() {
	particle_color = COLOR; // keeps the color/alpha fade from the process material
}

void fragment() {
	float n = texture(TEXTURE, fract(UV + scroll * TIME)).a;

	// circular falloff: 1 at the center, 0 at the edge of the quad
	float d = distance(UV, vec2(0.5)) * 2.0;
	float mask = 1.0 - smoothstep(1.0 - edge_softness, 1.0, d);

	// eroding the noise with the mask gives ragged, wispy edges instead of a clean circle
	float a = smoothstep(threshold, 1.0, n * mask) * density;

	COLOR = vec4(particle_color.rgb, clamp(a, 0.0, 1.0) * particle_color.a);
}