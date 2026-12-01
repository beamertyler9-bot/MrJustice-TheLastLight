shader_type spatial;
// Rivers, streams, lakes and the cola: a lit, see-through liquid surface.
//  - moving ripples (carried downstream on rivers, drifting slowly on lakes) bend the light,
//    so the sun glints off the surface and the sky reflects at grazing angles;
//  - clear and pale in the shallows by the bank, deep and dark in the middle;
//  - a soft foam line where it meets the bank, white water down steep cascades;
//  - the cola is dark and glossy, amber where it is shallow, with rising fizz.
// Lava stays opaque and glowing.
// Lighting is worked out here from the sun (unshaded), so the water costs one pass however
// many lamps are near: transparent lit surfaces are redrawn once per light on phones.
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled, shadows_disabled;
uniform vec3 sun_dir = vec3(-0.45, 0.75, -0.45);
uniform vec4 sun_color : source_color = vec4(1.0, 0.94, 0.82, 1.0);
uniform float light_level = 1.0;
uniform vec4 liquid_color : source_color = vec4(0.2, 0.5, 0.6, 1.0);
uniform vec4 foam_color : source_color = vec4(0.9, 0.94, 0.85, 1.0);
uniform vec4 sky_color : source_color = vec4(0.62, 0.78, 0.9, 1.0);
uniform float world_time = 0.0;
uniform bool lava = false;
uniform bool cola = false;
uniform bool still_lake = false;
uniform float foam_start = 0.78;
uniform float wave_strength = 0.08;
varying vec2 flow_uv;
varying vec3 world;
varying float bank_factor;
varying float body_shade;
varying float fall_factor;

void vertex() {
	flow_uv = UV; bank_factor = COLOR.a; body_shade = COLOR.r;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	fall_factor = 1.0 - smoothstep(0.35, 0.75, abs(world_normal.y));
}

