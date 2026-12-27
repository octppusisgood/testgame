extends RefCounted
## Simulation only. All timestamps use the host's battle clock, and all state
## belongs to a durable actor (or a shared target), never to a rig or UI node.
const Roster=preload("res://hero/roster.gd")
const SWEEP:=290.
const SWING:=PI*84./180.
const ECHO_RADIUS:=1100.
const AID_RADIUS:=240.
const DEPOT_RADIUS:=260.
const TETHER:=540.

static func notice(w,what:String)->bool:
	w.info(what)
	return false

static func active(a:Dictionary,t:float)->bool:
	return a.has("duty") and t<a.duty.stop

static func second(a:Dictionary,t:float)->bool:
	return a.get("agent_id")=="sparrow" and active(a,t)

static func step(w,a:Dictionary):
	if a.get("agent_id")!="rue" or not a.has("duty"):return
	var k:Dictionary=a.duty
	if k.cast<0 or k.pulse>=5:return
	if w.s.time>=k.cast+k.pulse:
		heal(w,k.spot,AID_RADIUS,8.,false)
		k.pulse+=1

static func activate(w)->bool:
	var s:Dictionary=w.s
	var a:Dictionary=w.actor()
	var f:Dictionary=s.field
	if not a.has("duty") or s.hp<=0. or s.outcome!="":return false
	if w.party and not w.party.alive(w.active_player):return false
	if f.inside>=0 or f.riding>=0:return notice(w,"请先离开建筑或载具")
	if f.dash>0. or s.air>0. or not f.task.is_empty():return notice(w,"当前动作结束后再发动")
	var profile:=Roster.read(a.agent_id)
	var k:Dictionary=a.duty
	if second(a,s.time):return recall(w,k)
	if s.time<k.ready:return notice(w,"%s  ·  还需 %.1f 秒"%[profile.skill,k.ready-s.time])
	var p:Vector2=s.player
	var dir:=Vector2.from_angle(s.face)
	var message:String=profile.call+"  ·  "+profile.skill
	match a.agent_id:
		"sparrow":
			if w.pedestrian_blocked(p,19.):return notice(w,"这里没有落脚点")
			message+="   ·   6 秒内再次发动可折返"
			s.exhausted=false
		"flare":
			var hits:=breach(w,p,dir)
			if hits==0:return notice(w,"朝向近处的入侵者发动破阵")
			message+="   ·   命中 %d 个目标"%hits
		"rue":
			k.pulse=0
			message+="   ·   在花环内接受救护"
		"ratchet":
			if k.stock<1:return notice(w,"没有回收件   ·   击杀入侵者回收零件")
			var rounds:=issue_ammo(w,p)
			if rounds==0:return notice(w,"附近没有缺少普通弹的主副武器")
			k.stock-=1
			message+="   ·   已装填 %d 发   余 %d 份"%[rounds,k.stock]
		"polaris":
			if s.get("command_until",0.)>s.time:return notice(w,"统筹指令正在生效，无需重复下令")
			s.command_until=s.time+profile.duration
			message+="   ·   全队减伤，营地防护与生产加速"
		"echo":
			k.echo=survey(w,p)
			s.survey_until=s.time+profile.duration
			mark_echo(w,p,ECHO_RADIUS,profile.duration)
			message+="   ·   共享 %d 个坐标"%k.echo.size()
		_:return false
	k.spot=p
	k.dir=dir
	k.cast=s.time
	k.stop=s.time+profile.duration
	k.ready=s.time+profile.recast
	w.senses.power(w)
	step(w,a)
	w.info(message)
	return true

