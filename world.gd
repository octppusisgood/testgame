extends RefCounted
const City=preload("res://city/layout.gd")
const Driving=preload("res://city/driving.gd")
var rift=preload("res://rift/invasion.gd").new()
var city=City.new()
var civilians=preload("res://city/civilians.gd").new()
const SenseTiming=preload("res://tests/load_marks.gd")
var senses=preload("res://senses/field.gd").new()
const Duty=preload("res://hero/duty.gd")
const Skills=preload("res://talents.gd")
const Swarm=preload("res://swarm.gd")
const ISO=preload("res://projection.gd")
signal fx(key:String,at:Vector2,delta:Vector2)
signal invader_strike(species:int,source:Vector2,dir:Vector2,skin:int,zone:Dictionary)
signal shell_burst(salvo:Dictionary)
signal impact(point:Vector2,item:int,ammo:int,dir:Vector2)
const Catalog=preload("res://catalog.gd")
var cfg:Dictionary=Catalog.rules()
var s:Dictionary
var crowd=Swarm.new()
var camera=ISO.new()
# The range uses full-size plates. City input is aligned with the shorter cels.
var art_scale:=1.
var aim_offset:Vector2:
	get: return Vector2(0,54.*art_scale)
var look=Vector2.ZERO
var impact_object:Dictionary={}
var presentation_time:=0.
# Actual on-foot displacement, excluding blocked axes, seats and rolls.
var stride_velocity:=Vector2.ZERO
var stride_tick:=-1
var defense_shots:Dictionary={}
var performance_cue:Dictionary={}
var shot_pick:Dictionary={}
func gesture(action:String,duration:float,source:=Vector2.ZERO):
	performance_cue={"action":action,"at":s.time,"duration":duration,"source":source}

var impact_offset:=Vector2.ZERO
var pick_enemy:Callable # Optional viewport query, never serialized.
var blocks:Array=[]
var cover_version:=0
var short_cover:Dictionary={}
var long_cover:Dictionary={}
var cover_index:=[]
var cover_stamp:=-1
var cover_count:=-1

# Foot placement and line traces share a conservative shortlist. A cell covers
# every possible start point, the margin covers the full query segment. Test
# exact original rectangles afterwards, preserving cover and doorway behavior.
func nearby_cover(p:Vector2,reach:float)->Array:
	if reach>660. or blocks.size()<=24:return blocks
	if cover_stamp!=cover_version or cover_count!=blocks.size() or not is_same(cover_index,blocks):
		short_cover.clear()
		long_cover.clear()
		cover_index=blocks
		cover_stamp=cover_version
		cover_count=blocks.size()
	var cache:=short_cover if reach<=64. else long_cover
	var cell:=Vector2i(floori(p.x/320.),floori(p.y/320.))
	if not cache.has(cell):
		var local:Array[Rect2]=[]
		var zone:=Rect2(Vector2(cell)*320.,Vector2(320.,320.)).grow(65. if reach<=64. else 661.)
		for rect:Rect2 in blocks:
			if rect.intersects(zone,true):local.append(rect)
		cache[cell]=local
	return cache[cell]
var scenery:Array=[]
var noise:=280.0
var rng:=RandomNumberGenerator.new()
# This derived index is rebuilt from unclaimed boxes after load. One kill
# cluster gets one pickup, even when several drop rules fire together.
var energy=preload('res://energy.gd').new()
var loot_spots:Dictionary={}
var note:=""
var note_time:=0.0
var gate:Vector2
var max_time:float
var active_player:=1
var party # Non-null only while a cooperative simulation owns this world.
var testing:=false
var field=preload("res://features.gd").new()
const Radio=preload("res://city/radio24.gd")
const Front=preload("res://city/front24.gd")
var front24:=false
var long_run:=false

func configure(long_game:bool,lockdown:=false):
	if front24 or (long_run and not long_game):
		cfg=Catalog.rules()
		gate=v(cfg.gate)
	long_run=long_game
	front24=lockdown and not long_run
	if front24: Front.configure(self)
	if long_game:
		for key in ["day","days","gate_hp","sources"]:
			cfg[key]=cfg.expedition[key]
	max_time=cfg.day*cfg.days

func v(pair:Array)->Vector2:
	return Vector2(pair[0],pair[1])

func relay_sensory(key:String,p:Vector2,delta:Vector2):
	senses.event(self,key,p,delta)

func _init():
	fx.connect(relay_sensory)
	camera.isometric=true
	camera.viewport=Vector2.ZERO
	max_time=cfg.day*cfg.days
	gate=v(cfg.gate)
	scenery=city.buildings
	blocks=city.solids.duplicate()


func actor(pid:=0)->Dictionary:
	return s.players[active_player if pid==0 else pid]

