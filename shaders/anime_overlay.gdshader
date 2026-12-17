shader_type canvas_item;
// Full-screen anime accents for big specials:
//   lines   – radial speed lines converging on `focus` (screen UV), flickering on twos.
//   impact  – an impact frame: the screen thresholded to two tones and inverted.
//   flash   – a white-out that fades after the impact.
uniform float lines : hint_range(0.0, 1.0) = 0.0;
uniform float impact : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec2 focus = vec2(0.5, 0.5);
uniform vec4 light_tone : source_color = vec4(1.0, 0.96, 0.84, 1.0);
uniform vec4 dark_tone : source_color = vec4(0.05, 0.02, 0.06, 1.0);
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 d = (uv - focus) * aspect;
	float r = length(d);
	float angle = atan(d.y, d.x);
	float beat = floor(TIME * 12.0);                       // redrawn on twos, like cel animation
	float slot = floor((angle + 3.14159) * 38.0);
	float n = hash(slot * 12.9898 + beat * 78.233);
	float width = fract((angle + 3.14159) * 38.0);
	float stroke = smoothstep(0.5, 0.0, abs(width - 0.5) * (1.6 + n * 2.0));
	float reach = mix(0.22, 0.5, hash(slot + beat * 3.1));
	float streak = step(0.72, n) * stroke * smoothstep(reach, reach + 0.25, r);
	vec4 col = vec4(light_tone.rgb, streak * lines * 0.85);
	if (impact > 0.001) {
		vec3 s = texture(screen_tex, uv).rgb;
		float l = dot(s, vec3(0.299, 0.587, 0.114));
		vec3 two = mix(light_tone.rgb, dark_tone.rgb, step(0.42, l));
		col = mix(col, vec4(two, 1.0), impact);
	}
	col.rgb = mix(col.rgb, vec3(1.0), flash);
	col.a = max(col.a, flash);
	COLOR = col;
}