static func recall(w,k:Dictionary)->bool:
	var s:Dictionary=w.s
	var start:Vector2=s.player
	var dest:Vector2=k.spot
	var meters:=start.distance_to(dest)
	if meters>TETHER:return notice(w,"超出信标范围，靠近后重试")
	if not w.clear_line(start,dest):return notice(w,"折返路线受阻")
	# Validate the whole swept path including bridges and the character's
	# radius. A vehicle or newly placed wall must not strand the player.
	var steps:=maxi(1,ceili(meters/13.))
	for i in range(1,steps+1):
		var p:=start.lerp(dest,float(i)/steps)
		if w.pedestrian_blocked(p,20.):return notice(w,"落点或折返路线受阻")
		for b in s.buildings:
			if b.hp>0. and b.p.distance_squared_to(p)<44.*44.:return notice(w,"折返路线被工事挡住")
	k.stop=s.time
	k.return_from=start
	k.return_at=s.time
	s.player=dest
	s.vel=Vector2.ZERO
	w.stride_velocity=Vector2.ZERO
	w.info("燕子  ·  返回信标")
	return true

static func breach(w,p:Vector2,dir:Vector2)->int:
	var candidates:=[]
	var edge:=cos(SWING*.5)
	for u in w.crowd.units:
		if u.hp<=0.:continue
		var offset:Vector2=u.p-p
		var ds:=offset.length_squared()
		if ds>SWEEP*SWEEP or ds>1. and dir.dot(offset.normalized())<edge:continue
		candidates.append([ds,u])
	candidates.sort_custom(func(x,y):return x[0]<y[0] if x[0]!=y[0] else x[1].uid<y[1].uid)
	var n:=0
	for pair in candidates:
		var enemy:Dictionary=pair[1]
		if enemy.hp<=0 or not w.clear_line(p,enemy.p):continue
		var resistance:float=w.rift.ARMOR[enemy.tier] if enemy.has("tier") else 0.
		w.field.deal(enemy,85.*(1.-resistance))
		w.fx.emit("hit",enemy.p,w.iso(dir))
		n+=1
		if n>=14:break
	return n

static func seats(w)->Array:return w.party.seat_order if w.party else [1]
static func body(w,id:int)->Dictionary:
	return w.s if not w.party or id==w.active_player else w.party.personal[id].body

static func heal(w,p:Vector2,r:float,amount:float,only_one:bool)->int:
	var candidates:=[]
	for id in seats(w):
		if w.party and not w.party.alive(id):continue
		var b:=body(w,id)
		var cap:float=w.life() if id==w.active_player else w.party.personal[id].get("life",100.+15.*w.s.players[id].stats.life+2.*w.party.personal[id].kit.perks[0])
		if b.hp>0 and b.hp<cap and p.distance_squared_to(b.player)<=r*r:candidates.append([b,cap,b.player])
	for m in w.s.field.members:
		if m.hp<=0 or m.get("down",0.)>0:continue
		var cap:float=m.get("base_hp",100.)+(40. if m.get("vest",0)>0 else 0.)
		if m.hp<cap and p.distance_squared_to(m.p)<=r*r:candidates.append([m,cap,m.p])
	if only_one and candidates.size()>1:
		var lowest=0
		for j in range(1,candidates.size()):
			if candidates[j][0].hp/candidates[j][1]<candidates[lowest][0].hp/candidates[lowest][1]:lowest=j
		candidates=[candidates[lowest]]
	for row in candidates:
		row[0].hp=minf(row[1],row[0].hp+amount)
		if only_one:
			w.actor().duty.mend=row[2]
			w.actor().duty.mend_at=w.s.time
	return candidates.size()

static func issue_ammo(w,p:Vector2)->int:
	var caller:int=w.active_player
	var total:=0
	for id in seats(w):
		if w.party and not w.party.alive(id):continue
		if p.distance_squared_to(body(w,id).player)>DEPOT_RADIUS*DEPOT_RADIUS:continue
		if w.party:w.party.focus(id)
		var s:Dictionary=w.s
		var d:Dictionary=s.field
		if d.unarmed:continue
		var options:Array=[d.weapon]
		for index in d.slots:
			if index>=0 and index not in options:options.append(index)
		for index:int in options:
			if index not in d.guns or not w.field.is_firearm(index) or d.types[index]!=0:continue
			var capacity:int=w.field.mag_for(index)
			var count:=mini(capacity-w.field.loaded(index),mini(24,ceili(capacity*.5)))
			if count<=0:continue
			d.clip[index]=w.field.loaded(index)+count
			if index==d.weapon:
				s.ammo=d.clip[index]
				if s.ammo>=capacity:s["reload"]=0.
			total+=count
			if caller!=id:w.info("棘轮补给   ·   %s +%d 发"%[w.cfg.guns[index].name,count])
			break
	if w.party:w.party.focus(caller)
	return total

