extends RefCounted
## Original 3D source for the eight-view comic vehicle library. Units are
## metres. +X points to the nose, +Y is up, +Z is the right-hand door.
const RUBBER=Color("1e2432")
const DARK=Color("29354a")
const VOID=Color("101728")
const SILVER=Color("bac7d2")
const STEEL=Color("73889d")
const WHITE=Color("f0f4f5")
const GLASS=Color("366186")
const SKY=Color("8ed2ee")
const RED=Color("f23240")
const TAIL=Color("fb1836")
const AMBER=Color("ffad21")
const BULB=Color("fff5c1")
const BLUE=Color("135bcb")
const OLIVE=Color("62816d")
const SAND=Color("baa078")
const SIDES=[-1.,1.]
const PAINT=0.
const WINDOW=1.
const LAMP=2.
const CHROME=3.
const FLAT=4.
var verts:=PackedVector3Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var uvs:=PackedVector2Array()
# UV2.y is a positive tyre radius for rotating parts, 0 for fixed bodywork,
# -1 for cockpit glass and -2 for the cut-away part of a helicopter.
var motion_uv:=PackedVector2Array()
var pivot:=Vector2.ZERO
const Cabin=preload("res://tools/vehicle_interior.gd")
var idx:=PackedInt32Array()
var paint:=Color.WHITE
var model:=0

func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color,center:Vector3,finish:=PAINT):
	var normal=(b-a).cross(c-a).normalized()
	if normal==Vector3.ZERO: return
	if normal.dot(a-center)<0.: normal=-normal
	var base=verts.size()
	var quad=c!=d
	for p in ([a,b,c,d] if quad else [a,b,c]):
		verts.append(p)
		normals.append(normal)
		colors.append(col)
		uvs.append(Vector2(finish,p.y))
		motion_uv.append(pivot)
	idx.append_array(PackedInt32Array([base,base+1,base+2]))
	if quad: idx.append_array(PackedInt32Array([base,base+2,base+3]))

func cap(ring:Array,col:Color,center:Vector3,finish:=PAINT):
	var p=Vector3.ZERO
	for v in ring: p+=v
	p/=ring.size()
	for j in ring.size(): face(p,ring[j],ring[(j+1)%ring.size()],ring[(j+1)%ring.size()],col,center,finish)

func join(a:Array,b:Array,ink:Color,finish:=PAINT):
	var o=Vector3.ZERO
	for v in a: o+=v
	for v in b: o+=v
	o/=a.size()*2.
	for j in a.size():
		var k=(j+1)%a.size()
		face(a[j],a[k],b[k],b[j],ink,o,finish)

func rim(y:float,x0:float,x1:float,w:float,r:float,z:=0.)->Array:
	r=clampf(r,.0001,minf(w*.98,(x1-x0)*.48))
	return [Vector3(x0+r,y,z-w),Vector3(x1-r,y,z-w),Vector3(x1,y,z-w+r),Vector3(x1,y,z+w-r),Vector3(x1-r,y,z+w),Vector3(x0+r,y,z+w),Vector3(x0,y,z+w-r),Vector3(x0,y,z-w+r)]

func hull(levels:Array,col:Color,finish:=PAINT,z:=0.):
	var bottom:Array=[]
	var prev:Array=[]
	var original=Vector3.ZERO
	for t in levels:
		var ring=rim(t[0],t[1],t[2],t[3],t[4],z)
		if prev.is_empty():
			bottom=ring
			original=Vector3((t[1]+t[2])*.5,(t[0]+levels.back()[0])*.5,z)
		else:
			join(prev,ring,t[5] if t.size()>5 else col,finish)
		prev=ring
	cap(bottom,col.darkened(.19),original,finish)
	cap(prev,col,original,finish)

func box(x:float,y:float,z:float,l:float,h:float,w:float,c:Color,cut:=.012,bv:=.0,shine:=PAINT):
	var s=minf(minf(h,w),l)*.48
	var f=minf(bv,s)
	var a=x-l*.5
	var b=x+l*.5
	var top=y+h*.5
	var bottom=y-h*.5
	if f>.001:
		hull([[bottom,a+f,b-f,w*.5-f,cut],[bottom+f,a,b,w*.5,cut],[top-f,a,b,w*.5,cut],[top,a+f,b-f,w*.5-f,cut]],c,shine,z)
	else: hull([[bottom,a,b,w*.5,cut],[top,a,b,w*.5,cut]],c,shine,z)

func tube(a:Vector3,b:Vector3,r:float,c:Color,steps:=12,other:=-1.,finish:=PAINT):
	var axis=a.direction_to(b)
	var side=axis.cross(Vector3.UP if absf(axis.y)<.93 else Vector3.FORWARD).normalized()
	var up=side.cross(axis)
	var x=[]
	var y=[]
	if other<0: other=r
	for j in steps:
		var theta=TAU*j/steps
		var lift=side*cos(theta)+up*sin(theta)
		x.append(a+lift*r)
		y.append(b+lift*other)
	join(x,y,c,finish)
	cap(x,c,(a+b)*.5,finish)
	cap(y,c,(a+b)*.5,finish)

func rod(x:float,y:float,z:float,X:float,Y:float,Z:float,r:float,c:Color,steps:=8):
	tube(Vector3(x,y,z),Vector3(X,Y,Z),r,c,steps)

func axis_wheel(x:float,y:float,z:float,r:float,span:float,sign_f:float,c:Color,n:=20,finish:=PAINT):
	tube(Vector3(x,y,z*sign_f),Vector3(x,y,(z+span)*sign_f),r,c,n,r,finish)

