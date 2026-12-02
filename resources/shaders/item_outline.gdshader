shader_type canvas_item;
render_mode blend_mix;

uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 1.0); // Glow/outline color
uniform float glowSize : hint_range(0.0, 300.0) = 15.0;            // Reach in texture pixels
uniform int glowDensity : hint_range(1, 30) = 3;                   // Samples per direction (rings)
uniform int glowRadialCoverage : hint_range(1, 32) = 4;            // Number of directions
uniform float glowAngle : hint_range(0.0, 6.28) = 1.57;            // Starting angle (useful for trails)
uniform float glowSharpness : hint_range(0.0, 5.0) = 1.0;          // Falloff with distance
uniform float alphaThreshold : hint_range(0.0, 1.0) = 0.2;         // Below this alpha, pixel can receive glow

void fragment() {
	vec4 col = texture(TEXTURE, UV);

	// Early out: opaque pixels never get glow, so skip every extra texture fetch.
	if (col.a >= alphaThreshold) {
		COLOR = col;
	} else {
		vec2 px = TEXTURE_PIXEL_SIZE;

		// Per-direction rotation step: computed once instead of sin/cos inside the loops.
		float step_angle = TAU / float(glowRadialCoverage);
		float cs = cos(step_angle);
		float sn = sin(step_angle);

		// Direction of the first sample (matches original: angle = step * (i+1) + glowAngle).
		float a0 = step_angle + glowAngle;
		vec2 dir0 = vec2(sin(a0), cos(a0));

		float inv_density = 1.0 / float(glowDensity);
		float acc = 0.0;

		// Rings outer, directions inner: the pow() weight is computed once per ring,
		// and the direction is rotated by a 2x2 multiply instead of calling sin/cos.
		for (int j = 0; j < glowDensity; j++) {
			float dist = glowSize * float(j + 1) * inv_density;
			float weight = pow(float(glowDensity - j) * inv_density, glowSharpness);
			vec2 offset_scale = px * dist;

			vec2 dir = dir0;
			float ring = 0.0;
			for (int i = 0; i < glowRadialCoverage; i++) {
				ring += texture(TEXTURE, UV + dir * offset_scale).a;
				dir = vec2(dir.x * cs + dir.y * sn, dir.y * cs - dir.x * sn);
			}
			acc += ring * weight;
		}

		COLOR = vec4(line_color.rgb, clamp(acc * line_color.a, 0.0, 1.0));
		// For a cut-out outline only (no sprite), use: COLOR.a = max(COLOR.a - col.a * 10.0, 0.0) on the sprite branch.
	}
}