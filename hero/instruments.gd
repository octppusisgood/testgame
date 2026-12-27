extends RefCounted
## Authoritative field tools. Only bounded points/times travel in player
## state. Visuals read this state and never apply damage themselves.
const Duty=preload("res://hero/duty.gd")
const Driving=preload("res://city/driving.gd")
const Fleet=preload("res://city/fleet.gd")
const Void=preload("res://void_weapon.gd")
const AID:=260.
const FIX:=196.
const ORDER:=380.
const RESONATE:=460.
const MARK_BONUS:=1.2

static func tool_state(w)->Dictionary:
	return w.actor().get_or_add("instrument",{})

static func enabled(w)->bool:
	var s:Dictionary=w.s
	return s.hp>0. and s.outcome=="" and s.field.inside<0 and s.field.dash<=0. and not s.field.unarmed and (not w.party or w.party.alive(w.active_player))

# Query only intersecting cells during dense battles. For equal distances
# keep the simulation-array order, including after a restored keyframe.
static func targets(w,p:Vector2,reach:float,limit:int,dir:=Vector2.ZERO,angle:=360.,tracked:=false,agents_only:=false)->Array:
	var pool:Array=[]
	var close:bool=w.crowd.units.size()>=80
	if close:
		for i in w.crowd.close_ids(p,reach):pool.append(w.crowd.units[i])
	else:pool.append_array(w.crowd.units)
	if not agents_only:
		pool.append(w.s.portal)
		pool.append(w.s.boss)
		pool.append_array(w.s.nests)
	var edge:=cos(deg_to_rad(angle*.5))
	var rows:=[]
	var n:=0
	for e:Dictionary in pool:
		n+=1
		if e.hp<=0. or (tracked and e.get("radar_until",0.)<=w.s.time):continue
		var delta:Vector2=e.p-p
		var ds:=delta.length_squared()
		if ds>reach*reach:continue
		if angle<360. and ds>.01 and dir.dot(delta)<edge*sqrt(ds):continue
		rows.append([ds,n,e])
	rows.sort_custom(func(x,y):return x[0]<y[0] if x[0]!=y[0] else x[1]<y[1])
	var result:=[]
	for row in rows:
		var obj:Dictionary=row[2]
		if row[0]>.01 and not w.clear_line(p,obj.p):continue
		result.append(obj)
		if result.size()>=limit:break
	return result

static func strength(w,i:int)->float:
	var f=w.field
	var d:Dictionary=f.d
	var e:Dictionary=w.cfg.guns[i]
	var v:float=e.damage*(1.+f.gear_stat("damage")+d.level[i]*.09+d.perks[5 if e.owner=="ratchet" else 4]*.03)+w.actor().stats.damage*3
	v=maxf(0.,v)*maxf(0.,1.+f.bonus(i,"damage"))*Void.multiplier(f.phase(i))
	if d.mastery>=4:v*=1.1
	if d.mastery>=8:v*=1.15
	if d.mastery>=10:v*=1.25
	return v

static func mark(s:Dictionary,e:Dictionary,life:float):
	e.designated=maxf(e.get("designated",0.),s.time+life)
	s.designation_until=maxf(s.get("designation_until",0.),e.designated)

static func hit(w,e:Dictionary,i:int,value:float,origin:Vector2)->bool:
	if e.hp<=0. or w.s.outcome!="":return false
	var f=w.field
	var dist:=origin.distance_to(e.p)
	var prior:float=e.hp
	if e.has("tier"):value*=1.-w.rift.ARMOR[e.tier]
	f.deal(e,f.contact_damage(i,e,dist,0,value))
	if e.hp>=prior:return false
	f.on_impact(i,e,dist,0,prior)
	Duty.impact(w,{"gun":i},e,dist,prior)
	if e.hp<=0:
		f.d.kill_timer=f.mut("combat_regen")
		w.s.hp=minf(w.life(),w.s.hp+f.mut("lifesteal"))
	var dir:=origin.direction_to(e.p)
	w.fx.emit("hit",e.p,w.iso(dir))
	w.impact_object=e
	w.impact.emit(e.p,i,0,dir)
	w.impact_object={}
	return true

