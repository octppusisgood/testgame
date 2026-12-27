extends RefCounted
## Transient world-space attack art. The simulation owns all targeting and
## damage. A disconnected renderer cannot affect RNG, saves or hit timing.
const PALETTE=[
	"ffac4e","ff6950","ffd568","ff8939","ef525d","ffcb45",
	"d575ff","5bf7d2","c2eeff","ff426e","b3e746","4bfaff",
	"4bf2fc","ffc456","ff5337","ff772f","ff973b","46dcff",
	"ae8aff","fbd956","ff6b32","ff551d","97ed5a","5899ff",
	"ffad28","b267ff","ffdd77","d075ff"]
const MAX_IMPACTS=48
const MAX_MELEE=20
const FLAT=Vector2(1.,.5)
const HOT=Color("fff9dd")
const INK=Color("171029")
var impacts=[]
var melee=[]
var mist:GradientTexture2D
var colors=[]
# Particle detail is budgeted only when casts overlap. Every visible impact
# retains its direction, colour, travel time and attack footprint.
var crowded=false
var halo:GradientTexture2D
var packed_burst:=PackedVector2Array()
var fragment_indices:=PackedInt32Array()
var burst_palette:=PackedColorArray()
var heavy:=false

func _init():
	for value in PALETTE: colors.append(Color(value))
	mist=GradientTexture2D.new()
	mist.width=96
	mist.height=96
	mist.gradient=Gradient.new()
	mist.gradient.offsets=PackedFloat32Array([0.,.22,.53,1.])
	mist.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.68),Color(1,1,1,.2),Color(1,1,1,0)])
	mist.fill=GradientTexture2D.FILL_RADIAL
	mist.fill_from=Vector2(.5,.5)
	mist.fill_to=Vector2(1.,.5)

func reset():
	impacts.clear()
	melee.clear()

func emit(i:int,source:Vector2,dir:Vector2,skin:int,z:Dictionary):
	if z.is_empty():
		if melee.size()<MAX_MELEE: melee.append({"i":i,"p":source,"dir":dir,"age":0.})
		return
	if impacts.size()>=MAX_IMPACTS: impacts.pop_front()
	var duration=.52
	match i:
		6,9,11,14,19: duration=.36
		8,10,12,15,17,21,22,25,26,27: duration=.78
	impacts.append({"i":i,"p":source,"dir":dir,"skin":skin,"z":z,"age":0.,"duration":duration})

func advance(dt:float,frozen:bool,slow:bool):
	var elapsed=0. if frozen else dt*(.3 if slow else 1.)
	for j in range(melee.size()-1,-1,-1):
		melee[j].age+=elapsed
		if melee[j].age>=.24: melee.remove_at(j)
	for j in range(impacts.size()-1,-1,-1):
		var fx=impacts[j]
		fx.age+=dt if fx.i==27 else elapsed
		if fx.age>=fx.duration: impacts.remove_at(j)

func glow(v,p:Vector2,r:float,c:Color,alpha:float,ratio:=1.):
	var extent=Vector2(r,r*ratio)
	v.draw_texture_rect(mist,Rect2(p-extent,extent*2.),false,Color(c,alpha))

func streak(v,a:Vector2,b:Vector2,c:Color,width:float,fade:float):
	if a.distance_squared_to(b)<.1: return
	v.draw_line(a,b,Color(c,.15*fade),width*2.5,true)
	v.draw_line(a,b,Color(c,.86*fade),width,true)
	v.draw_line(a,b,Color(HOT,fade),maxf(1.,width*.29),true)

func path(v,points:PackedVector2Array,c:Color,width:float,fade:float):
	v.draw_polyline(points,Color(INK,.73*fade),width+3.,true)
	v.draw_polyline(points,Color(c,fade),width,true)
	v.draw_polyline(points,Color(HOT,.88*fade),maxf(1.,width*.22),true)

func glint(v,p:Vector2,r:float,c:Color,alpha:float,angle:=0.):
	if r<1.25 or alpha<.035: return
	glow(v,p,r*1.9,c,.76*alpha)
	var pts=PackedVector2Array()
	for j in 8:
		var len=r*(.14 if j%2 else (1. if j%4==0 else .64))
		pts.append(p+Vector2.from_angle(angle+j*PI/4.)*len)
	v.draw_colored_polygon(pts,Color(HOT,alpha))

