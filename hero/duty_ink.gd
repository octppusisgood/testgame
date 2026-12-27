extends RefCounted
## One shared set of transient drawings. No nodes, timers or particles are
## spawned per target. Cast positions and timers come from the saved world.
const Badge=preload("res://hero/identity.gd")
const R=preload("res://hero/roster.gd")
const D=preload("res://hero/duty.gd")
const COOL=Color("72f4ff")
const VIOLET=Color("d0baff")
const PAPER=Color("fff9e3")
const SHADE=Color("071a32")
const FRAME=Rect2(-64,-64,1408,848)
const SKIRT=Vector2(1,.5)

static func ring(v,pos:Vector2,r:float,tint:Color,wide:=1.5,start:=0.,span:=TAU,n:=46):
	var points:=PackedVector2Array()
	for i in n+1:points.append(pos+Vector2.from_angle(start+span*i/n)*SKIRT*r)
	v.draw_polyline(points,tint,wide,true)

static func cross_at(v,p:Vector2,r:float,c:Color):
	for xy in [Vector2.RIGHT,Vector2.UP]:
		v.draw_line(p-xy*r,p+xy*r,Color(SHADE,c.a*.72),r*.88,true)
	for xy in [Vector2.RIGHT,Vector2.UP]:v.draw_line(p-xy*r,p+xy*r,c,r*.59,true)

static func brackets(v,p:Vector2,r:float,c:Color):
	for i in 4:
		var u:=Vector2.from_angle(i*PI*.5+PI*.25)
		var edge:=p+u*r
		var side:=u.orthogonal()
		var q:=edge-u*r*.38
		var pts:=PackedVector2Array([q+side*r*.38,edge,q-side*r*.38])
		v.draw_polyline(pts,Color(SHADE,c.a*.82),3.25,true)
		v.draw_polyline(pts,c,1.62,true)

static func crest(v,p:Vector2,r:float,c:Color):
	v.draw_circle(p,r,Color(SHADE,c.a*.64),true,-1,true)
	for k in 4:
		v.draw_arc(p,.82*r,PI*k*.5+.12,PI*(k+1)*.5-.12,11,c,1.35,true)
	Badge.star(v,p,r*1.18,c)
	Badge.star(v,p,r*.56,Color(PAPER,c.a))

static func jet(v,origin:Vector2,end:Vector2,t:float,c:Color):
	var d:=end-origin
	var n:=d.orthogonal().normalized()
	for i in [-1.,1.]:
		var arc:=PackedVector2Array()
		for j in 14:
			var u:=j/13.
			arc.append(origin+d*u+n*sin(u*PI)*i*16.*t)
		v.draw_polyline(arc,Color(c,.55*(1.-t)),2.75,true)
	v.draw_line(origin,end,Color(PAPER,1.-t),2.,true)

static func ground(v):
	var w=v.game
	var s:Dictionary=w.s
	var now:float=s.time+w.presentation_time
	for id in s.players:
		var a:Dictionary=s.players[id]
		if not a.has("duty"):continue
		var k:Dictionary=a.duty
		if k.stop<=now and k.return_at+.44<=now and k.last+.44<=now:continue
		var age:float=now-k.cast
		var pos:Vector2=w.screen(k.spot)
		var c:=R.accent(a)
		if a.agent_id=="sparrow" and now-k.return_at<.44:
			jet(v,w.screen(k.return_from)-Vector2(0,21),pos-Vector2(0,21),(now-k.return_at)/.44,c)
		if a.agent_id=="echo" and k.has("ping") and now-k.last<.44:
			var u:float=(now-k.last)/.44
			ring(v,w.screen(k.ping),180.*sqrt(u),Color(c,1.-u),2.)
		if k.stop<=now or age<0.:continue
		var fade:=clampf((k.stop-now)*3.5,0.,1.)
		match a.agent_id:
			"sparrow":
				ring(v,pos,40.,Color(SHADE,.8*fade),4.,now,TAU,24)
				for j in 3:ring(v,pos,40.,Color(c,fade),2.5,2.*age+TAU*j/3.,1.81,10)
				ring(v,pos,22.+15.*fmod(age,1.),Color(c,1.-fmod(age,1.)))
			"flare":
				if Rect2(-320,-190,1920,1100).has_point(pos):breach(v,w,k,pos,age/.54,c)
			"rue":
				if not Rect2(-250,-200,1780,1120).has_point(pos):continue
				var pulse:=fmod(age,1.)
				var scale:=minf(age*5.,1.)*D.AID_RADIUS
				ring(v,pos,scale,Color(SHADE,.48*fade),5.)
				ring(v,pos,scale,Color(c,.94*fade),2.)
				ring(v,pos,scale*sqrt(pulse),Color(c,(1.-pulse)*.78),3.)
				var arc:=PackedVector2Array()
				for i in 65:
					var angle:=TAU*i/64.
					arc.append(pos+Vector2.from_angle(angle)*SKIRT*scale*(.72+.23*cos(4.*angle-age)))
				v.draw_polyline(arc,Color(c,.54*fade),1.7,true)
				for j in 4:
					var angle:=TAU*j/4.+age*.25
					cross_at(v,pos+Vector2.from_angle(angle)*SKIRT*scale,9.,Color(c,fade))
				cross_at(v,pos,15.,Color(c,.75*fade))
			"ratchet":
				var u:=age/.85
				ring(v,pos,D.DEPOT_RADIUS*sqrt(u),Color(c,.82*(1.-u)),3.3)
				for i in 12:
					var axis:=Vector2.from_angle(i*TAU/12.)*SKIRT
					v.draw_line(pos+axis*(12.+215.*u),pos+axis*(34.+224.*u),Color(PAPER,1.-u),2.,true)
			"polaris":
				if age<1.1:ring(v,pos,580.*age,Color(c,.9-.81*age),2.6)
			"echo":
				if age<1.85:
					for j in 2:
						var u:=clampf((age-j*.22)/1.62,0.,1.)
						if u>0.:ring(v,pos,D.ECHO_RADIUS*u,Color(c,.95*(1.-u)),3.-j,0.,TAU,72)
				if FRAME.has_point(pos):
					for j in 3:ring(v,pos,46.,Color(c,fade*.73),1.7,age*2.+j*TAU/3.,1.6,10)
					ring(v,pos,25.,Color(c,fade*.58),1.5)

