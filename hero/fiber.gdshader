shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled,fog_disabled;
uniform bool rim_ink = false;
uniform float blink = 0.;
varying float material_id;
varying vec3 pigment;
void vertex(){
    material_id=round(COLOR.a*255.);
    pigment=COLOR.rgb;
    if(material_id==7. || material_id==8.) {
        float original=VERTEX.y;
        float lid=-.046 + .7*abs(VERTEX.x*VERTEX.x);
        VERTEX.y=mix(original,lid+(original+.033)*(material_id==8.?.112:.002),blink);
        VERTEX.z+=.115*(VERTEX.y-original);
    }
}
#include "res://hero/palette.gdshaderinc"
void fragment(){
    vec3 n=normalize(NORMAL);
    if(dot(n,VIEW)<0.) n=-n;
    vec3 key=normalize(vec3(-.42,.80,.52));
    float l=dot(n,key);
    float g=dot(n,normalize(key+VIEW));
    float edge=1.-clamp(n.z,0.,1.);
    float rim=smoothstep(.59,.95,edge)*smoothstep(-.26,.04,n.y+n.x*.8);
    vec3 c=pigment;
    vec3 tone=mix(vec3(.46,.45,.57),vec3(.75,.73,.77),smoothstep(-.18,-.135,l));
    tone=mix(tone,vec3(1.01,1.,1.),smoothstep(.25,.285,l));
    tone+=vec3(.095,.086,.08)*smoothstep(.76,.79,l);
    vec3 final_color=c*tone+.16*rim*vec3(.74,.86,1.);
    int k=int(material_id+.5);
    if(k==1){
        final_color=c*mix(vec3(.98,.72,.69),vec3(1.01,.995,.98),smoothstep(-.20,-.12,l));
        final_color+=.035*smoothstep(.80,.85,l);
    }
    if(k==2){
        float streak=1.-smoothstep(.022,.05,abs(n.y-.39+.065*sin(n.x*11.)));
        final_color=c*tone+vec3(.08,.09,.15)*smoothstep(.90,.922,g)+vec3(.19,.22,.32)*streak*smoothstep(.33,.81,l)+rim*.168;
    }
    if(k==3) final_color+=.18*smoothstep(.904,.923,g)+.17*smoothstep(.97,.985,g)+.04*edge;
    if(k==4 || k==7 || k==8) final_color=c;
    if(k==5){
        vec3 s=mix(vec3(.60,.36,.39),vec3(.92,.68,.51),smoothstep(-.22,-.17,l));
        s=mix(s,vec3(1.03,1.02,.97),smoothstep(.24,.3,l));
        final_color=c*s+vec3(.08,.10,.16)*smoothstep(.77,.8,l)+vec3(.4,.32,.23)*rim;
    }
    if(k==6) final_color=c*tone+vec3(.18,.1,.1)*smoothstep(.80,.86,g);
    if(rim_ink && k!=4 && k<7) final_color=mix(final_color,vec3(.047,.054,.103),smoothstep(.84,.96,edge));
    ALBEDO=comic_albedo(clamp(final_color,0.,1.));
}
