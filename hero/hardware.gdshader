shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
varying vec3 enamel;
varying float phosphor;
void vertex() {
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
	ALBEDO=comic_albedo(mix(metal,enamel*1.2,phosphor));
}
