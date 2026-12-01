#include "res://shaders/road_surface.gdshaderinc"
vec3 landscape_tone(vec3 point, vec3 normal, float region) {
	vec2 p = point.xz;
	float upland = smoothstep(62.0, 330.0, point.y);
	float basin = smoothstep(0.38, 0.73, ground_macro(p * 0.53));
	vec3 tint = mix(vec3(0.82, 0.98, 0.88), vec3(1.11, 1.045, 0.84), basin * 0.68 + upland * 0.28);
	if (region > 2.5) {
		tint = mix(vec3(0.91, 0.94, 0.99), vec3(1.13, 1.03, 0.88), basin * 0.67);
	}
	return mix(vec3(1.0), tint, smoothstep(0.51, 0.93, normal.y) * 0.67);
}

// Shared by the streamed ground and the atlas, so swapping geometry doesn't
// change the lighting or ground tint on a straight chunk boundary.
vec4 terrain_vista(vec3 point, vec3 normal, vec4 paint, float view_distance) {
	float region = ground_region(point.xz);
	if (abs(region - 4.0) < 0.25) {
		vec4 ash = volcanic_surface(point.xz, view_distance);
		ash.rgb = worn_road(ash.rgb, point.xz, region);
		ash.a *= 1.0 - ground_road_ink(point.xz).r;
		return ash;
	}
	vec3 tint = pow(max(paint.rgb, vec3(0.0)), vec3(2.2));
	float detail_fade = 1.0 - smoothstep(110.0, 280.0, view_distance);
	if (detail_fade > 0.01) {
		tint *= mix(vec3(1.0), ground_color_detail(point.xz, region).rgb * 1.75, 0.76 * detail_fade);
	}
	tint *= (0.96 + ground_macro(point.xz) * 0.055) * landscape_tone(point, normal, region);
	float slope = max(1.0 - smoothstep(0.45, 0.88, normal.y), 1.0 - paint.a);
	float rock_fold = point.y * 0.13 + point.x * 0.031 + point.z * 0.026;
	float fracture = sin(point.x * 0.011 + point.z * 0.017) + sin(point.z * 0.043 - point.x * 0.022);
	float strata = 0.91 + 0.035 * sin(rock_fold + fracture * 2.75);
	strata += 0.030 * sin(rock_fold * 2.2 + fracture * 4.8) * (1.0 - smoothstep(180.0, 560.0, view_distance));
	vec3 stone = pow(vec3(0.46, 0.43, 0.39), vec3(2.2)) * strata;
	vec3 surface = mix(tint, stone, slope * 0.83);
	float snowline = 375.0 + 45.0 * ground_macro(point.xz * 0.22);
	float snow = smoothstep(snowline, snowline + 145.0, point.y)
		* smoothstep(0.37, 0.79, normal.y) * (1.0 - smoothstep(0.2, 0.47, region));
	surface = mix(surface, vec3(0.77, 0.84, 0.89), snow);
	float pale_chalk = smoothstep(440.0, 780.0, point.y) * (1.0 - abs(region - 1.0));
	surface = mix(surface, vec3(0.55, 0.40, 0.48), clamp(pale_chalk * 0.8, 0.0, 1.0));
	return vec4(worn_road(surface, point.xz, region), 0.0);
}
