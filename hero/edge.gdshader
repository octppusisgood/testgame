shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled,fog_disabled;
varying float inked;
void vertex(){
    float k=round(COLOR.a*255.);
    inked=(k==4. || k==7. || k==8.)?0.:1.;
    float width=k==1.?.002:k==4.?0.:k==3.?.002:k==2.?.0026:.0048;
    VERTEX+=NORMAL*width;
}
#include "res://hero/palette.gdshaderinc"
void fragment(){ if(inked<.5) discard; ALBEDO=comic_albedo(vec3(.047,.054,.103)); }
