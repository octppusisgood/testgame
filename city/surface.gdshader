shader_type canvas_item;
render_mode unshaded;
varying vec2 tile;
void vertex() {
	tile=VERTEX;
}
float seed(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.11369,.13787,.10989));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
void fragment(){
	float fleck=seed(floor(tile*.71))-.5;
	float patch=seed(floor(tile*.14))-.5;
	float grain=(fleck*.042+patch*.011);
	float mask=1.0-smoothstep(.32,.8,COLOR.b);
	COLOR.rgb+=grain*(.5+mask);
	COLOR.rgb*=vec3(1.01,1.001,.993)+.013*sin(dot(tile,vec2(.003,.0015)));
}