# A fan of tapered trails. Each fragment follows its own ballistic arc.
func burst(v,p:Vector2,c:Color,t:float,r:float,n:int,gravity:=.82):
	var fade=1.-t*t
	if fade<.04: return
	var travel=t*(2.-t)
	if heavy:
		packed_burst.clear()
		fragment_indices.clear()
		burst_palette.clear()
	for j in n:
		var dir=Vector2.from_angle(j*2.39996+.27)
		var speed=r*(.47+.53*absf(sin(j*13.73+1.7)))
		var dx=dir*Vector2(1.,.76)*speed
		var head=p+dx*travel+Vector2.DOWN*speed*gravity*t*(t-.88)
		var trail=(dx+Vector2.DOWN*speed*gravity*(t-.56))*(.3-.2*t)
		if trail.length_squared()<1.: continue
		var cross=trail.orthogonal().normalized()*(1.5+j%3)*fade
		var tail=head-trail
		if heavy:
			var id:=packed_burst.size()
			packed_burst.append(head)
			packed_burst.append(tail+cross)
			packed_burst.append(tail-cross)
			burst_palette.append(Color(HOT,fade))
			burst_palette.append(Color(c,fade))
			burst_palette.append(Color(c,fade))
			fragment_indices.append(id)
			fragment_indices.append(id+1)
			fragment_indices.append(id+2)
		else:
			v.draw_colored_polygon(PackedVector2Array([head,tail+cross,tail-cross]),Color(c,fade))
			v.draw_line(tail,head,Color(HOT,fade),1.1,true)
	if heavy and not packed_burst.is_empty():
		RenderingServer.canvas_item_add_triangle_array(v.get_canvas_item(),fragment_indices,packed_burst,burst_palette)

func arc(v,p:Vector2,r:float,c:Color,width:float,fade:float,start:=0.,span:=TAU,ratio:=.5):
	if heavy and span==TAU and r>2.:
		if halo==null:
			halo=GradientTexture2D.new()
			halo.width=256
			halo.height=256
			halo.fill=GradientTexture2D.FILL_RADIAL
			halo.fill_from=Vector2(.5,.5)
			halo.fill_to=Vector2(1.,.5)
			halo.gradient=Gradient.new()
			halo.gradient.offsets=PackedFloat32Array([0.,.75,.905,.924,.938,.982,1.])
			var clear:=Color(1.,1.,1.,0.)
			halo.gradient.colors=PackedColorArray([clear,clear,Color(1.,1.,1.,.19),Color.WHITE,Color.WHITE,Color(1.,1.,1.,.07),clear])
		var half:=Vector2(r,r*ratio)*1.075
		v.draw_texture_rect(halo,Rect2(p-half,half*2.),false,Color(c,fade))
		return
	var pts=PackedVector2Array()
	for j in 41:
		pts.append(p+Vector2.from_angle(start+span*j/40.)*Vector2(1.,ratio)*r)
	v.draw_polyline(pts,Color(c,.24*fade),width*2.6,true)
	v.draw_polyline(pts,Color(c,fade),width,true)
	v.draw_polyline(pts,Color(HOT,.9*fade),maxf(1.,width*.3),true)

func slash(v,p:Vector2,angle:float,r:float,span:float,c:Color,t:float,squash:=1.):
	if t>.958: return
	var outer=PackedVector2Array()
	var inner=PackedVector2Array()
	var alpha=1.-t*t
	for j in 23:
		var s=j/22.
		var dir=Vector2.from_angle(angle+(s-.5)*span+(t-.32)*.93)*Vector2(1.,squash)
		outer.append(p+dir*r)
		inner.append(p+dir*(r-r*(.24 if squash==1. else .102)*sin(PI*s)*alpha))
	var edge=outer.duplicate()
	inner.reverse()
	outer.append_array(inner.slice(1,inner.size()-1))
	v.draw_colored_polygon(outer,Color(c,alpha*.86))
	v.draw_polyline(edge,Color(INK,alpha),4.,true)
	v.draw_polyline(edge,Color(HOT,alpha),2.,true)

func claw(v,f):
	var w=v.game
	var t=f.age/.24
	var p=w.screen(f.p)
	if not Rect2(-90,-90,1460,900).has_point(p): return
	var dir=w.iso(f.dir).normalized()
	if dir==Vector2.ZERO: dir=Vector2.RIGHT
	var size=22.+minf(24.,int(f.i/3)*4.)
	var center=p+w.iso(f.dir*36.)-Vector2(0,22.)
	var c=colors[f.i]
	var angle=dir.angle()
	var alpha=1.-t
	if v.dense:
		v.draw_line(center-dir*14.,center+dir*10.,Color(c,alpha),3.,true)
		v.draw_line(center-dir.orthogonal()*6.,center+dir.orthogonal()*6.,Color(HOT,alpha),2.,true)
		return
	match f.i%3:
		0:
			for k in [-1.,1.]:
				var d=dir.rotated(k*(.83-.67*minf(1.,t*3.)))
				var b=center+d*size*.24
				var a=b-d*size*1.26
				streak(v,a,b,c,3.6,alpha)
				streak(v,b,b-dir.orthogonal()*k*7.,c,3.,alpha)
		1:
			for k in [-1,0,1]:
				slash(v,center-dir*size+dir.orthogonal()*k*7.,angle,size*(1.+t*.42),1.56,c,t)
		2:
			for k in [-1,0,1]:
				var b=center+dir.orthogonal()*k*6.+dir*6.
				streak(v,b-dir*size*(1.-t),b,c,4.,alpha)
			burst(v,center,c,t,size*1.37,7)
	glint(v,center,size*.67*alpha,c,alpha,.4)

