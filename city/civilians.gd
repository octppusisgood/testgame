extends RefCounted
## Local street encounters. Only plain save data belongs to the world. The
## actor's stable citizen index survives rescue, redeployment and departure.
const Skills=preload("res://talents.gd")
const Driving=preload("res://city/driving.gd")
const FootRoutes=preload("res://city/foot_routes.gd")
var paths:=FootRoutes.new()
const PEOPLE=preload("res://sprites/city/npcset.png")
const STRIDE=preload("res://sprites/city/npcstride.png")
# Per-frame foot baselines prevent a change of direction from changing height.
const BODY_FRAMES:=[
	Rect2(95,7,130,304),Rect2(402,11,140,298),Rect2(702,13,172,294),Rect2(1031,9,126,300),
	Rect2(87,314,140,312),Rect2(398,316,144,308),Rect2(690,316,186,308),Rect2(1029,313,134,311),
	Rect2(95,630,128,306),Rect2(400,630,132,306),Rect2(696,630,184,302),Rect2(1033,630,122,306),
	Rect2(85,941,148,308),Rect2(392,941,150,308),Rect2(692,941,182,308),Rect2(1027,940,142,309)]
const STEP_FRAMES:=[
	Rect2(119,5,106,308),Rect2(402,5,136,308),Rect2(704,5,158,308),Rect2(999,5,196,306),
	Rect2(111,316,110,306),Rect2(394,313,148,311),Rect2(696,314,164,310),Rect2(989,316,216,306),
	Rect2(111,627,114,309),Rect2(402,627,132,309),Rect2(700,628,154,308),Rect2(997,628,208,308),
	Rect2(99,940,126,309),Rect2(390,940,156,309),Rect2(690,940,172,309),Rect2(989,940,216,309)]
const HURT=preload("res://sprites/city/npchurt.png")
const DOWN=preload("res://sprites/city/npcdown.png")
const HURT_FRAMES:=[
	Rect2(59,11,196,300),Rect2(366,15,182,290),Rect2(714,17,138,296),Rect2(1037,29,134,282),
	Rect2(55,320,212,304),Rect2(350,320,204,302),Rect2(700,336,146,290),Rect2(1025,344,148,282),
	Rect2(49,632,228,304),Rect2(374,634,184,300),Rect2(700,642,152,298),Rect2(1033,658,146,280),
	Rect2(53,945,216,308),Rect2(356,945,208,304),Rect2(692,959,166,294),Rect2(1025,969,150,284)]
# Fallen characters cross the raw atlas quarters. Use individual bounds.
const DOWN_FRAMES:=[
	Rect2(45,57,161,240),Rect2(302,73,266,225),Rect2(585,131,320,119),Rect2(922,107,321,135),
	Rect2(33,365,196,258),Rect2(286,365,279,247),Rect2(582,430,329,129),Rect2(921,425,320,124),
	Rect2(30,664,195,266),Rect2(282,677,281,252),Rect2(579,726,338,141),Rect2(922,725,326,137),
	Rect2(20,965,206,275),Rect2(281,980,290,255),Rect2(580,1036,338,134),Rect2(920,1022,327,142)]
const TROOPS=preload("res://sprites/city/military.png")
const ARMED_FRAMES:=[
	Rect2(73,7,134,304),Rect2(386,9,142,302),Rect2(694,9,178,300),Rect2(1039,9,136,302),
	Rect2(73,316,138,308),Rect2(388,316,140,308),Rect2(692,314,178,310),Rect2(1039,313,134,311),
	Rect2(83,632,136,306),Rect2(390,632,134,306),Rect2(704,634,160,304),Rect2(1003,630,186,296),
	Rect2(83,943,134,308),Rect2(390,943,134,308),Rect2(702,945,150,306),Rect2(1003,943,184,302)]
const TROOPS_HIT=preload("res://sprites/city/military_hit.png")
const ARMED_HURT:=[
	Rect2(67,27,180,286),Rect2(364,23,174,290),Rect2(694,37,160,276),Rect2(1029,47,142,266),
	Rect2(65,338,188,288),Rect2(368,334,174,292),Rect2(694,354,174,272),Rect2(1029,364,142,262),
	Rect2(37,700,180,206),Rect2(304,690,273,218),Rect2(590,751,337,121),Rect2(934,731,320,121),
	Rect2(38,1011,189,210),Rect2(303,996,275,231),Rect2(586,1057,343,135),Rect2(934,1044,320,119)]
const Art=preload("res://armament.gd")
const TACTICAL_ATTACK=preload("res://sprites/city/military_attack.png")
const TACTICAL_POSES:=[
	Rect2(82,14,135,303),Rect2(361,14,205,304),Rect2(640,15,300,303),Rect2(1030,13,141,305),
	Rect2(82,321,135,311),Rect2(361,321,215,311),Rect2(640,321,300,311),Rect2(1030,321,141,311),
	Rect2(37,637,239,315),Rect2(375,637,161,315),Rect2(642,642,265,308),Rect2(942,637,312,311),
	Rect2(36,954,245,300),Rect2(376,954,155,300),Rect2(646,954,262,300),Rect2(944,951,309,303)]
const TACTICAL_MUZZLES:=[
	Vector2(147,91),Vector2(557,123),Vector2(928,86),Vector2(1100,47),
	Vector2(149,404),Vector2(563,439),Vector2(928,395),Vector2(1100,357),
	Vector2(259,681),Vector2(457,728),Vector2(890,761),Vector2(1239,698),
	Vector2(267,994),Vector2(459,1039),Vector2(891,1077),Vector2(1237,1009)]
