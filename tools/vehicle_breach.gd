extends RefCounted
## Additional broken geometry in the same local coordinates as vehicle_mesh.
const Fleet=preload("res://city/fleet.gd")
const DARK=Color("121a29")
const EDGE=Color("96a5b2")
const INNER=Color("354453")

static func plate(m,a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
	m.face(a,b,c,d,col,Vector3(0,.7,0),5.)
	m.tube(b,c,.019,EDGE,5)

static func add(m,id:int,k:int):
	var l:float=Fleet.BODY[id]*.5
	var w:float=Fleet.BEAM[id]*.5
	var hood=id<=7 or id==16
	var tracked=id==12 or id==13
	var heli=id>=20
	var height:float=[.951,.842,.951,.951,1.12,.951,1.077,1.077,1.38,1.38,1.38,1.38,1.37,1.2,1.35,1.38,1.12,1.35,1.47,1.38,2.17,2.93][id]
	var u:=.745*l if hood else (-.76*l if tracked else (.17 if heli else -.46*l))
	var skin:Color=m.paint if k<4 else INNER
	var lifted:float=[0.,.19,.47,.77,.69][k]
	# Exposed engine block and a buckled, split hood.
	if hood or tracked or heli:
		var length:=.53 if id in [6,7] else l*.378
		if heli: length=1.26
		if tracked: length=1.17
		var base=u-length*.46
		m.box(u,height+.035,.0,length,.063,w*1.42,DARK,.04)
		for j in 6:
			m.box(base+length*(.1+j*.13),height+.085,.035,length*.069,.06,w*.89,INNER if j%2 else EDGE)
		for s in [-1.,1.]:
			var a=Vector3(base,height+.093,s*w*.736)
			var b=Vector3(base+length*.79,height+lifted*(.83 if s>0 else 1.23),s*w*.68)
			var c=Vector3(base+length*(.56 if s>0 else .78),height+lifted*(1.1 if s>0 else .72),s*.16)
			var d=Vector3(base,height+.075,s*.027)
			plate(m,a,b,c,d,skin)
			m.tube(a,b,.016,EDGE,5)
			m.tube(d,c,.026,DARK,5)
			if k>=2: m.tube(a.lerp(b,.83),Vector3(base+length*.64,height+.077,s*w*.643),.022,EDGE,6)
	# Hinged metal flaps and hanging side armour, with a visible inner frame.
	var h:=height*.72 if hood else 1.19
	if heli: h=1.37
	if id==6 or (id>=8 and id<=11): h=1.72
	var xx:float=-.96 if id==6 or (id>=8 and id<=11) else l*.12
	for sign_z in [-1.,1.]:
		var side:float=w*sign_z
		var away:float=(.081 if k==1 else .279 if k==2 else .447)*sign_z
		var root=Vector3(xx+.263,h+.16,side)
		var flap=root+Vector3(-.62,-.043*k,away)
		plate(m,root,flap,flap+Vector3(.164,-.24-.035*k,away*.4),root+Vector3(-.02,-.287,0),skin)
		if k>=2:
			m.tube(root,flap,.032,INNER,6)
			m.tube(root-Vector3(.028,.26,0),flap+Vector3(-.122,-.326,away*.53),.022,EDGE,5)
			# The cable follows the torn door, retaining two chassis anchors
			# until severe damage snaps the forward end.
			var wire=Color("ef702d") if k<4 else DARK
			var joint=root+Vector3(-.13,-.31,away*.9)
			var loop=joint+Vector3(-.21,-.095*k,.055*sign_z)
			var tip=loop+Vector3(-.181,.19 if k==2 else -.114,-.065*sign_z)
			m.tube(root-Vector3(0.,.08,0.),joint,.025,DARK,6)
			m.tube(joint,loop,.021,wire,6)
			m.tube(loop,tip,.021,wire,6)
			if k>=3:
				m.tube(tip,tip+Vector3(-.023,-.078,.032*sign_z),.025,EDGE,5)
				m.tube(flap,flap+Vector3(-.04,-.368,.129*sign_z),.032,DARK,6)
	if not (tracked or heli):
		var low:=.39 if hood else .67
		var anchor=Vector3(l+.01,low,-w*.78)
		var mid=Vector3(l+.163,low-.057*k,.02)
		var end=Vector3(l+.17,.16+.06*(4-k),w*.66)
		m.tube(anchor,mid,.075,INNER,6)
		m.tube(mid,end,.083,EDGE,6)
		if k>=2:
			m.tube(mid,Vector3(l-.139,.24,w*.12),.055,DARK,5)
			m.tube(end,Vector3(l-.11,low+.07,w*.9),.03,INNER,5)
	if k==4:
		# Torn roof ribs on an open, collapsed shell.
		for j in 3:
			var at=Vector3(-l*(.15+.141*j),height+.04,w*(.68-.49*j))
			plate(m,at,at+Vector3(-.18,1.12+j*.223,.16),at+Vector3(.23,.74,.121),at+Vector3(.35,0,.02),INNER)

