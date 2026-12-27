extends RefCounted
## Presentation only. Local effect timing follows world time and is paused with it.
const Ordnance=preload("res://camp/ordnance.gd")
const Art=preload("res://armament.gd")
const EJECT_DELAY=[.026,.012,.277,.030,.440,.032]
const TRAIL=[48.,36.,31.,89.,168.,67.]
const STROKE=[2.1,1.9,1.3,2.25,3.4,3.0]
const Attack=preload("res://hero/attack_ink.gd")
const Feedback=preload("res://combat_feedback.gd")
var feedback:=Feedback.new()
var shots={}
var hits=[]
var breaks=[]
var awards=[]
var rng=RandomNumberGenerator.new()
static var bloom:GradientTexture2D
var apex=119.
var practice:=false
func _init():
	if not bloom:
		bloom=GradientTexture2D.new()
		bloom.width=96
		bloom.height=96
		bloom.fill=GradientTexture2D.FILL_RADIAL
		bloom.fill_from=Vector2(.5,.5)
		bloom.fill_to=Vector2(1.,.5)
		bloom.gradient=Gradient.new()
		bloom.gradient.offsets=PackedFloat32Array([0.,.18,.47,.76,1.])
		bloom.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.72),Color(1,1,1,.32),Color(1,1,1,.09),Color(1,1,1,0)])
static func glow(v,p:Vector2,size:float,col:Color):
	v.draw_texture_rect(bloom,Rect2(p-Vector2.ONE*size,Vector2.ONE*size*2),false,col)


func reset():
	feedback.reset()
	shots.clear()
	hits.clear()
	breaks.clear()
	awards.clear()
	rng.seed=1238

const Imprint=preload("res://void_weapon.gd")
func bang(w,rocket:bool):
	var d=w.s.field
	var i=d.fired_id
	if i<0 or w.field.is_tool(i) or w.field.model(i) in [6,8]: return
	var dir=d.fire_vec
	if shots.size()>=64:shots.erase(shots.keys()[0])
	shots[w.s.tick]={"gun":w.field.model(i),"id":i,"phase":d.get("fired_phase",0),"origin":w.s.player,"time":w.s.time,"nose":dir*49.-Vector2(0,82),"port":dir*22.-Vector2(0,82),
		"type":w.field.ammo_style(d.fire_type),"hue":w.field.ammo_color(d.fire_type),"pending":true,"aim":dir,"rocket":rocket,"gain":rng.randf_range(.82,1.14),
		"spent":false,"twist":rng.randf_range(-.07,.07),"kick":rng.randf_range(-40.,40.),"quiet":d.mods[i][2]}
	if w.cfg.guns[i].has("owner") and d.fire_type==0 and d.get("fired_phase",0)==0:
		shots[w.s.tick].hue=Color(w.cfg.guns[i].tint)
func hit(w,p:Vector2,i:int,t:int,dir:Vector2):
	var obj:Dictionary=w.impact_object
	var kind:="paper" if practice else feedback.material(w,obj)
	var record:={"p":p,"offset":w.impact_offset,"t":w.s.time,"type":w.field.ammo_style(t),"hue":w.field.ammo_color(t),"ammo":w.cfg.ammo[t].id,
		"kind":kind,"item":w.field.model(i),"a":w.iso(dir).angle(),"r":rng.randf_range(-PI,PI)}
	if w.field.is_tool(i):
		record.hue=Color(w.cfg.guns[i].tint)
		record.item=8 # contact lacks casing or bullet hole
	record.finish=obj.has("species") and obj.hp<=0
	feedback.contact(w,record,obj)
	feedback.push(hits,record,56)

func wound(w):
	feedback.wound(w,rng.randf_range(-PI,PI))

func draw_floor(v):
	var w=v.game
	feedback.floor_marks(v,w,w.s.time+w.presentation_time)