static func survey(w,p:Vector2)->Array:
	# Materialise a bounded list only on a cast, not a full map scan per frame.
	var picks:=[]
	for obj in w.s.nests:
		if obj.hp>0 and obj.p.distance_squared_to(p)<=ECHO_RADIUS*ECHO_RADIUS:picks.append({"kind":"nest","p":obj.p,"id":obj.id})
	for obj in w.s.field.get("citizens",{}).values():
		if not obj.used and not obj.get("dead",false) and obj.p.distance_squared_to(p)<=ECHO_RADIUS*ECHO_RADIUS:
			picks.append({"kind":"civilian","p":obj.p,"id":obj.citizen})
	var caches:=[]
	for obj in w.s.boxes:
		if obj.used or obj.p.distance_squared_to(p)>ECHO_RADIUS*ECHO_RADIUS:continue
		if obj.kind not in ["crate","rescue"]:continue
		var row={"kind":obj.kind,"p":obj.p,"id":obj.id}
		if obj.kind=="rescue":picks.append(row)
		else:caches.append(row)
	caches.sort_custom(func(x,y):return p.distance_squared_to(x.p)<p.distance_squared_to(y.p))
	picks.append_array(caches.slice(0,12))
	return picks

static func dismiss(s:Dictionary,kind:String,id:int):
	if s.get("survey_until",0.)<=s.time:return
	for a in s.players.values():
		if a.get("agent_id")!="echo" or a.duty.stop<=s.time:continue
		var found:Array=a.duty.echo
		for i in range(found.size()-1,-1,-1):
			if found[i].kind==kind and found[i].id==id:found.remove_at(i)

static func mark_echo(w,p:Vector2,radius:float,life:float):
	var end:float=w.s.time+life
	w.s.echo_until=maxf(w.s.get("echo_until",0.),end)
	for e in w.crowd.units:
		if e.hp>0. and p.distance_squared_to(e.p)<=radius*radius:e.radar_until=maxf(e.get("radar_until",0.),end)

static func impact(w,q:Dictionary,e:Dictionary,distance:float,old:float):
	if old<=0 or e.hp>=old or not e.has("uid"):return
	var a:Dictionary=w.actor()
	if not a.has("duty"):return
	var k:Dictionary=a.duty
	var t:float=w.s.time
	var assigned:bool=w.cfg.guns[q.gun].get("owner","")==a.agent_id
	if a.agent_id=="ratchet" and e.hp<=0 and assigned and w.s.field.get("operator_trial",false):k.wrench_kills=k.get("wrench_kills",0)+1
	if a.agent_id=="ratchet" and e.hp<=0 and k.stock<4:
		k.progress+=2 if assigned else 1
		if k.progress>=6:
			k.progress-=6
			k.stock+=1
			w.info("回收件 +1   ·   库存 %d / 4"%k.stock)
	if not assigned:return
	match a.agent_id:
		"sparrow":
			if q.get("stride",false) and t-k.last>=.25:
				w.s.stamina=minf(w.field.endurance(),w.s.stamina+2.)
				k.last=t
		"flare":
			if distance<=200. and e.hp>0:
				e.burn=maxf(2.,e.get("burn",0.))
				if w.s.field.get("operator_trial",false) and k.cast>=0.:w.s.field.training_hit=true
				if w.party:e.burn_owner=w.active_player


