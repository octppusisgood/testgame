shader_type canvas_item;
render_mode unshaded;
uniform float clock=0.;
varying vec2 land;
void vertex(){
	land=VERTEX;
}
float noise(vec2 c) {
	vec3 p=fract(c.xyx*vec3(.0973,.1089,.119));
	p+=dot(p,p.yzx+26.13);
	return fract((p.x+p.y)*p.z);
}
float soft(vec2 uv) {
	vec2 b=floor(uv), u=smoothstep(vec2(0.),vec2(1.),fract(uv));
	return mix(mix(noise(b),noise(b+vec2(1.,0.)),u.x),mix(noise(b+vec2(0.,1.)),noise(b+vec2(1.)),u.x),u.y);
}
void fragment(){
	float t=clock;
	vec2 banks=COLOR.rg;
	float edge=min(banks.x,1.-banks.x);
	float deck=min(banks.y,1.-banks.y)/max(fwidth(banks.y),.000001);
	vec2 p=vec2(land.x-land.y,(land.x+land.y)*.75);
	float crest=soft(vec2(p.x*.016+t*.16,p.y*.125-t*.88));
	float wave=soft(vec2(p.x*.025,p.y*.044-t*.34)+crest*.84);
	float ripples=soft(vec2(p.x*.006-t*.07,p.y*.044-t*.42)+vec2(crest*.08,wave*.33));
	vec3 c=mix(vec3(.09,.447,.59),vec3(.22,.73,.75),.4+.42*wave+.11*cos(land.x*.021));
	c+=vec3(.06,.10,.065)*smoothstep(.56,.72,ripples);
	c+=vec3(.15,.18,.13)*smoothstep(.707,.79,crest);
	c+=vec3(.48,.46,.38)*smoothstep(.81,.91,wave+max(.0,ripples-.58)*.3);
	c+=vec3(.12,.086,.026)*smoothstep(.60,.75,ripples)*smoothstep(.50,.86,crest);
	c=mix(c,vec3(.058,.204,.31),.65*(1.-smoothstep(.015,.16,edge+crest*.034)));
	c=mix(c,vec3(.055,.17,.24),.70*(1.-smoothstep(1.,21.,deck+wave*7.)));
	float foam=1.-smoothstep(.0,.006,abs(edge-(.023+.011*wave)));
	c+=foam*vec3(.16,.31,.28)*smoothstep(.31,.63,ripples);
	float quays=1.-smoothstep(.002,.009,edge);
	c=mix(c,vec3(.114,.191,.233),quays);
	COLOR=vec4(c,1.);
}
