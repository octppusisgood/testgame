extends RefCounted
## Immutable content lives here. Timers, ritual marks and growth live on the
## unit itself so snapshots never contain handles or references to other units.
const HP=[42.,78.,123.,210.,335.,550.,810.,1350.,1580.]
const POWER=[5.,8.,10.,13.,16.,20.,22.,27.,32.]
const PACE=[104.,99.,96.,87.,81.,73.,69.,63.,56.]
const HEIGHT=[36.,44.,55.,68.,84.,103.,124.,145.,169.]
const ARMOR=[0.,.04,.06,.09,.12,.14,.16,.22,.24]
const TITLES=["小怪","强化小怪","精英怪","高级精英怪","超级个体","高危险单位","区域统治者","大 Boss","位面领主"]
const ITEMS=["冷星楔","定界钉","无名砝码"]
const ORDER=[[0,1,2],[2,1,0],[0,2,1]]
const SEALS=["时标","巢眼","索结","战旗","输液管","蛇颈","反射镜","碑文","秤盘"]
const SKINS=["码头","医院","工厂"]
const CODEX="res://data/invaders.json"
var book:Array=JSON.parse_string(FileAccess.get_file_as_string(CODEX))

func bind(w):
	for i in w.cfg.enemies:
		var change=w.cfg.enemies[i]
		for key in ["name","skill","counter","clan","place"]:
			if change.has(key): book[i][key]=change[key]
	var d=w.s.field
	for k in ["snared","blind"]:
		if not d.has(k): d[k]=0.
	if not d.has("rift_tools"): d.rift_tools=[false,false,false]
	if not d.has("fallen"): d.fallen=[]
	for n in w.s.nests: district(w,n)

func district(w,n):
	# Physical, surviving sites seed the portal. Only the first nearby site
	# counts. An overlapping district cannot reroll on every spawn.
	var best=1150.*1150.
	var kind=-1
	for h in w.s.field.houses:
		var ds=n.p.distance_squared_to(h.p)
		if h.hp>0 and ds<best:
			best=ds
			kind=h.kind
	var label="荒野"
	var line=[1,4,7,10,14,15,19,22,26]
	var skin=0
	match kind:
		2,14,21:
			label="医疗";line=[1,4,6,10,14,17,20,22,25];skin=1
		6,20,22:
			label="港运";line=[2,5,8,11,12,17,20,23,24]
		4,7,16,19:
			label="工业";line=[2,5,6,11,14,16,20,23,24];skin=2
		0,1,3,5,8,9,10,11,12,13,17:
			label="旧街";line=[1,4,7,9,13,15,18,21,26]
		15:
			label="交通";line=[2,5,7,11,13,16,18,21,25]
		18,23:
			label="林地";line=[0,3,8,10,12,15,19,22,26]
	n.zone=label
	n.line=line
	n.skin=skin

func emit(w,n,p:Vector2,raid:bool,tier:int):
	var idx=n.line[tier]
	spawn(w,p,idx,raid,n.skin)
	var u=w.crowd.units.back()
	u.source=n.id
	if raid:u.rally=w.s.player
	u.region=n.zone

func roll(w,n,index:int,raid:bool)->int:
	# One leader per source, at most one active world boss. Ordinary
	# reinforcements stay inexpensive and remain potential food.
	var progress=w.s.time/w.max_time
	var top=0
	for threshold in [.025,.055,.11,.2,.33,.47,.64,.81]:
		if progress>=threshold: top+=1
	if index==0 and top>=2 and (raid or n.get("introduced",-1)!=top):
		var rank=top
		for other in w.crowd.units:
			if other.hp<=0: continue
			if other.get("tier",0)>=7: rank=mini(rank,6)
			if other.get("source",-1)==n.id and other.get("tier",0)>=3: rank=mini(rank,2)
		if rank==top: n.introduced=top
		return rank
	if top>=2 and index>0 and index%9==0: return 2
	return 1 if top>=1 and (index+n.id)%3==1 else 0

