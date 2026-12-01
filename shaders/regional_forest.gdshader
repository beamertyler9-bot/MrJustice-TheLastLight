shader_type spatial;
render_mode cull_disabled;
uniform sampler2D albedo_atlas:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D normal_atlas:source_color,filter_linear_mipmap,repeat_disable;
uniform float forest_range=1780.0;
uniform float glow=0.0;
uniform bool unlit=false;
varying float range_fade;
varying vec2 tree_root;
varying vec2 view_uv;
varying vec3 card_right;
varying vec3 card_up;
varying vec3 card_forward;
void vertex(){
	tree_root=MODEL_MATRIX[3].xz;
	vec3 center=(MODEL_MATRIX*vec4(0.0,0.5,0.0,1.0)).xyz;
	vec3 offset=CAMERA_POSITION_WORLD-center;
	float horizontal=length(offset.xz);
	vec2 heading=horizontal>.001?offset.xz/horizontal:vec2(0.0,1.0);
	float pitch=clamp(offset.y/max(horizontal,1.0),-.6,1.5)*.72;
	vec3 facing=normalize(vec3(heading.x,pitch,heading.y));
	vec3 right=vec3(heading.y,0.0,-heading.x);
	vec3 up=normalize(cross(facing,right));
	float size=length(MODEL_MATRIX[1].xyz);
	range_fade=smoothstep(forest_range*0.89,forest_range,horizontal);
	vec3 world_point=center+right*VERTEX.x*size+up*(VERTEX.y-.5)*size;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world_point,1.0);
	if (horizontal >= forest_range) {
		POSITION=vec4(2.0,2.0,2.0,1.0);
	}
	// Keep the same silhouette as the tree turns to face the camera.
	float seed=fract(sin(dot(floor(tree_root),vec2(12.9898,78.233)))*43758.5453);
	float frame=floor(seed*4.0);
	float inset=2.0/float(textureSize(albedo_atlas,0).x);
	view_uv=vec2(mix(frame*0.25+inset,(frame+1.0)*0.25-inset,UV.x),UV.y);
	card_right=(VIEW_MATRIX*vec4(right,0.0)).xyz;
	card_up=(VIEW_MATRIX*vec4(up,0.0)).xyz;
	card_forward=(VIEW_MATRIX*vec4(facing,0.0)).xyz;
}
void fragment(){
	vec4 base=texture(albedo_atlas,view_uv);
	if(base.a<mix(.5,1.001,range_fade)){discard;}
	float far_detail = distance(CAMERA_POSITION_WORLD.xz, tree_root);
	vec3 n = vec3(0.0,.60,.80);
	if (far_detail < 1050.0) {
		n = mix(texture(normal_atlas,view_uv).rgb*2.0-1.0,n,smoothstep(750.0,1050.0,far_detail));
	}
	NORMAL=normalize(card_right*n.x+card_up*n.y+card_forward*n.z);
	ALBEDO=unlit?vec3(0.0):base.rgb;ROUGHNESS=0.9;SPECULAR=0.05;EMISSION=base.rgb*(glow+(unlit?1.0:0.0));
}
void light(){
	float facing=max(dot(NORMAL,LIGHT),0.0);
	float bands=0.18+smoothstep(0.13,0.32,facing)*0.36+smoothstep(0.57,0.78,facing)*0.46;
	DIFFUSE_LIGHT+=mix(vec3(0.44,0.50,0.57),vec3(1.0),bands)*bands*LIGHT_COLOR*ATTENUATION/PI;
}