var charge_bounds:=Rect2(-130,-50,1540,980)
func charge(v,u,pt:Vector2,h:float):
	if not charge_bounds.has_point(pt): return
	var w=v.game
	var c=colors[u.species]
	var origin=pt-Vector2(0,h*.52)+w.iso(u.dir)*h*.23
	var tick=w.crowd._timer
	if u.feeding>0:
		var food=w.screen(u.food)-Vector2(0,16)
		var f=clampf((u.meal-tick)/.8,0.,1.)
		streak(v,food,origin,c,3.,.57)
		var pulses=2 if crowded or v.dense else 6
		for k in pulses:
			var q=origin.lerp(food,fposmod(f*2.+float(k)/pulses,1.))
			glow(v,q,12.,c,.95)
			v.draw_circle(q,2.6,HOT)
		return
	var t=clampf(1.-(u.cast-tick)/maxf(.01,u.wind),0.,1.)
	if u.species>=18:
		if crowded and w.crowd.units.size()>=preload("res://city/visual_budget.gd").MANY and u.species<=20:
			var radius:float=h*(.36+.18*t)
			var pivot:=pt-Vector2(0,h*.52)
			var arm:=Vector2.from_angle(t*TAU)*radius
			match u.species:
				18:
					v.draw_line(pivot-arm,pivot+arm,c,2.5)
					v.draw_line(pivot,pivot+Vector2(arm.x,-arm.y),HOT,2.)
				19:
					for j in 6:glow(v,pivot+arm.rotated(j*TAU/6.),11.,c,.96)
				20:
					for j in [-1,1]:
						var tooth:Vector2=pivot+Vector2(j*radius,0)
						v.draw_line(tooth-Vector2(0,radius*.5),tooth+Vector2(-j*radius*.35,radius*.45),c,4.)
		else:signature(v,u.species,pt-Vector2(0,h*.52),h,t,c)
	var radius=6.+h*.12*t
	glow(v,origin,radius*3.3,c,.32+t*.52)
	if v.dense:
		glow(v,origin,6.+t*5.,HOT,.93)
		return
	for k in 7:
		var angle=k*TAU/7.+t*2.
		var d=Vector2.from_angle(angle)
		var p=origin+d*radius*(1.+(1.-t)*3.5)
		v.draw_line(p,p+d.rotated(.31)*radius*.57,Color(c,.4+t*.59),2.,true)
		v.draw_circle(p,1.8,HOT)
	glint(v,origin,radius*(.36+.7*t),c,.93,t*1.5)

