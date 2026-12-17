shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

// Meadow grass. Each instance is a clump of thin tapered blades (see atlas_grass.gd).
// Colour runs from the dark green of the ground at the root to a sunlit tip; broad
// patches follow the same noise as the terrain so lush hollows and dry spots line up.
// Wind arrives as travelling gusts that roll across the field, blades flutter on their
// own, the hero pushes them aside, and the far edge thins out blade by blade.

uniform float grass_distance = 105.0;
uniform vec3 bend_center = vec3(0.0, -1000.0, 0.0);
uniform vec2 wind_direction = vec2(0.8, 0.6);

varying vec3 grass_tint;
varying float blade_t;
varying float near_detail;
varying vec3 blade_normal;
varying float gust_glow;

float grass_hash(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float grass_noise(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);
	return mix(mix(grass_hash(i),grass_hash(i+vec2(1,0)),f.x),mix(grass_hash(i+vec2(0,1)),grass_hash(i+vec2(1,1)),f.x),f.y);}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float range = length(CAMERA_POSITION_WORLD - root);
	float t = UV.y;
	// Each blade has its own root, so a hash of it gives a stable per-blade random.
	float blade = fract(sin(dot(UV2, vec2(127.1, 311.7))) * 43758.5453);
	vec3 blade_root = vec3(UV2.x, 0.0, UV2.y);

	// Far blades drop out one by one (each at its own distance) instead of along one line.
	float cut = grass_distance * mix(0.58, 1.0, blade);
	float keep = 1.0 - smoothstep(cut - grass_distance * 0.12, cut, range);
	VERTEX = blade_root + (VERTEX - blade_root) * keep;

	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 wind = normalize(wind_direction);
	// Gusts: broad bands travelling downwind, broken up by noise so they never march in step.
	float along = dot(world.xz, wind);
	float wave = sin(along * 0.33 - TIME * 1.7 + grass_noise(world.xz * 0.045) * 5.0);
	float gust = smoothstep(-0.3, 1.0, wave) * (0.55 + 0.45 * grass_noise(world.xz * 0.02 + TIME * 0.05));
	float flutter = sin(TIME * (3.6 + blade * 2.2) + blade * 40.0 + root.x * 0.7) * 0.035;
	float bend = (0.05 + gust * 0.17) * t * t;
	vec3 push = vec3(wind.x, 0.0, wind.y) * bend + vec3(-wind.y, 0.0, wind.x) * flutter * t;
	// The hero (and anything tracking with him) parts the grass.
	vec2 away = world.xz - bend_center.xz;
	float reach = length(away);
	float trample = (1.0 - smoothstep(0.25, 1.15, reach)) * (1.0 - smoothstep(0.6, 1.6, abs(world.y - bend_center.y)));
	push += vec3(away.x, 0.0, away.y) / max(reach, 0.05) * trample * 0.32 * t;
	float lowered = length(push.xz);
	push.y -= lowered * lowered * 0.9 + trample * 0.12 * t;
	VERTEX += (transpose(MODEL_NORMAL_MATRIX) * push);

	// Colour: ground-dark roots, a darker side to some blades, a few dry stalks.
	vec2 p = root.xz;
	float broad = grass_noise(p * 0.011);
	float mid = grass_noise(p * 0.047 + vec2(13.1, 7.7));
	vec3 tint = INSTANCE_CUSTOM.rgb;
	tint *= 1.0 + (broad - 0.5) * 0.42 + (mid - 0.5) * 0.22;
	tint = mix(tint, tint * vec3(1.16, 1.06, 0.74), smoothstep(0.55, 0.82, broad) * 0.6);
	tint = mix(tint, tint * vec3(0.8, 0.97, 0.86), smoothstep(0.45, 0.15, mid) * 0.45);
	tint *= mix(vec3(0.86, 0.94, 0.9), vec3(1.08, 1.04, 0.92), blade);
	if (blade > 0.93) tint = mix(tint, vec3(0.55, 0.5, 0.28), 0.55);
	vec3 root_color = tint * vec3(0.5, 0.56, 0.42);
	vec3 tip_color = tint * vec3(1.06, 1.05, 0.86);
	grass_tint = mix(root_color, tip_color, smoothstep(0.0, 1.0, t));
	blade_t = t;
	near_detail = 1.0 - smoothstep(18.0, 45.0, range);
	gust_glow = gust * t * t * near_detail;
	blade_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	// Mostly the ground's own up-facing light (so the field reads as one surface),
	// with the cupped blade normal mixed in up close for form.
	vec3 n = blade_normal;
	if (!FRONT_FACING) n = vec3(-n.x, n.y, -n.z);
	n = normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.38 * near_detail));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Soft occlusion where the blades crowd together at the root.
	float occlusion = mix(1.0, mix(0.62, 1.0, smoothstep(0.0, 0.55, blade_t)), near_detail);
	ALBEDO = grass_tint * occlusion * (1.0 + gust_glow * 0.22);
	BACKLIGHT = grass_tint * 0.12 * blade_t;
	ROUGHNESS = 1.0;
}