const RAISE:=.055
const NAMES:=["林苒","方朔","许澄","陈岳","邵骁","沈锋"]
const ROLES:=["急诊医生","巡警","救生员","护林员","驻军","特种兵"]
const ENCOUNTER:=[Vector2(351,59),Vector2(-468,1008),Vector2(-1185,3645),Vector2(-3605,767),Vector2(1715,-2263),Vector2(-554,-1453)]
# The paths stay on pavement outside the hospital and precinct, above the
# high tide line, and on the flat side of the lodge's hillside trail.
const ROUTES:=[
	[ENCOUNTER[0],Vector2(429,67),Vector2(482,113),Vector2(328,112),Vector2(251,94),Vector2(292,55)],
	[ENCOUNTER[1],Vector2(-365,1017),Vector2(-272,1073),Vector2(-494,1055),Vector2(-725,1058),Vector2(-704,970),Vector2(-590,1002)],
	[ENCOUNTER[2],Vector2(-1002,3668),Vector2(-925,3725),Vector2(-1132,3786),Vector2(-1425,3704),Vector2(-1332,3634)],
	[ENCOUNTER[3],Vector2(-3558,931),Vector2(-3701,1007),Vector2(-3890,1110),Vector2(-3968,1203),Vector2(-3740,1155),Vector2(-3506,960),Vector2(-3425,737),Vector2(-3618,540)],
	[ENCOUNTER[4],Vector2(1846,-2254),Vector2(1902,-2324),Vector2(1910,-2595),Vector2(1947,-2470),Vector2(1960,-2298),Vector2(1837,-2200),Vector2(1743,-2213),Vector2(1648,-2260),Vector2(1451,-2265),Vector2(1446,-2222),Vector2(1550,-2220)],
	[ENCOUNTER[5],Vector2(-415,-1462),Vector2(-420,-1373),Vector2(-471,-1348),Vector2(-723,-1342),Vector2(-763,-1494),Vector2(-647,-1491)]]
const HELP_RANGE:=128.
const DANGER_RANGE:=240.
const STEP:=3
const PACE:=148.
const AID_WINDOW:=15.
const REACT:=.31
const STAGES:=["正常","受击","受伤","倒地","死亡","攻击"]
const FIRE_TIME:=.32
var showcase:Dictionary={}

static func role_of(e:Dictionary)->int:
	return e.get("citizen",posmod(int(e.get("id",1))-1,4))

static func stage(w,e:Dictionary)->int:
	if e.has("preview"): return e.preview
	if e.get("hp",100.)<=0: return 3 if e.get("down_until",0.)>w.s.time else 4
	if w.s.time<e.get("hit_until",-1.): return 1
	var elapsed:float=w.s.time-e.get("shot_at",-1.)
	if elapsed>=0. and elapsed<FIRE_TIME: return 5
	return 2 if e.get("hp",100.)<=(e.get("base_hp",100.)+(40. if e.get("vest",0)>0 else 0.))*.65 else 0

func preview(w,state:int,role:=0)->bool:
	showcase={}
	if state<0: return true
	if not (w.testing or w.s.field.get("qa",false) or w.s.field.get("city_demo",false)): return false
	var id:=clampi(role,0,NAMES.size()-1)
	var pos:Vector2=w.walkable(w.s.player+w.ground(Vector2(115,15)))
	showcase={"citizen":id,"preview":clampi(state,0,5),"name":NAMES[id],"p":pos,"heading":Vector2.RIGHT,
		"walk":0.,"moving":false,"prev":pos,"frame":w.s.tick,"alarm":0.,"hp":100.}
	return true

func shoot(w,e:Dictionary,target:Vector2):
	if e.get("hp",100.)<=0 or not target.is_finite(): return
	e.shot_at=maxf(w.s.time,e.get("hit_until",-1.))
	e.shot_origin=e.p
	e.shot_target=target
	e.heading=e.p.direction_to(target)

func hit(w,e:Dictionary,amount:float,source:=Vector2.INF)->bool:
	if amount<=0. or w.s.time<e.get("guard_until",0.) or e.get("hp",100.)<=0 or e.get("used",false) or e.get("left",false) or e.has("preview"): return false
	e.hp=maxf(0.,e.get("hp",100.)-amount)
	e.hit_until=w.s.time+REACT
	e.last_impact=w.s.time
	if source.is_finite():
		e.heading=e.p.direction_to(source)
		e.threat=source
		e.alarm=1.35
	if e.hp<=0:
		e.down_until=w.s.time+AID_WINDOW
		e.kind="救治 · 急救包 ×1"
		e.citizen=role_of(e)
		e.used=false
		e.moving=false
		e.prev=e.p
		if e.has("job"):
			if e.has("pending_car"): w.field.Boarding.stop(w,e,e.p)
			w.field.jobs()
			w.field.broadcast(e.name+"倒地 · 15 秒内靠近急救")
	return true

static func _enabled(w)->bool:
	return not w.testing or w.s.field.get("city_demo",false)

static func _populate(w):
	var records:Dictionary=w.s.field.get("citizens",{})
	for i in ROUTES.size():
		if records.has(i):
			if not records[i].has("hp"): records[i].hp=100.
			if not records[i].has("rounds"): records[i].rounds=[0,7,0,0,12,16][i]
			continue
		var p:Vector2=ENCOUNTER[i]
		records[i]={"citizen":i,"name":NAMES[i],"hp":100.,"kind":"rescue","p":p,"used":w.actor().earned.has("citizen_"+str(i)),
			"rounds":[0,7,0,0,12,16][i],"to":1,"sign":1,"pause":.7+.17*i,"alarm":0.,"threat":p,"scan":0.,"heading":Vector2.ONE.normalized(),
			"walk":0.,"moving":false,"prev":p,"frame":-STEP}
	w.s.field.citizens=records

static func _visible(w,p:Vector2)->bool:
	if p.distance_squared_to(w.s.player)>1800.*1800.: return false
	var pt:Vector2=w.screen(p)
	return pt.x>=-90 and pt.x<=1370 and pt.y>=-60 and pt.y<=855

func visible_people(w)->Array:
	var out=[]
	if not showcase.is_empty(): out.append(showcase)
	if not _enabled(w): return out
	for e:Dictionary in w.s.field.get("citizens",{}).values():
		if not e.used and _visible(w,e.p): out.append(e)
	return out

func nearest(w)->Dictionary:
	if not _enabled(w) or w.s.field.inside>=0 or w.s.field.riding>=0: return {}
	var target:=fallen_team(w)
	if not target.is_empty(): return target
	var best:=HELP_RANGE*HELP_RANGE
	for e:Dictionary in w.s.field.get("citizens",{}).values():
		if e.used or stage(w,e)==4: continue
		var dist:float=e.p.distance_squared_to(w.s.player)
		if dist<best and w.clear_line(e.p,w.s.player):
			target=e
			best=dist
	return target

func fallen_team(w)->Dictionary:
	var best:=HELP_RANGE*HELP_RANGE
	var target:Dictionary={}
	if w.s.field.inside>=0 or w.s.field.riding>=0: return target
	for m:Dictionary in w.s.field.members:
		if m.get("down_until",0.)<=w.s.time: continue
		var dist:float=m.p.distance_squared_to(w.s.player)
		if dist<best and w.clear_line(m.p,w.s.player):
			best=dist
			target=m
	return target