func start(serial:int,skills:Array,goods:Array):
	energy.reset()
	defense_shots.clear()
	if long_run: configure(true)
	look=Vector2.ZERO
	rng.seed=serial*3265+151
	loot_spots.clear()
	var loot_rng=RandomNumberGenerator.new()
	loot_rng.seed=serial*6271+193
	var player=Skills.fresh(skills,Catalog.goods(cfg,goods),rng.randi())
	s={"id":serial,"players":{1:player},"time":0.0,"tick":0,"outcome":"","kills":0,"rescued":0,
		"player":Vector2(0,300),"face":.06,"vel":Vector2.ZERO,"motion":"idle","phase":0.0,"duck":0.0,
		"stamina":100.0,"exhausted":false,"air":0.0,"height":0.0,"land":0.0,"aiming":false,
		"ammo":30,"reload":0.0,"cd":0.0,"hurt":0.0,"combat":0.0,"attack":0.0,"pitch":0.0,
		"hp":100.0+15*player.stats.life,"hunger":100.0,"hungry_tick":0.0,
		"buildings":[],"camp_level":0,"workers":0,"guards":0,"ration":0,"supply":0,"production":0.0,"job":0,
		"alarm":0.0,"next_wave":300.0,"wave":0,"drops":[],"boxes":[],"nests":[],"pad":{},"next_id":1,
		"portal":{"p":gate,"hp":cfg.gate_hp,"hit":-12.0,"regen":false,"history":[]},
		"boss":{"p":gate+Vector2(-210,0),"hp":300.0,"max":300.0,"revive":0.0,"count":0,
			"dest":gate+Vector2(340,15),"mode":"巡逻","cd":1.0,"mark":Vector2.ZERO,"warn":0.0,"dir":Vector2.DOWN,"step":0.0,"flash":0.0,"attack":0.0,"kind":2}}
	crowd=Swarm.new()
	crowd.body_radius=19
	crowd.health=42
	crowd.speed=85
	for i in cfg.crates.size():
		var g=[rng.randi_range(33,72),rng.randi_range(1,4),rng.randi_range(1,3),rng.randi_range(0,1)]
		if i==0: g=[90,6,3,1]
		if i==1: g=[60,4,2,1]
		for j in g.size():
			if not cfg.goods[j].get("crate",true): g[j]=0
		g=Catalog.goods(cfg,g)
		if not cfg.crate_pool.is_empty():
			# Extension drops use a separate stream so the map seed stays stable.
			var extra=cfg.crate_pool[posmod(hash(Vector2i(serial,i)),cfg.crate_pool.size())]
			g[extra]=1
		Catalog.Studio.drops(self,"crate",v(cfg.crates[i]),g,loot_rng)
		add_box(v(cfg.crates[i]),"crate",g)
	if long_run:
		for p in cfg.expedition.rescue: add_box(v(p),"rescue",[])
		s.next_wave=cfg.day*.625
	for p in cfg.rescue: add_box(v(p),"rescue",[])

	for i in cfg.sources.size():
		var p=v(cfg.sources[i])
		s.nests.append({"p":p,"hp":170.0,"kind":i%2,"next":16+i*5,"id":i})
	field.bind(self)
	rift.bind(self)
	senses.reset(self)
	noise=0.
	if front24:
		Front.deploy(self)
		return
	for n in s.nests:
		for j in 4:
			var loc=walkable(n.p+Vector2.from_angle(j*PI/2)*94,23.)
			rift.emit(self,n,loc,false,0)
	info("靠近橙色补给箱，按 E 搜刮。按 Tab 查看城区。")

func add_box(p:Vector2,kind:String,g:Array):
	if kind!="rescue": g=Catalog.goods(cfg,g)
	s.boxes.append({"id":s.next_id,"kind":kind,"p":p,"goods":g,"used":false})
	s.next_id+=1

func loot_cell(p:Vector2)->Vector2i:
	return Vector2i((p/56.).floor())

func cache_loot(p:Vector2,counts:Dictionary):
	var cell=loot_cell(p)
	var pack=loot_spots.get(cell,{})
	if pack.is_empty() or pack.used or not clear_line(pack.p,p):
		add_box(p,"cache",[])
		pack=s.boxes.back()
		pack.enemy_loot=true
		loot_spots[cell]=pack
	for i in counts: pack.goods[i]+=counts[i]

func claim_box(e:Dictionary):
	e.used=true
	if e.kind in ["crate","rescue"]:Duty.dismiss(s,e.kind,e.id)
	if not e.get("enemy_loot",false): return
	var cell=loot_cell(e.p)
	if loot_spots.get(cell,{}).get("id",-1)==e.id: loot_spots.erase(cell)
	s.boxes.erase(e)

func snapshot()->Dictionary:
	return {"version":1,"catalog":cfg.ids.duplicate(true),"rift_version":1,"state":s.duplicate(true),"crowd":crowd.units.duplicate(true),"rng":rng.state,"remainder":crowd._timer,"last_enemy_id":crowd.serial}