func wheels(xs:Array,w:float,r:float,heavy:=false,arch:=true,accent=SILVER):
	for x in xs:
		for k in SIDES:
			pivot=Vector2(x,r)
			var edge=w+.036
			var tire_width=.28 if not heavy else .39
			var n=24
			axis_wheel(x,r,edge-tire_width,r,tire_width-.03,k,RUBBER,n)
			tube(Vector3(x,r,k*(edge-.034)),Vector3(x,r,k*edge),r,Color("3e4551"),n,r*.90)
			axis_wheel(x,r,edge,r*.91,.009,k,RUBBER,n)
			axis_wheel(x,r,edge+.010,r*.698,.013,k,Color("0e1624"),n)
			axis_wheel(x,r,edge+.024,r*.61,.019,k,accent,n,CHROME)
			axis_wheel(x,r,edge+.044,r*.489,.011,k,DARK,n)
			axis_wheel(x,r,edge+.057,r*.247,.032,k,accent,12,CHROME)
			for u in (8 if heavy else 5):
				var a=u*TAU/(8 if heavy else 5)
				var pt=Vector3(x,r,(edge+.061)*k)
				var ray=Vector3(cos(a),sin(a),0.)*r
				tube(pt+ray*.18,pt+ray*.51,r*(.044 if heavy else .079),accent,6)
			axis_wheel(x+r*.536,r,edge+.053,r*.083,.021,k,AMBER,6)
			pivot=Vector2.ZERO
			if arch:
				var start=Vector3(x-r-.048,r,edge*k)
				for u in range(1,13):
					var a=PI-u*PI/12.
					var p=Vector3(x+cos(a)*(r+.045),r+sin(a)*(r+.044),edge*k)
					tube(start,p,.045 if heavy else .024,Color("313d4c") if heavy else paint,7)
					start=p

func lightbar(x:float,y:float,width:=1.15,police:=false):
	box(x,y,0,.225,.06,width+.05,VOID,.045,.01)
	for k in SIDES:
		var c=BLUE if k<0 and police else TAIL
		box(x,y+.09,k*width*.362,.192,.149,width*.282,c,.039,.035,LAMP)
		box(x+.016,y+.139,k*width*.36,.16,.039,width*.23,c.lightened(.6),.021,.015,LAMP)
	box(x,y+.075,0,.18,.122,width*.43,WHITE,.022,.02)

func mirrors(x:float,y:float,half:float,truck:=false):
	for k in SIDES:
		rod(x,y-.05,k*(half-.14),x-.061,y,k*(half+.155),.029,DARK,6)
		box(x-.061,y+.033,k*(half+.164),.124,.284 if truck else .122,.157 if truck else .214,DARK if truck else paint,.052,.029)
		box(x-.127,y+.033,k*(half+.164),.018,.226 if truck else .09,.117 if truck else .15,SKY,.008,.004,CHROME)

func cross_mark(x:float,y:float,z:float,sign_f:float,size:=.7,dir:=0):
	var c=Color("e62639")
	if dir==0:
		box(x,y,z*sign_f,size,size*.3,.032,c,0.,0.,FLAT)
		box(x,y,(z+.002)*sign_f,size*.3,size,.035,c,0.,0.,FLAT)
	elif dir==1:
		box(x,y,z,size,.022,size*.3,c,0.,0.,FLAT)
		box(x,y+.002,z,size*.3,.024,size,c,0.,0.,FLAT)
	else:
		box(x,y,z,.022,size,size*.3,c,0.,0.,FLAT)
		box(x+.001,y,z,.026,size*.3,size,c,0.,0.,FLAT)

func plates(front:float,tail:float,y:float):
	for x in [front,tail]:
		box(x,y,0,.048,.136,.41,Color("eaf0f4"),.014,.008)
		box(x+(.025 if x==front else -.025),y,0,.009,.055,.28,DARK)

func nose(x:float,back:float,w:float,y:float,grille=.79):
	box(x+.017,y-.16,0,.073,.155,w*1.58,DARK,.03,.017)
	box(x+.016,y,0,.05,.226,grille,VOID,.023,.016)
	for q in [-1,0,1]:
		box(x+.043,y+q*.064,0,.022,.022,grille*.93,STEEL)
	box(x+.063,y+.008,0,.022,.072,.166,SILVER)
	for k in SIDES:
		box(x+.01,y+.013,k*w*.697,.089,.206,w*.429,DARK,.041,.024)
		box(x+.05,y+.029,k*w*.685,.037,.128,w*.327,BULB,.021,.013,LAMP)
		box(x+.04,y-.037,k*w*.873,.063,.065,w*.103,AMBER,.018,.021,LAMP)
		box(back-.008,y+.003,k*w*.68,.05,.18,w*.433,Color("9a1228"),.032,.016)
		box(back-.036,y+.014,k*w*.679,.024,.093,w*.39,TAIL,.014,.011,LAMP)
		box(back-.049,y+.014,k*w*.545,.011,.046,w*.092,BULB,.002,.002,LAMP)
	plates(x+.072,back-.042,y-.143)

func cabin(x0:float,x1:float,a:float,b:float,w:float,h:float,rise:float,roof:Color,posts:Array,flare:=.13):
	var capw=w-flare
	hull([[h,x0,x1,w,.13],[h+.059,x0+.056,x1-.054,w-.01,.13]],DARK)
	Cabin.seats(self,a,b,w,h,rise,roof)
	pivot=Vector2(0,-1)
	hull([[h+.06,x0+.051,x1-.052,w-.01,.119],[h+rise,a,b,capw,.119]],GLASS,WINDOW)
	pivot=Vector2.ZERO
	hull([[h+rise-.022,a-.012,b+.009,capw+.02,.139],[h+rise+.051,a+.013,b-.019,capw+.013,.13],[h+rise+.1,a+.117,b-.092,capw-.067,.125]],roof)
	for k in SIDES:
		rod(x0+.116,h+.033,(w-.026)*k,a+.065,h+rise,(capw-.035)*k,.082,roof)
		rod(x1-.112,h+.013,(w-.021)*k,b-.073,h+rise,(capw-.02)*k,.048,roof)
		var wipe=Vector3(x1-.046,h+.076,w*.367*k)
		tube(wipe,wipe+Vector3(-.028,.038,w*.296),.016,STEEL,6)
		tube(wipe+Vector3(-.028,.038,-w*.132),wipe+Vector3(-.028,.038,w*.413),.022,VOID,6)
		for at in posts: rod(at,h+.027,(w+.003)*k,at-.042,h+rise,(capw+.011)*k,.048,DARK)
		rod(x0+.164,h+.031,w*k,x1-.164,h+.031,w*k,.02,SILVER)
		rod(x1-.052,h+.077,k*(w-.213),b-.004,h+rise-.01,k*(capw-.182),.021,DARK)