func _treat(w,e:Dictionary)->bool:
	if w.actor().bag[3]<1: return w.fail("救治需要 1 个急救包")
	w.actor().bag[3]-=1
	e.hp=minf(40.,e.get("base_hp",100.))
	e.guard_until=w.s.time+2.
	e.hit_until=-1.
	e.erase("down_until")
	e.erase("kind")
	e.erase("used")
	if e.has("job"):
		w.field.jobs()
		w.info(e.name+"已重新站起 · 急救包 −1")
	return true

func _expire(w,e:Dictionary):
	if e.get("dead",false) or e.get("down_until",INF)>w.s.time: return
	e.dead=true
	if e.has("job"):
		w.field.leave_gear(e)
		w.field.broadcast(e.name+"已阵亡 · 装备留在原地")

func rescue(w,e:Dictionary)->bool:
	if not e.has("citizen") or not is_same(e,nearest(w)): return false
	if e.has("job"): return stage(w,e)==3 and _treat(w,e)
	var id:int=e.citizen
	var key:="citizen_"+str(id)
	if w.actor().earned.has(key): return false
	if stage(w,e)==3 and not _treat(w,e): return false
	paths.routes.erase(-1-id)
	e.used=true
	w.field.recruit(e.p)
	var m:Dictionary=w.s.field.members.back()
	m.citizen=id
	m.name=e.name
	m.heading=e.heading
	m.prev=e.p
	m.walk=e.walk
	m.moving=false
	m.hp=m.get("base_hp",100.) if e.hp>=100. else minf(m.get("base_hp",100.),e.hp)
	if id>=4:
		# After recruitment ammunition comes from the same supply as any
		# other guard. The civilian's temporary patrol magazine is retired.
		m.gun=3 if id==4 else 1
		w.field.order([m.id-1],1,w.s.player)
	m.guard_until=e.get("guard_until",0.)
	Skills.grant(w.actor(),30,key)
	w.info("%s%s已加入队伍 · 可在成员面板分配工作"%[ROLES[id],e.name])
	return true

# Only nearby actors query the shared grid, at most once per quarter second.
func _sense(w,e:Dictionary):
	var at:Vector2=e.p
	var best:=DANGER_RANGE*DANGER_RANGE
	var danger:Dictionary={}
	var span:=Vector2.ONE*DANGER_RANGE
	for u:Dictionary in w.crowd.near_path(at-span,at+span):
		if u.hp<=0: continue
		var dist:float=u.p.distance_squared_to(at)
		if dist<best and w.clear_line(at,u.p):
			best=dist
			danger=u
	var boss:Dictionary=w.s.boss
	if boss.hp>0 and boss.p.distance_squared_to(at)<best and w.clear_line(at,boss.p): danger=boss
	if not danger.is_empty():
		e.threat=danger.p
		e.alarm=1.35
		e.pause=0.
		if best<52.*52. and w.s.time>=e.get("last_impact",-1.)+.7:
			hit(w,e,danger.get("damage",12.),danger.p)
		if e.hp>0 and e.citizen in [1,4,5] and danger.has("uid") and e.rounds>0 and w.s.time>=e.get("shoot_at",0.):
			e.rounds-=1
			e.shoot_at=w.s.time+(.84 if e.citizen==1 else (.61 if e.citizen==4 else .37))
			e.heading=at.direction_to(danger.p)
			w.crowd.hit(danger,14. if e.citizen==1 else (24. if e.citizen==4 else 19.),w)
			shoot(w,e,danger.p)

static func _turn(e:Dictionary,route:Array):
	var back:int=posmod(e.to-e.sign,route.size())
	if e.p.is_equal_approx(route[back]): back=posmod(back-e.sign,route.size())
	e.to=back
	e.sign=-e.sign

func mark_casualty(w,index:int)->bool:
	var d:Dictionary=w.s.field
	if index<0 or index>=d.members.size(): return w.fail("找不到成员")
	var m:Dictionary=d.members[index]
	if m.hp>0 or m.get("down_until",0.)<=w.s.time: return w.fail("该成员已不需要救援")
	d.mark=m.p
	w.info("%s 倒地 · 靠近互动，消耗 1 个急救包"%m.name)
	return true

# A map order uses the same member indexes and orders as a field click. Keep
# existing drivers at the wheel, and do not cancel a job for an invalid route.
func dispatch(w,ids:Array,mark:Variant)->bool:
	if not mark is Vector2 or not mark.is_finite(): return w.fail("请先在地图上标记目的地")
	var d:Dictionary=w.s.field
	var sent:=0
	var skipped:=0
	var near:=false
	var slots:=PackedVector2Array()
	var lead:=PackedVector2Array()
	var seen:={}
	for i:int in ids:
		if seen.has(i) or i<0 or i>=d.members.size(): continue
		seen[i]=true
		var m:Dictionary=d.members[i]
		if m.hp<=0: continue
		if m.has("pending_car"):
			var slot:int=m.pending_car
			if slot<0 or slot>=d.cars.size() or slot==d.riding or d.cars[slot].hp<=0 or d.cars[slot].fuel<=0:
				skipped+=1
				continue
			m.drive_goal=mark
			sent+=1
			continue
		if m.job==9:
			if m.seat<0 or m.seat>=d.cars.size() or m.seat==d.riding or d.cars[m.seat].hp<=0 or d.cars[m.seat].fuel<=0:
				skipped+=1
				continue
			m.dest=mark
			sent+=1
			continue
		var goal:Vector2=mark
		if not slots.is_empty():
			goal=slots[0]
			for k in range(slots.size(),slots.size()+16):
				var offset:=Vector2.from_angle(k*2.4)*(49.*sqrt(float(k)))
				var point:=slots[0]+offset
				var occupied:=false
				for other:Vector2 in slots:
					if point.distance_squared_to(other)<42.*42.: occupied=true
				if not occupied and FootRoutes.straight(w,slots[0],point):
					goal=point
					break
		var path:=FootRoutes.join_route(w,m.p,goal,lead)
		if path.is_empty(): path=paths.plan(w,m.p,goal)
		if path.is_empty():
			skipped+=1
			continue
		var end:=path[-1]
		if lead.is_empty() and path.size()>1:
			lead.append(m.p)
			lead.append_array(path)
		if not end.is_equal_approx(goal): near=true
		slots.append(end)
		w.field.order([i],6,end)
		paths.remember(w,m.id,6,end,path)
		sent+=1
	if sent==0: return w.fail("目的地无法到达或车辆不可用" if skipped else "先选择可行动的成员")
	var message:="%d 人已出发"%sent
	if near: message+=" · 目标有阻挡，改在附近停留"
	if skipped: message+=" · %d 人未能出发"%skipped
	w.info(message)
	return true