func restore(data:Dictionary):
	defense_shots.clear()
	var old=data.get("catalog",Catalog.LEGACY)
	if not Catalog.compatible(cfg,old):
		push_error("存档依赖缺失的物品配置，已停止载入")
		return
	configure(data.state.get("field",{}).get("days",3)>3,data.state.get("stage","")==Front.ID)
	start(data.state.id,[],Catalog.goods(cfg))
	s=data.state.duplicate(true)
	energy.sync(s)
	if old!=cfg.ids or s.get("field",{}).get("slots",[]).size()!=cfg.slot_names.size(): Catalog.migrate(s,cfg,old)
	var importing=s.get("field",{}).get("city_revision",0)<2
	field.bind(self,s.has("field"))
	if not old.weapons.has("fa_sparrow"):Catalog.Roster.legacy(self)
	for box in s.boxes:
		if box.get("enemy_loot",false) and not box.used:
			loot_spots[loot_cell(box.p)]=box
	if s.field.riding<0 and Driving.obstructs(self,s.player,Driving.WALKER):
		s.player=walkable(s.player)
		s.vel=Vector2.ZERO
	rng.state=data.rng
	crowd.units=data.crowd.duplicate(true)
	for u in crowd.units:
		if importing or Driving.obstructs(self,u.p,crowd.body_radius): u.p=walkable(u.p,crowd.body_radius)
	crowd._timer=data.remainder
	crowd.serial=int(data.get("last_enemy_id",0))
	crowd.reindex_ids()
	rift.bind(self)
	senses.reset(self)
	noise=0.
	for u in crowd.units:
		if u.has("species") or data.get("rift_version",0)>=1: continue
		var ratio=clampf(u.hp/(cfg.tiers[u.tier].hp if u.has("tier") else crowd.health*(1.8 if u.kind else 1.)),0.,1.)
		rift.setup(self,u,int(u.get("tier",u.kind))*3)
		u.hp*=ratio
	info("已恢复现场")

func info(msg:String):
	note=msg
	note_time=3.2

func iso(p:Vector2)->Vector2:
	return Vector2((p.x-p.y)*.70710678,(p.x+p.y)*.35355339)

func ground(d:Vector2)->Vector2:
	return Vector2(d.x+2*d.y,2*d.y-d.x)*.70710678

# Height changes the camera projection, never the planar ranges or minimap.
func ground_at(d:Vector2)->Vector2:
	var q=ground(d)-Vector2.ONE*City.elevation(s.player.x)*1.41421356
	if q.x+s.player.x< -City.TOWN:
		var k=1.41421356*City.GRADE
		q+=Vector2.ONE*((-City.TOWN-q.x-s.player.x)*k/(1.+k))
	return q

func screen(p:Vector2)->Vector2:
	var pos:Vector2=Vector2(640,390)+iso(p-s.player)-look
	if p.x< -City.TOWN or s.player.x< -City.TOWN: pos.y+=City.elevation(s.player.x)-City.elevation(p.x)
	return pos

# Spectator tests may select night without advancing the multiplayer clock.
var cycle_offset:=0.
func day_progress()->float: return fmod(s.time+(cycle_offset if testing else 0.),cfg.day)/cfg.day
func night()->bool: return day_progress()>=.625
func day()->int: return mini(int(cfg.days),1+int(s.time/cfg.day))
func life()->float: return 100.0+actor().stats.life*15+s.field.perks[0]*2+field.mut("energizer")
func mag()->int: return field.mag()
func signal_power()->float: return field.signal_at(s.player)
func projection_capacity(p:Vector2)->int:return floori(field.signal_at(p)*(5 if s.combat>0 else 10))
func capacity()->int:return projection_capacity(s.player)
func slots(g:Array)->int:
	var total:=0
	for i in g.size(): total+=ceili(float(g[i])/cfg.stack[i])
	return total

func core()->Dictionary:
	for b in s.buildings:
		if b.kind=="core" and b.hp>0: return b
	return {}

func nearest()->Dictionary:
	var obj:={}
	var best:=152.0
	var relay=s.field.stations[City.RELAY]
	if not s.field.relay and relay.state==0 and s.player.distance_to(relay.p)<best:
		obj={"kind":"relay","p":relay.p,"used":false}
		best=s.player.distance_to(relay.p)
	for e in s.boxes:
		if e.used: continue
		var d:float=e.p.distance_to(s.player)
		if d<best:
			obj=e
			best=d
	for b in s.buildings:
		var d:float=b.p.distance_to(s.player)
		if b.hp>0 and d<best and not obj.has("used"):
			obj=b
			best=d
	if not obj.is_empty() and not obj.has("used"):
		var aid=civilians.fallen_team(self)
		if not aid.is_empty(): return aid
	if obj.is_empty(): return civilians.nearest(self)
	return obj

func interact():
	var e=nearest()
	if e.is_empty():
		info("靠近补给箱、幸存者或营地再按 E")
		return
	if e.has("citizen"): return civilians.rescue(self,e)
	if not e.has("used"):
		if e.kind=="core": info("按 X 管理守卫、生产与弹药")
		else: info("按 X 修复建筑或调整生产")
		return
	if e.kind=="relay" and s.field.stations[City.RELAY].state<0:
		info("此处的中继已经拆除")
		return
	claim_box(e)
	match e.kind:
		"crate","cache":
			gesture("pickup",.51,e.p)
			var taken=[]
			for i in e.goods.size():
				actor().bag[i]+=e.goods[i]
				if e.goods[i]>0: taken.append(cfg.items[i]+" +"+str(e.goods[i]))
			info("已拾取  "+"   ".join(taken))
			if e.kind=="crate": Skills.grant(actor(),8,"box"+str(e.id))
		"rescue":
			field.recruit(e.p)
			Skills.grant(actor(),30,"help"+str(e.id))
			info("已救出市民 · 工人 +1，建营后可安排生产或驻防")
		"relay":
			s.field.relay=true
			s.field.stations[City.RELAY].state=1
			s.field.stations[City.RELAY].repair=0.
			field.power_grid(0.)
			Skills.grant(actor(),40,"relay")
			actor().bag[1]+=6
			info("中继站已修复 · 建材 +6，经验 +40")

