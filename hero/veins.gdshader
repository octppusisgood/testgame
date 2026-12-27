shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
uniform float level;
varying vec3 enamel;
varying float phosphor;
varying vec3 local;
void vertex(){
	local = VERTEX;
	enamel = vec3(UV, UV2.x);
	phosphor = UV2.y;
}
#include "res://hero/palette.gdshaderinc"
void fragment(){
	vec3 n=normalize(NORMAL);
	vec3 key=normalize(vec3(-.37,.82,.54));
	float l=dot(n,key);
	float rim=pow(1.-clamp(n.z,0.,1.),3.);
	float shine=smoothstep(.9,.965,dot(n,normalize(VIEW+key)));
	vec3 shade=mix(vec3(.43,.46,.59),vec3(.76,.8,.88),smoothstep(-.21,-.18,l));
	shade=mix(shade,vec3(1.04,1.05,1.08),smoothstep(.26,.29,l));
	shade+=.12*smoothstep(.75,.81,l);
	vec3 metal=enamel*shade+vec3(.13,.14,.16)*shine+vec3(.08,.12,.17)*rim*max(0.,n.y);
	vec3 base=mix(metal,enamel*1.2,phosphor);
	// Angular, continuous seams in the original local coordinates, including moving parts.
	vec2 uv=vec2(local.z,local.y+abs(local.x)*.51);
	float bend=abs(fract(uv.x*13.+uv.y*3.)-.5);
	float vein=abs(fract(uv.y*9.5 + uv.x*2. + bend*.74 + abs(fract(uv.x*28.)-.5)*.31)-.5);
	float pulse=.5+.5*cos(uv.x*23.-TIME*2.7);
	float mask=1.-smoothstep(.022*level,.035*level,vein);
	float front=abs(local.z-.025)+.028*cos(uv.y*160.+uv.x*25.);
	float covered=1.-smoothstep(.05,.11,front-(level-1.)*(level-1.)*.081);
	vec3 shell=mix(vec3(.048,.056,.17),vec3(.31,.14,.51),bend*1.6)*shade+rim*vec3(.14,.16,.28);
	shell+=vec3(.19,.35,.38)*shine;
	vec3 light=mix(vec3(.16,.98,.96),vec3(.88,.39,1.),(.5+.5*sin(uv.x*29.))*level*.25);
	vec3 patina=mix(base,shell,.152*level+.138);
	ALBEDO=comic_albedo(mix(base,mix(patina,light*(.76+.39*pulse),mask),covered));
}

