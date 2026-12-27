extends RefCounted
## Coordinates are in metres. Cab floor starts at the door belt line.
static func seats(m,a:float,b:float,w:float,h:float,rise:float,paint:Color,heli:=false):
	var x:=minf(b-.48,(a+b)*.5)
	var dashboard:=b+.026
	var trim:=paint.lerp(Color("293749"),.58)
	var y:=h+.11
	var width:=w*.51
	m.box((a+b)*.5,h+.037,0.,b-a,.076,1.57*w,m.DARK,.047,.009)
	m.box(dashboard,y,0.,.28,.143,1.57*w,m.RUBBER,.053,.04)
	m.box(dashboard-.117,y+.034,0.,.031,.083,w*.36,m.SKY,.009,.007,m.LAMP)
	m.rod(dashboard-.111,y+.037,-width,dashboard-.286,y+.14,-width,.026,m.STEEL)
	var hub:=Vector3(dashboard-.286,y+.14,-width)
	for n in 12:
		var r:=minf(.14,rise*.285)
		var u:=TAU*n/12.
		var v:=TAU*(n+1)/12.
		var p:=hub+Vector3(sin(u)*.24,sin(u),cos(u))*r
		m.tube(p,hub+Vector3(sin(v)*.24,sin(v),cos(v))*r,.018,m.VOID,5)
		if n%4==0: m.tube(p,hub,.012,m.STEEL,5)
	for side in [-1.,1.]:
		var z:float=width*side
		m.box(x,h+rise*.31,z,.178,rise*.597,w*.51,trim,.057,.029)
		m.box(x-.018,h+rise*.694,z,.156,rise*.239,w*.32,m.RUBBER,.048,.034)
		m.rod(x+.101,h+.082,z-.143*side,x+.088,h+rise*.546,z+.165*side,.033,m.STEEL,6)
		m.box(dashboard-.07,y+.087,z,.145,.074,w*.294,m.VOID,.019,.014)
		for j in 3:
			m.box(dashboard-.144,y+.092,z+.073*(j-1),.014,.036,.041,m.SKY if j!=2 else m.AMBER,.003,.002,m.LAMP)
		if heli:
			m.rod(x,h+rise*.92,z,x+.28,h+rise*.92,z,.047,m.RUBBER,6)
	if b-a>1.39:
		m.box(a+.147,h+rise*.266,0.,.146,rise*.501,w*1.39,trim,.051,.027)
		for k in [-1.,1.]:
			m.box(a+.141,h+rise*.57,k*width,.127,rise*.21,w*.278,m.DARK,.046,.028)

static func hatch(m,x:float,y:float,z:float,paint:Color):
	# Armoured vehicles have a recessed command well under an upright lid.
	var base:=Vector3(x,y,z)
	m.tube(base,base+Vector3.UP*.053,.279,m.STEEL,14)
	m.tube(base+Vector3.UP*.048,base+Vector3.UP*.058,.243,m.VOID,14)
	m.tube(base+Vector3(-.274,.236,0.),base+Vector3(-.211,.22,0.),.244,paint,14)
	m.tube(base+Vector3(-.21,.22,0.),base+Vector3(-.196,.216,0.),.17,m.DARK,14)
	m.box(x+.137,y+.094,z,.067,.08,.237,m.DARK)
	m.box(x+.103,y+.11,z,.009,.032,.142,m.SKY,.002,.002,m.LAMP)
	for k in [-1.,1.]:
		m.rod(x+.04,y+.057,z+.155*k,x+.017,y+.151,z+.155*k,.026,m.STEEL,6)