func car(id:int):
	var tones=[Color("479caa"),Color("ec3548"),Color("2874e6"),Color("ffbb19"),Color("365e50"),Color("1559bb")]
	paint=tones[id] if id<6 else Color("d94c32")
	var sport=id==1
	var hatch=id==2
	var patrol=id==5
	var jeep=id==4
	var pickup=id==16
	var big=jeep or pickup
	var w=[.893,.956,.865,.893,.942,.923,.997][id if id<6 else 6]
	var l=[2.19,2.283,1.925,2.19,2.26,2.29,2.53][id if id<6 else 6]
	var h=1.12 if big else (.842 if sport else .951)
	var r=.429 if big else .335
	var bottom=.32 if big else .211
	var base=WHITE if patrol else paint
	hull([[bottom,-l+.088,l-.051,w-.081,.22],
		[bottom+.148,-l,l,w,.198],[h-.193,-l,l,w,.182,base],[h-.078,-l+.042,l-.05,w-.014,.18],[h,-l+.12,l-.241,w-.091,.17]],paint)
	box(0,bottom-.027,0,2*l-.15,.134,2*w-.09,DARK,.19,.037)
	for k in SIDES:
		box(0,bottom+.046,k*w,l*1.18,.052,.055,SILVER,.01)
		box(-.038,h-.146,k*(w+.004),l*1.05,.042,.022,paint.lightened(.2))
		box(.302,h-.18,k*(w+.018),.189,.04,.026,SILVER)
		if not (sport or pickup): box(-.897,h-.18,k*(w+.018),.164,.04,.026,SILVER)
		for seam in ([-.81,.864] if sport else ([-.88,-.015,1.03] if not pickup else [-.68,.33,1.33])):
			box(seam,(bottom+h-.12)*.5,(w+.008)*k,.015,h-bottom-.24,.01,paint.darkened(.5))
		box(0,bottom+.283,k*(w+.014),1.77,.06,.019,paint.darkened(.18))
		if patrol:
			for j in range(2):
				box(0,bottom+.141*j+.079,k*(w+.029),1.87,.062,.021,BLUE)
			axis_wheel(.589,.65,w+.03,.168,.016,k,Color("e89b20"),6)
			axis_wheel(.589,.65,w+.049,.108,.025,k,Color("ffe68b"),6)
		if id==3:
			for j in range(-7,8):
				for t in 2:
					box(j*.132,h-.214-.075*t,k*(w+.032),.133,.076,.02,VOID if (j+t)%2 else WHITE,0.)
	if sport:
		cabin(-1.46,1.054,-.86,.38,w-.045,h,.412,paint,[-.564])
		box(-1.91,1.184,0,.251,.068,1.89,RED,.045,.023)
		for k in SIDES:
			box(-1.87,1.012,k*.65,.145,.319,.073,DARK)
			box(1.496,h+.003,k*.149,.92,.021,.183,WHITE)
			box(-.211,h+.516,k*.149,.871,.018,.183,WHITE)
			box(-1.695,h+.003,k*.149,.421,.018,.183,WHITE)
			box(.919,.467,k*w,.41,.183,.084,DARK,.02,.016)
	elif jeep:
		cabin(-2.137,1.264,-2.015,.787,w-.06,h,.624,paint,[-1.281,-.124],.075)
		roof_rack(-.56,h+.78,1.742,1.32)
		box(-.9,2.051,0,.933,.303,1.045,Color("a67548"),.05,.044)
		for k in SIDES:
			box(-.9,2.06,k*.37,.95,.322,.05,DARK)
			box(.052,2.05,.258*k,.51,.31,.383,Color("ca4537") if k>0 else OLIVE,.043,.021)
		box(l+.063,.51,0,.175,.18,1.84,DARK,.052,.035)
		for k in SIDES:
			rod(l+.183,.49,k*.582,l+.166,.99,k*.55,.041,SILVER)
		rod(l+.166,.99,-.55,l+.166,.99,.55,.043,SILVER)
	elif pickup:
		cabin(-.779,1.472,-.648,.953,w-.072,h,.58,paint,[.11])
		box(-1.639,h,.0,1.633,.089,1.733,DARK,.05)
		for k in SIDES: box(-1.662,h+.026,k*.875,1.519,.038,.086,STEEL)
		turret(-1.47,h+.039,0,.58,OLIVE,1.29)
	elif hatch:
		cabin(-1.802,1.011,-1.472,.471,w-.041,h,.564,paint,[-.312,-1.119])
		for k in SIDES: box(-.528,h+.677,k*.532,1.722,.067,.054,DARK)
	else:
		cabin(-1.628,1.067,-1.066,.441,w-.051,h,.477,WHITE if patrol else paint,[-.224])
		if patrol:
			lightbar(-.212,h+.596,1.239,true)
			rod(-1.956,h,.51,-2.002,1.73,.51,.016,VOID)
		if id==3:
			box(-.29,h+.618,0,.315,.1,.79,DARK)
			box(-.29,h+.723,0,.276,.139,.747,Color("ffdd35"),.05,.034)
			for j in range(-3,4):
				if j%2==0: box(-.15,h+.73,j*.087,.014,.075,.084,DARK)
	nose(l,-l,w,h-.295,.892 if big else .72)
	mirrors(1.112 if big else .744,h+.113,w)
	wheels([-l*.616,l*.642],w,r,big,true,STEEL if big else SILVER)