# Wind-up effects are sampled directly from live zones. Interrupted casts
# and disabled anchors therefore lose their approach graphics immediately.
func approach(v,u,z,a:Vector2,b:Vector2):
	var w=v.game
	var i=u.species
	var left=maxf(0.,z.left-w.crowd._timer)
	if left>.53 or v.dense and left>.23: return
	if not Rect2(-370,-280,2020,1310).intersects(Rect2(a,b-a).abs().grow(4.)): return
	var p=w.screen(u.p)-Vector2(0,w.rift.HEIGHT[u.tier]*.54)
	var t=clampf(1.-left/.53,0.,1.)
	var c=colors[i]
	match i:
		7,8,10,16,22:
			if i==10 and z.mode!="rim": return
			var height=145. if i==16 else 67.
			if i==16: p=a+Vector2(-88,-280);height=0.
			var speed=clampf(1.-left/(.32 if i==7 else .49),0.,1.)
			if speed<=0: return
			if crowded:
				var tail=maxf(0.,speed-.19)
				var start=p.lerp(a,tail)-Vector2(0,4.*tail*(1.-tail)*height)
				var end=p.lerp(a,speed)-Vector2(0,4.*speed*(1.-speed)*height)
				v.draw_line(start,end,c,6.,true)
				glow(v,end,23.,c,.96)
				v.draw_circle(end,4.,HOT)
				return
			var prev=p
			for k in 8:
				var s=maxf(0.,speed-(7-k)*.035)
				var q=p.lerp(a,s)-Vector2(0,4.*s*(1.-s)*height)
				if k>0: streak(v,prev,q,c,k*1.3,k/8.)
				prev=q
			glow(v,prev,29.,c,.93)
			v.draw_circle(prev,8.,c)
			v.draw_circle(prev,4.5,HOT)
		12:
			if crowded:
				v.draw_plate(a,z.r*(1.-t*.78),Color(c,.77))
				return
			for k in 3:
				arc(v,a,z.r*(1.-t*.78),c,4.,.76,k*TAU/3.+t*4.6,1.46)
		13:
			arc(v,a,maxf(4.,z.r*(.33+t*.65)),c,3.,.75,w.iso(u.dir).angle()+.36,TAU-.72)
		15:
			glow(v,a,64.*t,c,.76,.44)
			for k in 4:
				var q=a+Vector2.from_angle(k*2.4)*Vector2(1.,.5)*z.r*.72
				streak(v,q,q.lerp(a,t),c,2.,t)
		17:
			if crowded:
				var side=w.iso(z.at.direction_to(z.end).orthogonal()*z.r)
				var center=a.lerp(b,t)
				v.draw_line(center-side,center+side,Color(c,.8),5.,true)
				glow(v,center,z.r,c,.6,.45)
				return
			for k in 3:
				var q=a.lerp(b,t*(1.-.08*k))
				arc(v,q,z.r*.8,c,5.,.7,(b-a).angle()-1.25,2.5)
		18,19,20:
			if z.mode=="pull" and a==b:
				arc(v,a,z.r*(1.-t*.87),Color("6ef4c1"),4.,.89,t*PI,4.2)
				return
			if i==20: tendon(v,a,b,t,.94,u.skin==2)
			else:
				var q=a.lerp(b,t)
				var tail=a.lerp(b,maxf(0.,t-.43))
				streak(v,tail,q,c,13.,.9)
				if i==19:
					for j in [-1.,1.]:
						var tip=q+(tail-q).rotated(.59*j)*.46
						streak(v,tip,q,c,5.,.85)
				glint(v,q,15.,c,t)
		24,26:
			if a==b:
				var q=a-Vector2(0,315.*(1.-t))
				streak(v,q-Vector2(0,94),q,c,13.,t)
				glint(v,q,25.,c,t)
			else:
				for q in [a,b]: glint(v,q,17.,c,t)
		25:
			var d=(b-a).normalized()
			for q in [a,b]:
				streak(v,q-d*8.,q+d*8.,c,7.,t)

func tendon(v,a:Vector2,b:Vector2,t:float,alpha:float,steel:bool):
	if a.distance_to(b)<3.: return
	var axis=a.direction_to(b)
	var pts=PackedVector2Array()
	var side=axis.orthogonal()
	for j in 21:
		var f=j/20.
		var x=f*t
		var curve=sin(x*TAU*1.54-t*4.)*sin(PI*f)*(22.-t*15.)
		var q=a.lerp(b,x)+side*curve-Vector2(0,sin(PI*f)*26.)
		pts.append(q)
	var c=Color("ffbd50") if steel else Color("dc3b22")
	path(v,pts,c,8.,alpha)
	for j in range(2,20,2):
		var q=pts[j]
		if steel:
			v.draw_circle(q,4.,Color("737985",alpha))
			v.draw_circle(q,2.,Color(HOT,alpha))
		else:
			var tip=q-axis*8.+side*(9. if j%4 else -9.)
			v.draw_colored_polygon(PackedVector2Array([q-axis*3.,q+axis*4.,tip]),Color("ff9b5d",alpha))
	for d in [-1.,1.]:
		var hook=pts[20]-axis*14.+side*13.*d
		streak(v,pts[20],hook,c,5.,alpha)
		streak(v,hook,hook-axis*8.-side*d*9.,c,4.,alpha)

func flame(v,q:Vector2,h:float,c:Color,alpha:float,bend:float):
	if h<2.: return
	glow(v,q-Vector2(0,h*.43),h*.85,c,.79*alpha)
	for k in 2:
		var size=h*(1.-k*.42)
		var pts=PackedVector2Array()
		for a in [Vector2(-.22,0),Vector2(-.29,-.31),Vector2(-.10,-.63),Vector2(-.12,-1.),Vector2(.23,-.60),Vector2(.16,-.37),Vector2(.27,-.12),Vector2(.19,0)]:
			pts.append(q+(a+Vector2(bend*a.y*a.y,0))*size)
		v.draw_colored_polygon(pts,Color(c if k==0 else HOT,alpha))