func spawn(w,p:Vector2,idx:int,raid:bool,skin:=0):
	var t=int(idx/3)
	assert(idx>=0 and idx<book.size() and (t<8 or book[idx].origin=="本体穿门"))
	w.crowd.spawn(p,1 if t>=4 or idx==5 else 0,raid)
	setup(w,w.crowd.units.back(),idx,skin)

func setup(w,u,idx:int,skin:=0):
	var t=int(idx/3)
	u.species=idx
	u.tier=t
	u.hp=HP[t]*[1.,1.09,.96][idx%3]
	u.max_hp=u.hp
	u.speed=PACE[t]*[1.05,.96,1.][idx%3]
	u.damage=POWER[t]
	u.interval=[1.28,1.4,1.5][idx%3]
	if w.cfg.enemies.has(idx):
		var spec=w.cfg.enemies[idx]
		u.hp=spec.get("hp",u.hp)
		u.max_hp=u.hp
		u.damage=spec.get("damage",u.damage)
		u.speed=spec.get("speed",u.speed)
		u.interval=spec.get("interval",u.interval)
	u.skin=skin if idx==20 else 0
	if t<2: return
	u.ability=1.05+float(u.uid%5)*.15
	u.cast=0.
	u.wind=0.
	u.zones=[]
	u.phase=0
	u.growth=0
	u.feeding=0
	u.meal=0.
	u.hunt=1.
	u.open=0.
	u.marks=[]
	u.done=0
	u.echo=u.p
	u.progress_clock=0.
	if t>=7: grow(w,u)

func grow(w,u):
	var step=int(w.s.time/90.)
	if step<=u.growth: return
	var delta=step-u.growth
	u.growth=step
	var add=HP[u.tier]*.045*delta
	u.max_hp+=add
	u.hp+=add
	u.damage+=1.25*delta

static func hit_amount(u,amount:float)->float:
	if u.tier==8 and u.open<=0: return 0.
	if u.tier==7: amount*=1.8 if u.open>0 else (.52 if u.species==21 else .85)
	if u.species==14 and u.growth>0 and u.attack<=0: amount*=.76
	if u.get("cast",0)>0 and u.species in [16,17] and amount>=22.:
		u.zones.clear()
		u.cast=0.
		u.ability=2.5
		u.open=1.5
	if u.get("feeding",0)>0 and amount>=14.: u.feeding=0
	return amount*1.3 if u.get("open",0)>0 and u.tier<7 else amount

static func die(w,u):
	var d=w.s.field
	if d.fallen.size()>=32: d.fallen.pop_front()
	d.fallen.append({"p":u.p,"species":u.get("species",-1),"dir":u.dir,"left":.78,"skin":u.get("skin",0),
		"kind":u.kind,"tier":u.get("tier",-1),"growth":u.get("growth",0)})

func feed(w,u,dt):
	var limit=3 if u.tier==4 else 5
	if u.growth>=limit: return false
	u.hunt-=dt
	if u.feeding==0 and u.hunt>0: return false
	var pending=u.feeding>0
	u.hunt=2.2
	for prey in w.crowd.near_path(u.p-Vector2.ONE*95.,u.p+Vector2.ONE*95.):
		if prey.hp<=0 or prey.get("tier",9)>u.tier-3: continue
		if pending:
			if prey.uid!=u.feeding: continue
			u.meal-=dt
			if u.p.distance_to(prey.p)>195: break
			if u.meal>0: return true
			prey.hp=0.
			w.energy.spill(w.s,prey.p,prey.tier)
			u.growth+=1
			u.hp+=HP[u.tier]*.18
			u.max_hp+=HP[u.tier]*.18
			u.damage+=3.
			u.attack=.28
			break
		if prey.get("reserved",0.)>w.s.time or u.p.distance_to(prey.p)>150.: continue
		if not w.clear_line(u.p,prey.p): continue
		u.feeding=prey.uid
		u.meal=.8
		u.food=prey.p
		prey.reserved=w.s.time+.9
		return true
	u.feeding=0
	return false