func explosion(w,p:Vector2,radius:float,model:=-1,salvo:Dictionary={}):
	if breaks.size()>=22: breaks.pop_front()
	breaks.append({"p":p,"t":w.s.time,"size":radius,"spin":rng.randf_range(-.17,.17),"model":model})
	if not salvo.is_empty():breaks.back().salvo=salvo
func pickup(w,p:Vector2,xp:int):
	if not awards.is_empty() and w.s.time>=awards[0].t and w.s.time-awards[0].t<.48:
		awards[0].value+=xp
		awards[0].t=w.s.time
		awards[0].p=p
		return
	awards.clear()
	awards.append({"p":p,"t":w.s.time,"value":xp})

func trim(now:float):
	feedback.trim(now)
	for key in shots.keys():
		var life=now-shots[key].time
		if life<0. or life>1.65: shots.erase(key)
	for pool in [hits,breaks,awards]:
		for j in range(pool.size()-1,-1,-1):
			if now-pool[j].t>1. or now<pool[j].t: pool.remove_at(j)

func draw_ink(v):
	var w=v.game
	var now:float=w.s.time+w.presentation_time
	var body=w.screen(w.s.player)
	var d=w.s.field
	trim(now)
	v.draw_set_transform(Vector2.ZERO)
	if practice:feedback.floor_marks(v,w,now)
	feedback.surface(v,w,now)
	for shot in shots.values():
		if shot.pending:
			if d.riding<0:
				shot.nose=v.barrel-body
				shot.port=v.eject-body
			shot.pending=false
		var age=now-shot.time
		var i=shot.gun
		var where=w.screen(shot.origin)+v.kick
		var p=where+shot.nose
		# Latch the muzzle to the moving weapon during ignition only.
		if d.weapon==shot.id and age<.08 and d.riding<0 and d.dash<=0. and shot.aim.dot(v.gun_axis)>.78: p=v.barrel+v.kick
		if shot.phase>0 and age<.115 and not shot.quiet:
			var axis:Vector2=shot.aim.normalized()
			var u:float=age/.115
			var tint:Color=Imprint.TINT[shot.phase]
			var pos:Vector2=p+axis*(6.+u*23.)
			glow(v,pos,18.+shot.phase*4.,Color(tint,.8*(1.-u)))
			for side in [-1.,1.]:
				var end:Vector2=pos+axis*(5.+shot.phase*2.)+axis.orthogonal()*side*(3.+u*shot.phase*3.)
				Attack.streak(v,p,end,1.3+.5*shot.phase,Color(tint,1.-u))
			if shot.phase>=3:
				v.draw_arc(pos,3.+u*13.,0.,TAU,16,Color("79fffc",1.-u),1.4,true)
		if shot.rocket:
			if age<.15:
				Art.burst(v,5,where+shot.port-shot.aim*24,shot.aim.angle()+PI,82,Color(1,.9,.71,1.-age/.15))
			continue
		if age<.134 and not shot.quiet: Attack.muzzle(v,p,shot.aim.normalized(),i,age,shot.hue)
		if age<Art.FLASH_SEC[i]:
			var u=age/Art.FLASH_SEC[i]
			var gain=shot.gain*(.44 if shot.quiet else 1.)*w.cfg.guns[shot.id].get("flash_size",1.)
			var size=Art.FLASH_LEN[i]*gain*maxf(.72,w.art_scale)*(1.-.70*u*u)
			var rot=shot.aim.angle()+shot.twist
			if d.weapon==shot.id and d.riding<0 and shot.aim.dot(v.gun_axis)>.84: rot=v.gun_axis.angle()+shot.twist
			var hue=shot.hue
			glow(v,p,size*.71,Color(hue,.70*(1.-u)))
			Art.burst(v,i,p,rot,size,Color(1,.97,.86,1.-u*u),1.-.28*u)
			v.draw_circle(p,2.8+1.1*gain,Color("fff8dc"),true,-1,true)
		# Weapon-local pressure stroke follows recoil, never the camera.
		if not shot.quiet and age<Art.RETURN[i] and i in [2,3,4,5]:
			var recoil:=Art.recoil(i,age)
			var muzzle:float=shot.aim.angle()+PI
			var radius:float=Feedback.MASS[i]*maxf(.72,w.art_scale)*(12.+age*55.)
			v.draw_arc(p,radius,muzzle-.82,muzzle+.82,10,Color("fff4da",recoil*.45),1.45,true)
		if age<.39 and not shot.quiet:
			var u=age/.39
			var puff=p+shot.aim*12.*u-Vector2(0,19.*u)
			for j in 3: glow(v,puff+Vector2(j*2.-2,j*2.),5.+u*7.,Color("cdd8d9",.145*(1.-u)))
		if not shot.spent and age>=EJECT_DELAY[i]:
			shot.spent=true
			# Late pump/bolt actions can release after the player has moved.
			if d.weapon==shot.id and d.riding<0 and age<EJECT_DELAY[i]+.08:
				shot.port=v.eject-body
				shot.eject_origin=w.s.player
			feedback.expel(w,shot,EJECT_DELAY[i])
	for b in d.blasts:
		if b.has("battery"):Ordnance.fly(v,w,b)
		elif b.get("style","") in ["grenade","rocket"]: launch(v,w,b)
	for q in d.rounds: tracer(v,w,q)
	preload("res://hero/instrument_ink.gd").draw(v,practice)
	for spark in hits:
		var t=now-spark.t
		if t>=.23: continue
		impact_sparks(v,w,spark,t/.23)
	for blast in breaks: detonate(v,w,blast,now-blast.t)
	for cue in awards:
		var u=(now-cue.t)/.82
		if u>=1.: continue
		var p=body+Vector2(32,-94-32*u)
		var label="异界能量 +%d"%cue.value
		if u<.26:
			var hit=body-Vector2(0,(51.+w.s.height)*w.art_scale)
			var k=u/.26
			v.draw_arc(hit,5.+k*15.,0,TAU,24,Color("68fff6",.86*(1.-k)),2.,true)
			glow(v,hit,21.,Color("8c62ff",1.-k))
		v.txt(p+Vector2(1,2),label,17,Color("0a1729",1.-u*u))
		v.txt(p,label,17,Color("82ffea",1.-u*u))
	v.draw_set_transform(v.kick)