func roof_rack(x:float,y:float,l:float,w:float):
	for i in 6:
		box(x+(i-2.5)*l/5.,y,0,.052,.103,w,DARK)
	for k in SIDES: box(x,y+.052,k*w*.5,l,.151,.08,STEEL,.021,.018)

func turret(x:float,y:float,z:float,height:float,c:Color,length:float):
	tube(Vector3(x,y,z),Vector3(x,y+height*.675,z),.212,DARK,14,.155)
	box(x,y+height*.65,z,.6,.222,.553,c,.072,.028)
	box(x+.064,y+height,z,.79,.237,.295,DARK,.05,.021)
	box(x-.148,y+height,z+.211,.35,.338,.211,OLIVE,.031,.013)
	rod(x+.18,y+height,z,x+length,y+height,z,.052,VOID)
	rod(x+length-.109,y+height,z,x+length+.02,y+height,z,.078,STEEL)
	box(x+.272,y+height+.113,z,.058,.192,.078,DARK)

func build(n:int,level:=0)->ArrayMesh:
	model=n
	match model:
		0,1,2,3,4,5,16: car(model)
		6,7: van(model)
		8,9,10,11,15,19: truck(model)
		12,13: tank(model)
		14,17,18: carrier(model)
		20,21: helicopter(model)
	if level: preload("res://tools/vehicle_breach.gd").add(self,n,level)
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=uvs
	data[Mesh.ARRAY_TEX_UV2]=motion_uv
	data[Mesh.ARRAY_INDEX]=idx
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result

func van(id:int):
	var medic=id==6
	paint=WHITE if medic else Color("859bb7")
	var l=2.73 if medic else 2.409
	var w=1.016 if medic else .974
	var h=1.077
	var split=.558 if medic else -1.743
	var o=(split-l)*.5
	hull([[.27,-l+.09,l-.09,w-.085,.166],[.421,-l,l,w,.111],[.96,-l,l,w,.142],[h,-l+.05,l-.223,w-.064,.153]],paint)
	box(0,.21,0,l*1.91,.14,w*1.95,DARK,.133,.03)
	if medic:
		box(o,1.543,0,split+l,2.33,2.241,WHITE,.081,.04)
		box(o,1.197,0,split+l+.014,.236,2.256,RED,.078)
		box(o,1.3,0,split+l+.02,.062,2.26,Color("d4173f"))
		cabin(.518,2.105,.602,1.639,.969,h,.822,WHITE,[],.087)
		lightbar(1.13,2.02,1.45)
		cross_mark(-.659,2.718,0,1.,1.324,1)
		box(-2.077,2.766,0,.638,.123,1.16,SILVER,.044,.03)
		for j in 6: box(-2.305+j*.093,2.832,0,.047,.013,.96,STEEL)
		for k in SIDES:
			cross_mark(-.922,1.943,1.13,k,.817)
			box(-2.104,1.901,1.13*k,.603,.549,.022,DARK,.051)
			box(-2.104,1.91,1.145*k,.501,.452,.021,GLASS,.039,.006,WINDOW)
			box(-2.725,1.508,.482*k,.086,2.104,.918,SILVER)
			box(-2.76,1.508,.477*k,.047,2.038,.888,WHITE)
			box(-2.79,1.907,.477*k,.016,.58,.735,DARK)
			box(-2.8,1.907,.477*k,.021,.508,.678,GLASS,.009,.004,WINDOW)
			box(-2.796,1.22,.477*k,.025,.198,.862,RED)
			box(-2.81,1.437,.2*k,.028,.044,.196,STEEL)
			box(-2.785,.78,.998*k,.072,.341,.086,TAIL,.014,.019,LAMP)
			for u in [-2.411,.241]:
				box(u,2.523,k*1.141,.273,.106,.05,RED,.02,.022,LAMP)
				box(u,2.523,k*1.175,.11,.048,.014,BULB,.01,.008,LAMP)
			box(2.584,.941,.352*k,.126,.112,.48,RED)
			box(1.099,.793,1.025*k,1.02,.185,.034,RED)
		for j in [-1,0,1]:
			box(.575,2.396,j*.747,.073,.149,.337,TAIL if j else BULB,.034,.02,LAMP)
		cross_mark(2.263,h+.002,0,1.,.45,1)
	else:
		cabin(-2.37,1.997,-2.213,1.233,w-.017,h,.871,paint,[.065,-.991],.045)
		box(-.871,1.465,0,2.509,.866,1.917,paint,.066,.022)
		for k in SIDES:
			box(-.864,1.489,.96*k,2.246,.627,.021,paint.darkened(.15))
			box(-.854,1.493,.977*k,2.163,.536,.018,paint.lightened(.05))
			box(-.744,.986,.98*k,2.213,.03,.033,DARK)
			box(-2.43,1.044,k*.445,.03,.91,.84,STEEL)
			box(-2.446,1.044,k*.445,.02,.88,.803,paint)
			box(-.665,1.513,.995*k,.57,.36,.022,Color("f2a744"),.066)
			for j in [-1,0,1]: box(-.665+j*.135,1.513,1.012*k,.067,.31,.047,WHITE)
		roof_rack(-.577,2.101,2.67,1.423)
		for j in 3: box(-.711+j*.024,2.217+j*.052,0,2.977,.047,1.033,Color("cca376") if j!=1 else SILVER,.025,.014)
		for k in SIDES: box(-.635+k*.867,2.246,0,.06,.222,1.043,Color("f0b324"))
	for k in SIDES:
		box(.73,.971,k*(w+.009),.217,.055,.026,DARK)
		box(.937,.401,k*(w+.04),.748,.082,.125,SILVER)
		box(2.103 if medic else 1.903,.914,k*w,.158,.097,.032,AMBER,.008,.008,LAMP)
	nose(l,-l,w,.699,1.087)
	mirrors(1.628,1.27,w,true)
	wheels([-1.68 if medic else -1.491,1.91 if medic else 1.543],1.117 if medic else w,.388 if medic else .374,true)

