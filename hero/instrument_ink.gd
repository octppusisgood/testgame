extends RefCounted
## The simulator stores a short event per active operator, never a particle
## per monster. These strokes use the current camera, including F9 and co-op.
const Field=preload("res://hero/duty_ink.gd")
const Badge=preload("res://hero/identity.gd")
const R=preload("res://hero/roster.gd")
const Void=preload("res://void_weapon.gd")
const ICE=Color("ebffff")
const INK=Color("0b1933")
const GOLD=Color("ffc961")
const AQUA=Color("50f7fa")
const MAGENTA=Color("d096ff")
const VIEW=Rect2(-290,-330,1860,1410)

static func stroke(v,pts:PackedVector2Array,c:Color,r:=1.8):
	if pts.size()<2:return
	v.draw_polyline(pts,Color(c,c.a*.13),r*4.,true)
	v.draw_polyline(pts,Color(c,c.a*.79),r*1.7,true)
	v.draw_polyline(pts,Color(ICE,c.a),r*.61,true)

static func arc_path(v,center:Vector2,ray:float,r:float,span:float,c:Color,width:=1.7):
	var pts:=PackedVector2Array()
	for i in 19:pts.append(center+Vector2.from_angle(ray+span*(i/18.-.5))*Field.SKIRT*r)
	stroke(v,pts,c,width)

static func zap(v,start:Vector2,end:Vector2,age:float,c:Color):
	var base:=start.direction_to(end).orthogonal()
	var pts:=PackedVector2Array([start])
	var tick:=floorf(age*36.)*.72
	var length:=start.distance_to(end)
	var count:=clampi(int(length/14.),4,17)
	for j in range(1,count):
		var p:=start.lerp(end,float(j)/count)
		p+=base*(sin(j*17.4+tick)*4.6+cos(j*88.9+tick)*3.)
		pts.append(p)
		if j%5==2:v.draw_line(p,p+base*9.+Vector2(-7,-2),Color(c,c.a*.62),1.4,true)
	pts.append(end)
	stroke(v,pts,c,2.1)
	Badge.star(v,end,9.+2.*sin(tick),Color(ICE,c.a))

static func cogs(v,p:Vector2,t:float,c:Color):
	var a:=1.-t
	for j in 10:
		var axis:=Vector2.from_angle(j*TAU/10.+t*2.8)
		v.draw_line(p+axis*13.,p+axis*20.,Color(c,a),5.3,true)
	v.draw_arc(p,12.8,0.,TAU,25,Color(c,a),5.,true)
	v.draw_arc(p,6.7,0.,TAU,7,Color(ICE,a),2.,true)

static func scatter(v,p:Vector2,u:float,c:Color,n:=7):
	for j in n:
		var a:=Vector2.from_angle(j*2.43+.1)
		var q:=p+a*(11.+u*(15.+19.*sin(j*7.2)))+Vector2.DOWN*(19.*u*u)
		v.draw_line(q,q-a*(10.-7.*u),Color(c,(1.-u)*c.a),2.,true)
		if j%3==0:v.draw_circle(q,1.4,Color(ICE,(1.-u)*c.a))

static func command(v,p:Vector2,u:float,c:Color):
	# Cursor position becomes an actual narrowing field and orbital column.
	var span:=96.
	var high:=p-Vector2(0,2.+(1.-u)*31.)
	Field.ring(v,p,span,Color(c,.74),1.2)
	for j in 4:
		var a:=j*PI*.5+u*.74
		Field.ring(v,high,lerpf(99.,21.,u),Color(c,.96),2.6,a,1.05,15)
		var ray:=Vector2.from_angle(a)*Field.SKIRT
		v.draw_line(p+ray*83.,p+ray*102.,Color(ICE,.8),2.2,true)
	Field.brackets(v,p-Vector2(0,16),25.-u*11.,c)
	Badge.star(v,p-Vector2(0,16),7.,ICE)

static func column(v,p:Vector2,u:float,c:Color):
	var alpha:=maxf(0.,1.-u*1.44)
	var reach:=minf(1.,.13+u*4.6)
	var beam:=lerpf(6.,34.,minf(1.,u*4.))*alpha
	for ix in [-1,0,1]:
		var hit:=p+Vector2(18.*ix,-4.)
		var start:=hit-Vector2(-21.*ix,231.)
		var end:=start.lerp(hit,reach)
		if beam>.2:
			v.draw_line(start,end,Color(c,alpha*.19),beam*1.91,true)
			v.draw_line(start,end,Color(c,alpha*.71),beam,true)
			v.draw_line(start,end,Color(ICE,alpha),beam*.37,true)
	var r:=minf(1.,u*2.35)
	Field.ring(v,p,18.+93.*r,Color(c,1.-u),3.2)
	Field.ring(v,p,5.+84.*r,Color(ICE,1.-u),1.4)
	if u>.14:
		for k in 12:
			var ray:=Vector2.from_angle(k*TAU/12.)*Field.SKIRT
			var q:=p+ray*(21.+84.*r)
			var lift:=(31.+21.*sin(k*87.))*sin((u-.14)*3.65)
			v.draw_line(q-Vector2(0,lift),q-Vector2(0,lift*1.51),Color(c,1.-u),3.5,true)

