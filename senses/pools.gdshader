shader_type canvas_item;
render_mode unshaded, blend_add;

// World-space coordinates oriented along each emitter's forward direction.
// RGB carries the spectrum and intensity. Alpha carries the cutoff cosine.
void fragment() {
	vec2 q=UV*2.0-1.0;
	float d=length(q);
	float edge=COLOR.a;
	float t=1.0-smoothstep(0.0,1.0,d);
	if (edge>0.1) {
		t*=smoothstep(edge,mix(edge,1.0,0.46),q.x/max(0.00001,d));
		// A suspended light first grazes the pavement a few steps ahead.
		t*=mix(0.25,1.0,smoothstep(0.0,.22,d));
	}
	COLOR=vec4(COLOR.rgb*t,1.0);
}