static func _record(e:Dictionary,at:Vector2):
	var dist:float=at.distance_to(e.p)
	e.moving=dist>.01
	if e.moving:
		e.heading=at.direction_to(e.p)
		e.walk=fposmod(e.walk+dist,62.)

func walk_member(w,m:Dictionary,goal:Vector2,dt:float):
	# The render pose is driven by displacement committed on THIS tick.
	# Sampling the last work tick used to insert idle poses between steps.
	var at:Vector2=m.p
	m.prev=at
	m.moving=false
	if at.distance_squared_to(goal)<.000001:
		paths.routes.erase(m.id)
		return
	var via:=paths.waypoint(w,m.id,m.job,at,goal,dt)
	var step:=dt*PACE
	var following:bool=m.job==5 or m.has("work_offset")
	if following:
		# Ease into a formation slot and keep pace at walk and run speeds.
		# The distance cap keeps a distant follower from teleporting.
		var pace:=maxf(390.,w.s.vel.length()*1.12) if w.s.field.riding<0 else 390.
		if w.party:
			var leader:Dictionary=w.party.commander(m)
			if not leader.is_empty():pace=maxf(390.,leader.body.vel.length()*1.12) if leader.kit.riding<0 else 390.
		step=pace*dt
		var dist:=at.distance_to(goal)
		if via==goal and dist>=.35: step=minf(step,dist*(1.-exp(-12.*dt)))
	elif m.job==6 and via!=goal and via!=at:
		step=paths.file_step(w,m,via,step)
	var next:=at.move_toward(via,step)
	if next==at: return
	if not FootRoutes.step_clear(w,at,next):
		# A moving formation slot can skim a pole or bench. Keep forward
		# momentum along the edge if possible. Head-on blocks use the route.
		var slide:=at
		if following and goal==via and not w.s.vel.is_zero_approx() and FootRoutes._hits_fixture(w,at,next,true):
			for axis:Vector2 in [Vector2(goal.x,at.y),Vector2(at.x,goal.y)]:
				var q:=at.move_toward(axis,step)
				if q.distance_squared_to(goal)<slide.distance_squared_to(goal) and FootRoutes.step_clear(w,at,q): slide=q
		if slide!=at: next=slide
		else:
			via=paths.waypoint(w,m.id,m.job,at,goal,0.,true)
			next=at.move_toward(via,step)
			if not FootRoutes.step_clear(w,at,next): return
	m.p=next
	var travel:=at.distance_to(next)
	if travel<.001: return
	m.moving=true
	m.heading=at.direction_to(next)
	# Limit cadence while sprinting. Only actual travel advances the cycle.
	m.walk=fposmod(m.get("walk",0.)+minf(travel,dt*198.),62.)

func _update(w,e:Dictionary,dt:float):
	var route:Array=ROUTES[e.citizen]
	var at:Vector2=e.p
	e.prev=at
	e.frame=w.s.tick
	e.moving=false
	e.alarm=maxf(0.,e.alarm-dt)
	e.scan-=dt
	if e.scan<=0:
		e.scan=.25
		_sense(w,e)
	if e.hp<=0 or w.s.time<e.get("hit_until",-1.) or w.s.time<e.get("yield_until",0.): return
	var panic:bool=e.alarm>0
	if panic and e.rounds>0 and at.distance_to(e.threat)>92.:
		e.heading=at.direction_to(e.threat)
		return
	if panic:
		# Follow the safer end of this segment. Never bolt through a wall
		# or into the sea, even if the threat is directly on the footpath.
		var back:int=posmod(e.to-e.sign,route.size())
		if at.is_equal_approx(route[back]): back=posmod(back-e.sign,route.size())
		var forward:=at.move_toward(route[e.to],68.).distance_squared_to(e.threat)
		var reverse:=at.move_toward(route[back],68.).distance_squared_to(e.threat)
		if reverse>forward+96.: _turn(e,route)
		if maxf(forward,reverse)<at.distance_squared_to(e.threat): return
	elif at.distance_squared_to(w.s.player)<HELP_RANGE*HELP_RANGE and w.s.field.riding<0 and w.s.field.inside<0 and w.clear_line(at,w.s.player):
		if at.distance_to(w.s.player)>1.: e.heading=at.direction_to(w.s.player)
		return
	elif e.pause>0:
		e.pause-=dt
		return
	var target:Vector2=route[e.to]
	var key:int=-1-e.citizen
	var step:=dt*(154. if panic else 55.)*(.65 if e.hp<=65. else 1.)
	var via:=target if panic else paths.waypoint(w,key,e.to+10,at,target,dt)
	var q:=at.move_toward(via,step)
	var safe:=FootRoutes.step_clear(w,at,q,true)
	if not panic and not safe:
		via=paths.waypoint(w,key,e.to+10,at,target,0.,true)
		q=at.move_toward(via,step)
		safe=FootRoutes.step_clear(w,at,q,true)
	if (q==at and q!=target) or not safe:
		paths.routes.erase(key)
		_turn(e,route)
		e.pause=.27
		return
	e.p=q
	_record(e,at)
	if q.is_equal_approx(target):
		paths.routes.erase(key)
		var idx:int=e.to
		e.to=posmod(idx+e.sign,route.size())
		if not panic and idx%3==0: e.pause=1.4

