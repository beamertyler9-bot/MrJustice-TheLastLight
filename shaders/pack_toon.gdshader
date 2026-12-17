shader_type spatial;
// Supplied UltimateToonSource/stylized.gdshader, adapted for the game palette.
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform bool textured = false;
uniform bool palette_surface = false;
uniform vec4 shadow_tint : source_color = vec4(0.44, 0.50, 0.57, 1.0);
uniform float rim_blend = 0.055;
void fragment() {
	vec3 base = textured ? texture(albedo_texture, UV).rgb : vec3(1.0);
	// The supplied FBX people have unused black vertex-color channels. Their
	// original materials use the texture palette, so do not multiply those in.
	if (palette_surface) {
		float shade = dot(base, vec3(0.2126, 0.7152, 0.0722));
		base = vec3(clamp(0.52 + shade * 1.55, 0.52, 1.0));
	}
	ALBEDO = base * tint.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.05;
}
void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	float bands = 0.18 + smoothstep(0.13, 0.32, facing) * 0.36 + smoothstep(0.57, 0.78, facing) * 0.46;
	vec3 diffuse = mix(shadow_tint.rgb, vec3(1.0), bands) * bands;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += (diffuse + rim * rim_blend) * LIGHT_COLOR * ATTENUATION / PI;
}
