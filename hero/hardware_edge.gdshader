shader_type spatial;
render_mode unshaded,cull_front,shadows_disabled,fog_disabled;
void vertex(){VERTEX+=NORMAL*.00125;}
#include "res://hero/palette.gdshaderinc"
void fragment(){ALBEDO=comic_albedo(vec3(.034,.051,.095));}