func marks(w,u):
	if u.tier<6 or u.open>0 or not u.marks.is_empty() or u.done>0: return
	for j in 3:
		var at=w.walkable(u.p+Vector2.from_angle(j*TAU/3.+.18)*166.,18.)
		for k in 8:
			var overlap=false
			for m in u.marks:
				if m.distance_to(at)<110.: overlap=true
			if not overlap: break
			at=w.walkable(u.p+Vector2.from_angle(j*TAU/3.+.18+(k+1)*.39)*230.,18.)
		u.marks.append(at)
	u.growth=3 if u.tier==6 else u.growth

func interact(w):
	var d=w.s.field
	if d.riding>=0 or d.inside>=0: return w.fail("请先步行靠近节点")
	var closest=96.
	var owner={}
	var which=-1
	for u in w.crowd.units:
		if u.hp<=0 or u.get("tier",0)<6 or u.open>0: continue
		if u.tier==8 and u.done==3:
			var dist=w.s.player.distance_to(u.p)
			if dist<closest:
				owner=u;which=-1;closest=dist
		for j in u.marks.size():
			if u.marks[j]==null: continue
			var dist=w.s.player.distance_to(u.marks[j])
			if dist<closest:
				owner=u;which=j;closest=dist
	if owner.is_empty(): return w.fail("靠近发亮的节点按 O，距离需在 96 以内")
	if not w.clear_line(w.s.player,owner.p if which<0 else owner.marks[which],false): return w.fail("请绕到节点旁边")
	var u=owner
	var slot=u.species%3
	if which==-1:
		if not d.rift_tools[slot]:
			if not w.field.spend(4): return false
			d.rift_tools[slot]=true
		u.open=10.
		u.marks.clear()
		u.done=0
		w.info(ITEMS[slot]+"已锁定真身 · 10 秒内集中火力")
		return true
	if u.tier>=7 and which!=ORDER[slot][u.done]: return w.fail("顺序错误 · 先处理亮金色节点")
	if u.species==26:
		if u.done==1 and w.s.vel.length()<40.: return w.fail("动秤 · 移动中按 O")
		if u.done!=1 and w.s.vel.length()>=40.: return w.fail("静秤 · 停下再按 O")
	if u.species==24 and u.done==0: u.progress_clock=12.
	if u.species==25 and u.done==1 and u.cast<=0: return w.fail("界面尚未重叠 · 等领主蓄力时按 O")
	u.marks[which]=null
	u.done+=1
	if u.tier==6:
		u.growth-=1
		u.zones=u.zones.filter(func(z):return z.get("anchor",-1)!=which)
		w.info("已破坏"+SEALS[u.species-18]+" · 剩余 "+str(3-u.done))
	elif u.done==3:
		if u.tier==7:
			u.open=12.
			u.cast=0.
			u.zones.clear()
			u.ability=5.
			u.done=0
			u.marks.clear()
			w.info("破招成功 · 12 秒弱点暴露")
		else: w.info("靠近领主按 O 使用"+ITEMS[slot]+" · 首次制作需要 4 材料")
	else: w.info("破除节点 %d / 3"%u.done)
	return true

func circle(u,p:Vector2,r:float,delay:float,mode:="",anchor:=-1):
	u.zones.append({"at":p,"end":p,"r":r,"left":delay,"full":delay,"mode":mode,"anchor":anchor})

func line(u,p:Vector2,end:Vector2,r:float,delay:float,mode:="",anchor:=-1):
	circle(u,p,r,delay,mode,anchor)
	u.zones.back().end=end

