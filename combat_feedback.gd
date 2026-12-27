extends RefCounted
## Ephemeral, world-anchored marks. Never touches combat RNG or the save state.
const MAX_CASES:=56
const MAX_SCARS:=52
const MAX_STAINS:=32
const MAX_BURSTS:=48
const FRAME:=Rect2(-80,-160,1440,1040)
const ROSE=Color("b71d39")
const BRASS=Color("f8c258")
const CHAR=Color("211923")
const MASS=[.85,.76,1.25,1.,1.45,1.05,1.,1.26,1.]
const FLIGHT=[.36,.32,.47,.39,.48,.37]
var cases:Array[Dictionary]=[]
var scars:Array[Dictionary]=[]
var stains:Array[Dictionary]=[]
var bursts:Array[Dictionary]=[]
var hurt_at:=-100.

func reset():
	cases.clear()
	scars.clear()
	stains.clear()
	bursts.clear()
	hurt_at=-100.

func push(pool:Array,record:Dictionary,limit:int):
	if pool.size()>=limit:pool.pop_front()
	pool.append(record)

func trim(now:float):
	for pool in [cases,scars,stains,bursts]:
		while not pool.is_empty() and (now>=pool[0].until or now<pool[0].born):
			pool.pop_front()
	if now<hurt_at:hurt_at=-100.

func material(w,obj:Dictionary)->String:
	if obj.is_empty():return "wall"
	if obj.has("model"):return "vehicle"
	if obj.has("regen") or obj.has("next"):return "rift"
	if obj.has("species"):
		match w.rift.book[obj.species].clan:
			"机械":return "metal"
			"神鬼":return "rift"
			"虫群":return "insect"
			"深渊":return "void"
	return "flesh"

func fluid(kind:String)->Color:
	match kind:
		"insect":return Color("92bb38")
		"void":return Color("9238bd")
	return ROSE

func burst(w,pt:Vector2,offset:Vector2,kind:String,angle:float,spin:float,mass:float):
	var now:float=w.s.time
	var col:=fluid(kind)
	var k:=maxf(.72,w.art_scale)*mass
	var spray:=PackedVector2Array()
	for j in 7:spray.append(Vector2.from_angle(angle+sin(j*2.34+spin)*1.12))
	push(bursts,{"born":now,"until":now+.36,"p":pt,"o":offset,"rays":spray,"angle":angle,"spin":spin,"col":col,"k":k},MAX_BURSTS)
	# Limit the number of separate pools for sustained fire in one place.
	var center:Vector2=pt+w.ground(Vector2.from_angle(angle)*(9.+spin)*k)
	for j in range(stains.size()-1,maxi(-1,stains.size()-7),-1):
		var old:Dictionary=stains[j]
		if old.col==col and center.distance_squared_to(old.p)<155.:
			old.k=minf(1.7,old.k+.085)
			return
	push(stains,{"born":now,"until":now+11.,"p":center,"col":col,"spin":spin,"k":k},MAX_STAINS)

func wound(w,spin:float):
	hurt_at=w.s.time
	var offset:=Vector2(0,-(56.+w.s.height)*w.art_scale)
	burst(w,w.s.player,offset,"flesh",spin,.8*spin,1.15)

func contact(w,h:Dictionary,target:Dictionary):
	var now:float=h.t
	h.mass=MASS[h.item]*maxf(.72,w.art_scale)
	h.lift=h.offset-w.aim_offset
	if h.kind in ["flesh","void","insect"]:
		burst(w,h.p,h.lift,h.kind,h.a,h.r,MASS[h.item]*(1.24 if target.hp<=0 else 1.))
		return
	if h.kind not in ["wall","vehicle","paper"] or h.item==8:return
	var c:Dictionary={"born":now,"until":now+12.,"p":h.p,"o":h.lift,"kind":h.kind,"r":h.r,"k":h.mass}
	if h.kind=="vehicle":
		# Maintain a body-local coordinate so a moving vehicle doesn't leave
		# floating holes at its previous location.
		c.car=target
		c.local=(h.p-target.p).rotated(-target.dir.angle())*.81
		c.o=Vector2(0,-17.)
		h.lift=c.o
	if h.kind=="wall":c.cover=-1
	if h.kind=="paper":
		c.o+=Vector2.from_angle(h.r)*absf(h.r)*3.7
		h.lift=c.o
	push(scars,c,MAX_SCARS)