func impact_sparks(v,w,h:Dictionary,u:float):
	var p:Vector2=w.screen(h.p)+v.kick+h.lift
	if not Feedback.FRAME.has_point(p):return
	Attack.fracture(v,h,p,u)
	var hue:Color=h.hue
	var metal:bool=h.kind in ["metal","vehicle"]
	var hard:bool=metal or h.kind in ["wall","paper"]
	var size:float=h.mass*(1.+u*.3)
	var a:=1.-u
	var axis:=Vector2.from_angle(h.a)
	if h.kind=="rift":hue=Color("bb83ff")
	elif metal and h.ammo=="standard":hue=Color("ffba52")
	if u<.68:
		var tint:=Color.WHITE
		if h.type==2 or h.kind=="rift" or h.ammo=="frost":tint=hue.lightened(.21)
		tint.a=1.-smoothstep(.09,.66,u)
		Art.burst(v,7 if h.type==1 else 6,p,h.r+u*.5,(39. if hard else 27.)*size,tint)
		glow(v,p,size*17.,Color(hue,tint.a*.58))
	if h.ammo=="frost" or h.kind=="rift":
		var spin:float=h.r+u*.55
		v.draw_arc(p,4.+21.*u*size,0,TAU,6 if h.ammo=="frost" else 22,Color(hue,a),1.55,true)
		for j in 6:
			var d:=Vector2.from_angle(spin+j*TAU/6.)
			var c:=p+d*28.*u*size
			var r:=d*(5.-3.*u)*size
			var side:=r.orthogonal()*.37
			v.draw_colored_polygon(PackedVector2Array([c-r,c+side,c+r,c-side]),Color(hue,a))
	elif h.type==1 or h.ammo=="fast":
		for j in [-1.,1.]:
			var c:Vector2=p+axis.orthogonal()*j*size*4.
			v.draw_line(c-axis*11.*a,c+axis*(12.+18.*u)*size,Color(hue,a),1.4,true)
		if h.ammo=="glass":
			for j in 3:
				var d:=Vector2.from_angle(h.r+j*2.1)
				var c:=p+d*size*(7.+18.*u)
				v.draw_line(c,c+d.rotated(.65)*(7.-4.*u),Color("e6c8ff",a),1.9,true)
	elif h.type==2:
		for j in 4:
			var drift:=Vector2.from_angle(j*2.4+h.r)*(5.+j*2.)*size
			var c:=p+drift*sqrt(u)-Vector2(0,u*u*27.)
			v.draw_circle(c,(2.+float(j%2))*a,Color(hue,a),true,-1,true)
			if h.ammo=="tracer":v.draw_line(c,c+axis*7.*a,Color("ffdf82",a),1.35,true)
	# Concrete throws short chips, armor throws longer reflected sparks.
	for j in (7 if metal else (5 if hard else 2)):
		var d:=Vector2.from_angle(h.r+j*2.4)
		if hard:d=(d-axis*.65).normalized()
		var dist:float=(15.+(j*13)%29)*size*(1.22 if metal else .81)
		var to:=p+d*dist*(1.-a*a)+Vector2.DOWN*19.*u*u
		if h.kind=="wall" and j%2==0:
			v.draw_line(to-d*3.,to,Color("afa6a5",a),2.75,true)
		else:
			v.draw_line(to-d*(10. if metal else 5.)*a,to,Color(hue,a),1.95,true)
			if metal:v.draw_circle(to,1.14,Color("fffac3",a),true,-1,true)

