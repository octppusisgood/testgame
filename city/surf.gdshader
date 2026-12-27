shader_type canvas_item;
render_mode unshaded;
uniform float clock=0.;
uniform int surface=0;
uniform vec2 mouth=vec2(580.,934.);
varying vec2 land;

void vertex(){
	land=VERTEX;
}

float hash21(vec2 p) {
	vec3 h=fract(p.xyx*vec3(.1031,.1030,.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float field(vec2 p){
	vec2 i=floor(p);
	vec2 u=fract(p);
	u=u*u*(3.-2.*u);
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),u.x),mix(hash21(i+vec2(0.,1.)),hash21(i+vec2(1.)),u.x),u.y);
}

vec3 grass(vec2 p,float grain){
	float big=field(p*.0033);
	float turf=field(p*.017+.2*big);
	float blade=field(p*vec2(.12,.17)+turf*.5);
	float hue=big*.66+turf*.31+blade*.1;
	vec3 c=mix(vec3(.24,.467,.305),vec3(.64,.802,.38),hue);
	c+=vec3(.048,.037,.01)*smoothstep(.555,.60,hue);
	c-=vec3(.026,.043,.016)*(1.-smoothstep(.33,.365,hue));
	c+=vec3(.055,.044,.025)*smoothstep(.68,.78,blade);
	c+=grain*.056;
	return c;
}

vec3 sand(vec2 p,float coast,float grain){
	float valley=field(p*.009);
	float bank=field(vec2(p.x*.013,p.y*.037)+valley*.7);
	float wave=field(vec2(p.x*.023,p.y*.088)+bank*.24);
	float ridge=bank+.27*valley+.12*wave;
	vec3 c=mix(vec3(.905,.718,.457),vec3(1.,.912,.699),.73*valley+.27*bank);
	c+=vec3(.024,.021,.014)*smoothstep(.66,.74,ridge);
	c+=vec3(.032,.029,.02)*smoothstep(.79,.83,ridge);
	c-=vec3(.031,.023,.012)*(1.-smoothstep(.47,.51,ridge));
	float ripple=smoothstep(.67,.72,wave);
	c+=ripple*vec3(.047,.046,.037)*smoothstep(.28,.56,bank);
	c+=grain*.047;
	float wash=1.-smoothstep(.088,.126,coast+.011*sin(.035*p.x)+.035*bank);
	c=mix(c,c*vec3(.886,.888,.922),wash*.91);
	c+=vec3(.04,.042,.042)*wash*smoothstep(.66,.78,wave);
	return c;
}

vec3 ocean(vec2 p,float meters){
	float t=clock;
	vec2 screen_xy=vec2(p.x-p.y,(p.x+p.y)*.74);
	float band=field(vec2(p.x*.007-t*.142,p.y*.016+t*.3));
	float tile=field(screen_xy*vec2(.018,.115)+vec2(t*.24,-t*.81));
	float pool=field(screen_xy*vec2(.009,.028)+vec2(-.12*t,-.29*t)+tile*.26);
	float light=field(screen_xy*vec2(.019,.078)+vec2(-.15*t,-.60*t)+pool*.41);
	float depth=meters+(band-.5)*115.+(pool-.5)*65.;
	vec3 c=mix(vec3(.352,.845,.781),vec3(.025,.674,.761),smoothstep(-40.,315.,depth));
	c=mix(c,vec3(.047,.407,.678),smoothstep(175.,920.,depth));
	c+=(pool-.48)*vec3(.158,.148,.132);
	c+=smoothstep(.655,.69,pool)*vec3(.032,.046,.028);
	c+=smoothstep(.63,.72,tile)*vec3(.04,.077,.056);
	c+=vec3(.19,.209,.16)*smoothstep(.708,.766,light)*smoothstep(.35,.67,tile);
	c+=smoothstep(.797,.871,light+tile*.041)*vec3(.43,.38,.29);
	// The moving foam line retreats inside the collision shoreline.
	float estuary=smoothstep(0.,136.,max(mouth.x-p.x,p.x-mouth.y));
	float pulse=sin(.028*p.x+clock*1.866)+.57*sin(.068*p.x-clock*.89);
	float runup=13.+8.*sin(t*1.6+p.x*.004)+4.4*pulse;
	float front=meters-runup-4.3*tile-6.*band;
	float near_land=1.-smoothstep(0.,7.,front);
	vec3 wet=mix(vec3(.924,.789,.573),vec3(.762,.838,.68),smoothstep(0.,28.,meters));
	c=mix(c,wet,near_land*estuary);
	float phase=meters+.016*p.x+43.*band+15.*tile+28.*t;
	float crest=mod(phase,116.);
	float line=(1.-smoothstep(2.,8.,abs(crest-16.)))*smoothstep(.38,.72,pool+light*.19);
	float white=1.-smoothstep(1.2,8.,abs(front-4.));
	white+=smoothstep(.53,.68,light+tile*.15)*(1.-smoothstep(4.,37.,abs(front-8.)));
	white+=line*(1.-smoothstep(128.,413.,meters));
	c=mix(c,vec3(.948,1.,.977),clamp(white*estuary,0.,1.));
	// Suppress shoreline breakers at the river mouth.
	float plume=(1.-estuary)*(1.-smoothstep(4.,330.,meters));
	c=mix(c,vec3(.14,.535,.652)+.155*(pool-.45)+.14*smoothstep(.67,.77,tile),plume*.86);
	return c;
}

void fragment(){
	vec2 p=land;
	float grain=hash21(floor(p*.74))-.5;
	if(surface==0){
		float plume=COLOR.b>.5?smoothstep(.0,.93,COLOR.g):1.;
		COLOR=vec4(ocean(p,COLOR.r*2500.),plume);
	}else if(surface==1){
		COLOR=vec4(grass(p,grain),1.);
	}else{
		COLOR=vec4(sand(p,1.-COLOR.r,grain),1.);
	}
}