func truck(id:int):
	var fire=id==9
	var garbage=id==10
	var cargo=id==11
	var radar=id==15
	var rocket=id==19
	var military=rocket or radar
	var l={8:3.087,9:3.228,10:3.19,11:3.422,15:3.12,19:3.428}[id]
	paint={8:Color("ffa02d"),9:Color("dc253b"),10:Color("45a67a"),11:Color("e8a734"),15:Color("5f7a64"),19:Color("777e5b")}[id]
	var split=l-(2.36 if fire else 1.93)
	var w=1.162
	var h=1.38
	var end=-l+.12
	var len=split-end-.1
	var mid=(split+end-.1)*.5
	box(0,.6,0,2*l-.091,.519,1.922,DARK,.113,.052)
	box(mid,.933,0,len+.064,.317,w*2.014,paint,.065,.022)
	box((l+split)*.5,.887,0,l-split,.98,w*2.,paint,.097,.061)
	cabin(split,l,split+.054,l-.221,w-.039,h,.901,paint,[l-1.224] if fire else [],.048)
	nose(l,-l+.037,w,.786,1.27)
	rod(l-.065,1.4,0,l-.235,2.275,0,.026,STEEL)
	box(l+.033,1.139,0,.043,.311,1.379,DARK)
	for j in 3: box(l+.058,1.04+j*.091,0,.017,.032,1.233,SILVER)
	for k in SIDES:
		box(l-.98,1.291,k*w,.221,.057,.03,DARK)
		box(l-1.686,.433,k*(w+.065),.432,.106,.149,SILVER)
		box(.111,.616,k*1.041,.911,.479,.333,STEEL,.075,.037)
		for q in SIDES: box(.084+.314*q,.616,k*1.224,.055,.453,.036,DARK)
		rod(split-.064,1.2,k*1.113,split-.064,2.621,k*1.113,.09,STEEL)
		rod(split-.064,2.63,k*1.113,split-.144,2.85,k*1.113,.068,DARK)
		box(l-.769,2.403,k*.852,.2,.084,.139,AMBER,.021,.033,LAMP)
		box(l-.58,.715,k*1.17,.199,.096,.044,AMBER,.021,.019,LAMP)
	mirrors(l-.247,1.669,w,true)
	if not (fire or military): box(l-1.06,2.475,0,1.071,.235,1.806,paint.lightened(.07),.171,.089)
	if id==8 or cargo or fire or garbage:
		var top=3.143 if not fire else 2.376
		var color=Color("fffaf3") if id==8 else paint
		if cargo: color=Color("768371")
		var high=top-1.053
		if garbage:
			hull([[1.01,end,split-.1,w,.141],[1.784,end-.057,split-.1,w+.021,.183],[2.819,end+.53,split-.16,w+.019,.15],[3.074,end+.727,split-.253,w-.12,.14]],paint)
			box(end-.079,1.222,0,.366,.61,2.432,DARK,.056,.06)
			for k in SIDES:
				rod(end-.084,1.31,k*1.15,end+.68,2.866,k*1.17,.066,AMBER)
				rod(end-.062,1.292,k*1.07,end+.656,2.827,k*1.09,.11,DARK)
				box(mid+.2,1.93,1.193*k,len-.902,.243,.034,WHITE)
				for j in 6: box(mid-1.26+.589*j,1.875,1.192*k,.058,1.647,.072,paint.darkened(.23))
		else:
			box(mid,1.053+high*.5,0,len,high,2.353,color,.089,.059)
			box(mid,top,0,len+.037,.096,2.413,color.lightened(.18),.056,.035)
			box(mid,1.122,0,len+.029,.096,2.403,SILVER,.017,.021)
			for k in SIDES:
				for edge in [end+.073,split-.171]:
					box(edge,top-.5*high,k*1.162,.087,high,.086,SILVER)
				box(end-.024,1.068+high*.5,k*.528,.051,high-.144,.989,STEEL)
				box(end-.066,1.068+high*.5,k*.53,.046,high-.237,.899,color)
				box(end-.106,1.068+high*.5,k*.245,.03,high-.31,.042,DARK)
				if fire:
					for j in 3:
						var x=mid-(j-1)*1.231
						box(x,1.718,k*1.192,1.087,.979,.039,DARK)
						box(x,1.72,k*1.217,.988,.892,.024,SILVER)
						for q in 6: box(x,1.343+.149*q,1.231*k,.98,.022,.025,STEEL)
					box(l-1.1,1.111,k*1.173,2.062,.162,.054,WHITE)
					box(mid,.988,k*1.196,len,.101,.04,WHITE)
					axis_wheel(mid,1.754,1.243,.372,.04,k,RED,18)
					axis_wheel(mid,1.754,1.293,.266,.046,k,AMBER,18)
					axis_wheel(mid,1.754,1.346,.096,.066,k,DARK,12)
				elif cargo:
					box(mid,1.421,k*1.18,len,.737,.065,paint)
					for j in 6: box(end+.217+j*(len-.434)/5,2.11,1.207*k,.084,2.073,.063,DARK)
				else:
					box(mid,1.293,k*1.184,len-.26,.179,.031,paint)
					box(mid,2.21,k*1.184,1.162,.795,.027,paint,.077)
					for j in [-1,0,1]: box(mid+.745+j*.137,2.12+j*.209,k*1.181,.421,.066,.018,paint)
					for j in [-1,1]: box(mid-.756,2.105+.17*j,k*1.185,.273,.081,.021,STEEL)
		if fire:
			lightbar(l-.716,2.4,1.713,false)
			for k in SIDES:
				box(mid,2.532,k*.683,len*.87,.232,.563,WHITE,.071,.045)
				box(.025,2.723,k*.362,l*1.58,.18,.094,STEEL)
				box(.036,2.873,k*.331,l*1.45,.115,.086,SILVER)
			for j in range(-7,8): box(.318*j,2.861,0,.077,.067,.689,SILVER)
			for k in SIDES: box(-l+.283,2.486,k*.923,.211,.124,.173,TAIL,.022,.018,LAMP)
	if radar:
		box(mid,1.656,0,len-.068,1.194,2.168,OLIVE,.054,.042)
		for k in SIDES:
			for j in range(8): box(mid-1.52+j*.181,1.61,k*1.096,.081,.616,.061,DARK)
			box(mid+.967,1.621,k*1.094,.847,.918,.08,paint.darkened(.09))
		tube(Vector3(mid,2.199,0.),Vector3(mid,2.75,0.),.483,DARK,18,.217)
		var base=Vector3(mid,2.709,0)
		var aim=Vector3(-.619,.827,.292).normalized()
		tube(base-aim*.123,base+aim*.262,.204,STEEL,24,.954)
		tube(base+aim*.264,base+aim*.327,.946,WHITE,24,.906)
		tube(base+aim*.327,base+aim*1.004,.041,STEEL,9)
		tube(base+aim*.941,base+aim*1.109,.127,AMBER,12)
	if rocket:
		box(mid,1.278,0,2.87,.526,1.986,paint,.116,.017)
		for z in range(-2,3):
			for y in 3:
				var a=Vector3(mid-1.665,1.611+y*.398,z*.39)
				var b=a+Vector3(3.312,.782,0)
				tube(a,b,.199,OLIVE,10)
				tube(b,b+Vector3(.109,.02,0),.201,SILVER,10)
				tube(b+Vector3(.106,.023,0),b+Vector3(.121,.024,0),.157,VOID,12)
		for j in [-1.32,.151,1.18]:
			box(mid+j,2.403+j*.23,0,.184,1.328,2.072,paint.darkened(.17))
	var axles=[-l+.924,l-.924]
	if id!=8: axles.insert(1,-l+2.102)
	wheels(axles,w,.493,true,true,STEEL if military else SILVER)