// A little wave field: returns its slope (d/dx, d/dz).
vec2 waves(vec2 p, float t, float footprint) {
	vec2 slope = vec2(0.0);
	vec2 d1 = vec2(0.83, 0.56); float a1 = dot(p, d1) * 1.7 + t * 1.3;
	vec2 d2 = vec2(-0.45, 0.89); float a2 = dot(p, d2) * 2.9 - t * 1.9;
	vec2 d3 = vec2(0.97, -0.24); float a3 = dot(p, d3) * 5.3 + t * 2.6;
	vec2 d4 = vec2(-0.71, -0.70); float a4 = dot(p, d4) * 8.1 - t * 3.1;
	slope += d1 * cos(a1) * 1.7 * 0.05 * (1.0 - smoothstep(0.35, 1.4, footprint * 1.7));
	slope += d2 * cos(a2) * 2.9 * 0.03 * (1.0 - smoothstep(0.35, 1.4, footprint * 2.9));
	if (footprint < 0.27) {
		slope += d3 * cos(a3) * 5.3 * 0.012 * (1.0 - smoothstep(0.35, 1.4, footprint * 5.3));
		slope += d4 * cos(a4) * 8.1 * 0.006 * (1.0 - smoothstep(0.35, 1.4, footprint * 8.1));
	}
	return slope;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float lava_noise(vec2 point) {
 vec2 cell=floor(point);vec2 f=fract(point);f=f*f*(3.0-2.0*f);
 return mix(mix(hash(cell),hash(cell+vec2(1.0,0.0)),f.x),mix(hash(cell+vec2(0.0,1.0)),hash(cell+vec2(1.0)),f.x),f.y);
}

void fragment() {
	float camera_distance = length(CAMERA_POSITION_WORLD - world);
	if (!lava && camera_distance > 240.0 && fall_factor < 0.16) {
		// Unresolvable ripples, foam flecks and glints are dropped at distance.
		// The same depth and shoreline colors carry through from the detailed surface.
		float shore = still_lake ? smoothstep(0.34, 0.95, bank_factor) : smoothstep(0.26, 1.0, bank_factor);
		vec3 deep = liquid_color.rgb * (cola ? 0.38 : 0.45);
		vec3 pale = cola ? liquid_color.rgb * 1.35 + vec3(0.06, 0.02, 0.0) : mix(liquid_color.rgb, vec3(0.55, 0.78, 0.66), 0.45);
		float facing = abs((CAMERA_POSITION_WORLD.y - world.y) / camera_distance);
		float reflection = pow(1.0 - facing, 4.0);
		vec3 body = mix(deep, pale, shore);
		body = mix(body, sky_color.rgb * (cola ? 0.5 : 0.9), reflection * (cola ? 0.3 : 0.6));
		body = mix(body, foam_color.rgb, smoothstep(foam_start, 1.0, bank_factor) * 0.22);
		ALBEDO = body * light_level * (0.62 + 0.38 * max(sun_dir.y, 0.0)) * mix(vec3(1.0), sun_color.rgb, 0.35);
		ALPHA = clamp((cola ? mix(0.9, 0.62, shore) : mix(0.84, 0.42, shore)) + reflection * 0.25, 0.0, 1.0);
	} else if (lava) {
        vec2 molten_uv=still_lake ? world.xz*0.08+vec2(world_time*0.018,-world_time*0.012) : vec2(flow_uv.x*2.4,flow_uv.y*0.055-world_time*0.10);
        float broad=lava_noise(molten_uv);
        float folded=lava_noise(molten_uv*2.1+vec2(7.3,broad*1.8));
        float heat=smoothstep(0.26,0.72,broad*0.75+folded*0.25);
        float ribbons=(1.0-smoothstep(0.06,0.19,abs(folded-0.5)))*heat;
        float cooled_rim=pow(bank_factor,5.0)*0.5;
        vec3 body=mix(vec3(0.045,0.018,0.012),liquid_color.rgb*0.95,heat);
        body=mix(body,foam_color.rgb*0.80,ribbons*0.55);
        ALBEDO=mix(body,vec3(0.055,0.026,0.018),cooled_rim);
		ALPHA = 1.0;
	} else {
		// Ripples: rivers carry them downstream (UV.y is distance along the river).
		vec2 p = world.xz;
		vec2 flow = still_lake ? vec2(world_time * 0.12, world_time * 0.07) : vec2(0.0);
		float t = world_time * (still_lake ? 0.55 : 1.0);
		// Fade wavelengths once the pixel footprint can no longer resolve them.
		vec2 pixel = fwidth(p) * 0.75;
		float footprint = max(pixel.x, pixel.y);
		vec2 slope = vec2(0.0);
		if (footprint < 0.83) {
			slope = waves(p * 0.75 + flow, t, footprint) * 1.2;
		}
		if (!still_lake) {
			// Running water: streaks that slide along the river and a choppier surface.
			float along = flow_uv.y * 0.9 - world_time * 2.4;
			slope += vec2(0.0, cos(along + sin(flow_uv.x * 13.0 + flow_uv.y * 0.2) * 1.5) * 0.06);
		}
		slope *= mix(1.0, 0.45, fall_factor);
		vec3 n_world = normalize(vec3(-slope.x, 1.0, -slope.y));
		vec3 face_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		n_world = normalize(mix(n_world, face_world, fall_factor));
		vec3 view_world = normalize(CAMERA_POSITION_WORLD - world);
		vec3 sun = normalize(sun_dir);
		// Depth: the shallows by the bank are clear and pale, the middle deep and dark.
		// (Lakes shade from the middle out to the shore, so only the last stretch is shallow.)
		float shallow = still_lake ? smoothstep(0.34, 0.95, bank_factor) : smoothstep(0.26, 1.0, bank_factor);
		vec3 deep = liquid_color.rgb * (cola ? 0.38 : 0.45);
		vec3 shoal = cola ? liquid_color.rgb * 1.35 + vec3(0.06, 0.02, 0.0) : mix(liquid_color.rgb, vec3(0.55, 0.78, 0.66), 0.45);
		vec3 body = mix(deep, shoal, shallow);
		float eddies = sin(flow_uv.y * 0.57 - world_time * 2.15 + sin(flow_uv.x * 14.4) * 1.4);
		float ripples = sin(dot(p, vec2(0.80, 0.23)) - world_time * 0.83 + sin(p.y * 0.29));
		float relief = 1.0 - smoothstep(0.26, 0.82, footprint);
		body *= 1.0 + (still_lake ? ripples * 0.055 : eddies * 0.105) * relief;
		if (cola) body=mix(body,liquid_color.rgb*1.15+vec3(0.07,0.025,0.004),fall_factor*0.75);
		// The sky reflected at grazing angles.
		float facing = clamp(abs(dot(n_world, view_world)), 0.0, 1.0);
		float fresnel = pow(1.0 - facing, 4.0);
		body = mix(body, sky_color.rgb * (cola ? 0.5 : 0.9), fresnel * (cola ? 0.3 : 0.6));
		// Foam: a soft, broken line along the bank, flecks on the ripples, white water on cascades.
		float edge = smoothstep(foam_start, 1.0, bank_factor);
		float broken = smoothstep(-0.3, 0.8, sin(p.x * 3.1 + p.y * 2.3 + world_time * 0.9) * sin(p.x * 1.7 - p.y * 3.3 - world_time * 0.6));
		float crest = smoothstep(0.075, 0.11, length(slope)) * wave_strength * 2.0;
		float cascade = still_lake ? 0.0 : fall_factor * body_shade;
		float current_line = smoothstep(0.74, 0.95, eddies) * smoothstep(0.48, 0.83, bank_factor);
		float foam = edge * (0.15 + broken * (still_lake ? 0.23 : 0.41)) + crest;
		foam += still_lake ? 0.0 : current_line * relief * 0.14;
		if (cascade > 0.01) {
			float streak = sin(flow_uv.x * 87.0 + sin(flow_uv.x * 23.0) * 1.4 + sin(flow_uv.y * 0.09 - world_time * 2.8) * 0.8);
			float tumble = smoothstep(0.65, 0.95, sin(flow_uv.y * 0.35 - world_time * 8.0 + flow_uv.x * 12.0));
			foam += cascade * (0.35 + smoothstep(-0.3, 0.8, streak) * 0.4 + tumble * 0.16);
		}
		if (cola && camera_distance < 35.0) {
			// Fizz: tiny bubbles winking in and out (only close enough to see them).
			vec2 cell = floor(p * 3.0);
			float bubble = step(0.93, hash(cell + floor(world_time * 2.0 + hash(cell) * 7.0)));
			vec2 local = fract(p * 3.0) - 0.5;
			foam += bubble * (1.0 - smoothstep(0.08, 0.22, length(local))) * 0.8;
		}
		foam = clamp(foam, 0.0, 1.0);
		// Sunlight: soft shading, then a sharp glint where the ripples catch the sun.
		float sun_up = smoothstep(-0.05, 0.2, sun.y);
		float diffuse = 0.62 + 0.38 * max(dot(n_world, sun), 0.0) * sun_up;
		vec3 lit = mix(body, foam_color.rgb, foam) * mix(1.0, body_shade, 0.5) * diffuse * light_level * mix(vec3(1.0), sun_color.rgb, 0.35);
		float glint = pow(max(dot(reflect(-sun, n_world), view_world), 0.0), cola ? 60.0 : 90.0) * (1.0 - foam) * sun_up;
		ALBEDO = lit + sun_color.rgb * glint * (cola ? 0.9 : 1.4) * light_level;
		// See-through in the shallows, more solid in the deep and wherever it foams.
		float clear = cola ? mix(0.9, 0.62, shallow) : mix(0.84, 0.42, shallow);
		ALPHA = clamp(max(clear + fresnel * 0.25, foam), 0.0, 1.0);
		ALPHA = mix(ALPHA, 0.95, fall_factor);
	}
}
