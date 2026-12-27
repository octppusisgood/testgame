extends RefCounted
## 三夜封锁。All mutable state, including the pending wave, lives in the save.
const ID="lockdown24"
const GATE=Vector2(3000,-3000)
const DAY=480
const NIGHTS=3
# Stable site index, used by both the assault plan and regional encounters.
# Name, source, approach, guard count, local leader tier (zero based).
const SITES=[
	["西街",Vector2(-1290,300),Vector2(-675,304),3,0],
	["货运",Vector2(1510,1050),Vector2(1145,565),3,0],
	["研究所",Vector2(-160,-2700),Vector2(25,-1540),5,2],
	["客运站",Vector2(-2800,2830),Vector2(-2040,2110),5,2],
	["变电站",Vector2(1950,-660),Vector2(1210,-850),4,1],
	["松岭",Vector2(-3560,625),Vector2(-2960,1230),5,1],
	["灯塔",Vector2(30,3300),Vector2(-260,2130),4,1],
	["空港",Vector2(2370,-2790),Vector2(2190,-1870),6,3],
	["西北园",Vector2(-2800,-2240),Vector2(-2100,-1160),4,1],
	["游艇会",Vector2(2395,3330),Vector2(2110,2130),5,2]]
# [second, participating sites, squad size per site, strongest leader].
# Taking a site out deletes its share. Surviving sites never inherit it.
const PLAN=[
	[70,[0],3,0],[150,[1],4,0],[225,[4,6],3,1],
	[300,[0,1],6,1],[337,[5,4],4,1],[387,[3,6],4,2],[441,[2],5,2],
	[555,[8,9],4,1],[640,[0,4],5,2],[717,[1,3],5,2],
	[780,[2,6,8],6,2],[822,[4,5],6,3],[874,[0,9],6,2],[920,[1,7],5,3],
	[1020,[3,5],5,2],[1110,[2,7,9],5,3],[1190,[0,1,6],5,2],
	[1260,[3,4,8],7,3],[1300,[2,5,9],6,4],[1340,[1,6,7],7,3],
	[1380,[0,7],8,4]]
const PHASES=["搜集补给","首夜突袭","清剿外围","两岸夹击","决战准备","最后防线"]

static func phase(w)->String:
	return PHASES[(w.day()-1)*2+int(w.night())]

static func configure(w):
	w.cfg.day=DAY
	w.cfg.days=NIGHTS
	w.cfg.gate_hp=1200
	w.cfg.sources=SITES.map(func(row): return [row[1].x,row[1].y])
	w.cfg.gate=[GATE.x,GATE.y]
	w.gate=GATE

static func deploy(w):
	var s=w.s
	s.stage=ID
	s.order=0
	s.warning=-1
	s.next_wave=300
	# A few supplies and rescuable people away from the main roads.
	for point in [Vector2(-3020,300),Vector2(1700,3110),Vector2(-1310,-2040),Vector2(2990,-920)]:
		w.add_box(point,"rescue",[])
	for obj in s.boxes:
		obj.p=w.walkable(obj.p,24.)
	for n in s.nests:
		var spec=SITES[n.id]
		n.title=spec[0]
		n.p=w.walkable(n.p,40.)
		n.next=85.+n.id*7.
		w.rift.district(w,n)
		var approach=w.walkable(spec[2],28.)
		for i in spec[3]:
			send(w,n,n.p,false,spec[4] if i==0 else int(i%3==0 and spec[4]>=2))
		for i in (2 if n.id<2 else 3):
			send(w,n,approach,false,int(i==0 and spec[4]>=2))
	for p in [Vector2(2960,-2540),Vector2(3110,-3300)]:
		for tier in [2,1,0]: send(w,s.nests[7],p,false,tier)
	w.info("三夜封锁  ·  E 搜补给，Tab 看战区。守满 24 分钟或摧毁紫色传送门。")

static func send(w,n,origin:Vector2,assault:bool,tier:int)->bool:
	var s=w.s
	if w.crowd.units.size()>=180: return false
	var angle=w.rng.randf()*TAU
	for i in 24:
		var p=origin+Vector2.from_angle(angle+i*2.39996)*(70.+i*9.)
		if p.distance_squared_to(s.player)<420.*420. or (w.party and w.party.under(p,420.)) or w.pedestrian_blocked(p,25.): continue
		var clear=true
		for u in w.crowd.units:
			if u.p.distance_squared_to(p)<54.*54.:
				clear=false
				break
		if not clear: continue
		for b in s.buildings:
			if b.p.distance_squared_to(p)<95.*95. or (b.has("footprint") and b.footprint.grow(25.).has_point(p)):
				clear=false
				break
		if not clear: continue
		for m in s.field.members:
			if m.hp>0 and m.p.distance_squared_to(p)<180.*180.:
				clear=false
				break
		if not clear: continue
		w.rift.emit(w,n,p,assault,tier)
		var unit=w.crowd.units.back()
		if not assault:
			unit.post=origin
			unit.dir=Vector2.from_angle(angle)
		return true
	return false

static func next_order(s)->Array:
	for k in range(s.order,PLAN.size()):
		for n in s.nests:
			if n.id in PLAN[k][1]: return PLAN[k]
	return []

static func tick(w):
	var s=w.s
	if s.tick%60!=0: return
	while s.order<PLAN.size():
		var row=PLAN[s.order]
		if s.time<row[0]-18: break
		var names=PackedStringArray()
		for n in s.nests:
			if n.id in row[1]: names.append(n.title)
		if names.is_empty():
			s.order+=1
			continue
		if s.time<row[0]:
			if s.warning!=s.order:
				s.warning=s.order
				w.field.broadcast("即将出击  ·  "+" / ".join(names))
			break
		s.order+=1
		s.wave+=1
		var force=0
		for n in s.nests:
			if n.id not in row[1]: continue
			w.rift.district(w,n)
			for i in row[2]:
				var tier=row[3] if i==0 else int(i%3==0 and row[3]>0)
				if send(w,n,n.p,true,tier): force+=1
		if force>0: w.field.broadcast("第 %d 波  ·  %s 出动 %d 只"%[s.wave," / ".join(names),force])
	var order=next_order(s)
	s.next_wave=order[0] if not order.is_empty() else w.max_time
	# Stagger local replacements. A player actively clearing a site gets a
	# quiet window, while untouched approaches cannot grow without bound.
	for n in s.nests:
		if s.time<n.next: continue
		n.next=s.time+95.
		if n.p.distance_to(s.player)<580. or (w.party and w.party.under(n.p,580.)): continue
		var remaining=0
		for u in w.crowd.units:
			if u.get("source",-1)==n.id and not u.raid and u.hp>0: remaining+=1
		if remaining>=SITES[n.id][3]: continue
		w.rift.district(w,n)
		send(w,n,n.p,false,w.day()-1)