static func breach(v,w,k:Dictionary,p:Vector2,u:float,c:Color):
	var axis:float=k.dir.angle()
	var r:=D.SWEEP*(1.-pow(1.-u,3.))
	var shape:=PackedVector2Array([p])
	var arc:=PackedVector2Array()
	for j in 29:
		var point:Vector2=p+w.iso(Vector2.from_angle(axis+(j/28.-.5)*D.SWING)*r)
		shape.append(point)
		arc.append(point)
	if r>1.:
		v.draw_colored_polygon(shape,Color(c,.31*(1.-u)))
		v.draw_polyline(arc,Color(c,.41*(1.-u)),19.,true)
		v.draw_polyline(arc,Color(c,1.-u*u),7.,true)
		v.draw_polyline(arc,Color(PAPER,1.-u*u),2.,true)
		for i in 17:
			var d:Vector2=w.iso(Vector2.from_angle(axis+((i+.6)/17.-.5)*D.SWING))
			var offset:=r*(.73+.32*absf(sin(67.1*i)))
			var end:=p+d*offset-Vector2(0,25.+42.*u*absf(sin(i*6.8)))
			var start:=end-d*minf(59.,r*.34)
			v.draw_line(start,end,Color(c,.7*(1.-u)),5.,true)
			v.draw_line(start.lerp(end,.34),end,Color(PAPER,1.-u),1.8,true)

# Small number of shared contacts, even with several simultaneous scouts.
# Only living mobile civilians update their location after the sweep.
static func contacts(s:Dictionary)->Array:
	var out:=[]
	if s.get("survey_until",0.)<=s.time:return out
	var used:={}
	for a in s.players.values():
		if a.get("agent_id")!="echo" or a.duty.stop<=s.time:continue
		for obj in a.duty.echo:
			var key:String=obj.kind+str(obj.id)
			if used.has(key):continue
			used[key]=true
			if obj.kind=="civilian":
				var e:Dictionary=s.field.get("citizens",{}).get(obj.id,{})
				if e.is_empty() or e.get("dead",false) or e.used:continue
				out.append({"kind":"rescue","p":e.p})
			else:out.append(obj)
	return out

static func hue(kind:String)->Color:
	match kind:
		"crate":return Color("ffd771")
		"nest":return Color("ff776f")
	return Color("69efb5")

static func on_map(pen,app,center:Vector2,ratio:float):
	var s:Dictionary=app.sim.s
	if s.get("survey_until",0.)<=s.time:return
	var detailed:=ratio>=.025
	for a in s.players.values():
		if a.get("agent_id")!="echo" or a.duty.stop<=s.time:continue
		var pos:Vector2=app.map_point(a.duty.spot,center,ratio)
		ring(pen,pos,D.ECHO_RADIUS*ratio,Color(COOL,.8),1.3)
	for o in contacts(s):
		var p:Vector2=app.map_point(o.p,center,ratio)
		var r:=5.2 if detailed else 3.2
		pen.draw_circle(p,r,Color(SHADE,.87),true,-1,true)
		pen.draw_arc(p,r,0,TAU,14,COOL,1.2,true)
		pen.draw_circle(p,r*.61,hue(o.kind),true,-1,true)