func tick(w,dt:float):
	if w.s.tick%STEP!=1: return
	var d:Dictionary=w.s.field
	if _enabled(w):
		if not d.has("citizens") or d.citizens.size()<ROUTES.size() or not d.citizens[0].has("rounds"): _populate(w)
		for e:Dictionary in d.citizens.values():
			if e.used: continue
			if e.hp<=0: _expire(w,e)
			elif w.party:
				var id:int=w.party.nearest(e.p)
				if id>0 and w.party.under(e.p,1450.):
					var prev:int=w.active_player
					w.party.focus(id)
					_update(w,e,dt*STEP)
					w.party.focus(prev)
			elif _visible(w,e.p): _update(w,e,dt*STEP)
	for m:Dictionary in d.members:
		if m.hp<=0:
			if m.has("down_until"): _expire(w,m)
			continue
		if m.shelter>=0 or m.job==9: continue
		# Guards, combatants and followers already take damage in crew().
		if m.job in [0,2,7] and (w.s.tick/STEP+m.id)%5==0 and w.s.time>=m.get("last_impact",-1.)+.7:
			var enemy:Dictionary=w.field.nearest_enemy(m.p,52.)
			if not enemy.is_empty(): hit(w,m,enemy.get("damage",7.),enemy.p)

# Ground stains stay on the projected contact point. The smaller clothing
# mark is evaluated in sprite coordinates, including reflection and reaction.
static func _pool(v,p:Vector2,h:float,dead:bool,direction:float):
	var q:=p+Vector2(-direction*h*.115,1.8)
	var r:=h*(.245 if dead else .14)
	v.ellipse(q,r,r*.32,Color("541720c9"))
	v.ellipse(q+Vector2(r*.55,-r*.11),r*.69,r*.19,Color("671326b4"))
	v.ellipse(q+Vector2(-r*.26,r*.09),r*.71,r*.21,Color("8b2031b0"))
	v.ellipse(q+Vector2(r*1.45,r*.15),r*.14,r*.076,Color("761925cf"))
	v.ellipse(q+Vector2(r*.7,r*.41),r*.104,r*.067,Color("721023c2"))

static func _wound(v,e:Dictionary,pose:int,state:int,foot:Vector2,h:float,aspect:float,flip:bool,floor_p:Vector2,scale:float):
	var point:=Vector2(.43,.36)
	match state:
		1: point=Vector2(.394,.376) if pose==0 else Vector2(.55,.365)
		2: point=Vector2(.407,.414) if pose==2 else Vector2(.59,.414)
		3: point=Vector2(.54,.47) if pose==0 else Vector2(.35,.456)
		4: point=Vector2(.307,.52) if pose==2 else Vector2(.69,.54)
	var dir:float=-1. if flip else 1.
	var at:=foot+Vector2(dir*(point.x-.5)*aspect,point.y-1.)*h
	var r:=scale*4.1
	v.draw_circle(at,r,Color("5f101ad2"),true,-1.,true)
	v.draw_circle(at+Vector2(dir*r*.68,r*.58),r*.75,Color("8f1625e8"),true,-1.,true)
	v.draw_line(at+Vector2(-dir*r*.18,r*.8),at+Vector2(dir*r*.1,r*1.9),Color("750f1ed2"),r*.55,true)
	if state!=1: return
	var f:=.38 if e.has("preview") else clampf(1.-(e.hit_until-v.game.s.time)/REACT,0.,1.)
	for i in 5:
		var delta:=Vector2(-dir*f*(16.+i*8.),-(35.-i*14.)*f+f*f*88.)*scale
		var q:=at+delta
		if q.y>=floor_p.y: continue
		var col:=Color("a81725")
		col.a=1.-f
		v.draw_line(q,q-delta.normalized()*(1.5+i*.7),col,(1.2+i%3*.55),true)

# The projectile is a view of a single recorded crew hit, never a second
# damaging round. Local art anchors use source pixels and the exact body pose.
static func _socket(base:Vector2,rect:Rect2,tip:Vector2,scale:float,flip:bool)->Vector2:
	var offset:=Vector2(tip.x-rect.get_center().x,tip.y-rect.end.y)
	if flip: offset.x=-offset.x
	return base+offset*scale/rect.size.y

static func _shot_effects(v,start:Vector2,target:Vector2,axis:Vector2,t:float,gun:int,rear:bool):
	if t<0.: return
	var scale:float=v.game.art_scale
	var duration:float=Art.FLASH_SEC[gun]
	if t<duration:
		var alpha:=1.-t/duration
		var size:float=Art.FLASH_LEN[gun]*scale*(.67+.36*alpha)
		if not rear: v.ink.glow(v,start,size*.58,Color(1.,.69,.29,.73*alpha))
		Art.burst(v,gun,start+v.kick,axis.angle(),size,Color(1.,.95,.81,alpha),.86)
		v.draw_set_transform(v.kick)
		if not rear: v.draw_circle(start,1.65+alpha*.65,Color("fffada"),true,-1.,true)
	var span:=start.distance_to(target)
	if span<3. or axis.dot(target-start)<=0.: return
	var fly:=clampf(span/1740.,.043,.167)
	var tail:=start.lerp(target,clampf((t-.022)/fly,0.,1.))
	var nose:=start.lerp(target,clampf(t/fly,0.,1.))
	if t<fly+.022:
		v.draw_line(tail,nose,Color("f9ac4579"),3.6,true)
		v.draw_line(tail,nose,Color("ffe9a6"),1.36,true)
		v.draw_circle(nose,1.45,Color("ffe7bf"),true,-1.,true)
	if t>=fly and t<fly+.07:
		var f:=(t-fly)/.07
		for i in 3:
			var ray:=axis.rotated(float(i-1)*.85)
			v.draw_line(target+ray*8.*f,target+ray*(4.+11.*f),Color(1.,.73,.39,1.-f),1.5,true)

# In a firing pose only the shoulders, torso and legs of the walking plate
# are visible. Independent forearms and a weapon follow the same grip transform.
const CLOTH:=[Color("d3d8e9"),Color("313e56"),Color("70dce2"),Color("637043")]
const OUTLINE:=Color("141723")
static func _body(v,sheet:Texture2D,rect:Rect2,at:Vector2,h:float,flip:bool):
	var pts:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var side:=rect.size.aspect()>.58
	var outline:=[Vector2(0,0),Vector2(1,0),Vector2(1,.225)]
	if side:
		outline.append_array([Vector2(.685,.288),Vector2(.57,.375),Vector2(.572,.507),Vector2(.593,.557),Vector2(.678,.608),Vector2(1,.689),Vector2(1,1),Vector2(0,1),Vector2(0,.743),Vector2(.142,.691),Vector2(.21,.656),Vector2(.287,.643),Vector2(.353,.622),Vector2(.357,.562),Vector2(.363,.427),Vector2(.332,.358),Vector2(.295,.303),Vector2(.133,.292),Vector2(0,.255)])
	else:
		outline.append_array([Vector2(.8,.289),Vector2(.745,.391),Vector2(.737,.54),Vector2(.781,.645),Vector2(1,.675),Vector2(1,1),Vector2(0,1),Vector2(0,.681),Vector2(.238,.64),Vector2(.248,.424),Vector2(.13,.30),Vector2(0,.222)])
	for t in outline:
		pts.append(at+Vector2((t.x-.5)*rect.size.aspect()*(-1. if flip else 1.),t.y-1.)*h)
		uv.append((rect.position+t*rect.size)/sheet.get_size())
	v.draw_polygon(pts,PackedColorArray([Color.WHITE]),uv,sheet)