func tank(id:int):
	var light=id==13
	paint=Color("c4a571") if light else Color("566f61")
	var w=1.189 if light else 1.477
	var l=2.344 if light else 3.018
	var height=1.197 if light else 1.369
	var wheel_r=.346 if light else .387
	var count=6 if light else 7
	var mount=Vector3(-.273,height+.21,0)
	hull([[.313,-l+.366,l-.34,w-.174,.16],[.773,-l,l,w-.032,.21],[height-.24,-l+.17,l-.17,w+.045,.181],[height,-l+.23,l-.789,w-.164,.221]],paint)
	for side in SIDES:
		var offset=w*side
		var width=.463 if light else .612
		var tread=w+width*.44
		var len=l-.397
		box(0,wheel_r+.069,offset,l*2-.44,wheel_r*2+.076,width,RUBBER,.14,.058)
		box(0,.992 if not light else .901,offset,l*2.004,.2,width+.153,paint,.091,.036)
		for j in count:
			var at=(j-(count-1)*.5)*(2.*(len-.105)/(count-1))
			pivot=Vector2(at,wheel_r)
			axis_wheel(at,wheel_r+.055,tread,wheel_r,.06,side,DARK)
			axis_wheel(at,wheel_r+.055,tread+.061,wheel_r*.823,.054,side,paint)
			axis_wheel(at,wheel_r+.055,tread+.116,wheel_r*.669,.039,side,paint.darkened(.26))
			axis_wheel(at,wheel_r+.055,tread+.157,wheel_r*.334,.029,side,paint.lightened(.066),8)
			for u in 5:
				var angle=u*TAU/5.
				axis_wheel(at+cos(angle)*wheel_r*.5,wheel_r+.055+sin(angle)*wheel_r*.5,tread+.155,.029,.021,side,STEEL,6)
			pivot=Vector2.ZERO
		for j in range(-13,14):
			box(len*j/13.,.059,offset,.163,.115,width+.066,DARK if j%2 else STEEL)
		for d in SIDES:
			for j in 6:
				var t=-PI*.5+PI*j/5.
				box(d*(len+cos(t)*wheel_r),wheel_r+.061+sin(t)*wheel_r,offset,.106,.131,width+.071,DARK)
		for j in 6:
			var x=-l+.169+(.5+j)*(l*2-.333)/6.
			box(x,height-.267,side*(tread+.145),(l*2-.399)/6.-.018,.52,.161,paint,.033,.041)
			box(x,height-.113,side*(tread+.228),.161,.028,.032,STEEL)
		box(l-.151,height-.183,offset,.218,.194,.46,DARK,.052,.04)
		for z in SIDES: rod(l-.079,height-.144,offset+.094*z,l+.04,height-.144,offset+.094*z,.069,BULB,10)
		box(-l+.104,1.,offset,.098,.138,.277,TAIL,.021,.015,LAMP)
		for j in 6: box(-l+.33+j*.135,height+.018,.533*side,.061,.067,.673,DARK)
		box(-l+.403,height+.16,side*w*.853,.593,.286,.442,paint.darkened(.092),.062,.034)
	tube(mount-Vector3.UP*.204,mount,.831 if light else 1.01,DARK,16)
	var ty=height+.573
	hull([[height+.091,-1.469,.97,w*.628,.239],[ty-.067,-1.501,1.165,w*.769,.345],[ty+.337,-1.226,.705,w*.649,.272]],paint)
	for k in SIDES:
		box(-.797,ty+.027,w*.732*k,1.388,.443,.286,paint.lightened(.09),.062,.045)
		for j in 3: box(-1.272+j*.489,ty+.027,w*.836*k,.046,.412,.089,DARK)
		rod(.617,ty-.047,w*.716*k,1.096,ty+.207,w*.871*k,.078,DARK,9)
	tube(Vector3(-.338,ty+.302,.309),Vector3(-.338,ty+.49,.309),.349,paint.lightened(.112),16)
	Cabin.hatch(self,-.338,ty+.49,.309,paint)
	rod(-1.036,ty+.258,-.522,-1.162,ty+1.176,-.55,.023,DARK)
	box(.921,ty+.021,0,.766,.569,.688,paint.darkened(.122),.115,.069)
	var range_x=3.792 if light else 4.755
	var base=Vector3(1.163,ty+.036,0.)
	var head=Vector3(range_x,ty+.16,0.)
	tube(base,head,.121 if light else .162,paint,16,.092 if light else .119)
	tube(base,base.lerp(head,.17),.231,paint.lightened(.07),14,.184)
	for t in [.224,.56,.75,.93]:
		tube(base.lerp(head,t-.022),base.lerp(head,t+.026),.142 if light else .178,DARK if t>.88 else OLIVE,16)
	tube(head-Vector3.RIGHT*.18,head+Vector3.RIGHT*.07,.157,paint,12,.171)
	rod(range_x+.064,head.y,0,range_x+.085,head.y,0,.107,VOID,12)
	if not light: turret(-.536,ty+.302,-.344,.442,paint,1.054)

