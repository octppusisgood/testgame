shader_type canvas_item;
render_mode unshaded;
uniform sampler2D normals:filter_nearest;
void fragment(){
	vec4 base=texture(TEXTURE,UV);
	vec3 center=texture(normals,UV).rgb;
	float border=0.;
	float outline=0.;
	float crease=0.;
	float depth=0.;
	float edge=0.;
	for(int i=0;i<8;i++){
		float a=float(i)*.785398163;
		vec2 d=vec2(cos(a),sin(a));
		vec2 p=UV+d*TEXTURE_PIXEL_SIZE*2.8;
		vec4 color=texture(TEXTURE,p);
		vec3 normal=texture(normals,p).rgb;
		border=max(border,color.a);
		outline=max(outline,1.-color.a);
		vec3 n=texture(normals,UV+d*TEXTURE_PIXEL_SIZE*1.62).rgb;
		crease=max(crease,length(n.xy-center.xy));
		depth=max(depth,normal.z-center.z);
		edge=max(edge,length(texture(TEXTURE,UV+d*TEXTURE_PIXEL_SIZE*1.4).rgb-base.rgb));
	}
	vec3 dark=vec3(.034,.064,.117);
	float line=max(.52*smoothstep(.3,.51,crease),.86*smoothstep(.014,.048,depth));
	line=max(line,.38*smoothstep(.31,.68,edge));
	line=max(line,smoothstep(.28,.88,outline)*.65);
	vec3 result=mix(base.rgb,dark,line);
	COLOR=vec4(result,max(base.a,border));
}