static func perform(w,aim:Vector2):
	if not enabled(w):return
	var s:Dictionary=w.s
	var f=w.field
	var d:Dictionary=s.field
	var spec:Dictionary=f.gun()
	var i:int=d.weapon
	var a:Dictionary=w.actor()
	var k:=tool_state(w)
	var origin:Vector2=s.player
	var dir:=Vector2.from_angle(s.face)
	var at:=origin+dir*float(spec.reach)
	w.shot_pick={}
	var pick:Dictionary=w.pick_enemy.call() if w.pick_enemy.is_valid() else {}
	if not pick.is_empty() and pick.get("unit",{}).get("hp",0.)>0. and w.clear_line(origin,pick.unit.p):
		dir=origin.direction_to(pick.unit.p)
		if not dir.is_zero_approx():s.face=dir.angle()
	if spec.owner=="polaris":
		# Keep the designated ground position fixed, even if the tracked
		# enemy moves, the player turns, or another weapon is selected.
		if k.has("pending"):return
		var offset:Vector2=pick.unit.p-origin if not pick.is_empty() else w.ground_at(aim)
		at=origin+offset.limit_length(float(spec.reach))
		if not offset.is_zero_approx():
			dir=offset.normalized()
			s.face=dir.angle()
		if not w.clear_line(origin,at):
			s.cd=.18
			if k.get("blocked_at",-3.)<s.time-.9:
				w.info("指挥板  ·  落点被遮挡")
				k.blocked_at=s.time
			return
	d.fired_at=s.time
	d.fired_id=i
	d.fired_phase=f.phase(i)
	d.swap_at=-1000.
	d.melee=0.
	d.fire_type=0
	s.attack=.235
	s.cd=spec.cooldown*(.9 if d.mastery>=5 else 1.)/maxf(.1,1.+f.bonus(i,"rate"))
	s.combat=5.
	f.trait_event(i,"shot")
	k.primary={"id":spec.owner,"from":origin,"at":s.time,"dir":dir,"targets":[],"p":at,"phase":d.fired_phase}
	w.fx.emit("tool_"+spec.owner,origin,w.iso(dir))
	var power:=strength(w,i)
	if spec.owner=="polaris":
		k.pending={"gun":i,"from":origin,"p":at,"due":s.time+spec.delay,"strength":power,"phase":d.fired_phase}
		return
	for e:Dictionary in targets(w,origin,spec.reach,spec.targets,dir,spec.angle):
		if not hit(w,e,i,power,origin):continue
		k.primary.targets.append(e.p)
		if spec.owner=="echo" and e.hp>0.:
			e.radar_until=maxf(e.get("radar_until",0.),s.time+4.)
			s.echo_until=maxf(s.get("echo_until",0.),e.radar_until)
			if e.has("uid"):e.slow=maxf(e.get("slow",0.),2.)
	if spec.owner=="rue" and not k.primary.targets.is_empty() and a.has("duty"):
		k.pulses=(int(k.get("pulses",0))+1)%3
		if k.pulses==0:
			Duty.heal(w,origin,AID,6.,true)
			k.cycles=k.get("cycles",0)+1

static func step(w):
	var a:Dictionary=w.actor()
	if not a.has("instrument") or not a.instrument.has("pending"):return
	var k:Dictionary=a.instrument
	var req:Dictionary=k.pending
	var s:Dictionary=w.s
	if s.time<req.due:return
	k.erase("pending")
	if s.outcome!="" or s.hp<=0.:return
	var spec:Dictionary=w.cfg.guns[req.gun]
	var points:=[]
	for e:Dictionary in targets(w,req.p,spec.radius,spec.targets):
		var locked:bool=e.get("designated",0.)>s.time
		if not hit(w,e,req.gun,req.strength*(MARK_BONUS if locked else 1.),req.from):continue
		if locked and s.field.get("operator_trial",false):s.field.training_hit=true
		points.append(e.p)
		if e.hp>0.:mark(s,e,4.)
	w.fx.emit("tool_strike",req.p,Vector2.ZERO)
	k.strike={"at":s.time,"p":req.p,"targets":points,"phase":req.phase}

