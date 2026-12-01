uniform bool paint_world_roads = false;
uniform sampler2D road_grid : filter_nearest, repeat_disable;
uniform sampler2D road_ink : filter_linear, repeat_disable;
uniform vec2 road_domain_origin = vec2(0.0);
uniform vec2 road_domain_size = vec2(1.0);
uniform vec2 road_page_size = vec2(1.0);

uniform sampler2D road_wear_atlas : filter_linear, repeat_disable;
uniform bool paint_road_wear = false;

vec2 road_atlas_uv(vec2 point) {
	vec2 cell = floor(point / 48.0);
	vec2 location = cell - road_domain_origin;
	if (!paint_world_roads || any(lessThan(location, vec2(0.0))) || any(greaterThanEqual(location, road_domain_size))) return vec2(-1.0);
	vec2 page = round(texture(road_grid, (location + 0.5) / road_domain_size).rg * 255.0) - 1.0;
	if (page.x < 0.0) return vec2(-1.0);
	return (page * 34.0 + vec2(1.0) + fract(point / 48.0) * 32.0) / road_page_size;
}

vec3 ground_road_ink(vec2 point) {
	vec2 uv = road_atlas_uv(point);
	return uv.x < 0.0 ? vec3(0.0) : texture(road_ink, uv).rgb;
}