func fault(v,q:Vector2,r:float,c:Color,t:float,fade:float,n:int):
	for j in n:
		var pts=PackedVector2Array([q])
		var dir=Vector2.from_angle(2.4*j+.36)
		var dist=r*(.72+.28*sin(1.87*j))*(.69+.31*t)
		for k in range(1,6):
			pts.append(q+dir.rotated(.2*sin(k*7.7+j*2.1))*FLAT*dist*k*.2)
		path(v,pts,c,4.*(1.-t)+1.,fade)
		var pos=pts[3]-Vector2(0,4.*t*(1.-t)*r*(.3+.3*absf(sin(j*5.3))))
		var s=r*.098*(1.-t*.7)
		v.draw_colored_polygon(PackedVector2Array([pos+Vector2(-s,s*.1),pos-Vector2(s*.43,s),pos+Vector2(s,-s*.4),pos+Vector2(s*.65,s)]),Color("322641",fade))
		v.draw_line(pos-Vector2(s*.43,s),pos+Vector2(s,-s*.4),Color(c,fade),2.,true)

func blast_line(v,a:Vector2,b:Vector2,c:Color,t:float,fade:float,i:int):
	var dir=(b-a).normalized()
	var side=dir.orthogonal()
	var radius=(1.-t)*11.+1.
	if i==24: radius*=1.28
	if i==25:
		var pts=PackedVector2Array()
		for k in 24:
			var q=a.lerp(b,k/23.)+side*sin(k*4.36)*14.
			pts.append(q)
			if k%3==0:
				var tip=q+side*(19.+(1.-t)*absf(sin(k*.6))*67.)+dir*sin(k)*13.
				v.draw_colored_polygon(PackedVector2Array([q-dir*9.,q+dir*9.,tip]),Color("392574",fade))
				v.draw_line(q,tip,Color(c,fade),3.,true)
		path(v,pts,c,radius,fade)
	else:
		streak(v,a,b,c,radius*1.65,fade)
		for s in [-1,1]:
			var d=side*s*(8.+t*22.)
			streak(v,a.lerp(b,.12)+d,b.lerp(a,.12)+d,c,2.,fade)
	for k in 6:
		var q=a.lerp(b,(k+.5)/6.)
		glow(v,q,42.,c,.57*fade)
		if k%2==0: burst(v,q,c,t,54.,6)
	glint(v,a,25.,c,fade,.56)
	glint(v,b,25.,c,fade,.56)

func release_cluster(v,f,a:Vector2,b:Vector2,t:float):
	var c:Color=colors[f.i]
	var fade:=1.-smoothstep(.05,1.,t)
	if fade<.04: return
	var grow:=1.-(1.-t)*(1.-t)
	if a.distance_squared_to(b)<.1:
		var size:float=f.z.r
		v.draw_plate(a,size*(.52+grow*.48),Color(c,.82*fade))
		glow(v,a,size*.72,c,.64*fade,.58)
		if f.i in [15,16]:
			v.draw_line(a-Vector2(0,55.*fade),a,Color(HOT,fade),3.,true)
		return
	var front:=a.lerp(b,minf(1.,grow*1.6))
	var tail:=a.lerp(b,t*.8)
	if f.i==17:
		var side:Vector2=v.game.iso(f.z.at.direction_to(f.z.end).orthogonal()*f.z.r)
		v.draw_line(front-side,front+side,Color(c,fade),16.,true)
		v.draw_line(front-side,front+side,Color(HOT,.96*fade),3.,true)
	else:
		v.draw_line(tail,front,Color(c,.74*fade),6.5,true)
		v.draw_line(tail,front,Color(HOT,.92*fade),1.7,true)
	glow(v,front,18.,c,fade)

func render(v):
	heavy=v.dense and v.game.crowd.units.size()>=preload("res://city/visual_budget.gd").MANY
	for f in melee: claw(v,f)
	var w=v.game
	var boss=w.s.boss
	if boss.warn>0:
		var t=1.-boss.warn/.76
		var q=w.screen(boss.mark)-Vector2(0,310.*(1.-t))
		streak(v,q-Vector2(0,95),q,colors[27],12.,t)
		glint(v,q,24.,colors[27],t,t*3.)
	var detailed=0
	var major:=0
	for f in impacts:
		var a=w.screen(f.z.at)
		var b=w.screen(f.z.end)
		if not Rect2(-375,-350,2030,1420).intersects(Rect2(a,b-a).abs().grow(4.)): continue
		var t=f.age/f.duration
		# Preserve every hit shape. Identical simultaneous boss releases only
		# need one signature, including when the warning zones already expired.
		if heavy and impacts.size()>=4 and f.i>=21 and f.i<27:
			var bit:=1<<int(f.i)
			if major&bit:
				release_cluster(v,f,a,b,t)
				continue
			major|=bit
		if v.dense and f.i<21 and (crowded or impacts.size()>10 or (heavy and impacts.size()>=4)):
			if detailed>=(1 if heavy else 3) or (f.i==17 and detailed>0):
				release_cluster(v,f,a,b,t)
				continue
			detailed+=1
		release(v,f,a,b,t)

