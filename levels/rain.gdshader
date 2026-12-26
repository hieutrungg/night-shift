shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Falling streaks: the mesh never changes, each streak only slides down with time.
// Lamps and flashlights light them, so the rain shows where there is light.

uniform vec4 colour : source_color = vec4(0.62, 0.68, 0.75, 0.36);
uniform float ceiling_height = 7.0;
uniform float fall_speed = 9.0;
uniform float streak_length = 0.42;
uniform float streak_width = 0.008;
// Nothing falls inside the truck: its world-to-local transform and half size.
uniform mat4 shelter;
uniform vec3 shelter_half = vec3(0.0);

varying float visible_part;

void vertex() {
	// UV holds the corner, UV2 the streak's own start and speed.
	float top = ceiling_height * fract(UV2.x - TIME * fall_speed * UV2.y / ceiling_height);
	vec3 at = vec3(VERTEX.x, top, VERTEX.z);
	vec3 to_eye = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(at, 1.0)).xyz;
	vec3 across = normalize(vec3(to_eye.z, 0.0, -to_eye.x) + vec3(0.0001, 0.0, 0.0));
	vec3 inside = abs((shelter * MODEL_MATRIX * vec4(at, 1.0)).xyz) - shelter_half;
	bool covered = max(inside.x, max(inside.y, inside.z)) < 0.0;
	visible_part = covered ? 0.0 : smoothstep(1.0, 3.5, length(to_eye));
	VERTEX = at + across * (UV.x - 0.5) * streak_width + vec3(0.0, UV.y * streak_length, 0.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = colour.rgb;
	ALPHA = colour.a * visible_part * sin(UV.y * PI);
	EMISSION = colour.rgb * 0.06;
}

void light() {
	// Water scatters light from any side.
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.5 / PI;
}
