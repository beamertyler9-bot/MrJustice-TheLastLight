shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Licking flames on a quad: noise rises up the blade and is masked into tongues of fire.
// UV.y runs 0 (top) to 1 (bottom) on a QuadMesh.

uniform vec4 core : source_color = vec4(1.0, 0.62, 0.22, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.32, 0.05, 1.0);
uniform float speed = 1.6;
uniform float strength = 0.55;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.3 + noise(p * 4.3 + 9.1) * 0.15; }

void fragment() {
	vec2 uv = UV;
	float across = abs(uv.x - 0.5) * 2.0;           // 0 at the blade, 1 at the quad's sides
	float t = TIME * speed;
	float n = fbm(vec2(uv.x * 4.0, uv.y * 3.5 + t));
	float n2 = fbm(vec2(uv.x * 7.0 + 5.0, uv.y * 6.0 + t * 1.7));
	float body = smoothstep(0.95, 0.05, across * 1.15 + (n - 0.5) * 1.0);   // hugs the blade
	float tongues = smoothstep(0.35, 0.75, n2 + (1.0 - uv.y) * 0.15);
	float ends = smoothstep(0.0, 0.08, uv.y) * smoothstep(1.0, 0.85, uv.y);
	float a = clamp(body * mix(0.2, 1.0, tongues) * ends, 0.0, 1.0);
	vec3 col = mix(rim.rgb, core.rgb, smoothstep(0.35, 0.95, a));
	ALBEDO = col * strength * a;
	ALPHA = a;
}