func carrier(id:int):
	var police=id==14
	var heavy=id==18
	paint=Color("3f566f") if police else (Color("b7a175") if heavy else OLIVE)
	var w=1.112 if police else (1.41 if heavy else 1.266)
	var l=2.572 if police else (3.24 if heavy else 2.988)
	var y=1.06 if not heavy else 1.17
	var h=2.116 if police else (1.995 if heavy else 1.873)
	hull([[.482,-l+.377,l-.518,w-.338,.209],[y,-l,l,w,.175],[y+.169,-l,l-.066,w,.188],[h,-l+.192,l-1.094,w-.229,.177],[h+.07,-l+.27,l-1.209,w-.294,.244]],paint)
	var axles=[-1.694,1.713] if police else ([-2.296,-1.069,.97,2.219] if heavy else [-1.974,-.594,1.913])
	wheels(axles,w,.536,not police,false,paint)
	for k in SIDES:
		var height=(y+h)*.5
		var z=k*(w-.053)
		var front=l-.69
		face(Vector3(front+.308,height-.139,k*.095),Vector3(front+.308,height-.139,z*.821),Vector3(front-.304,height+.303,z*.784),Vector3(front-.304,height+.303,k*.095),GLASS,Vector3(0.,1.,0.),WINDOW)
		for j in 4:
			var xx=l-1.28-j*((2*l-1.803)*.247)
			box(xx,height+.025,z,.542,.307,.132,paint.darkened(.19),.037,.018)
			box(xx,height+.052,z*1.067,.339,.124,.036,GLASS,.019,.009,WINDOW)
		if police:
			box(0,y+.089,w*k,l*1.822,.134,.06,WHITE)
			axis_wheel(0,1.506,w+.041,.198,.023,k,AMBER,6)
			for j in range(6):
				rod(front+.298,height-.145,k*(.166+j*.106),front-.26,height+.31,k*(.166+j*.104),.016,DARK,6)
		else:
			for j in range(5):
				box(-l+.872+j*(l*.34),y+.041,(w+.06)*k,.73,.3,.159,paint.lightened(.07),.061,.025)
		box(l-.082,y+.056,k*w*.648,.175,.177,.424,DARK,.037,.026)
		box(l+.007,y+.057,k*w*.648,.042,.09,.319,BULB,.01,.012,LAMP)
		box(-l+.007,y+.108,k*w*.683,.068,.142,.328,TAIL,.017,.008,LAMP)
		box(-l+.087,1.242,k*.411,.219,1.155,.768,paint.darkened(.167),.025,.033)
		box(-l-.028,1.458,k*.141,.031,.091,.126,SILVER)
	box(l,.914,0,.143,.223,1.991,DARK,.042,.024)
	box(.012,h+.125,.028,l*1.214,.144,w*1.269,paint.lightened(.059),.095,.051)
	turret(.122,h+.17,-.157,.577 if police else .698,paint,1.86 if heavy else 1.119)
	for k in SIDES: tube(Vector3(-l+.969,h+.185,k*.418),Vector3(-l+.969,h+.313,k*.418),.301,STEEL if police else paint,15)
	Cabin.hatch(self,-l+.969,h+.313,.418,paint)
	if police: lightbar(.944,h+.157,1.284,true)
	else: rod(-l+.442,h,-.676,-l+.543,h+1.091,-.737,.018,VOID)