static func repair(w)->Dictionary:
	var origin:Vector2=w.s.player
	var best:={}
	var ratio:=1.
	var maximum:=0.
	var anchor:=origin
	for group in [w.s.buildings,w.s.field.cars]:
		for target:Dictionary in group:
			if target.hp<=0:continue
			var point:Vector2=target.p
			if target.has("footprint"):
				# Claimed buildings provide cover themselves. Work from the
				# nearest facade, never from a point inside their walls.
				var rect:Rect2=target.footprint
				point=origin.clamp(rect.position,rect.end)
			if origin.distance_squared_to(point)>FIX*FIX:continue
			if target.has("footprint"):point=point.move_toward(origin,1.)
			var car:=target.has("model")
			var cap:float=Fleet.max_hp(target.model) if car else target.max
			if cap<=0. or target.hp/cap>=ratio:continue
			if not w.clear_line(origin,point,not car):continue
			if car:
				var obstruction:=Driving.first_hit(w,origin,origin.direction_to(point),origin.distance_to(point))
				if not obstruction.is_empty() and not is_same(obstruction.car,target):continue
			best=target
			anchor=point
			ratio=target.hp/cap
			maximum=cap
	if best.is_empty():return {}
	var prior:float=best.hp
	best.hp=minf(maximum,best.hp+ceilf(maximum*.25))
	if not best.has("model"):w.field.sync_house(best)
	else:
		best.previous_hp=best.hp
		best.hit_at=-10.
	return {"p":anchor,"amount":best.hp-prior}

static func special(w)->bool:
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var a:Dictionary=w.actor()
	if not enabled(w) or d.riding>=0 or not d.task.is_empty():return w.fail("请在地面使用器械")
	if d.special>0:return w.fail("器械冷却中")
	var spec:Dictionary=w.field.gun()
	var points:=[]
	var origin:Vector2=s.player
	var line:String=spec.name+"   ·   "+spec.skill
	match spec.owner:
		"rue":
			if not a.has("duty") or Duty.heal(w,origin,AID,22.,true)==0:return w.fail("附近没有需要救护的伤员")
			points.append(a.duty.mend)
		"ratchet":
			if not a.has("duty") or a.duty.stock<1:return w.fail("需要 1 份回收件  ·  用扳手击杀可回收")
			var result:=repair(w)
			if result.is_empty():return w.fail("靠近受损载具或营地工事，残骸无法修复")
			a.duty.stock-=1
			points.append(result.p)
			line+="   ·   耐久 +%d    余 %d 份"%[roundi(result.amount),a.duty.stock]
		"polaris":
			for u in targets(w,origin,ORDER,16,Vector2.ZERO,360.,false,true):
				mark(s,u,6.)
				points.append(u.p)
			if points.is_empty():return w.fail("附近没有可集火的入侵者")
			line+="   ·   标记 %d 个目标"%points.size()
		"echo":
			var damage:=strength(w,d.weapon)*3.
			for u in targets(w,origin,RESONATE,12,Vector2.ZERO,360.,true):
				if hit(w,u,d.weapon,damage,origin):points.append(u.p)
			if points.is_empty():return w.fail("先用声波扫描或回声测绘追踪附近的目标")
			s.combat=5.
			line+="   ·   共振 %d 个信号"%points.size()
		_:return false
	var k:=tool_state(w)
	k.special_at=s.time
	k.secondary={"id":spec.owner,"from":origin,"targets":points,"at":s.time,"phase":w.field.phase(d.weapon)}
	d.special=spec.cooldown_skill
	d.buff=0.
	d.times[d.weapon]={"buff":0.,"special":d.special}
	w.field.trait_event(d.weapon,"skill")
	w.info(line)
	w.fx.emit("tool_alt_"+spec.owner,origin,Vector2.ZERO)
	return true