static func _limb(v,a:Vector2,b:Vector2,size:float,tint:Color):
	var side:=a.direction_to(b).orthogonal()*size
	if side.y>0: side=-side
	var mid:=a.lerp(b,.53)
	v.draw_circle(a,size*.545+.65,OUTLINE,true,-1.,true)
	v.draw_circle(b,size*.427+.65,OUTLINE,true,-1.,true)
	v.draw_colored_polygon(PackedVector2Array([a+side*.599,b+side*.487,b-side*.487,a-side*.599]),OUTLINE)
	v.draw_circle(a,size*.545,tint,true,-1.,true)
	v.draw_circle(b,size*.427,tint,true,-1.,true)
	v.draw_colored_polygon(PackedVector2Array([a+side*.54,b+side*.42,b-side*.42,a-side*.54]),tint)
	v.draw_colored_polygon(PackedVector2Array([a-side*.32,mid-side*.188,mid+side*.12,b-side*.17,b-side*.42,a-side*.54]),tint.darkened(.24))
	v.draw_line(a+side*.35,mid+side*.27,tint.lightened(.41),size*.094,true)
	v.draw_line(mid+side*.19,mid.lerp(b,.37)-side*.21,tint.darkened(.19),size*.084,true)

static func _arms(v,id:int,base:Vector2,h:float,axis:Vector2,gun:int,age:float,skin:Variant=-1)->Vector2:
	var sign_x:float=1. if axis.x>=0. else -1.
	var shoulder:=base-Vector2(0,h*.707)
	var recoil:=Art.recoil(gun,age)
	var rise:=1.-smoothstep(-RAISE,.0,age)
	var tilt:float=sign_x*(rise*.56-Art.KICK[gun]*recoil*.58)
	var aim:=axis.rotated(tilt)
	var side:=Vector2(-aim.y,aim.x)*sign_x
	var ratio:=1.-.48*absf(axis.y)
	var grip:Vector2=shoulder+aim*h*(.226 if gun==0 else .156)*ratio+Vector2(0,h*.006)-aim*Art.PULL[gun]*recoil*.55
	var near_arm:=shoulder-Vector2(sign_x*h*.078,0)
	var far_arm:=shoulder+Vector2(sign_x*h*.086,0)
	var width:=h*.073
	var right:Vector2=grip+side*width*.57
	var left:Vector2=right+aim*width*(.34 if gun==0 else 1.49)*ratio
	var elbow:=near_arm+Vector2(sign_x*.086,.092)*h
	var support:=far_arm+Vector2(sign_x*.069,.096)*h
	var cloth:Color=CLOTH[id]
	var cuff:=Color("e9b684") if id==2 else cloth
	v.draw_line(shoulder,far_arm,cloth.darkened(.16),width*.72,true)
	_limb(v,far_arm,support,width,cloth.darkened(.16))
	_limb(v,support,left,width*.75,cuff.darkened(.16))
	var size:float=Art.held_scale(gun)*v.game.art_scale*(1.12 if gun==0 else 1.)
	var mat:=Transform2D(aim*size*ratio,side*size,grip+v.kick).translated_local(-Art.GRIP[gun])
	Art.draw(v,gun,mat,maxf(0.,age),0.,true,Color.WHITE,skin)
	v.draw_set_transform(v.kick)
	var glove:=Color("694939") if id in [1,3] else Color("f4c598")
	v.draw_circle(left,width*.47,OUTLINE,true,-1.,true)
	v.draw_circle(left,width*.34,glove,true,-1.,true)
	_limb(v,near_arm,elbow,width,cloth)
	_limb(v,elbow,right,width*.79,cuff)
	v.draw_circle(right,width*.46,OUTLINE,true,-1.,true)
	v.draw_circle(right,width*.35,glove,true,-1.,true)
	for j in 3:
		var knuckle:=right+side*float(j-1)*width*.19
		v.draw_line(knuckle-aim*width*.11,knuckle+aim*width*.22,glove.lightened(.19),width*.11,true)
		v.draw_line(knuckle-aim*width*.14+side*width*.09,knuckle+aim*width*.22+side*width*.09,glove.darkened(.38),width*.066,true)
	return mat*Art.NOSE[gun]-v.kick

func _firing(v,e:Dictionary,p:Vector2,id:int,h:float,sample:bool):
	var w=v.game
	var elapsed:float=fposmod(w.s.time,.74) if sample else w.s.time-e.shot_at
	var age:=elapsed-RAISE
	var direction:Vector2=e.heading if sample else e.shot_origin.direction_to(e.shot_target)
	if direction.is_zero_approx(): direction=Vector2.RIGHT
	var octant:int=v.sector(direction.angle()+PI*.25)
	var axis:Vector2=w.iso(direction).normalized()
	var flip:=octant in [3,4,5]
	var rear:=octant in [5,6,7]
	var weapon=e.get("gun",3 if id>=4 else 0)
	var gun:int=v.game.field.model(weapon) if weapon>=0 and v.game.field.is_firearm(weapon) else 0
	var base:=p+Vector2.DOWN-axis*h*.025*Art.pulse(age,.024,.139)
	var target:Vector2=p+axis*minf(h*2.1,105.)-Vector2(0,h*.4) if sample else w.screen(e.shot_target)-Vector2(0,h*.405)
	var muzzle:Vector2
	v.ellipse(p,17.5,6.8,Color("09142758"))
	if id>=4:
		var col:int=[2,1,0,1,2,8,3,8][octant]
		if age>=0. and age<.143 and col<3: col+=9
		var index:=(id-4)*4+col
		var source:Rect2=TACTICAL_POSES[index]
		muzzle=_socket(base,source,TACTICAL_MUZZLES[index],h,flip)
		if sample: target=muzzle+axis*h*1.8
		if octant==6: _shot_effects(v,muzzle,target,axis,age,gun,true)
		v.sprite(TACTICAL_ATTACK,source,base,h,flip,Color.WHITE,p.y+1.)
		if octant!=6: _shot_effects(v,muzzle,target,axis,age,gun,false)
	else:
		var col:int=[3,1,0,1,3,0,3,0][octant]
		var use_stride:=octant in [0,4,5,7]
		var tex:Texture2D=STRIDE if use_stride else PEOPLE
		var rect:Rect2=STEP_FRAMES[id*4+col] if use_stride else BODY_FRAMES[id*4+col]
		if not rear:
			_body(v,tex,rect,base,h,flip)
		muzzle=base-Vector2(0,h*.852) if octant==6 else _arms(v,id,base,h,axis,gun,age,v.game.field.skin(weapon))
		if sample: target=muzzle+axis*h*1.8
		_shot_effects(v,muzzle,target,axis,age,gun,octant==6)
		if octant==6: v.sprite(tex,rect,base,h)
		elif rear: _body(v,tex,rect,base,h,flip)