func blocked(p:Vector2,margin:=20.0)->bool:
	if maxf(absf(p.x),absf(p.y))>City.LIMIT-margin or city.water_blocked(p,margin): return true
	for b:Rect2 in nearby_cover(p,margin):
		if b.grow(margin).has_point(p): return true
	return false

func pedestrian_blocked(p:Vector2,margin:=20.)->bool:
	return blocked(p,margin) or Driving.obstructs(self,p,margin)

func walkable(p:Vector2,margin:=20.,avoid_cars:=true)->Vector2:
	var q=p.clampf(-City.LIMIT+margin,City.LIMIT-margin)
	if not blocked(q,margin) and not (avoid_cars and Driving.obstructs(self,q,margin)): return q
	for ring in range(1,19):
		for i in 16:
			var point=q+Vector2.from_angle(i*PI*.125)*(24*ring)
			if not blocked(point,margin) and not (avoid_cars and Driving.obstructs(self,point,margin)): return point
	return Vector2(0,300)

func clear_line(a:Vector2,b:Vector2,vehicles:=true)->bool:
	var area:=Rect2(a,b-a).abs().grow(.01)
	for rect:Rect2 in nearby_cover(a,maxf(area.size.x,area.size.y)):
		if not rect.intersects(area): continue
		var c:=rect.position
		var e:=rect.end
		var h:=Vector2(c.x,e.y)
		var k:=Vector2(e.x,c.y)
		for edge in [[c,h],[h,e],[e,k],[k,c]]:
			if Geometry2D.segment_intersects_segment(a,b,edge[0],edge[1])!=null: return false
	if vehicles and s.has("field"):
		var skip:int=s.field.riding if a==s.player or b==s.player else -1
		if not Driving.first_hit(self,a,a.direction_to(b),a.distance_to(b),skip).is_empty(): return false
	return true

func near_base()->bool:
	var c=core()
	return not c.is_empty() and s.player.distance_to(c.p)<360

func placement(index:int,point:Vector2)->Dictionary:
	# Inspection is pure. The builder commits the position checked here, including snapping.
	var p=point
	var result={"at":p,"why":"","snapped":false}
	if index<0 or index>=cfg.builds.size():
		result.why="未知设施"
		return result
	var spec=cfg.builds[index]
	var kind=spec[0]
	var c=core()
	if kind in ["wall","spikes"]:
		for old in s.buildings:
			if old.hp>0 and old.kind==kind and p.distance_to(old.p)<114:
				var shift=p-old.p
				p=old.p+(Vector2(signf(shift.x)*87,0) if absf(shift.x)>absf(shift.y) else Vector2(0,signf(shift.y)*87))
				result.at=p
				result.snapped=true
				break
	if kind=="core" and not c.is_empty(): result.why="已有营地核心"
	elif kind not in ["core","tower"] and c.is_empty(): result.why="需要先建营地核心"
	elif kind not in ["core","tower"] and c.p.distance_to(p)>s.field.radius: result.why="超出营地范围"
	elif s.field.inside>=0: result.why="请先离开建筑"
	elif not s.field.free and actor().bag[1]<spec[2]: result.why="还缺 %d 建材"%(int(spec[2])-actor().bag[1])
	elif p.distance_to(s.player)>235: result.why="太远了，走近后建造"
	elif p.distance_to(s.player)<56: result.why="请留出角色站位"
	elif p.distance_to(gate)<340: result.why="离传送门太近"
	elif city.water_blocked(p,67): result.why="水面无法建造"
	elif blocked(p,67): result.why="地形阻挡"
	elif Driving.blocks_placement(self,p,39. if kind in ["wall","barricade"] else 22.): result.why="请避开载具"
	else:
		for b in s.buildings:
			if b.hp>0 and b.p.distance_to(p)<86:
				result.why="与其他设施太近"
				return result
		for tower in s.field.stations:
			if tower.state>=0 and tower.p.distance_to(p)<78:
				result.why="请避开信号塔"
				return result
		for e in s.nests+s.boxes:
			if not e.get("used",false) and e.p.distance_to(p)<82:
				result.why="请避开物资和目标"
				break
	return result

func build(index:int,p:Vector2)->bool:
	var preview=placement(index,p)
	if preview.why!="": return fail(preview.why)
	p=preview.at
	var d=cfg.builds[index]
	var kind=d[0]
	if not s.field.free: actor().bag[1]-=int(d[2])
	for old in s.buildings:
		if old.hp<=0 and old.p.distance_to(p)<74: old.dismantled=true
	s.buildings.append({"kind":kind,"cost":int(d[2]),"p":p,"hp":float(d[3]),"max":float(d[3]),"cd":0.0,"id":s.next_id})
	s.next_id+=1
	if kind=="core":
		s.camp_level=maxi(s.camp_level,1)
		if not actor().earned.has("core"): s.supply+=50
	elif not actor().earned.has(kind): s.camp_level=mini(5,s.camp_level+1)
	field.power_grid(0.)
	Skills.grant(actor(),20,kind)
	info(d[1]+"已建成")
	return true