func tracer(v,w,q,remote=null):
	var i=w.field.model(q.gun)
	var k=w.field.ammo_style(q.type)
	var color=w.field.ammo_color(q.type)
	var phase:int=q.get("phase",0)
	var owner:String=w.cfg.guns[q.gun].get("owner","")
	if phase:color=Imprint.TINT[phase]
	elif owner!="" and q.type==0:color=Color(w.cfg.guns[q.gun].tint)
	var gain=clampf(q.residual/.046,0.,1.) if q.residual>0. else 1.
	var width=STROKE[i]*[1.,1.06,1.22][k]*w.cfg.ammo[q.type].get("trail_width",1.)
	var socket=shots[q.born].nose if shots.has(q.born) else w.iso(q.dir).normalized()*36*w.art_scale-Vector2(0,76+q.height)*w.art_scale
	if remote!=null:socket=remote
	var from=w.screen(q.start)+socket+v.kick
	var head=w.screen(q.p)-w.aim_offset+v.kick
	var dir=w.iso(q.dir).normalized()
	# Converge to the swept hit plane over the first few frames.
	if q.has("assist_offset"):
		var progress:=clampf(q.length/q.assist_stop,0.,1.)
		head+=(socket+w.aim_offset).lerp(q.assist_offset,progress)
	elif q.residual<=0:
		var ease=clampf(q.length/maxf(90.,w.ground(q.cursor).length()),0.,1.)
		head+=(socket+w.aim_offset)*(1.-ease)
	var dist=from.distance_to(head)
	if dist<1.5 or dir.dot(head-from)<0.: return
	var axis=from.direction_to(head)
	var length=minf(dist,TRAIL[i]*[1.,1.37,1.11][k]*gain*w.cfg.ammo[q.type].get("trail_length",1.))
	var tail=head-axis*length
	v.draw_line(tail,head,Color(color,.13*gain),width*3.2,true)
	glow(v,head,width*4.4,Color(color,.62*gain))
	v.draw_line(tail,head,Color(color,.78*gain),width,true)
	v.draw_line(head-axis*(length*.63),head,Color("fff7d2",.85*gain),width*.56,true)
	var flank=axis.orthogonal()
	if owner!="" and length>11.:
		match owner:
			"echo":
				for step in 2:
					var p:Vector2=head-axis*(6.+15.*step)
					var hoop:=PackedVector2Array()
					for j in 15:
						var a:=j*TAU/14.
						hoop.append(p+(axis*.32*cos(a)+flank*sin(a))*(6.+2.*step))
					v.draw_polyline(hoop,Color(color,.73*gain),1.6,true)
			"rue":
				preload("res://hero/duty_ink.gd").cross_at(v,head-axis*10.,4.75,Color(color,gain))
			"polaris":
				preload("res://hero/identity.gd").star(v,head,7.,Color(color,gain))
			"sparrow":
				for j in [-1.,1.]:v.draw_line(tail+flank*j*4.,head-axis*10.,Color(color,.65*gain),1.3,true)
			"ratchet":
				v.draw_line(head-axis*7.,head,Color(color,.8*gain),4.6,true)
			"flare":
				v.draw_circle(head,2.3,Color("ffcf78",gain),true,-1,true)
	if phase>=2:
		Attack.streak(v,tail+flank*phase,head,1.25,Color("5affea",gain*.91))
		if phase==4:Attack.streak(v,tail-flank*4.,head,1.5,Color("b089ff",gain*.9))
	if k==1:
		v.draw_line(tail+flank*3.,head+flank*2.,Color(color,.76*gain),1.,true)
		v.draw_line(tail-flank*3.,head-flank*2.,Color(color,.76*gain),1.,true)
		v.draw_line(head-axis*7.-flank*3.,head+axis*4.,Color("aaefff",gain),2.25,true)
		v.draw_line(head-axis*7.+flank*3.,head+axis*4.,Color("aaefff",gain),2.25,true)
	elif k==2:
		for j in 6:
			var pos=head-axis*length*(j/6.)+flank*sin(q.age*42.+j*3.5+q.seed)*j*1.1
			v.draw_circle(pos,(3.7-.52*j),Color(color,(.93-j*.1)*gain),true,-1,true)
	elif i==4:
		v.draw_line(tail-axis*length*.5,tail,Color(color,.3*gain),1.4,true)
	v.draw_line(head-axis*minf(9.,length),head,Color("ffffe6",gain),width*1.41,true)
	v.draw_circle(head,width*1.16,Color("fffcec",gain),true,-1,true)