const Humans=preload("res://hero/people.gd")
const Team=preload("res://camp/team.gd")

func _comic(v,e:Dictionary,p:Vector2,id:int,state:int,h:float,sample:bool)->bool:
	if not v.use_rig or v.rig==null or not v.is_inside_tree(): return false
	var w=v.game
	# Share the rig's baked eight-way poses for big squads. Keep live bones
	# for individual loadouts, small teams and close-up demonstrations.
	if not sample and w.s.field.members.size()>16 and (e.get("gun",-1)<0 or state in [1,2,3,4]):
		var aim:Vector2=e.shot_origin.direction_to(e.shot_target) if state==5 else e.get("heading",Vector2.RIGHT)
		var ray:Vector2=w.iso(Vector2.RIGHT if aim.is_zero_approx() else aim)
		var age:float=w.s.time-e.get("shot_at",0.)-RAISE
		var axis:=ray.normalized()
		var rear:=axis.y<-.62
		var hit:=clampf((e.get("hit_until",0.)-w.s.time)/REACT,0.,1.) if state==1 else 0.
		if state in [3,4]: _pool(v,p,h,state==4,signf(axis.x) if axis.x else 1.)
		v.draw_texture_rect(v.ink.bloom,Rect2(p-Vector2(24,11),Vector2(48,22)),false,Color("08172abf"))
		var tip:=Team.pose(v,p,e,id,state,h,ray,age,not e.has("job") and (id>=4 or id==1),sin(hit*PI))
		if state in [1,2]:
			var wound:=p-Vector2(0,h*(.48 if state==2 else .58))
			v.draw_circle(wound,2.7,Color("961f2abd"))
			if state==1:v.draw_line(wound,wound-axis*hit*12.,Color("be2b3bd9"),1.6)
		if state==5:
			_shot_effects(v,tip,w.screen(e.shot_target)-Vector2(0,h*.405),axis,age,3 if id>=4 else 0,rear)
		return true
	var atlas:Humans=v.get_node_or_null("HumanAtlas55")
	if not atlas:
		atlas=Humans.new()
		atlas.name="HumanAtlas55"
		v.add_child(atlas)
	atlas.crowd_mode(v.game.crowd.units.size()>=preload("res://city/visual_budget.gd").MANY)
	var person=atlas.take(v.rig.bones,id,e,v.game.s.tick,state)
	if not person: return false
	var clock:float=w.s.time
	var direction:Vector2=e.get("heading",Vector2.RIGHT)
	var age:=0.
	if state==5:
		if not sample: direction=e.shot_origin.direction_to(e.shot_target)
		age=(fposmod(clock,.74) if sample else clock-e.shot_at)-RAISE
	if direction.is_zero_approx(): direction=Vector2.RIGHT
	var ray:Vector2=w.iso(direction)
	var axis:=ray.normalized()
	var weapon:int=e.get("gun",3 if id>=4 else 0)
	var firearm:bool=weapon>=0 and weapon<w.cfg.guns.size() and w.field.is_firearm(weapon)
	var gun:int=w.field.model(weapon) if firearm else 0
	var key:=""
	if state==5 or (state==0 and ((firearm and e.has("gun")) or (not e.has("job") and (id>=4 or id==1)))):
		key=w.cfg.guns[weapon].key if firearm else "pistol"
		if not Humans.Rack.catalog().has(key): key=Humans.Rack.CLASSES[gun] if gun<6 else "smg"
	var flinch:=0.
	if state==1: flinch=sin(PI*(.56 if sample else clampf((e.hit_until-clock)/REACT,0.,1.)))
	var walk:float=e.get("walk",0.)
	if not sample and not e.has("job") and e.get("moving",false):
		var t:=clampf(float(w.s.tick-e.frame+1)/STEP,0.,1.)
		walk-=e.prev.distance_to(e.p)*(1.-t)
	if atlas.needs_pose:person.animate(atan2(ray.x,ray.y*2.),clock,walk*TAU/62.,e.get("moving",false),state,flinch,key,age,preload("res://void_weapon.gd").stage(e.get("imprint",0)))
	var scale_factor:=h/1.675
	var tint:=Color(.74,.78,.81) if state==4 else Color.WHITE.lerp(Color(1.45,.54,.55),flinch)
	v.ellipse(p,34. if state==4 else (21. if state==3 else 17.5),6.8,Color("09142758"))
	if state in [3,4]: _pool(v,p,h,state==4,signf(axis.x) if axis.x else 1.)
	var muzzle:Vector2=p+Humans.project(person.muzzle)*scale_factor
	var target:=Vector2.ZERO
	var rear:=axis.y<-.62
	if state==5:
		target=muzzle+axis*h*1.8 if sample else w.screen(e.shot_target)-Vector2(0,h*.405)
		if rear: _shot_effects(v,muzzle,target,axis,age,gun,true)
	atlas.draw_cell(v,p,scale_factor,tint)
	if state==5 and not rear: _shot_effects(v,muzzle,target,axis,age,gun,false)
	if state in [1,2,3,4]:
		var wound:Vector2=p+Humans.project(person.wound)*scale_factor
		v.draw_circle(wound,h*.028,Color("831122dc"),true,-1,true)
		for j in 6:
			var drip:=Vector2.from_angle(1.61*j)*h*(.041+.074*flinch)
			v.draw_circle(wound+drip,h*.009,Color("b41629e5"),true,-1,true)
			if j%2==0: v.draw_line(wound+drip,wound+drip+Vector2.DOWN*h*.032,Color("a01621e1"),h*.008,true)
	return true