func case_pose(c:Dictionary,now:float)->Vector3:
	var u:float=clampf((now-c.born)/c.flight,0.,1.64)
	var ground:Vector2=c.start+c.delta*minf(u,1.)
	var z:float
	if u<=1.:
		z=(1.-u)*(c.height+c.throw_height*u)
	else:
		var b:=u-1.
		ground+=c.delta*(b*.33)
		var t:=b/.41 if b<.41 else (b-.41)/.23
		z=(7.6 if b<.41 else 2.2)*4.*t*(1.-t)*c.k
	return Vector3(ground.x,ground.y,maxf(0.,z))

func expel(w,shot:Dictionary,delay:float):
	var i:int=shot.gun
	var launch:float=shot.time+delay
	var k:=maxf(.72,w.art_scale)
	var lateral:Vector2=shot.aim.orthogonal()
	var impulse:Vector2=(lateral*44.-shot.aim*(18.+shot.kick*.25))*k
	var pt:Vector2=shot.get("eject_origin",shot.origin)
	var height:float=maxf(4.,-shot.port.y)
	pt+=w.ground(Vector2(shot.port.x,shot.port.y+height))
	var flight:float=FLIGHT[i]*(1.+shot.kick*.002)
	var arc:float=maxf(1.65*height,113.*k)+.23*shot.kick
	push(cases,{"born":launch,"until":launch+6.5,"flight":flight,"start":pt,"delta":impulse,"height":height,"throw_height":arc,
		"spin":shot.twist*130.,"gun":i,"k":k,"rest":launch+flight*1.64},MAX_CASES)

func render_case(v,w,c:Dictionary,now:float):
	var q:=case_pose(c,now)
	var foot:Vector2=w.screen(Vector2(q.x,q.y))+v.kick
	if not FRAME.has_point(foot):return
	var p:=foot-Vector2(0,q.z)
	var angle:float=c.spin+minf((now-c.born)/c.flight,1.64)*11.
	var gain:=1.-smoothstep(c.until-1.3,c.until,now)
	var radius:float=(4.6 if c.gun in [2,4,5] else 3.4)*c.k
	if now>=c.rest:
		radius*=.77
		if w.crowd.units.size()>=preload("res://city/visual_budget.gd").MANY:
			var flat:=Vector2.from_angle(angle)*radius
			v.draw_line(p-flat,p+flat,Color(BRASS,gain),1.9*c.k)
			return
	var axis:=Vector2.from_angle(angle)*radius
	var hue:=Color("f24e35") if c.gun==2 else BRASS
	if q.z>.1:v.draw_line(foot-Vector2(2,0),foot+Vector2(2,0),Color("140f25",.34),1.7,true)
	v.draw_line(p-axis,p+axis,Color(CHAR,gain),3.45*c.k,true)
	v.draw_line(p-axis,p+axis,Color(hue,gain),1.95*c.k,true)
	v.draw_circle(p+axis,1.32*c.k,Color("ffe8a1",gain),true,-1,true)

func floor_marks(v,w,now:float):
	trim(now)
	for st in stains:
		var p:Vector2=w.screen(st.p)+v.kick
		if not FRAME.has_point(p):continue
		var gain:float=smoothstep(.09,.30,now-st.born)*(1.-smoothstep(st.until-2.2,st.until,now))
		if gain<=0.:continue
		var k:float=st.k
		if w.crowd.units.size()>=preload("res://city/visual_budget.gd").MANY:
			var spat:=Vector2(4.5*k,0)
			v.draw_line(p-spat,p+spat,Color(st.col.darkened(.26),gain*.92),5.7*k,true)
			v.draw_line(p+spat,p+spat*1.6+Vector2.DOWN*k*2.,Color(st.col,gain*.8),2.4*k,true)
			continue
		for j in 6:
			var pt:Vector2=p+Vector2.from_angle(st.spin+2.4*j)*Vector2(2.7,1.6)*j*k
			var r:=k*(4.6 if j==0 else (2.7-.32*j))
			var side:=Vector2(r*.78,0)
			v.draw_line(pt-side,pt+side,Color(st.col.darkened(.42),gain*.88),r*1.22,true)
			if j<2:v.draw_line(pt-side*.75,pt+side*.34,Color(st.col,gain*.72),r*.62,true)
	for c in cases:
		if now>=c.rest:render_case(v,w,c,now)

