shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform float flood = 0.0;
uniform float flow = 0.0;

void fragment() {
	vec2 p = UV * vec2(14.0, 22.0);
	float swell = sin(p.y * 2.1 + sin(p.x * 0.63 + flow * 0.41) * 1.6 - flow * 1.39);
	float cross_current = cos(p.x * 1.74 - p.y * 0.73 + flow * 0.88);
	float reflection = pow(max(0.0, (swell + cross_current * 0.49) / 1.49), 5.0);
	float pooled = smoothstep(-0.38, 0.72,
		sin(p.x * 0.62 + sin(p.y * 0.35)) + cos(p.y * 0.77 - p.x * 0.2));

	ALBEDO = mix(vec3(0.068, 0.15, 0.135), vec3(0.19, 0.34, 0.30), reflection * 0.61);
	ROUGHNESS = mix(0.53, 0.31, flood);
	METALLIC = 0.17;
	NORMAL_MAP = vec3(0.5 + cross_current * 0.09, 0.5 + swell * 0.10, 1.0);
	ALPHA = mix(0.045 + pooled * 0.30, 0.72, flood);
}