float road_hash(vec2 seed) {
	vec2 p = fract(seed * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float road_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = fract(p);
	t *= t * (3.0 - 2.0 * t);
	return mix(mix(road_hash(cell), road_hash(cell + vec2(1.0, 0.0)), t.x),
		mix(road_hash(cell + vec2(0.0, 1.0)), road_hash(cell + 1.0), t.x), t.y);
}

// Sparse, partly buried gravel with a lit rim.
vec2 road_gravel(vec2 point, float scale) {
	vec2 grid = point * scale;
	vec2 cell = floor(grid);
	float seed = road_hash(cell + vec2(13.0, 57.0));
	vec2 center = vec2(.28) + .44 * vec2(seed, road_hash(cell + 42.0));
	vec2 q = fract(grid) - center;
	q = vec2(q.x + (seed - .5) * q.y, q.y) * vec2(1.0, 1.35);
	float radius = mix(.11, .29, road_hash(cell + 25.0));
	float footprint = max(fwidth(grid.x), fwidth(grid.y));
	float pixel = clamp(footprint, .02, .25);
	float grit = 1.0 - smoothstep(radius - pixel * .4, radius + pixel * .65, length(q));
	grit *= smoothstep(.53, .76, seed) * (1.0 - smoothstep(.24, .66, pixel + footprint * .4));
	return vec2(grit, grit * clamp(.52 - (q.x + q.y) * 1.7, 0.0, 1.0));
}

vec3 road_pigment(vec2 point, float region) {
	vec3 dust = vec3(0.62, 0.54, 0.44);
	if (region > 0.5 && region < 1.5) dust = vec3(0.69, 0.54, 0.49);
	else if (region > 2.5 && region < 3.5) dust = vec3(0.75, 0.62, 0.45);
	else if (region > 3.5 && region < 4.5) dust = vec3(0.53, 0.46, 0.41);
	else if (region > 4.5 && region < 5.5) dust = vec3(0.55, 0.50, 0.50);
	else if (region > 5.5) dust = vec3(0.65, 0.66, 0.60);
	float footprint = max(fwidth(point.x), fwidth(point.y));
	float grains = 1.0 - smoothstep(.035, .22, footprint);
	float patches = road_noise(point * .86 + vec2(12.0, 7.0));
	float exposed = road_noise(point * 2.6 + 8.0);
	float fine = road_noise(point * 10.5);
	vec3 earth = pow(dust, vec3(2.2));
	vec3 soil = mix(earth * vec3(.72, .74, .79), earth * vec3(1.19, 1.15, 1.08), patches);
	soil *= .93 + .16 * exposed + (fine - .5) * .15 * grains;
	if (footprint < .24) {
		vec2 stones = road_gravel(point, 3.8);
		soil = mix(soil, earth * (.69 + stones.y * .84), stones.x * .68);
	}
	return soil;
}

// Staggered paving courses with varied stone lengths and rounded corners.
vec3 stone_joints(vec2 point) {
	vec2 q = mat2(vec2(0.96, 0.28), vec2(-0.28, 0.96)) * point;
	q *= vec2(1.55, 2.23);
	float row = floor(q.y);
	q.x *= mix(0.82, 1.22, road_hash(vec2(row, 11.0)));
	q.x += road_hash(vec2(row, 71.0));
	vec2 block = floor(q);
	vec2 center = fract(q) - vec2(0.5);
	vec2 inset = vec2(0.49, 0.46) - abs(center);
	float bevel = min(min(inset.x, inset.y), (inset.x + inset.y - 0.12) * 0.5);
	float pixel = clamp(max(fwidth(q.x), fwidth(q.y)), 0.015, 0.49);
	float tile = smoothstep(0.012 - pixel * 0.2, 0.093 + pixel * 0.22, bevel);
	float material = road_hash(block + vec2(61.0, 23.0));
	float cut = (1.0 - smoothstep(0.065, 0.185, bevel)) * tile * (0.50 + (center.x * 0.22 + center.y * 0.62));
	return vec3(tile, material, cut * (1.0 - smoothstep(0.15, 0.45, pixel)));
}

vec3 sett_pigment(vec2 point, float region) {
	vec3 joints = stone_joints(point);
	vec3 base = mix(vec3(0.20, 0.173, 0.139), vec3(0.38, 0.34, 0.28), joints.y);
	if (region > 5.5) base = mix(base, vec3(0.28, 0.30, 0.36), 0.48);
	else if (region > 2.5 && region < 3.5) base *= vec3(1.20, 1.04, 0.86);
	float weather = sin(point.x * 1.83 + point.y * 0.53) * sin(point.y * 2.13);
	return mix(vec3(0.145, 0.125, 0.098), base * (0.95 + weather * 0.14 + joints.z * 0.22), joints.x);
}

vec2 road_micro_relief(vec2 point, float stone, float mask) {
	float visible = 1.0 - smoothstep(0.06, 0.31, max(fwidth(point.x), fwidth(point.y)));
	if (visible < 0.005 || mask < 0.005) return vec2(0.0);
	vec2 p = point;
	vec2 grit_at = p * 7.5;
	float grains = road_noise(grit_at);
	vec2 grit = vec2(grains - road_noise(grit_at + vec2(.51, 0.0)),
		grains - road_noise(grit_at + vec2(0.0, .51))) * .23;
	if (stone > 0.08) {
		float height = stone_joints(p).x;
		vec2 stone_lift = vec2(stone_joints(p + vec2(0.043, 0.0)).x - height,
			stone_joints(p + vec2(0.0, 0.043)).x - height);
		grit = mix(grit, -stone_lift * 0.33, stone);
	}
	return grit * visible * mask;
}

vec3 worn_road(vec3 ground, vec2 point, float region) {
	vec2 uv = road_atlas_uv(point);
	if (uv.x < 0.0) return ground;
	vec3 paint = texture(road_ink, uv).rgb;
	if (paint.y < 0.003) return ground;
	vec3 wear = paint_road_wear ? texture(road_wear_atlas, uv).rgb : vec3(0.0);
	float clumps = road_noise(point * 2.25);
	float edge_noise = (road_noise(point * .72) - .5) * .61 + (clumps - .5) * .31;
	float edge = clamp(paint.x + edge_noise * (1.0 - abs(paint.x * 2.0 - 1.0)), 0.0, 1.0);
	vec3 dry_soil = road_pigment(point, region);
	float abrasion = road_noise(point * .38 + vec2(12.0, 4.0));
	float ruts = smoothstep(.16, .59, wear.r);
	vec3 compacted = dry_soil * mix(vec3(.75, .78, .82), vec3(.93, .87, .79), abrasion);
	vec3 soil = mix(dry_soil, compacted, ruts) * (1.0 + wear.g * .12);
	vec3 surface = soil;
	if (paint.z > 0.015) {
		float near = 1.0 - smoothstep(0.16, 0.78, max(fwidth(point.x), fwidth(point.y)));
		vec3 setts = mix(vec3(0.26, 0.231, 0.187), sett_pigment(point, region), near);
		float joint_weather = wear.b * smoothstep(.46, .70, abrasion);
		vec3 seam_tint = region > 2.5 ? vec3(.75, .65, .52) : vec3(.55, .67, .43);
		setts *= mix(vec3(1.0), seam_tint, joint_weather * .7);
		surface = mix(soil, setts, smoothstep(0.06, 0.74, paint.z));
	}
	float verge = max(0.0, paint.y - paint.x) * (1.0 - paint.z);
	float shoulder_amount = verge * mix(.19, .67, smoothstep(.28, .77, clumps));
	vec3 shoulder = mix(ground, dry_soil * vec3(1.05, .98, .89), shoulder_amount);
	return mix(shoulder, surface, edge * .99);
}