func launch(v,w,b):
	var t=clampf(1.-b.left/b.total,0.,1.)
	var start=w.screen(b.origin)+v.kick-Vector2(0,83+b.height)*w.art_scale
	var end=w.screen(b.p)+v.kick
	if b.style=="rocket":
		if shots.has(b.get("born",-1)):
			start=w.screen(b.origin)+v.kick+shots[b.born].nose
		else: start=start.move_toward(end,minf(49.,start.distance_to(end)*.45))
		var axis=start.direction_to(end)
		var p=start.lerp(end,t)
		if b.get("phase",0)>0:glow(v,p,50.,Imprint.TINT[b.phase])
		v.draw_line(start,p,Color("e3d7b936"),6,true)
		for j in 9:
			var k=j/9.
			v.draw_circle(p.lerp(start,k)+Vector2.UP*9*k,3.+4.*k,Color("696b76",.55-.3*k),true,-1,true)
		Art.burst(v,1,p-axis*10.,axis.angle()+PI,47.,Color(1,.85,.48))
		v.draw_line(p-axis*14,p+axis*5.,Color("122134"),10,true)
		v.draw_line(p-axis*13,p+axis*4.,Color("b4b661"),7,true)
		v.draw_line(p+axis*4,p+axis*12,Color("ff8449"),5,true)
	else:
		if t<.165: return
		var air=clampf((t-.165)/.645,0.,1.)
		var base=start.lerp(end,air)
		var y=4.*air*(1.-air)*minf(apex,50.+.13*start.distance_to(end))
		if t>.81: y=14.*sin(PI*(t-.81)/.19)
		var p=base-Vector2(0,y+9.)
		for k in 5:
			var prev=maxf(0.,air-(k+1)*.019)
			var trail=start.lerp(end,prev)-Vector2(0,4.*prev*(1.-prev)*minf(apex,50.+.13*start.distance_to(end))+9.)
			if t<.81: v.draw_circle(trail,3.-k*.3,Color("ffe071",.76-.13*k),true,-1,true)
		glow(v,p,20.+b.get("phase",0)*5.,Color(Imprint.TINT[b.phase] if b.get("phase",0)>0 else Color("ffe789"),.59+sin(t*24.)*.18))
		var tr=Transform2D(t*11.,p).scaled_local(Vector2.ONE*.135).translated_local(-Art.CENTER[6])
		Art.draw(v,6,tr)
		v.draw_circle(p+Vector2(4,-6),2.8,Color("ff532f") if t>.53 else Color("ffe770"),true,-1,true)

