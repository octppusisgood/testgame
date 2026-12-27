extends RefCounted
## Forward travel, rise, attack recoil and number of pulses per windup.
## Keep hit positions on the sprite, with the original feet fixed for aim assist.
const TRACK=[
	Vector4(.11,.19,.15,1),Vector4(-.09,.24,.16,3),Vector4(.27,.08,.23,2),
	Vector4(.18,.13,.32,2),Vector4(.09,-.09,.26,4),Vector4(-.21,.07,.18,1),
	Vector4(-.08,.16,.15,3),Vector4(.05,.14,.24,3),Vector4(.24,-.04,.19,1),
	Vector4(.27,-.12,.28,4),Vector4(-.15,-.06,.15,2),Vector4(.22,.04,.17,2),
	Vector4(-.24,.18,.24,2),Vector4(.21,.24,.18,5),Vector4(.22,-.06,.27,1),
	Vector4(.23,.09,.28,4),Vector4(-.15,.08,.12,5),Vector4(.21,.15,.25,3),
	Vector4(-.13,.21,.13,1),Vector4(.05,.15,.08,2),Vector4(-.07,.09,.11,3)]
static func move(u,dir:Vector2,h:float,tick:float)->Vector2:
	var i:int=u.species
	var track:Vector4=TRACK[i-6]
	var distance:=minf(h,127.)
	if u.attack>0:
		var a:=clampf(1.-(u.attack-tick)/.28,0.,1.)
		return distance*(dir*track.z*sin(sqrt(a)*PI)+Vector2.UP*track.y*sin(a*TAU)*.51)
	if u.flash>0:
		return -dir*distance*.073*clampf((u.flash-tick)/.09,0.,1.)
	if u.cast>0 or u.feeding>0:
		var t:=clampf(1.-(u.cast-tick)/maxf(u.wind,.01),0.,1.)
		var surge:=smoothstep(.76,1.,t)
		var load:=smoothstep(0.,.43,t)*(1.-surge)
		var pulse:=sin(t*TAU*track.w)
		return distance*(dir*track.x*(surge-load*.54)+Vector2.UP*track.y*(load*(.81+.19*pulse)-surge*.18))
	if i in [6,7,12,13,18,19,24,25,26]:
		return Vector2.UP*distance*(.03+.026*sin(u.step*1.45))
	return Vector2.UP*distance*.031*absf(sin(u.step*PI*.5))