func release(v,f,a:Vector2,b:Vector2,t:float):
	var w=v.game
	var i=f.i
	var r=f.z.r
	var c=colors[i]
	var fade=1.-smoothstep(.16,1.,t)
	var axis=(b-a).normalized()
	var facing=w.iso(f.dir).normalized()
	var source=w.screen(f.p)
	var mid=a.lerp(b,.5)
	var grow=1.-pow(1.-t,4.)
	var mode=f.z.mode
	if fade<.026: return
	match i:
		6,11:
			var start=source-Vector2(0,w.rift.HEIGHT[int(i/3)]*.58)
			if i==11:
				blast_line(v,start,b-Vector2(0,14),c,t,fade,i)
				burst(v,start,c,t,67.,13)
			else:
				var side=axis.orthogonal()
				if absf((b-start).cross(side))>2.: v.draw_colored_polygon(PackedVector2Array([start,b+side*r,b-side*r]),Color(c,.37*fade))
				for j in [-1.,0.,1.]: streak(v,start,b+side*r*j,c,5.,fade)
				glint(v,start,54.,c,fade,t*2.)
		7,10,22:
			if mode!="rim":
				glow(v,a,r,c,fade,.71)
				burst(v,a,c,t,r,16)
			for j in 12:
				var d=Vector2.from_angle(j*TAU/12.+.19)
				var p=a+d*FLAT*r*grow*(.82 if mode=="rim" else .48+.4*absf(sin(3.72*j)))
				p.y-=4.*t*(1.-t)*(15.+29.*absf(sin(j*7.9)))
				if i==7: flame(v,p,(1.-t)*36.,c,fade,.21*sin(j+t*5.))
				else:
					var radius=4.+absf(sin(j*67.))*10.
					v.draw_circle(p,radius,Color("3a5325",.74*fade))
					v.draw_circle(p,radius*.79,Color(c,fade))
					v.draw_circle(p-Vector2(1,2),radius*.27,Color(HOT,fade))
			arc(v,a,r*(.72+.28*grow),c,5.,fade)
		8:
			var radius=r*(.63+grow*.37)
			for j in 10:
				var d=Vector2.from_angle(j*TAU/10.)*FLAT
				var e=Vector2.from_angle((j+1)*TAU/10.)*FLAT
				v.draw_line(a,a+d*radius,Color(c,fade),2.,true)
				for k in [0.28,.54,.82]:
					var pts=PackedVector2Array([a+d*radius*k,a+(d+e)*radius*k*.39,a+e*radius*k])
					v.draw_polyline(pts,Color(HOT,fade),2.,true)
			burst(v,a,c,t,49.,9)
		9,14:
			var fake=mode=="fake"
			var h=33. if i==9 else 44.
			var blade=Color("c1afff") if fake else c
			var center=a-Vector2(0,h)
			var angle=Vector2(facing.x,facing.y*2.).angle()
			var reach=f.z.at.distance_to(f.z.end)
			slash(v,center,angle,reach*.83,.88 if i==9 else 1.42,blade,t,.5)
			if not fake:
				streak(v,center,center+w.iso(f.dir)*reach*.88,c,3.,fade)
				if i==14: slash(v,center,angle-.36,reach*.73,1.38,blade,t,.5)
				burst(v,center+w.iso(f.dir)*reach*.83,blade,t,64.,12)
		12:
			glow(v,a,r,c,.58*fade,.58)
			v.ellipse(a,r*.46*(1.-t),r*.25*(1.-t),Color("131336",fade))
			for j in 5:
				var start=t*6.+j*TAU/5.
				var chain=PackedVector2Array()
				for k in 23:
					var angle=start+k*.1
					var d=Vector2.from_angle(angle)*FLAT
					chain.append(a+d*r*(1.-.036*k)*(1.-t*.65)-Vector2(0,k*1.7*t))
				path(v,chain,c,4.,fade)
			glint(v,a-Vector2(0,22*t),37.,c,fade,t*5.)
		13:
			var gap=Vector2(facing.x,facing.y*2.).angle()+.36
			for k in 3: arc(v,a,r-(1.-grow)*k*24.,c,6.-k,fade,gap,TAU-.72)
			for j in 12:
				var p=a+Vector2.from_angle(gap+(j+.5)*(TAU-.72)/12.)*FLAT*r
				glint(v,p,12.*fade,c,fade,PI*.5)
		15,16,27:
			fault(v,a,r,c,t,fade,8)
			glow(v,a,r*.8,c,fade,.67)
			if i==15:
				for j in 4:
					var root=a+Vector2((j-1.5)*19.,sin(j*4.)*12.)
					var tip=root+Vector2(15.,-(44.+j%3*27.))*fade
					v.draw_colored_polygon(PackedVector2Array([root-Vector2(12,0),tip,root+Vector2(12,0)]),Color("592638",fade))
					v.draw_line(root+Vector2(9,0),tip,Color(c,fade),3.,true)
			else:
				streak(v,a-Vector2(0,(210. if i==27 else 83.)*fade),a,c,28.*fade+1.,fade)
				arc(v,a,r*grow,c,5.,fade)
			burst(v,a,c,t,r,15)
		17:
			var side=w.iso(f.z.at.direction_to(f.z.end).orthogonal())*r
			var front=side.orthogonal().normalized()
			if front.dot(axis)<0: front=-front
			for j in 3:
				var center=a.lerp(b,clampf(.45+grow*.55-j*.22,0.,1.))
				var top=PackedVector2Array()
				var base=PackedVector2Array()
				for k in 26:
					var x=k/12.5-1.
					var q=center+side*x
					var height=(.45+.55*cos(x*1.5))*(43.+12.*sin(k*1.52+j+t*12.))*fade
					var p=q+front*height
					base.append(q-front*12.)
					top.append(p)
					if k%3==0: burst(v,p,c,t,40.,4)
					if k%2==0:
						v.draw_circle(p,7.+4.*absf(sin(k+t*6)),Color("ccfaff",fade))
						v.draw_circle(p+front*16.,2.+k%4,Color(HOT,fade))
				for k in 25:
					v.draw_colored_polygon(PackedVector2Array([base[k],base[k+1],top[k+1],top[k]]),Color("147dcb",fade*.6))
					if k%3==0: v.draw_line(base[k],top[k],Color(c,fade*.83),3.,true)
				v.draw_polyline(top,Color(c,fade),10.,true)
				v.draw_polyline(top,Color(HOT,fade),4.,true)
		18,19:
			if i==18:
				for j in 4:
					var q=a.lerp(b,(j+t)/4.)
					arc(v,q,29.,c,3.,fade,t*3.,TAU,1.)
					streak(v,q,q+Vector2.from_angle(t*7.+j)*24.,c,4.,fade)
				streak(v,a,b,c,7.,fade)
			else:
				for s in [-1.,1.]:
					streak(v,a+axis.orthogonal()*s*24.,b,c,6.,fade)
					slash(v,b-axis*38.,axis.angle()+s*.58,56.,1.63,c,t)
				burst(v,b,c,t,88.,15)
		20:
			var jaw=source-Vector2(0,61)+facing*37.
			if f.skin==1:
				for k in 3:
					arc(v,a,(1.-t*.73)*r*(.5+.24*k),Color("44eebb"),5.,fade,t*4.+k*1.6,4.6)
				streak(v,a,jaw,Color("4bffbe"),6.,fade)
			else:
				tendon(v,a,b,1.-t*t,fade,f.skin==2)
				if f.skin==0:
					tendon(v,jaw,b-Vector2(0,19),1.-t*t,fade,false)
				else:
					for j in 5:
						var q=a.lerp(b,(j+t)/5.)
						var cross=axis.orthogonal()*19.
						path(v,PackedVector2Array([q+cross,q+axis*13.,q-cross]),Color("ffc941"),4.,fade)
			burst(v,b,c,t,54.,8)
		21,23:
			if mode=="fire":
				streak(v,a,b,c,13.,fade)
				for j in 15:
					var q=a.lerp(b,(j+.5)/15.)
					var size=(51.+28.*sin(j*1.5+t*8.))*(1.-t*.8)
					flame(v,q,size,Color("ff5816"),fade,sin(j*5.+t*3.)*.25)
			elif mode=="shock":
				for k in 3:
					var pts=PackedVector2Array()
					for j in 29:
						var q=a.lerp(b,j/28.)
						pts.append(q+axis.orthogonal()*sin(j*11.4+k*2.3+floor(t*10.))*17.)
					path(v,pts,Color("99cdff"),3.,fade)
			else:
				for j in 12:
					var q=a.lerp(b,(j+.5)/12.)
					var tip=q+Vector2(-13.,-33.-26.*absf(sin(j*2.)))*fade
					v.draw_colored_polygon(PackedVector2Array([q-Vector2(12,0),q+Vector2(12,0),tip]),Color("63eaff",fade))
					v.draw_line(q+Vector2(7,0),tip,Color(HOT,fade),3.,true)
		24,25:
			if a!=b:
				blast_line(v,a,b,c,t,fade,i)
				glint(v,mid,43.,c,fade,t*2.)
			else:
				arc(v,a,r*grow,c,9.,fade)
				burst(v,a,c,t,r*1.18,24)
				streak(v,a-Vector2(0,330),a,c,44.*fade+2.,fade)
				glint(v,a,91.,c,fade,.22)
		26:
			if mode!="rim":
				var bar=a-Vector2(0,113.-t*33.)
				var left=bar-Vector2(87.,sin(9.*t)*13.)
				var right=bar*2.-left
				path(v,PackedVector2Array([left,right]),c,6.,fade)
				for p in [left,right]:
					var tray=p+Vector2(0,59)
					for s in [-1.,1.]: streak(v,p,tray+Vector2(s*32.,0),c,2.,fade)
					arc(v,tray,33.,c,6.,fade,0.,PI)
				streak(v,bar-Vector2(0,47),a,c,10.,fade)
				glint(v,bar,31.,c,fade)
				burst(v,a,c,t,121.,19)
			for k in 2: arc(v,a,r*(1.-k*.15),c,6.,fade)
			for j in 18:
				var dir=Vector2.from_angle(j*TAU/18.+t*.21)*FLAT
				streak(v,a+dir*r*.85,a+dir*r,c,3.,fade)