func fail(msg:String)->bool:
	info(msg)
	return false

func has_lab()->bool:
	for b in s.buildings:
		if b.kind=="lab" and b.hp>0 and not core().is_empty() and core().p.distance_to(b.p)<s.field.radius+20: return true
	return false

func manage(key:String):
	if not near_base(): return fail("回到营地核心附近再操作")
	var a=actor()
	match key:
		"guard":
			if not s.field.members.is_empty():
				for m in s.field.members:
					if m.hp>0 and m.job!=1: return field.order([m.id-1],1,s.player)
				return field.order(range(s.field.members.size()),2,s.player)
			if s.workers+s.guards==0: return fail("先救援市民")
			if s.workers>0:
				s.guards+=1
				s.workers-=1
			else:
				s.workers=s.guards
				s.guards=0
		"job": s.job=1-s.job
		"load":
			if a.bag[0]<=0:return fail("背包里没有普通弹药")
			var n=mini(30,a.bag[0])
			s.supply+=n
			a.bag[0]-=n
		"take":
			if s.supply<=0:return fail("营地没有可取的弹药")
			var n=mini(30,s.supply)
			s.supply-=n
			a.bag[0]+=n
		"meal":
			if s.ration<=0:return fail("营地没有可取的口粮")
			a.bag[2]+=s.ration
			s.ration=0
		"repair":
			if a.bag[1]<1: return fail("需要一份建材")
			var target={}
			for b in s.buildings:
				if b.hp>0 and b.hp<b.max and b.p.distance_to(s.player)<370 and (target.is_empty() or b.hp/b.max<target.hp/target.max): target=b
			if target.is_empty(): return fail("附近没有受损设施")
			target.hp=minf(target.max,target.hp+92+45*a.stats.repair)
			field.sync_house(target)
			a.bag[1]-=1
	return true

func item(i:int):
	return field.Stock.consume(self,i)

func project(goods:Array)->bool:
	if s.hp<=0 or s.outcome!="" or not s.pad.is_empty() or goods.size()>cfg.items.size() or goods.size()<Catalog.LEGACY.items.size(): return false
	goods=Catalog.goods(cfg,goods)
	for i in goods.size():
		if not field.Stock.valid_count(goods[i]) or goods[i]>actor().bag[i]: return false
	if slots(goods)>capacity(): return false
	for i in goods.size(): actor().bag[i]-=goods[i]
	s.pad={"goods":goods.duplicate(),"p":s.player,"left":cfg.extraction,"reason":"","cap":capacity()}
	info("投影已放置，守住青色区域")
	return true

func cancel_pad():
	if s.pad.is_empty(): return
	if slots(s.pad.goods)>0: add_box(s.pad.p,"cache",s.pad.goods)
	s.pad={}
	info("已取消投影，物资留在原处")

func _transfer(dt:float):
	var z=s.pad
	if z.is_empty(): return
	z.reason=""
	z.cap=projection_capacity(z.p)
	if slots(z.goods)>z.cap: z.reason="投影点信号不足"
	if s.player.distance_to(z.p)>128: z.reason="离开投影区"
	for u in crowd.units:
		if u.hp>0 and u.p.distance_squared_to(z.p)<128*128:
			z.reason="怪物进入投影"
			break
	if s.boss.hp>0 and s.boss.p.distance_to(z.p)<128: z.reason="守门者干扰"
	if z.reason=="": z.left-=dt