func cast(w,u,goal:Vector2):
	var p:Vector2=u.p
	var dir=p.direction_to(goal)
	if dir.is_zero_approx(): dir=Vector2.RIGHT
	var side=dir.orthogonal()
	var t=u.tier
	var wind=[0.,0.,.73,1.,1.18,1.42,1.25,1.46,1.65][t]
	u.dir=dir
	w.senses.attack_sound(w,u)
	u.ability=wind+3.+.22*t
	u.wind=wind
	u.cast=wind
	u.phase+=1
	match u.species:
		6: line(u,p,p+dir*310.,57.,wind,"blind")
		7: circle(u,goal,67.,wind+.32,"wisp")
		8: circle(u,goal,96.,wind,"web")
		9:
			line(u,p,p+dir*268.,80.,wind)
			for signum in [-1,1]: line(u,p+side*130*signum,p+dir*268.+side*130*signum,57.,wind,"fake")
		10:
			circle(u,p,125.,wind)
			circle(u,p,255.,wind+.78,"rim")
		11: line(u,p,p+dir*565.,31.,wind,"pierce")
		12: circle(u,goal,148.+u.growth*18,wind,"pull")
		13:
			for j in 3: circle(u,p,115.+j*95.,wind+j*.59,"wave")
		14: line(u,p,p+dir*206.,115.,wind,"push")
		15:
			for j in 5: circle(u,p+dir*(100+j*108),90.,wind+j*.16,"break")
		16:
			circle(u,goal,95.,wind,"break")
			for j in 4: circle(u,goal+Vector2.from_angle(j*PI*.5)*147.,82.,wind+.57,"break")
		17: line(u,p,p+dir*452.,140.,wind,"push")
		18,19,20:
			for j in u.marks.size():
				var m=u.marks[j]
				if m==null: continue
				var delay=wind+j*.28
				match u.species:
					18: line(u,m,u.echo,53.,delay,"echo",j)
					19: line(u,m,goal+(goal-m).normalized()*80.,42.,delay,"dive",j)
					20:
						if u.skin==1: circle(u,m,178.,delay,"pull",j)
						elif u.skin==2: line(u,m,m+dir*340,72.,delay,"push",j)
						else: line(u,m,goal,58.,delay,"pull",j)
			u.echo=goal
		21:
			for j in 3: line(u,goal+side*float(j-1)*138.-dir*215.,goal+side*float(j-1)*138.+dir*215.,48.,wind+j*.24,"fire")
		22:
			if u.open<=0: u.hp=minf(u.max_hp,u.hp+u.max_hp*.018*(3-u.done))
			for j in 6: circle(u,goal+Vector2.from_angle(j*TAU/6)*127.,91.,wind+j*.18,"break")
		23:
			for j in 3:
				var axis=dir.rotated((j-1)*1.03)
				line(u,goal-axis*195.,goal+axis*195.,58.,wind+j*.36,["fire","shock","ice"][j])
		24:
			for j in 3:
				var axis=dir.rotated(j*PI/3.)
				line(u,goal-axis*312.,goal+axis*312.,42.,wind,"fire")
			circle(u,goal,162.,wind+.85,"break")
		25:
			for j in range(-2,3):
				var c=goal+side*j*130.
				line(u,c-dir*242.,c+dir*242.,60.,wind+abs(j)*.53,"echo")
		26:
			var moving=w.s.vel.length()>40.
			if w.party:
				var id:int=w.party.nearest(goal)
				if id>0 and id!=w.active_player:moving=w.party.personal[id].body.vel.length()>40.
			circle(u,goal,178.,wind,"still" if moving else "move")
			circle(u,goal,307.,wind+.68,"rim")

