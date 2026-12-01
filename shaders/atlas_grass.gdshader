shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform float grass_distance = 105.0;
varying vec3 grass_tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 eye = CAMERA_POSITION_WORLD-root;
	float range = length(eye);
	float fade = 1.0-smoothstep(grass_distance*.76,grass_distance,range);
	float height = UV.y;
	float phase = INSTANCE_CUSTOM.a * 6.283 + root.x*.076 + root.z*.115;
	float gust = sin(TIME*1.9+phase)*.67 + sin(TIME*3.2+root.z*.14)*.33;
	vec3 wind = vec3(.72,0.0,.56)*gust*height*height*.16;
	VERTEX *= fade;
	VERTEX += (transpose(MODEL_NORMAL_MATRIX)*wind)*fade;
	grass_tint = INSTANCE_CUSTOM.rgb * mix(.73,1.19,height);
}

void fragment() {
	// Both sides of each thin blade receive the same ground-facing light.
	NORMAL = normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
	ALBEDO = grass_tint;
	ROUGHNESS = 1.0;
}
