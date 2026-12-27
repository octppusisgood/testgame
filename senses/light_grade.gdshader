shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_nearest;
uniform float day = 1.0;
uniform float sunset = 0.0;
uniform float clouds = 0.0;
uniform float rain = 0.0;

// Keep the original ink and contact shadows under the light. A single
// screen sample is graded against the lower resolution visibility buffer.
void fragment() {
	vec3 raw=textureLod(scene,SCREEN_UV,0.0).rgb;
	vec2 uv=UV;
	vec3 lit=textureLod(TEXTURE,uv,0.0).rgb;
	float energy=max(lit.x,max(lit.y,lit.z));
	vec3 night=vec3(0.33,0.44,0.64)-rain*vec3(0.032,0.04,0.063);
	vec3 daylight=vec3(1.0,1.0,1.0)-clouds*vec3(0.17,0.14,0.10);
	vec3 sky=mix(night,daylight,day)+sunset*vec3(0.23,0.038,-0.117);
	vec3 air=mix(vec3(0.015,0.032,0.073),vec3(0.),day)+clouds*vec3(0.014,0.024,0.031);
	vec3 base=raw*sky+air*(1.0-raw);
	vec3 flood=raw*(0.5*lit+0.62)+lit*vec3(.22,.19,.15);
	vec3 color=mix(base,flood,clamp(energy*1.16,0.0,1.0)*(1.0-day*0.82));
	color+=lit*mix(0.115,0.058,day)*sqrt(max(raw,vec3(0.0)));
	// Keep bright projectiles and small luminous details readable by night.
	float peak=max(raw.r,max(raw.g,raw.b));
	float chroma=peak-min(raw.r,min(raw.g,raw.b));
	color=mix(color,max(color,raw),smoothstep(.78,1.0,peak)*(.20+.58*chroma)*(1.0-day));
	vec2 v=(UV-.5)*vec2(1.,.87);
	color*=1.0-smoothstep(.12,.47,dot(v,v))*(1.0-day)*.19;
	color+=rain*lit*vec3(.030,.05,.066);
	COLOR=vec4(color,1.0);
}