func _move(dt:float,input:Dictionary):
	var a=actor()
	var d:Vector2=input.get("move",Vector2.ZERO)
	var f=s.field
	if f.inside>=0 or f.riding>=0 or f.dash>0: d=Vector2.ZERO
	var aim:Vector2=input.get("aim",Vector2.RIGHT*250)
	s.pitch=clampf(atan2(aim.y+(64+s.height)*art_scale, maxf(130,aim.length()*2.0))*.35,-.18,.22)
	var fire:bool=input.get("fire",false) and f.inside<0
	# Legacy scripted inputs can still exercise precision without a viewport.
	s.focus_aim=input.get("aiming",false)
	s.aiming=s.focus_aim or fire
	var direction:=ground(d).normalized()
	f.aim_set=input.has("aim")
	if f.aim_set: f.aim=aim
	var facing:=ground_at(aim+aim_offset).normalized() if f.aim_set else Vector2.from_angle(s.face)
	if f.unarmed and s.time-f.fist_at<.22: facing=f.fist_dir
	if not facing.is_zero_approx(): s.face=facing.angle()
	var stealth:bool=input.get("quiet",false)
	var relay:=Duty.second(a,s.time)
	if s.stamina>30 or relay: s.exhausted=false
	var fast:bool=input.get("sprint",false) and not stealth and not s.exhausted and not d.is_zero_approx() and not s.aiming
	var recover=(11+f.perks[2]*.5)*(1.+(field.mut("rest")*.01 if d.is_zero_approx() else 0.))
	s.stamina=clampf(s.stamina+dt*((-19. if not relay else 0.)*(1.-field.mut("iron_lungs")*.01)/(1+.24*a.stats.energy) if fast else recover),0,field.endurance())
	if s.stamina<=0 and not relay: s.exhausted=true
	var factor:float=direction.dot(Vector2.from_angle(s.face))
	var pace:=95.0 if stealth else (365.0 if fast else 196.0)
	s.motion="idle" if d.is_zero_approx() else ("sneak" if stealth else ("run" if fast else ("back" if factor<-.59 else ("side" if factor<.59 else "walk"))))
	pace*=maxf(.1,1.+field.gear_stat("speed"))
	if f.snared>0: pace*=.53
	if s.motion in ["side","back"]: pace*=.83
	s.duck=move_toward(s.duck,1.0 if stealth else 0.0,dt*6)
	if f.riding>=0: field.drive(dt,input.get("move",Vector2.ZERO))
	elif f.inside>=0 or f.dash>0: s.vel=Vector2.ZERO
	else: s.vel=s.vel.move_toward(direction*pace*(1+.08*a.stats.speed+.01*f.perks[3]+field.mut("cheetah")*.01),dt*1900)
	var before:Vector2=s.player
	var delta:Vector2=s.vel*dt if f.riding<0 else Vector2.ZERO
	if f.dash>0 and f.riding<0:
		var t=1.-f.dash/field.DASH_TIME
		var after=minf(1.,t+dt/field.DASH_TIME)
		delta=f.dash_dir*(smoothstep(0.,1.,after)-smoothstep(0.,1.,t))*field.DASH_LENGTH
	for step in [Vector2(delta.x,0),Vector2(0,delta.y)]:
		if step==Vector2.ZERO: continue
		var q:Vector2=s.player+step
		if blocked(q) or Driving.obstructs(self,q,Driving.WALKER,s.player): continue
		var ok:=true
		for b in s.buildings:
			if b.hp>0 and b.p.distance_to(q)<44 and b.p.distance_to(q)<b.p.distance_to(s.player) and s.height<22: ok=false
		if ok: s.player=q
	stride_tick=s.tick
	stride_velocity=(s.player-before)/dt if dt>0. and f.riding<0 and f.dash<=0 else Vector2.ZERO
	s.phase+=s.player.distance_to(before)*PI/(90.0 if fast else (46.0 if stealth else 71.0))
	for key in ["land","cd","hurt","combat","attack","alarm"]: s[key]=maxf(0,s[key]-dt)
	if input.get("jump",false) and f.dash<=0 and f.inside<0 and f.riding<0 and s.air+s.land<=0 and s.stamina>=10:
		s.stamina-=10
		s.air=.72
		fx.emit("jump",s.player,Vector2.UP)
	if s.air>0:
		s.air=maxf(0,s.air-dt)
		var t:float=s.air/.72
		s.height=4*t*(1-t)*94*(1.+.01*field.mut("cat_step"))
		if s.air<=0:
			s.land=.15
			fx.emit("land",s.player,Vector2.UP)
	senses.motion(self,stealth,fast)
	if f.unarmed:
		field.unarmed_step(fire or input.get("melee",false))
		return
	if f.inside>=0 or f.dash>0: return
	if field.is_tool(f.weapon):
		if s.cd<=0. and (fire or input.get("melee",false)):field.shot(aim,input.get("melee",false))
		return
	if f.endless and s.ammo==0: s.ammo=mag()
	if s["reload"]>0:
		s["reload"]=maxf(0,s["reload"]-dt*(1+.15*a.stats.reload))
		if s["reload"]==0:
			var n=mini(mag()-s.ammo,field.reserve())
			s.ammo+=n
			f.clip[f.weapon]=s.ammo
			field.supply(-n)
			if n>0: field.trait_event(f.weapon,"reload")
	elif not field.is_blade(f.weapon) and (input.get("reload",false) or s.ammo==0) and s.ammo<mag() and field.reserve()>0:
		s["reload"]=field.reload_time()
		fx.emit("reload",s.player,Vector2.ZERO)
	elif s.cd<=0 and (fire or input.get("melee",false)):
		var melee:bool=input.get("melee",false) or s.ammo==0 or field.is_blade(f.weapon)
		if absf(angle_difference(s.face,facing.angle()))<.33 or melee: field.shot(aim,melee)

func gate_hit(dmg:float):
	if s.outcome!="" or s.portal.hp<=0: return
	var g=s.portal
	g.hp=maxf(0,g.hp-dmg)
	g.hit=s.time
	g.history.append([s.time,dmg])
	if s.boss.hp>0:
		s.boss.mode="回防"
		s.boss.dest=gate

func enemy_dead(p:Vector2,_kind:int,tier:=0):
	s.kills+=1
	if party:
		var seat:int=active_player if party.scorer<0 else party.scorer
		if seat>0 and party.personal.has(seat) and not party.ends.has(seat):
			party.personal[seat].kills+=1
	Catalog.Studio.drops(self,"kill",p)
	fx.emit("kill",p,Vector2.UP)
	var has_gun=s.kills%12==0 and not cfg.loot.is_empty()
	energy.spill(s,p,tier,2,field.random_gun() if has_gun else -1)

func pickups(dt:float):
	energy.step(self,dt)