func helicopter(id:int):
	var attack=id==20
	paint=Color("526d60") if attack else Color("396d9e")
	var radius=.93 if attack else 1.336
	var end=4.323 if attack else 4.834
	var high=1.923 if attack else 2.696
	var tail=-5.259 if attack else -5.921
	var lower=.466
	pivot=Vector2(0,-2)
	hull([[lower,-1.411,end-1.088,radius*.553,.414],[.67,-1.826,end-.319,radius*.834,.523],[1.101,-1.906,end,radius,.526],[high*.766,-1.958,end-.296,radius,.51],[high,-1.804,end-1.426,radius*.689,.453]],paint)
	var cockpit=1.142 if attack else 2.033
	pivot=Vector2.ZERO
	Cabin.seats(self,cockpit+.246,end-1.42,radius*.87,1.16,high-1.06,paint,true)
	pivot=Vector2(0,-1)
	hull([[1.16,cockpit,end-.042,radius*1.002,.41],[high*.823,cockpit+.134,end-.331,radius*.981,.433],[high+.103,cockpit+.246,end-1.42,radius*.687,.315]],GLASS,WINDOW)
	pivot=Vector2.ZERO
	var hx=.52 if attack else .70
	var hy=2.83 if attack else 3.57
	var mid=(high+1.38)*.5
	box(hx-.363,high+.195,0,2.71,.474,radius*1.47,paint,.31,.097)
	for k in SIDES:
		rod(end-.038,1.163,k*.089,end-1.353,high+.123,k*.115,.047,paint)
		rod(cockpit+.676,1.168,k*radius,cockpit+.557,high+.049,k*radius*.688,.052,paint)
		rod(end-.356,1.166,k*radius*.836,end-1.497,high+.079,k*radius*.565,.041,DARK)
		if attack:
			rod(2.479,1.161,k*radius,2.353,high+.103,k*radius*.708,.059,paint)
		else:
			box(.343,1.552,k*(radius-.05),2.709,1.773,.181,paint.lightened(.06),.06,.023)
			for u in 3:
				var q=u*.918-.586
				axis_wheel(q,1.971,radius+.029,.239,.087,k,DARK,12)
				axis_wheel(q,1.971,radius+.117,.187,.031,k,GLASS,12,WINDOW)
			box(-.657,1.271,radius*1.039*k,.319,.061,.064,SILVER)
			box(.34,1.008,radius*1.037*k,2.582,.233,.048,Color("ff864b"))
			box(.331,.562,1.574*k,2.683,.122,.339,SILVER,.04,.037)
			rod(.114,.615,k*radius,.114,.557,k*1.62,.069,DARK)
		tube(Vector3(-1.52,high+.177,k*radius*.708),Vector3(1.071,high+.171,k*radius*.708),.287 if attack else .335,paint.lightened(.061),18)
		rod(-1.723,high+.17,k*radius*.708,-1.54,high+.171,k*radius*.708,.218,DARK,16)
		rod(1.04,high+.178,k*radius*.708,1.173,high+.177,k*radius*.708,.242,STEEL,16)
		rod(1.175,high+.178,k*radius*.708,1.212,high+.177,k*radius*.708,.187,VOID,14)
		if attack:
			box(.193,1.22,k*1.382,.926,.142,2.18,paint,.192,.034)
			for z in [1.457,2.013]:
				rod(-.53,1.001,k*z,1.049,1.001,k*z,.211,STEEL if z<2. else paint,14)
				rod(1.047,1.001,k*z,1.09,1.001,k*z,.18,RUBBER,14)
				for n in 5:
					var ray=Vector2.from_angle(n*TAU/5.)*.107
					rod(1.073,1.001+ray.y,k*z+ray.x,1.093,1.001+ray.y,k*z+ray.x,.032,STEEL,6)
			box(.262,1.314,k*2.359,.337,.067,.093,RED if k<0 else Color("56fdd7"),.017,.021,LAMP)
		for x in [-1.162,2.953]:
			rod(x-.081,.7,k*radius*.624,x,.205,k*(radius+.146),.067,DARK)
			axis_wheel(x,.209,radius+.113,.208,.138,k,RUBBER,14)
			axis_wheel(x,.209,radius+.25,.116,.018,k,STEEL,9)
	if attack:
		rod(end-.316,.913,0,end+.826,.85,0,.078,DARK,8)
		box(end-.499,.837,0,.652,.442,.553,DARK,.145,.046)
		tube(Vector3(end-.133,1.164,0),Vector3(end+.111,1.145,0),.16,STEEL,14,.087)
	else:
		box(end-.026,1.19,0,.126,.243,1.238,DARK,.013,.03)
		for k in SIDES: box(end+.051,1.179,k*.337,.062,.113,.277,BULB,.018,.014,LAMP)
	var boom=Vector3(-1.609,mid-.21,0.)
	var fin=Vector3(tail,mid+.272,0.)
	tube(boom,fin,.49 if attack else .727,paint,12,.196)
	tube(boom.lerp(fin,.716),boom.lerp(fin,.754),.311 if attack else .383,AMBER,12,.288 if attack else .36)
	box(tail+.489,mid+.26,0,.568,.093,2.101,paint,.136,.023)
	var apex=Vector3(tail-.523,mid+1.269,0.)
	var wing=[fin+Vector3(-.1,-.238,.0),fin+Vector3(.787,-.206,0),apex+Vector3(.456,0,0),apex]
	face(wing[0],wing[1],wing[2],wing[3],paint,fin-Vector3.BACK)
	tube(fin,apex,.092,paint,8)
	rod(tail-.576,mid+1.271,.0,tail-.435,mid+1.271,.0,.083,RED)
	var center=Vector3(tail-.148,mid+.653,.148)
	rod(center.x,center.y,-.201,center.x,center.y,.326,.119,STEEL)
	for j in 4:
		var d=Vector3(cos(.73+j*PI*.5),sin(.73+j*PI*.5),0)
		tube(center,center+d*.696,.046,DARK,7)
		tube(center+d*.577,center+d*.712,.046,AMBER,7)
	rod(hx,high+.346,0,hx,hy,0,.119,DARK,12)
	rod(hx,hy-.098,0,hx,hy+.047,0,.28,STEEL,16)
	rod(hx,hy+.041,0,hx,hy+.113,0,.169,DARK,12)
