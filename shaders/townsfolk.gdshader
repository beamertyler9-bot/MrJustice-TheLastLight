shader_type spatial;
// Townsfolk: vertex colour carries shading and fixed details; CUSTOM0/CUSTOM1 carry how much
// of each palette slot a vertex shows (skin, hair, three cloths, trim, leather, metal).
uniform vec4 skin : source_color = vec4(0.78, 0.58, 0.45, 1.0);
uniform vec4 hair : source_color = vec4(0.27, 0.2, 0.15, 1.0);
uniform vec4 cloth_a : source_color = vec4(0.85, 0.8, 0.7, 1.0);
uniform vec4 cloth_b : source_color = vec4(0.35, 0.3, 0.25, 1.0);
uniform vec4 cloth_c : source_color = vec4(0.4, 0.5, 0.45, 1.0);
uniform vec4 trim : source_color = vec4(0.75, 0.6, 0.3, 1.0);
uniform vec4 leather : source_color = vec4(0.36, 0.24, 0.16, 1.0);
uniform vec4 metal : source_color = vec4(0.62, 0.62, 0.6, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.5, 0.54, 0.64, 1.0);
uniform float rim_blend = 0.08;
// Above zero, the metal slot glows (the Dissonance's sound-lines).
uniform float metal_glow = 0.0;
varying vec4 w0;
varying vec4 w1;
varying float metallic_w;

void vertex() {
	w0 = CUSTOM0;
	w1 = CUSTOM1;
}

void fragment() {
	float total = w0.x + w0.y + w0.z + w0.w + w1.x + w1.y + w1.z + w1.w;
	vec3 pal = skin.rgb * w0.x + hair.rgb * w0.y + cloth_a.rgb * w0.z + cloth_b.rgb * w0.w
		+ cloth_c.rgb * w1.x + trim.rgb * w1.y + leather.rgb * w1.z + metal.rgb * w1.w;
	vec3 base = COLOR.rgb * (pal + vec3(max(0.0, 1.0 - total)));
	ALBEDO = base;
	METALLIC = w1.w * 0.6;
	// Cloth and skin are matte; leather and hair have a little sheen, metal more.
	ROUGHNESS = mix(0.92, 0.38, clamp(w1.w + w1.z * 0.3 + w0.y * 0.25, 0.0, 1.0));
	SPECULAR = 0.08 + w1.w * 0.4 + w1.z * 0.08;
	EMISSION = metal.rgb * w1.w * metal_glow * COLOR.rgb;
}

void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	// Soft two-step toon light, kin to the rest of the cast.
	float bands = 0.24 + smoothstep(0.02, 0.35, facing) * 0.42 + smoothstep(0.5, 0.85, facing) * 0.34;
	vec3 diffuse = mix(shadow_tint.rgb, vec3(1.0), bands) * bands;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	DIFFUSE_LIGHT += (diffuse + rim * rim_blend) * LIGHT_COLOR * ATTENUATION / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), 24.0) * (1.0 - ROUGHNESS) * 0.35 * LIGHT_COLOR * ATTENUATION;
}
