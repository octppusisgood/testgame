shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform bool auxiliary=false;
#include "res://tools/battle_damage.gdshaderinc"
varying vec3 world;
uniform vec2 travel=vec2(0.);
varying vec3 local_coord;

void vertex(){
	if (UV2.y>0.) {
		float offset=(chassis.z==12.||chassis.z==13.)?.055:0.;
		vec2 axle=UV2+vec2(0.,offset);
		float roll=-(VERTEX.z<0.?travel.x:travel.y)/UV2.y;
		float c=cos(roll), s=sin(roll);
		mat2 spin=mat2(vec2(c,s),vec2(-s,c));
		VERTEX.xy=axle+spin*(VERTEX.xy-axle);
		NORMAL.xy=spin*NORMAL.xy;
	}
	local_coord=VERTEX;
	if(stage>0.) {
		panel_pos=VERTEX;
		panel_normal=NORMAL;
		VERTEX=buckle(VERTEX);
	}
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

#include "res://hero/palette.gdshaderinc"
void fragment(){
	// Opaque highlights and open glass share one depth pass with the ink layer.
	if (UV2.y< -1.5) {
		if (local_coord.x>(chassis.z==20.?1.142:2.033)&&local_coord.y>1.16) discard;
	} else if (UV2.y< -.5) {
		float shine=fract(dot(local_coord,vec3(.65,.58,.84)));
		if ((shine>.155&&abs(shine-.218)>.014)||stage>2.5) discard;
	}
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.) n=-n;
	vec3 sun=normalize(vec3(-.62,.94,.45));
	float ndl=dot(n,sun);
	float edge=1.-clamp(n.z,0.,1.);
	float lighting=.63+.12*smoothstep(-.46,-.36,ndl)+.20*smoothstep(-.10,.02,ndl)+.18*smoothstep(.47,.53,ndl);
	vec3 shade=mix(vec3(.85,.91,1.06),vec3(1.04,1.025,.973),smoothstep(-.38,.8,ndl));
	vec3 c=COLOR.rgb*lighting*shade;
	float gloss=pow(max(0.,dot(n,normalize(sun+VIEW))),14.);
	float gg=pow(edge,2.);
	float h=UV.y;
	float paint=UV.x;
	c+=.18*vec3(1.,.975,.904)*smoothstep(.21,.88,gloss)+.068*vec3(.6,.77,1.)*gg;
	c*=.77+.23*smoothstep(0.,.97,h);
	if(paint>.5&&paint<1.5) {
		float panel=world.x*.8+world.z*.34+world.y*.43;
		float streak=abs(fract(panel*.68)-.48);
		vec3 t=mix(vec3(.055,.108,.203),vec3(.33,.64,.82),clamp(.16+.48*ndl+.15*n.y+.24*h,0.,1.));
		t*=.79+.25*smoothstep(.18,.53,fract(h*.98+.12));
		t+=vec3(.15,.205,.23)*smoothstep(.32,.33,streak);
		t+=vec3(.38,.38,.34)*(1.-smoothstep(.014,.021,abs(streak-.264)));
		t+=vec3(.11,.16,.19)*step(.5,edge);
		c=t;
	}
	if(paint>1.5&&paint<2.5) c=COLOR.rgb*1.13+.05;
	if(paint>2.5&&paint<3.5) c=COLOR.rgb*mix(.62,1.23,smoothstep(.08,.24,n.y))+.12*gloss;
	if(paint>3.5) c=COLOR.rgb*(.83+.19*lighting);
	if(stage>0.) c=scar(c,paint,panel_pos,panel_normal);
	if(auxiliary) c=vec3(n.xy*.5+.5,clamp(.5+(VERTEX.z+20.)*.066,.03,.97));
	ALBEDO=comic_albedo(c);
}