func shatter(v,w,b,t:float):
	var p=w.screen(b.p)+v.kick
	var size:float=b.size
	if t<.13:
		var a=1.-t/.13
		glow(v,p-Vector2(0,39),size*1.65,Color(1.,.66,.24,a))
		Art.burst(v,6,p-Vector2(0,40),b.spin,size*1.63,Color(1.,.95,.77,a))
	for side in [-1.,1.]:
		var u=(t-(.14 if side<0 else .24))/.58
		if u<0. or u>=1.: continue
		var center=p+size*Vector2(side*(.26+.14*u),-.24-.52*u)
		Art.burst(v,8,center,b.spin+side*.42,size*(.34+.77*sqrt(u)),Color(1.,.78,.64,1.-smoothstep(.18,1.,u)))
	for i in 20:
		var u=t/(.68+i*.016)
		if u>=1.: continue
		var a=Vector2.from_angle(i*2.4+b.spin)
		var pos=p+a*size*(.74+.39*sin(i*3.9))*Vector2(1.,.52)*(1.-pow(1.-u,2.))
		pos.y-=(1.-u)*26.+u*(1.-u)*(174.+11.*i)
		var f=Vector2.from_angle(11.*u+i*4.7)*(3.+i%6)
		var hue=Color("ffd269") if u<.35 else Color("8794a7")
		v.draw_line(pos-f,pos+f,Color("141824"),5.,true)
		v.draw_line(pos-f-Vector2.DOWN,pos+f*.46-Vector2.DOWN,hue,2.,true)

func detonate(v,w,b,t:float):
	if b.has("salvo"):
		Ordnance.detonate(v,w.screen(b.p)+v.kick,b.salvo,t)
		return
	if b.model>=0: shatter(v,w,b,t)
	if t>.74: return
	var u=t/.74
	var p=w.screen(b.p)+v.kick
	var size=b.size
	var top=p-Vector2(0,8.+size*.33*u)
	if b.model>=0: top.y-=size*.26
	var k=1.-pow(1.-u,4.)
	if u<.58:
		v.draw_set_transform(p,0,Vector2(1,.5))
		v.draw_arc(Vector2.ZERO,size*k,0.,TAU,42,Color("ffd884",1.-u/.58),4.5,true)
		v.draw_set_transform(Vector2.ZERO)
		glow(v,top,size*1.26*k,Color("ff7221",.88*(1.-u/.58)))
	Art.burst(v,8,top,b.spin,size*(.62+.78*k),Color(1.,1.,1.,1.-smoothstep(.22,.89,u)))
	for j in 17:
		var axis=Vector2.from_angle(j*2.4+b.spin)
		var pos=p+axis*size*(.46+.54*k)*Vector2(1,.61)+Vector2(0,-sin(PI*u)*(10+j*4))
		v.draw_line(pos-axis*9.,pos,Color("ffbc52",1.-u),2.2,true)
