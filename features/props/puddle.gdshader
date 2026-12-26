shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Rings of raindrops: one drop per cell of a grid, each with its own moment.
vec2 ring_slope(vec2 at, float moment) {
	vec2 cell = floor(at);
	float chance = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
	float age = fract(moment + chance);
	vec2 offset = fract(at) - vec2(0.3 + chance * 0.4, 0.3 + fract(chance * 7.3) * 0.4);
	float reach = length(offset);
	float wave = sin((reach - age * 0.45) * 70.0) * smoothstep(0.06, 0.0, abs(reach - age * 0.45));
	return offset / max(reach, 0.001) * wave * (1.0 - age);
}

void fragment() {
	vec2 slope = ring_slope(UV * vec2(9.0, 5.0), TIME * 1.1) + ring_slope(UV * vec2(7.0, 4.0) + 3.7, TIME * 0.9);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz * 0.35);
	vec2 patch = (UV - vec2(0.5)) * 2.0;
	float edge = 1.0 - smoothstep(0.55, 0.95, length(patch));
	float grazing = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.012, 0.015, 0.018);
	METALLIC = 0.1;
	ROUGHNESS = 0.06 + sin(UV.x * 53.0 + UV.y * 17.0) * 0.015;
	SPECULAR = 0.8;
	// A faint sky tint at grazing angles keeps unlit water from reading as a hole.
	EMISSION = vec3(0.004, 0.005, 0.006) * grazing;
	ALPHA = edge * mix(0.6, 0.9, grazing);
}
