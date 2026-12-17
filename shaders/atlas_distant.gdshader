shader_type spatial;
render_mode diffuse_burley;
#include "res://shaders/regional_ground.gdshaderinc"
#include "res://shaders/volcanic_surface.gdshaderinc"
#include "res://shaders/terrain_vista.gdshaderinc"
uniform int terrain_chunk_count = 0;
uniform vec2 terrain_origin = vec2(0.0);
uniform vec2 terrain_extent = vec2(1.0);
uniform sampler2D terrain_ownership : filter_nearest, repeat_disable;
varying vec3 world_point;
varying vec3 world_normal;
vec4 horizon_surface(vec3 point, vec3 normal, vec4 paint) {
	vec3 tint = paint.rgb * paint.rgb * 0.92;
	float slope = max(1.0 - smoothstep(0.45, 0.88, normal.y), 1.0 - paint.a);
	vec3 rock = vec3(0.17, 0.145, 0.125);
	float region = ground_region(point.xz);
	float snow = smoothstep(405.0, 550.0, point.y)
		* smoothstep(0.37, 0.79, normal.y) * (1.0 - smoothstep(0.2, 0.47, region));
	vec3 surface = mix(mix(tint, rock, slope * 0.83), vec3(0.77, 0.84, 0.89), snow);
	if (abs(region - 4.0) < 0.25) {
		surface = mix(vec3(0.071, 0.049, 0.045), tint, 0.28);
	}
	return vec4(surface, 0.0);
}
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 cell = floor(world_point.xz / 48.0) - terrain_origin;
	if (terrain_chunk_count > 0 && all(greaterThanEqual(cell, vec2(0.0))) && all(lessThan(cell, terrain_extent))) {
		if (texture(terrain_ownership, (cell + vec2(0.5)) / terrain_extent).r > 0.5) {
			discard;
		}
	}
	float view_distance = distance(CAMERA_POSITION_WORLD, world_point);
	// Soften the edge of the finite atlas into the sky on long aerial views.
	// The dither leaves the terrain in the opaque pass and never hides nearby land.
	if (view_distance > 650.0) {
		vec2 relative = world_point.xz - terrain_origin * 48.0;
		vec2 edge = min(relative, terrain_extent * 48.0 - relative);
		float border = min(edge.x, edge.y);
		if (border < 380.0) {
			float coverage = 1.0 - (1.0 - smoothstep(0.0, 380.0, border))
				* smoothstep(650.0, 1150.0, view_distance);
			float pattern = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
			if (pattern >= coverage) { discard; }
		}
	}
	vec4 vista;
	if (view_distance > 2400.0) {
		vista = horizon_surface(world_point, world_normal, COLOR);
	} else {
		vista = terrain_vista(world_point, world_normal, COLOR, view_distance);
		if (view_distance > 1650.0) {
			vista = mix(vista, horizon_surface(world_point, world_normal, COLOR),
				smoothstep(1650.0, 2400.0, view_distance));
		}
	}
	ALBEDO = vista.rgb;
	EMISSION = vec3(0.45, 0.10, 0.01) * vista.a;
	ROUGHNESS = 1.0;
	SPECULAR = 0.22;
}
