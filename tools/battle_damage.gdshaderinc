// Offline only. All fracture coordinates are in unrotated vehicle space.
uniform float stage=0.;
uniform vec3 chassis=vec3(2.,1.,0.);
varying vec3 panel_pos;
varying vec3 panel_normal;

float grit(vec2 a){
	vec3 b=fract(vec3(a.xyx)*vec3(.1031,.103,.0973));
	b+=dot(b,b.yzx+33.33);
	return fract((b.x+b.y)*b.z);
}
float scuff(vec2 a){
	vec2 id=floor(a);
	vec2 f=fract(a);
	return mix(mix(grit(id),grit(id+vec2(1,0)),f.x),mix(grit(id+vec2(0,1)),grit(id+1.),f.x),f.y);
}
vec3 buckle(vec3 p){
	float id=chassis.z;
	float u=p.x/chassis.x;
	float v=p.z/chassis.y;
	float front=smoothstep(.44,1.,u);
	float ceiling=smoothstep(.46,1.65,p.y);
	float sign_z=mod(id,2.)<1.?1.:-1.;
	float crush=max(0.,stage-1.);
	float wreck=step(3.5,stage);
	float fold=sin(p.x*6.7+v*2.+id)*.055+cos(p.z*9.3-p.x)*.04;
	p.x-=front*crush*(.083+.034*sign_z*v)+ceiling*wreck*.29;
	p.z+=sign_z*(front*.046*crush+ceiling*wreck*.147);
	p.y-=smoothstep(.28,.93,p.y)*(.065*front*crush+ceiling*max(0.,crush-1.)*.072);
	p.y+=fold*(front+ceiling*.53)*crush*.49;
	p.y*=1.-wreck*(.245+.21*ceiling+.087*sin(p.x*2.1+v+id));
	p.y+=wreck*(fold*.86+.072*v)*smoothstep(.12,.38,p.y);
	if(id>=20. && p.x< -1.5) p.y*=1.-.61*wreck*smoothstep(1.5,4.,-p.x);
	if((id==12. || id==13.) && u>.5 && p.y>.85) p.y-=wreck*.73*(u-.5);
	return p;
}
// A torn panel has a black opening, a bent return and a thin bright lip.
// Use object space, so all eight drawings share the same broken edges.
float tear(vec2 a) {
	float theta=atan(a.y,a.x);
	return length(a)+.116*sin(7.*theta)+.09*sin(12.*theta+.56)+.068*cos(19.*theta);
}
vec3 scar(vec3 c,float finish,vec3 p,vec3 normal){
	vec3 n=abs(normal);
	vec2 q=n.y>max(n.x,n.z)?p.xz:n.x>n.z?p.zy:p.xy;
	float rough=scuff(q*5.)*.64+scuff(q*14.)*.36;
	float id=chassis.z;
	float u=p.x/chassis.x;
	float v=p.z/chassis.y;
	vec3 black=vec3(.038,.052,.081);
	vec3 steel=vec3(.72,.81,.86);
	if(finish>.5 && finish<1.5){
		vec2 a=vec2(p.z-.24,p.y-1.22);
		if(n.z>n.x) a=vec2(p.x-.48,p.y-1.23);
		if(id>5.5 && id!=16.) a.y-=.42;
		if(id>=8. && id<=11.) a.x+=n.z>n.x?-1.9:0.;
		float d=tear(a*3.1);
		float radial=abs(sin(atan(a.y,a.x)*5.+.25*sin(length(a)*17.)));
		if(stage>=3.5 || d<stage*.58-.29 || (stage>1.5 && rough<.16*stage)) return black;
		if(radial<.1/max(.24,length(a)) && d<stage*.75+.79 || (d<1.04 && d>.93)) return vec3(.83,.95,1.);
		return c*(1.-stage*.09);
	}
	if(finish>1.5 && finish<2.5 && (stage>=2. || v>.15 && u>.65)) return black;
	float h=id>=8. && id!=16.?1.1:.685;
	vec2 side=vec2(p.x-.12*chassis.x,p.y-h);
	if(id>=20.) side=vec2(p.x-.33,p.y-1.32);
	if(id==6. || (id>=8. && id<=11.)) side=vec2(p.x+.96,p.y-1.77);
	float gap=tear(side/vec2(.61,.397))+.52*(1.-abs(v));
	gap=min(gap,tear(vec2((v+.34)*2.6,(p.y-h)*2.75))+4.8*(1.-abs(u)));
	gap=min(gap,tear(vec2((u-.65)*5.2,(v-.16)*2.83))+max(0.,1.-p.y)*1.16);
	if(stage>=3.5){
		float luma=dot(c,vec3(.23,.6,.17));
		c=mix(black,vec3(.405,.456,.54),luma)*(.91+.13*sin(2.*p.x));
		if(rough<.29) c*=.61;
	} else {
		c*=1.-.32*smoothstep(1.,1.41,rough+stage*.17);
	}
	float hole=gap-(stage*.41-.057);
	if(p.y>.33 && finish<4.5){
		if(hole<-.14) return black;
		if(hole<.015) return vec3(.16,.195,.235);
		if(hole<.084) return steel;
		if(hole<.205) c*=.52;
	}
	return c;
}
