shader_type spatial;
render_mode cull_back;
// Skin for FleshFigure. Everything is looked up from where the vertex sat in the
// rest pose (CUSTOM0/1), so the skin never slides while the body bends.

uniform sampler2D skin : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D face : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(1.0);
uniform float tiles_per_metre = 2.0;
uniform float roughness = 0.6;
uniform float bump = 1.0;
// How much fresh blood runs over the skin, 0 to 1.
uniform float blood = 0.0;
// Centre and size of the face picture on the rest pose, in metres. Zero size: no face.
uniform vec4 face_area = vec4(0.0);

varying vec3 rest;
varying vec3 rest_normal;

void vertex() {
	rest = CUSTOM0.xyz;
	rest_normal = CUSTOM1.xyz;
}

vec3 bumped(vec3 normal, vec3 at, vec2 uv, vec3 map) {
	vec3 across = dFdx(at);
	vec3 down = dFdy(at);
	vec2 uv_across = dFdx(uv);
	vec2 uv_down = dFdy(uv);
	vec3 side_a = cross(down, normal);
	vec3 side_b = cross(normal, across);
	vec3 tangent = side_a * uv_across.x + side_b * uv_down.x;
	vec3 binormal = side_a * uv_across.y + side_b * uv_down.y;
	float size = inversesqrt(max(max(dot(tangent, tangent), dot(binormal, binormal)), 1e-12));
	vec2 slope = (map.xy * 2.0 - 1.0) * bump;
	return tangent * size * slope.x + binormal * size * slope.y;
}

float speckle(vec2 at) {
	vec2 cell = floor(at);
	vec2 share = smoothstep(0.0, 1.0, fract(at));
	vec4 hash = fract(sin(vec4(dot(cell, vec2(12.99, 78.23)), dot(cell + vec2(1.0, 0.0), vec2(12.99, 78.23)),
		dot(cell + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(cell + 1.0, vec2(12.99, 78.23)))) * 43758.5);
	return mix(mix(hash.x, hash.y, share.x), mix(hash.z, hash.w, share.x), share.y);
}

// Narrow streams that creep down the body, wider where they gather. The arms are
// held out sideways in the rest pose, so there they run towards the hands.
float stream(vec3 at) {
	float on_arm = smoothstep(0.19, 0.24, abs(at.x)) * step(1.2, at.y);
	float along = mix(at.y, -abs(at.x), step(0.5, on_arm));
	float around = mix(atan(at.x, at.z + 0.02) * 6.0 + at.x * 34.0, atan(at.y - 1.455, at.z + 0.07) * 5.0, step(0.5, on_arm));
	float path = speckle(vec2(around, along * 2.6 + TIME * 0.12)) * 0.65
		+ speckle(vec2(around * 2.3, along * 7.0 + TIME * 0.2)) * 0.35;
	return smoothstep(0.62 - blood * 0.22, 0.72, path);
}

void fragment() {
	vec3 share = pow(abs(normalize(rest_normal)), vec3(4.0));
	share /= share.x + share.y + share.z;
	vec3 at = rest * tiles_per_metre;
	vec2 front = vec2(at.x, -at.y);
	vec2 side = vec2(at.z, -at.y);
	vec2 top = at.xz;
	vec3 colour = texture(skin, side).rgb * share.x + texture(skin, top).rgb * share.y
		+ texture(skin, front).rgb * share.z;
	vec3 slope = bumped(NORMAL, VERTEX, side, texture(skin_normal, side).xyz) * share.x
		+ bumped(NORMAL, VERTEX, top, texture(skin_normal, top).xyz) * share.y
		+ bumped(NORMAL, VERTEX, front, texture(skin_normal, front).xyz) * share.z;
	colour *= tint;
	float hollow = 0.0;
	if (face_area.z > 0.0) {
		vec2 spot = (rest.xy - face_area.xy) / face_area.zw;
		float shown = (1.0 - smoothstep(0.42, 0.52, length(spot))) * smoothstep(-0.05, 0.35, rest_normal.z);
		vec3 look = texture(face, vec2(spot.x + 0.5, 0.5 - spot.y)).rgb;
		colour = mix(colour, look * tint, shown);
		// Sockets and mouths stay pits: no highlight may land in them.
		hollow = shown * (1.0 - smoothstep(0.02, 0.12, max(look.r, max(look.g, look.b))));
		slope *= 1.0 - shown * 0.7;
	}
	float wet = 0.0;
	if (blood > 0.0) {
		wet = stream(rest) * blood * (1.0 - hollow);
		colour = mix(colour, vec3(0.085, 0.002, 0.002), wet * 0.85);
		slope *= 1.0 - wet * 0.6;
	}
	NORMAL = normalize(NORMAL + slope);
	ALBEDO = colour * (1.0 - hollow);
	ROUGHNESS = mix(mix(roughness, 0.12, wet), 1.0, hollow);
	SPECULAR = 0.5 * (1.0 - hollow);
}