# Caster-side tells stay attached even when the destination is offscreen.
func signature(v,i:int,p:Vector2,h:float,t:float,c:Color):
	var r:=h*(.36+.18*t)
	var phase:=TAU*t
	match i:
		18: # Time ray, hands spin in opposite directions
			arc(v,p,r,c,1.6,.77,phase,TAU,.78)
			for j in [-1,1]:
				var end:=p+Vector2.from_angle(phase*j)*Vector2(1.,.78)*r
				streak(v,p,end,c,2.,.9)
				glint(v,end,6.,c,.96)
		19: # Hive cells
			for j in 6:
				var at:=p+Vector2.from_angle(j*TAU/6.+phase)*r
				var cell=PackedVector2Array()
				for k in 7:cell.append(at+Vector2.from_angle(k*TAU/6.)*r*.19)
				path(v,cell,c,1.8,.9)
		20: # Harpoon jaws
			for j in [-1,1]:
				var at:=p+Vector2(j*r,.18*r)
				arc(v,at,r*.58,c,3.,.9,phase*.17+PI*.5 if j==-1 else -PI*.5,PI,.93)
				streak(v,at+Vector2.UP*r,at,c,3.,.7)
		21:
			for j in [-1,0,1]:
				var at:=p+Vector2(j*.78,-.72+absf(j)*.25)*r
				flame(v,at,r*.86,c,.85,sin(phase+j)*.54)
		22:
			for j in 5:
				var at:=p+Vector2.from_angle(j*TAU/5.+phase)*Vector2(r,r*.5)
				glow(v,at,r*.45,c,.82)
				arc(v,at,r*.14,c,2.,.85,0.,TAU,1.35)
		23:
			for j in 3:
				var end:=p+Vector2.from_angle(j*TAU/3.+phase)*r
				slash(v,end,j*TAU/3.+phase,r*.55,2.17,c,t*.76)
		24:
			glow(v,p,r*.77,c,.55+t*.39)
			for j in 8:
				var d:=Vector2.from_angle(j*TAU/8.+phase)
				streak(v,p+d*r*.69,p+d*r*1.15,c,3.,.79)
			arc(v,p,r*.72,c,3.,.75,-phase,TAU,1.)
		25:
			for j in [-1,1]:
				var at:Vector2=p+Vector2.RIGHT*j*r*(1.46-t)
				path(v,PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*j*r*.14,at-Vector2.RIGHT*j*r*.075,at+Vector2.DOWN*r]),c,3.,.91)
		26:
			var pin:=p+Vector2.UP*r*.95
			glint(v,pin,r*.28,c,.91,phase)
			for j in [-1,1]:
				var at:=pin+Vector2(j,j*sin(phase)*.24)*r
				streak(v,pin,at,c,2.,.88)
				for k in [-1,1]:streak(v,at,at+Vector2(.24*k,.51)*r,c,1.,.82)
				arc(v,at+Vector2.DOWN*r*.51,r*.24,c,2.,.9,0.,PI)

