shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
varying vec3 crystal;
varying float along;
void vertex(){
	crystal=vec3(UV,UV2.x);
	along=VERTEX.z;
}
#include "res://hero/palette.gdshaderinc"
void fragment(){
	float pulse=.89+.11*sin(TIME*3.-along*21.);
	ALBEDO=comic_albedo(crystal*mix(1.,pulse,step(.68,crystal.g)));
}