static func overlay(v):
	var w=v.game
	var s:Dictionary=w.s
	var now:float=s.time+w.presentation_time
	v.draw_set_transform(v.kick)
	var command:bool=s.get("command_until",0.)>now
	for id in s.players:
		var a:Dictionary=s.players[id]
		if not a.has("duty"):continue
		var k:Dictionary=a.duty
		if k.stop<=now and k.get("mend_at",-60.)+.7<=now and not command:continue
		var age:float=now-k.cast
		var pos:Vector2=w.screen(k.spot)
		var c:=R.accent(a)
		if a.agent_id=="rue" and k.has("mend_at") and now-k.mend_at<.7:
			var p:Vector2=w.screen(k.mend)
			var u:float=(now-k.mend_at)/.7
			cross_at(v,p-Vector2(0,76.+u*42.),10.,Color(c,1.-u))
		if command and (not w.party or w.party.alive(id)):
			var b:Dictionary=D.body(w,id)
			var at:Vector2=w.screen(b.player)
			if FRAME.has_point(at):
				var f:=minf(1.,s.command_until-now)
				crest(v,at+Vector2(-28,-64-b.height),10.,Color(VIOLET,f))
				for i in 2:ring(v,at,35.,Color(VIOLET,f*.9),1.7,i*PI+now*2.,2.1,14)
		if k.stop<=now or age<0. or not FRAME.has_point(pos):continue
		var fade:=minf(1.,(k.stop-now)*3.5)
		match a.agent_id:
			"sparrow":
				var up:=pos-Vector2(0,39.+6.*sin(now*6.))
				v.draw_line(pos,up,Color(c,fade*.6),2.,true)
				crest(v,up,10.,Color(c,fade))
			"rue":
				for j in 9:
					var dist:=D.AID_RADIUS*(.4+.6*absf(sin(j*8.)))
					var u:=fmod(age+j*.137,1.)
					var t:=TAU*j/9.+age*.24
					var p:=pos+Vector2.from_angle(t)*SKIRT*dist-Vector2(0,15.+u*51.)
					cross_at(v,p,6.+4.*u,Color(c,fade*sin(u*PI)))
			"ratchet":
				var t:=age/.85
				for j in 5:
					var origin:=pos+Vector2((j-2)*12.,-73.-26.*sin(t*PI)-j%2*7)
					var col:=Color(c,1.-t*t)
					v.draw_line(origin-Vector2(0,7),origin+Vector2(0,8),Color(SHADE,col.a),7.,true)
					v.draw_line(origin-Vector2(0,8),origin+Vector2(0,7),col,4.75,true)
					v.draw_line(origin-Vector2(0,12),origin-Vector2(0,8),Color(PAPER,col.a),3.1,true)
			"polaris":
				if age<1.6:crest(v,pos-Vector2(0,111.+age*27.),26.,Color(VIOLET,minf(1.,1.6-age)))
	if s.get("survey_until",0.)>now:
		for obj in contacts(s):
			var p:Vector2=w.screen(obj.p)-Vector2(0,(91. if obj.kind!="crate" else 36.)+4.*sin(now*4.))
			if not FRAME.has_point(p):continue
			var c:=hue(obj.kind)
			if obj.kind=="rescue":cross_at(v,p,8.,c)
			elif obj.kind=="crate":brackets(v,p,11.,c)
			else:crest(v,p-Vector2(0,32),9.,c)
			v.draw_arc(p-Vector2(0,32 if obj.kind=="nest" else 0),13.,0,TAU,21,Color(COOL,.85),1.3,true)
	if s.get("echo_until",0.)>now or s.get("designation_until",0.)>now:
		var shown:=0
		for u in w.crowd.units:
			var locked:bool=u.get("designated",0.)>now
			if u.hp<=0. or not locked and (u.get("radar_until",0.)<=now or shown>=40):continue
			var p:Vector2=w.screen(u.p)
			if not FRAME.has_point(p):continue
			p.y-=42.+6.*minf(6.,u.get("tier",1))
			if locked:
				brackets(v,p,23.+3.*sin(now*8.),VIOLET)
				Badge.star(v,p-Vector2(0,21.),7.2,VIOLET)
			else:
				p.y-=14.+2.*sin(now*6.)
				var pin:=PackedVector2Array([p-Vector2(6,6),p,p+Vector2(6,-6)])
				v.draw_polyline(pin,SHADE,4.,true)
				v.draw_polyline(pin,COOL,2.,true)
				shown+=1
	v.draw_set_transform(Vector2.ZERO)