func hurt(amount:float):
	if s.field.inv>0:
		s.field.slow=1.4
		return
	if s.field.safe: return
	if s.hurt>0 or s.height>24 or s.outcome!="": return
	if field.mut("dodge")>0 and rng.randf()*100<field.mut("dodge"): return
	if s.get("command_until",0.)>s.time:amount*=.8
	amount*=maxf(0.,1.-field.gear_stat("armor"))*(1.-field.mut("tough_skin")*.01)
	if s.field.armor>0 and amount>0.:
		var absorbed:=minf(amount*.6,s.field.armor)
		s.field.armor-=absorbed
		amount-=absorbed*(.35/.6)
	s.hp=maxf(0,s.hp-amount)
	if s.hp>0 and amount>0: field.trait_event(s.field.weapon,"hurt")
	s.combat=5.0
	s.hurt=.54
	fx.emit("hurt",s.player,Vector2.ZERO)

func damage_building(b:Dictionary,dmg:float):
	if b.hp<=0: return
	if s.get("command_until",0.)>s.time:dmg*=.5
	if b.kind in ["wall","barricade"]:dmg*=1.-.05*field.Resonance.phase(b)
	b.hp=maxf(0,b.hp-dmg)
	s.alarm=5.0
	b.hit=s.time
	field.sync_house(b)
	if b.hp<=0:
		if b.kind=="core": field.broadcast("营地失守 · 等级和剩余设施保留，可重建",b.p)
		field.power_grid(0.)

func _gate(dt:float):
	var b=s.boss
	var g=s.portal
	b.flash=maxf(0,b.flash-dt)
	b.attack=maxf(0,b.attack-dt)
	while not g.history.is_empty() and g.history[0][0]<s.time-8: g.history.pop_front()
	var sum:=0.0
	for h in g.history: sum+=h[1]
	g.regen=b.hp>0 and g.hp<cfg.gate_hp and s.time-g.hit>=8 and sum<cfg.gate_hp*.02
	if g.regen: g.hp=minf(cfg.gate_hp,g.hp+dt*3.8)
	if b.hp<=0:
		b.revive=maxf(0,b.revive-dt)
		if b.revive>0: return
		b.p=gate
		b.hp=b.max
		b.cd=1.0
		b.mode="巡逻"
		b.erase("last_wave")
	var hp_max:float=300+110*(day()-1)
	if b.max<hp_max:
		b.hp+=hp_max-b.max
		b.max=hp_max
	var seat:int=senses.guard(self,b)
	var in_range:bool=seat>0
	var speed:=88.0
	if b.mode=="回防" and b.p.distance_to(gate)>40:
		b.dest=gate
		speed=326
	elif in_range:
		b.mode="拦截"
		b.dest=gate+(b.trace-gate).limit_length(300)
		speed=145
	elif b.trail_until>s.time:
		b.mode="搜索"
		b.dest=gate+(b.trace-gate).limit_length(320)
		speed=108.
		if b.p.distance_squared_to(b.dest)<8.*8.:b.dir=b.dir.rotated(dt*2.75)
	elif b.mode!="巡逻" or b.p.distance_to(b.dest)<10:
		b.mode="巡逻"
		b.dest=gate+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(230,348)
	var move:Vector2=b.p.direction_to(b.dest)
	if move!=Vector2.ZERO:
		b.dir=move
		b.step+=dt*6
		var next=b.p.move_toward(b.dest,speed*dt)
		if not Driving.obstructs(self,next,36.,b.p): b.p=next
	b.cd-=dt
	if b.warn>0:
		b.warn=maxf(0,b.warn-dt)
		if b.warn==0:
			b.attack=.25
			invader_strike.emit(27,b.p,b.dir,0,{"at":b.mark,"end":b.mark,"r":137.,"mode":"gate"})
			fx.emit("gate_pulse",b.mark,Vector2.UP)
			var riding=s.field.riding>=0
			field.blast_cars(b.mark,137.,24+5*day())
			if party:party.hit_circle(b.mark,137.,24+5*day(),false)
			elif not riding and s.player.distance_to(b.mark)<137: hurt(24+5*day())
	elif in_range and b.cd<=0 and b.p.distance_to(b.trace)<660 and senses.contact(seat,b.p):
		b.warn=.76
		b.mark=b.trace
		b.cd=maxf(.95,2.15-.22*day())

func defense_origin(b:Dictionary,target:Vector2)->Vector2:
	if not b.has("footprint"): return b.p
	var rect:Rect2=b.footprint
	var delta:Vector2=target-b.p
	return b.p+delta*((rect.size.x*.5+2.)/maxf(1.,maxf(absf(delta.x),absf(delta.y))))

func _survival(dt:float):
	var a=actor()
	s.hunger=maxf(0,s.hunger-dt*(.18 if long_run else .47)*(1.-field.mut("metabolism")*.01)*(1.+(.18*(1.-field.mut("light_legs")*.01) if s.motion=="run" else 0.))/(1+.18*a.stats.ration))
	if s.hunger<=0:
		s.hungry_tick-=dt
		if s.hungry_tick<=0:
			s.hp=maxf(0,s.hp-5)
			s.hungry_tick=5