func draw(v,e:Dictionary,p:Vector2):
	var member:=e.has("job")
	if member and (e.shelter>=0 or e.job==9): return
	var w=v.game
	var id:=role_of(e)
	if member and (e.get("left",false) or (e.hp<=0 and not e.has("down_until"))): return
	if not member and not e.has("preview"):
		var t:=clampf(float(w.s.tick-e.frame+1)/STEP,0.,1.)
		p=w.screen(e.prev).lerp(p,t)
	var alarm:bool=not member and e.alarm>0
	var height:float=[111.,119.,112.,118.,120.,119.][id]*w.art_scale
	var state:=stage(w,e)
	var sample:=e.has("preview")
	var clock:float=w.s.time
	if state==3 and clock<e.get("hit_until",-1.): state=1
	var comic:=_comic(v,e,p,id,state,height,sample)
	if state==5:
		if not comic: _firing(v,e,p,id,height,sample)
		if sample: v.tag(p-Vector2(0,height+11.),ROLES[id]+" · 攻击",v.MINT)
		elif member and v.field_page=="crew": v.tag(p-Vector2(0,height+11.),e.name+" · 攻击",v.MINT)
		return
	if comic:
		if state==3: height*=.65
	else:
		var d:Vector2=e.get("heading",e.p.direction_to(w.s.player)).rotated(PI*.25)
		var octant:int=v.sector(d.angle())
		var half_step:bool=e.get("moving",false) and e.walk>=31.
		var alt:bool=octant in [5,7] or (half_step and octant!=6)
		var col:int=[3,2,1,2,3,0,0,0][octant] if alt else [2,1,0,1,2,3,3,3][octant]
		var flip:=octant in [3,4,5] or (half_step and octant==6)
		var sheet:Texture2D=STRIDE if alt else PEOPLE
		var source:Rect2
		if id>=4:
			sheet=TROOPS
			source=ARMED_FRAMES[(id-4)*4+col+(8 if alt else 0)]
		else: source=STEP_FRAMES[id*4+col] if alt else BODY_FRAMES[id*4+col]
		var stride:float=sin(e.walk*TAU/62.) if e.get("moving",false) else 0.
		var lift:=absf(stride)*(2.5 if alarm else 1.25)
		var base:=p+Vector2(0,1.-lift)
		var tint:=Color.WHITE
		var pose:=0
		var raw_height:=height
		if state in [1,2]:
			pose=0 if state==1 else 2
			if octant in [2,6]: pose+=1
			sheet=TROOPS_HIT if id>=4 else HURT
			source=ARMED_HURT[(id-4)*4+pose] if id>=4 else HURT_FRAMES[id*4+pose]
			flip=octant in [3,4,5]
			height*=.96 if state==1 else .91
			if state==1:
				var t:=.56 if sample else clampf((e.hit_until-clock)/REACT,0.,1.)
				base-=Vector2((-1 if flip else 1)*height*.11,height*.063)*sin(t*PI)
				tint=Color.WHITE.lerp(Color(1.45,.54,.55),t*t)
			else: base.y+=.7*sin(clock*3.8)
		elif state in [3,4]:
			sheet=TROOPS_HIT if id>=4 else DOWN
			var down_time:float=e.get("down_until",clock+AID_WINDOW)-clock
			pose=int(down_time<AID_WINDOW-1.2) if state==3 else (2+id%2)
			if sample and state==3: pose=int(clock*.65)%2
			source=ARMED_HURT[(id-4)*4+pose+8] if id>=4 else DOWN_FRAMES[id*4+pose]
			flip=octant in [3,4,5]
			if state==3:
				height*=.73 if pose==0 else .62
				base.y+=3.+sin(clock*3.2)*.7
			else:
				height=height*1.13/source.size.aspect()
				base.y+=height*.55
				tint=Color(.74,.78,.81)
		v.ellipse(p,34. if state==4 else (21. if state==3 else 17.5),6.8,Color("09142758"))
		if state in [3,4]: _pool(v,p,raw_height,state==4,-1. if flip else 1.)
		v.sprite(sheet,source,base,height,flip,tint,p.y+1 if state<3 else -1.)
		if state in [1,2,3,4]: _wound(v,e,pose,state,base,height,source.size.aspect(),flip,p,w.art_scale)
	if sample:
		v.tag(p-Vector2(0,height+11.),ROLES[id]+" · "+STAGES[state],v.MINT if state==0 else v.RED)
		return
	if state==4: return
	if state==3:
		var remaining:float=maxf(0.,e.down_until-clock)
		v.tag(p-Vector2(0,height+11.),e.name+" · 倒地 %d 秒"%ceili(remaining),v.RED,remaining/AID_WINDOW)
		return
	var near:bool=e.p.distance_squared_to(w.s.player)<240.*240.
	if member:
		var gear:String=" · "+w.cfg.guns[e.gun].name if e.get("gun",-1)>=0 else ""
		if (near and not v.compact_hud and not v.dense) or v.field_page=="crew" or e.hp<95.:
			v.tag(p-Vector2(0,height+10),e.name+" · "+("受伤" if state==2 else ("登车中" if e.has("pending_car") else w.field.JOBS[e.job]))+gear,v.RED if state else v.MINT,e.hp/(140. if e.get("vest",0)>0 else 100.))
	elif near or alarm or state:
		var suffix:String=" · "+STAGES[state] if state else ((" · 警戒" if e.rounds>0 else " · 避险") if alarm else "")
		v.tag(p-Vector2(0,height+12),ROLES[id]+" "+e.name+suffix,v.RED if alarm or state else v.MINT,e.hp/100. if e.hp<100. else -1.)
	elif not v.compact_hud and not v.dense:
		var top:=p-Vector2(0,height+13.)
		v.draw_circle(top,6.5,v.INK,true,-1,true)
		v.draw_line(top-Vector2(3.8,0.),top+Vector2(3.8,0.),v.MINT,2.,true)
		v.draw_line(top-Vector2(0.,3.8),top+Vector2(0.,3.8),v.MINT,2.,true)