func strike(w,u,z):
	w.invader_strike.emit(u.species,u.p,u.dir,u.skin,z)
	if z.mode=="fake": return
	var s=w.s
	var damage=u.damage*1.22
	if z.mode=="echo" and u.species==18 and z.at!=z.end and u.p.distance_to(Geometry2D.get_closest_point_to_segment(u.p,z.at,z.end))<z.r:
		w.crowd.hit(u,damage,w)
	if u.tier>=5:
		var count=1+int(z.at.distance_to(z.end)/maxf(z.r*1.4,56.))
		var power=damage*(1.8 if u.tier==5 else 2.3)
		for k in count:
			var spot=z.at.lerp(z.end,(k+.5)/count)
			w.field.blast_cover(spot,z.r,power/count)
			w.field.blast_cars(spot,z.r,power/count)
		for b in s.buildings:
			if b.hp<=0 or b.has("source_house"): continue
			var q=z.at if z.at==z.end else Geometry2D.get_closest_point_to_segment(b.p,z.at,z.end)
			if b.p.distance_to(q)<z.r+26.: w.damage_building(b,power)
	if z.mode in ["break","shock"]: w.fx.emit("explosion",z.at,Vector2(z.r,0 if u.species==16 else -1))
	if w.party:
		var prev:int=w.active_player
		var bounds:=Rect2(Vector2(z.at),Vector2(z.end)-Vector2(z.at)).abs().grow(float(z.r)+1.)
		for slot in w.party.actors:
			var pos:Vector2=w.s.player if slot.id==w.active_player else slot.body.player
			if not bounds.has_point(pos) or not w.party.alive(slot.id):continue
			w.party.focus(slot.id)
			strike_player(w,u,z,damage)
		w.party.focus(prev)
	else:strike_player(w,u,z,damage)

func strike_player(w,u,z,damage:float):
	var s=w.s
	var nearest:Vector2=z.at if z.at==z.end else Geometry2D.get_closest_point_to_segment(s.player,z.at,z.end)
	var danger=s.player.distance_to(nearest)
	if danger>z.r or s.field.riding>=0 or s.field.inside>=0 or s.height>24 or s.field.inv>0: return
	if z.mode=="rim" and danger<z.r*.55: return
	if z.mode=="wave" and (danger<z.r-76. or (s.player-z.at).normalized().dot(u.dir)>.94): return
	if z.mode=="still" and s.vel.length()<40.: return
	if z.mode=="move" and s.vel.length()>=40.: return
	if z.mode=="blind":
		if w.clear_line(u.p,s.player): s.field.blind=1.35
		return
	if z.mode=="web": s.field.snared=1.8;return
	if z.mode=="ice": s.field.snared=1.45
	if z.mode=="wisp" and not w.clear_line(u.p,s.player): return
	if z.mode in ["pull","push"]:
		var to=s.player+u.p.direction_to(s.player)*(100. if z.mode=="push" else -96.)
		if not w.pedestrian_blocked(to,19.) and w.clear_line(s.player,to): s.player=to
	w.hurt(damage)

func tick(w,u,dt:float,goal:Vector2,can_cast:=true)->bool:
	if u.tier>=7: grow(w,u)
	if u.species==24 and u.progress_clock>0 and u.done in [1,2]:
		u.progress_clock=maxf(0.,u.progress_clock-dt)
		if u.progress_clock<=0:
			u.marks.clear()
			u.done=0
			if u.p.distance_squared_to(w.s.player)<700.*700.: w.info("反射镜失焦 · 12 秒内校准三面镜子")
	u.open=maxf(0.,u.open-dt)
	u.ability-=dt
	for j in range(u.zones.size()-1,-1,-1):
		var z=u.zones[j]
		z.left-=dt
		if z.left<=0:
			u.zones.remove_at(j)
			strike(w,u,z)
			if u.hp<=0: return true
	if u.cast>0:
		u.cast=maxf(0.,u.cast-dt)
		if u.cast==0:
			u.attack=.28
			if u.tier<7: u.open=.9
		return true
	if not can_cast:return false
	if u.tier in [4,5] and feed(w,u,dt): return true
	var ds=u.p.distance_squared_to(goal)
	if ds<620.*620.: marks(w,u)
	var reach=[0,0,292,244,300,436,470,484,520][u.tier]
	if u.species in [11,16]: reach=486
	if u.species==25 and u.done==1: reach=760
	if u.ability<=0 and ds<=reach*reach and not (u.tier==6 and u.done==3):
		cast(w,u,goal)
		return true
	return false