static func action(v,w,e:Dictionary,source:Vector2,age:float,alt:bool,practice:bool):
	var official:=R.read(e.id)
	var c:=Color(official.color)
	if e.phase>0:c=c.lerp(Void.TINT[e.phase],.38+e.phase*.074)
	var m:=.7 if alt else (.415 if e.id=="ratchet" else .395)
	if age>=m or age<0.:return
	var t:=age/m
	var fade:=1.-smoothstep(.36,1.,t)
	var base:Vector2=w.screen(e.from)+v.kick
	var lift:Vector2=Vector2.UP*(54. if practice else 56.*w.art_scale)
	var center:=base+lift
	if not VIEW.has_point(center):return
	var dir:Vector2=w.iso(e.get("dir",Vector2.RIGHT))*Vector2(1.,2.)
	var ray:=dir.angle()
	var focus:=Color(c,fade)
	if alt:
		match e.id:
			"polaris","echo":
				var size:=212. if e.id=="polaris" else 286.
				var spread:=minf(1.,t*1.56)
				for j in 4:
					Field.ring(v,base,26.+size*spread,Color(c,fade*.74),2.,j*PI*.5+t,.98,13)
				if e.id=="polaris":Field.crest(v,center-Vector2(0,38.+t*12.),13.,Color(GOLD,fade))
				else:
					for j in 3:Field.ring(v,base,12.+(size-j*24.)*spread,Color(MAGENTA,fade*.56),1.2)
			"rue","ratchet":
				var target:Vector2=w.screen(e.targets[0])+v.kick
				Field.ring(v,target,25.+26.*t,Color(c,fade),2.4)
				if e.id=="rue":
					Field.cross_at(v,target+lift-Vector2(0,15.+32.*t),13.,focus)
					for j in 6:
						var q:=target+Vector2.from_angle(TAU*j/6.+t*1.78)*Field.SKIRT*34.
						v.draw_line(q,q+Vector2.UP*(36.+12.*sin(t*PI)),Color(c,fade*.55),1.6,true)
				else:
					var at:=target+lift*.7
					cogs(v,at,t,c)
					scatter(v,at,t,GOLD)
					if t<.46:zap(v,source,at,age,Color(GOLD,.74))
	elif e.id=="ratchet":
		var u:=smoothstep(.05,.78,t)
		var stop:=ray-1.16+2.3*u
		var arc:=maxf(.07,1.87*u*(1.-smoothstep(.77,1.,t)))
		var radius:=float(official.weapon.reach)
		for i in 3:arc_path(v,center,stop-arc*.5,radius-i*11.,arc,Color(GOLD if i==0 else c,fade*(1.-i*.24)),3.4-i*.92)
		var tip:=center+Vector2.from_angle(stop)*Field.SKIRT*radius
		v.draw_line(center+Vector2.from_angle(stop)*Field.SKIRT*(radius-38.),tip,focus,2.6,true)
		Badge.star(v,tip,11.,Color(ICE,fade))
	elif e.id=="echo":
		for j in 4:
			var pct:=clampf(t*1.45-j*.116,0.,1.)
			if pct>0. and pct<1.:
				var r:float=25.+pct*(official.weapon.reach-25.)
				arc_path(v,center,ray,r,deg_to_rad(official.weapon.angle),Color(c if j%2==0 else MAGENTA,(1.-pct)*.91),2.6-j*.38)
	elif e.id=="rue":
		v.draw_arc(source,5.+11.*t,0.,TAU,18,focus,2.2,true)
		if e.targets.is_empty():
			for sign_dir in [-1.,1.]:zap(v,source,source+Vector2.from_angle(ray+.24*sign_dir)*Field.SKIRT*(61.+48.*t),age,focus)
	for dest:Vector2 in e.targets:
		var p:Vector2=w.screen(dest)+lift+v.kick
		if not VIEW.has_point(p):continue
		match e.id:
			"rue":
				if not alt:zap(v,source,p,age,focus)
				elif center.distance_to(p)>46.:Field.jet(v,source,p,t,focus)
			"ratchet":
				if not alt:scatter(v,p,t,focus,11)
			"polaris":
				Field.brackets(v,p,18.+(1.-t)*17.,Color(GOLD,fade))
			"echo":
				if alt:
					for j in 2:v.draw_arc(p,(1.-t)*(25.+j*12.)+4.,0.,TAU,18,Color(MAGENTA if j else ICE,fade),2.,true)
					if t>.32:scatter(v,p,(t-.32)/.68,focus)
				else:v.draw_arc(p,7.+16.*t,-1.5+t,3.2+t,19,focus,1.87,true)

static func draw(v,practice:bool):
	var w=v.game
	var s:Dictionary=w.s
	var now:float=s.time+w.presentation_time
	for id in s.players:
		var actor:Dictionary=s.players[id]
		if not actor.has("instrument"):continue
		var k:Dictionary=actor.instrument
		for key in ["primary","secondary"]:
			if not k.has(key):continue
			var event:Dictionary=k[key]
			var age:float=now-event.at
			if age>=.71 or age<0. or (event.id=="polaris" and key=="primary"):continue
			var start:Vector2=w.screen(event.from)-Vector2(0,56.*w.art_scale)
			if id==w.active_player and start.distance_squared_to(v.barrel)<170.*170. and w.field.gun().get("owner")==event.id:start=v.barrel
			action(v,w,event,start+v.kick,age,key=="secondary",practice)
		if k.has("pending"):
			var p:Vector2=w.screen(k.pending.p)+v.kick
			if VIEW.has_point(p):command(v,p,clampf(1.-(k.pending.due-now)/.52,0.,1.),Color("e1c4ff"))
		if k.has("strike") and now-k.strike.at<.64:
			var p:Vector2=w.screen(k.strike.p)+v.kick
			var t:float=(now-k.strike.at)/.64
			if t>=0. and VIEW.has_point(p):column(v,p,t,Color("ca9eff") if k.strike.phase<2 else AQUA)