func _economy(dt:float):
	var a=actor()
	_survival(dt)
	var c=core()
	if c.is_empty(): return
	if has_lab() and s.workers>0 and s.field.power>=s.field.load:
		s.production+=dt*s.workers*(1+.25*a.stats.machine)*field.station_factor("lab")
		if s.production>=47:
			s.production-=47
			if s.job==0: s.ration+=1
			else: s.supply+=32
			Skills.grant(a,25,"production")
	if s.hunger<34 and s.ration>0 and s.player.distance_to(c.p)<340:
		s.ration-=1
		s.hunger+=56
	for b in s.buildings:
		if b.hp<=0 or b.p.distance_to(c.p)>s.field.radius+20: continue
		if b.kind=="gun" and s.field.power<s.field.load: continue
		if b.kind!="gun" and not (b.kind=="core" and s.guards>0): continue
		b.cd-=dt
		if b.cd>0 or s.supply<=0: continue
		var target={}
		var best:=404.0*404.0
		var focus_order:bool=s.get("designation_until",0.)>s.time
		var locked:=false
		b.cd=.16
		for u in crowd.units:
			if u.hp<=0: continue
			var d:float=b.p.distance_squared_to(u.p)
			var priority:bool=focus_order and u.get("designated",0.)>s.time
			if (priority and not locked and d<404.*404. or priority==locked and d<best) and clear_line(defense_origin(b,u.p),u.p):
				locked=priority
				best=d
				target=u
		if not target.is_empty():
			s.supply-=1
			b.cd=.45 if b.kind=="gun" else .65/s.guards
			crowd.hit(target,(29+a.stats.turret*9+8*b.get("up",0))*field.Resonance.bonus(b)*(field.Instruments.MARK_BONUS if locked else 1.),self)
			var origin=defense_origin(b,target.p)
			defense_shots[b.id]=[s.time,iso(target.p-b.p).normalized(),screen(target.p)-screen(b.p)]
			fx.emit("defend",origin,iso(target.p-origin))

func _spawn():
	if s.nests.is_empty() or testing or s.field.pause_spawn: return
	if front24:
		Front.tick(self)
		return
	var raid:bool=s.time>=s.next_wave
	if raid:
		s.next_wave+=cfg.day
		s.wave+=1
		field.broadcast("入夜 · 存活的能量点正在派出入侵者",core().get("p",null))
	for n in s.nests:
		if raid or s.time>=n.next:
			var count:int=(12+day()*5 if raid else 2)
			if not raid:
				n.next=s.time+(23 if night() else 48)
				var stationed:=0
				for u in crowd.units:
					if not u.raid and u.get("source",-1)==n.id: stationed+=1
				if stationed>=9 and core().is_empty(): continue
			rift.district(self,n)
			for i in count:
				var p:Vector2=n.p+Vector2.from_angle(i*2.4)*rng.randf_range(48,150)
				if crowd.units.size()>=500: break
				if pedestrian_blocked(p,23.): p=walkable(p,23.)
				var attacks=raid or (not core().is_empty() and i==0)
				rift.emit(self,n,p,attacks,rift.roll(self,n,i,raid))

func finish(reason:String):
	if s.outcome!="": return
	s.outcome=reason
	s.boss.revive=0

func advance(dt:float,input:Dictionary):
	if s.outcome!="": return
	if s.hp<=0: finish("dead");return
	s.tick+=1
	s.time=s.tick/60.0
	note_time-=dt
	if SenseTiming.active:SenseTiming.start("movement")
	_move(dt,input)
	civilians.tick(self,dt)
	if SenseTiming.active:SenseTiming.stop("movement")
	if s.portal.hp<=0:
		finish("gate" if s.hp>0 else "dead")
		return
	_step_status(dt)
	_step_fallen(dt)
	if SenseTiming.active:SenseTiming.start("field")
	field.field_step(dt)
	if SenseTiming.active:SenseTiming.stop("field")
	_shared_step(dt)
	if SenseTiming.active:SenseTiming.start("pickups")
	pickups(dt)
	_transfer(dt)
	if SenseTiming.active:SenseTiming.stop("pickups")
	if s.hp<=0: finish("dead")
	elif s.portal.hp<=0: finish("gate")
	elif s.time>=max_time: finish("survive")
	elif not s.pad.is_empty() and s.pad.left<=0: finish("extract")

func _step_status(dt:float):
	Duty.step(self,actor())
	for key in ["snared","blind"]: s.field[key]=maxf(0.,s.field[key]-dt)

func _step_fallen(dt:float):
	for j in range(s.field.fallen.size()-1,-1,-1):
		s.field.fallen[j].left-=dt
		if s.field.fallen[j].left<=0: s.field.fallen.remove_at(j)

func _shared_step(dt:float):
	if front24 and s.tick%60==0: Radio.tick(self)
	if SenseTiming.active:SenseTiming.start("defense")
	_spawn()
	_economy(dt)
	if SenseTiming.active:
		SenseTiming.stop("defense")
		SenseTiming.start("sense_frame")
	senses.frame(self)
	_gate(dt)
	if SenseTiming.active:
		SenseTiming.stop("sense_frame")
		SenseTiming.start("swarm")
	if not s.field.freeze: crowd.tick(dt*(.3 if s.field.slow>0 else 1.),self)
	if SenseTiming.active:SenseTiming.stop("swarm")