# Tiny holes are 4–6 pixels in the city. A filtered stamp avoids two
# tessellated arcs per hole and three separate strokes for the chipped rim.
static var chips:Array[Texture2D]=[]
static func chip_texture(wall:bool)->Texture2D:
	if chips.is_empty():
		for style in 2:
			var image=Image.create_empty(48,48,false,Image.FORMAT_RGBA8)
			for y in 48:
				for x in 48:
					var v:=(Vector2(x,y)-Vector2(23.5,23.5))*.1
					var radius:=v.length()
					var col:=Color("100f2000")
					if radius<.86:col=Color("100f20e9")
					elif (v-Vector2(0,.31)).length()<1.:col=Color("f2ddbc9e")
					if style==1:
						for j in 3:
							var d:=v.rotated(-j*2.1)
							if absf(d.y)<.18 and d.x>.5 and d.x<2.2-j*.32:col=Color("342732c0")
					if col.a>0.:image.set_pixel(x,y,col)
			image.generate_mipmaps()
			chips.append(ImageTexture.create_from_image(image))
	return chips[1 if wall else 0]

func surface(v,w,now:float):
	for m in scars:
		var world:Vector2=m.p
		var flat:Vector2=m.o
		if m.kind=="vehicle":
			if m.car.hp<=0:continue
			world=m.car.p+m.local.rotated(m.car.dir.angle())
			if m.car.fly and w.Driving.airborne(w,m.car):flat.y+=-104.+4.*sin(w.s.time*3.)
		elif m.kind=="wall":
			# Recheck on a cover rebuild only. Ruins must not retain floating holes.
			if m.cover!=w.cover_version:
				m.cover=w.cover_version
				m.intact=false
				for r:Rect2 in w.blocks:
					if r.grow(.5).has_point(world):
						m.intact=true
						break
			if not m.intact:continue
		var p:Vector2=w.screen(world)+flat+v.kick
		if not FRAME.has_point(p):continue
		var a:=1.-smoothstep(m.until-2.,m.until,now)
		var radius:float=m.k*2.95
		if w.crowd.units.size()>100 and m.kind!="paper":
			var square:=Vector2.ONE*(radius*2.4)
			v.draw_texture_rect(chip_texture(m.kind=="wall"),Rect2(p-square,square*2.),false,Color(1.,1.,1.,a))
			continue
		v.draw_circle(p+Vector2(0,.7),radius,Color("f2ddbc",.62*a),true,-1,true)
		v.draw_circle(p,radius*.86,Color("100f20",a*.91),true,-1,true)
		if m.kind=="wall":
			for j in 3:
				var d:=Vector2.from_angle(m.r+j*2.1)*radius
				v.draw_line(p+d*.5,p+d*(2.2-j*.32),Color("342732",.63*a),1.,true)
	for c in cases:
		if now>=c.born and now<c.rest:render_case(v,w,c,now)
	for b in bursts:
		var u:float=(now-b.born)/.36
		if u<0. or u>=1.:continue
		var p:Vector2=w.screen(b.p)+v.kick+b.o
		if not FRAME.has_point(p):continue
		var gain:=1.-smoothstep(.43,1.,u)
		var shade:=Color(b.col.darkened(.52),gain)
		var paint:=Color(b.col,gain)
		var fleck:=Color(b.col.lightened(.38),gain)
		var y:float=(-b.o.y*.68*u*u-14.*sin(PI*u))*b.k
		var rays:PackedVector2Array=b.rays
		for j in 7:
			var d:=rays[j]
			var len:float=(17.+(j*17)%37)*b.k
			var xy:Vector2=p+d*len*(1.-(1.-u)*(1.-u))
			xy.y+=y
			var tail:Vector2=xy-d*(3.+j%4)*b.k*(1.-u)
			v.draw_line(tail,xy,shade,3.7*b.k,true)
			v.draw_line(tail,xy,paint,2.3*b.k,true)
			if j%2==0:
				if w.crowd.units.size()>100:v.draw_line(xy-d*.6,xy, fleck,2.25*b.k,true)
				else:v.draw_circle(xy,1.25*b.k,fleck,true,-1,true)
	var age:=now-hurt_at
	if age>=0. and age<.33:
		var body:Vector2=w.screen(w.s.player)+v.kick-w.aim_offset
		var u:=age/.33
		for j in 6:
			var a:=j*PI/3.+.22
			var radius:float=w.art_scale*(51.+u*23.)
			v.draw_arc(body,radius,a,a+.47,8,Color("ff3544",(1.-u)*.8),2.8,true)
			v.draw_arc(body,radius+1.5,a,a+.32,6,Color("ffecbd",1.-u),1.2,true)

