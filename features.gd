extends RefCounted
## Runtime services tied to one world. Values in s.field are the save boundary.
const Instruments=preload("res://hero/instruments.gd")
const Stock=preload("res://supply/resources.gd")
const Production=preload("res://supply/production.gd")
const Resonance=preload("res://camp/imprint.gd")
const VoidWeapon=preload("res://void_weapon.gd")
const Boarding=preload("res://city/boarding.gd")
const Studio=preload("res://studio_rules.gd")
const Catalog=preload("res://catalog.gd")
const Art=preload("res://armament.gd")
const Ballistics=preload("res://ballistics.gd")
const Skills=preload("res://talents.gd")
const JOBS=["待命","守营","建设","拾荒","收集","跟随","前往","操作","藏匿","驾驶"]
const City=preload("res://city/layout.gd")
const SITES=City.NAMES
const SPECIAL=Art.SKILL
const DASH_TIME=.40
const DASH_LENGTH=153.
var wref:WeakRef
var w:
	get: return wref.get_ref()
var s:Dictionary
var d:Dictionary
var a:Dictionary
var cfg:Dictionary
var sites:Array=[]
var grid:Array=[]
var lights:Array=[]
var current={}
var terrain:Array=[]
var signature:=""
var base_nodes:Array=[]
var base_by_id:Dictionary={}
var best_phase:Dictionary={}
# Session-only indexes. The save file keeps the stable, remappable arrays.
var hot_weapons={}
var equipped_mods={}
var mod_totals={}
var workshop:Array=[]
var last_power=-100

func bind(world,restoring:=false):
	last_steer_step=0.
	wref=weakref(world)
	s=world.s
	cfg=world.cfg
	a=world.actor()
	terrain=world.city.solids.duplicate()
	sites=[]
	grid=[]
	signature=""
	if not restoring:
		s.field={"guns":[1,0,8],"slots":[1,0],"weapon":1,"clip":[],"reserve":[],"types":[],"level":[],"mods":[],"special":0.0,"buff":0.0,
			"cash":0,"parts":8,"fuel":15.0,"power":0.0,"load":0,"energy":0.0,"grid":false,"armor":0,"grenades":2,"serum":0,"exposure":0.0,
			"roll":0.0,"inv":0.0,"slow":0.0,"melee":0.0,"toxin":0.0,"burn":[],"blasts":[],"shells":3,"support_cd":0.,
			"houses":[],"inside":-1,"task":{},"members":[],"cars":[],"riding":-1,"warehouse":Catalog.goods(cfg),"orders":[],"relay":false,
			"radius":330.0,"mark":null,"next_refresh":2,"completed":0,"target":-1,"dna":[],"perks":[0,0,0,0,0,0,0],"mastery":0,
			"mut":{},"mut_cache":[],"wind":0.,"kill_timer":0.,"treat":0.,"bounty":0,"police":0.,"permit":false,"charges":0,"qa":false,"safe":false,"endless":false,"freeze":false,"pause_spawn":false,"free":false,"forced_signal":-1.0,"days":int(cfg.days),"day":cfg.day,"gate_hp":cfg.gate_hp}
		d=s.field
		while d.slots.size()<cfg.slot_names.size(): d.slots.append(-1)
		for j in cfg.guns.size():
			d.clip.append(int(cfg.guns[j].get("mag",1)) if j in [0,1] else 0)
			d.reserve.append(Catalog.sized(cfg.ammo.size()))
			if j==0: d.reserve[j][0]=24
			d.types.append(0)
			d.level.append(0)
			d.mods.append(Catalog.sized(cfg.mods.size(),false))
	else:
		d=s.field
	Stock.setup(d)
	if not d.has("imprint"):d.imprint={}
	if not d.has("worn"): d.worn={}
	if not d.has("unarmed"):
		d.unarmed=false
		d.stow_at=-10.
		d.fist_at=-10.
		d.fist_side=1
		d.fist_dir=Vector2.RIGHT
		d.fist_pending=false
	var importing=restoring and d.get("city_revision",0)<2
	populate_city()
	if not d.has("scopes"): d.scopes=d.mods.map(func(m): return 1 if m[1] else 0)
	if not d.has("rounds"):
		d.rounds=[]
		d.fired_at=-1000.
		d.fired_id=-1
		d.fire_type=0
		d.fire_vec=Vector2.RIGHT
		d.aim=Vector2.ZERO
		d.aim_set=false
		d.cast_at=-1000.
		d.swap_at=-1000.
		d.dash=0.
		d.dash_dir=Vector2.RIGHT
		d.times=[]
		for i in cfg.guns.size(): d.times.append({"buff":0.,"special":0.})
		d.times[d.weapon]={"buff":d.buff,"special":d.special}
		d.active_slot=maxi(0,d.slots.find(d.weapon))
		if d.slots[0]==d.slots[1]: d.slots[1]=-1
	if not d.has("extra_storage"): d.extra_storage=0
	hot_weapons.clear()
	equipped_mods.clear()
	mod_totals.clear()
	if restoring: normalize_loadout()
	else: s.ammo=d.clip[d.weapon]
	for h in d.houses:
		world.scenery[h.id].house=h
	refresh_terrain()
	if importing: restore_locations()
	if restoring and d.get("parking_revision",0)<1: Driving.restore_parking(world)
	d.parking_revision=1
	power_grid(0.0)

# Solo and rejoined co-op seats can hold the previous firearm variant.
# Migration is idempotent. A converted tool with empty firearm sockets is
# left intact, including its live secondary cooldown and pending strike.
func migrate_tools():
	for i in cfg.guns.size():
		if not is_tool(i):continue
		var converted:bool=loaded(i)>0 or d.clip[i]>0 or d.types[i]!=0 or d.scopes[i]!=0 or d.mods[i].has(true) or d.times[i].buff>0.
		if not converted and d.reserve[i].all(func(n):return n==0):continue
		for t in d.reserve[i].size():
			var count:int=d.reserve[i][t]+(loaded(i) if t==d.types[i] else 0)
			if count>0:
				if t==0:a.bag[cfg.index.items.ammo]+=count
				else:d.reserve[0][t]+=count
			d.reserve[i][t]=0
		for j in d.mods[i].size():
			if not d.mods[i][j]:continue
			if not d.free:
				if j==1 and d.scopes[i]>0:d.parts+=int(cfg.scopes[d.scopes[i]].get("cost",4))
				else:d.parts+=int(cfg.mods[j].get("cost",4))
			d.mods[i][j]=false
		d.scopes[i]=0
		d.types[i]=0
		d.clip[i]=0
		d.times[i]={"buff":0.,"special":0.}
		hot_weapons.erase(i)
		invalidate_mods(i)
		if d.weapon==i:
			s.ammo=0
			s["reload"]=0.
			s.attack=0.
			d.buff=0.
			d.special=0.
	if d.get("fired_id",-1)>=0 and is_tool(d.fired_id) and not a.has("instrument"):
		d.fired_id=-1
		d.fired_at=-1000.
	for j in range(d.rounds.size()-1,-1,-1):
		if is_tool(d.rounds[j].gun):d.rounds.remove_at(j)
	for task in d.orders:
		if task.id==3 and is_tool(task.gun):task.gun=1 if task.ammo==0 else 0

func normalize_loadout():
	migrate_tools()
	# A new content revision can alter a slot, magazine or socket while a run
	# is suspended. Return anything displaced instead of silently losing it.
	var updated={}
	for key in d.worn.values():
		if not cfg.index.items.has(key): continue
		var cell=cfg.index.items[key]
		var r=cfg.goods[cell]
		if r.get("effect","")=="gear" and not updated.has(r.slot): updated[r.slot]=key
		else: a.bag[cell]+=1
	d.worn=updated
	for i in d.times.size():
		if d.times[i].special>0 or d.times[i].buff>0: hot_weapons[i]=true
		var occupied={}
		for n in d.mods[i].size():
			if not d.mods[i][n]: continue
			var mount=cfg.mods[n].get("mount","")
			if mount=="": continue
			if mount in occupied:
				d.mods[i][n]=false
				if n==1: d.scopes[i]=0
			else: occupied[mount]=true
		if not is_firearm(i): continue
		var current_mag=loaded(i)
		var limit=mag_for(i)
		if current_mag>limit:
			add_ammo(i,d.types[i],current_mag-limit)
			d.clip[i]=limit
			if i==d.weapon: s.ammo=limit

func populate_city():
	if d.get("city_revision",0)>=2: return
	# Migration is done only on the R4 copy. Reuse player-owned state by stable
	# index and reattach it to its new footprint, including an occupied base.
	var imported=d.has("stations")
	var old=d.get("stations",[])
	d.weather=d.get("weather",0)
	d.news=d.get("news",[])
	d.stations=[]
	d.erase("rings")
	for i in City.STATIONS.size():
		var q=City.STATIONS[i]
		var prev:Dictionary=old[i] if i<old.size() else {}
		d.stations.append({"station_id":i,"name":q[0],"p":Vector2(q[1],q[2]),"r":q[3],"factor":q[4],"state":prev.get("state",q[5]),"repair":prev.get("repair",0.)})
	for i in w.scenery.size():
		var e=w.scenery[i]
		if i>=d.houses.size():
			d.houses.append({"id":i,"hp":1000.,"looted":false,"citizens":1+i%3,"hit":-20.,"claimed":false})
		var h=d.houses[i]
		h.p=e.p
		h.kind=e.art
		h.title=e.title
	var old_positions=[Vector2(410,250),Vector2(-950,-500),Vector2(-1110,1070),Vector2(1530,-630)]
	for i in City.PARKED.size():
		var entry=City.PARKED[i]
		var p=Vector2(entry[1],entry[2])
		if d.has("city_revision"): break
		if imported and i<4 and i<d.cars.size():
			if d.cars[i].p==old_positions[i] and d.riding!=i:
				d.cars[i].p=p
				d.cars[i].dir=Vector2.from_angle(entry[3]*PI*.25)
			continue
		add_car(entry[0],p)
		d.cars.back().dir=Vector2.from_angle(entry[3]*PI*.25)
	if imported:
		s.boxes=s.boxes.filter(func(b): return b.kind!="relay")
		for b in s.buildings:
			if b.has("source_house"):
				b.p=d.houses[b.source_house].p
				b.footprint=terrain[b.source_house]
	d.city_revision=2

func restore_locations():
	if d.riding<0: s.player=w.walkable(s.player)
	for v in d.cars:
		if v.hp<=0: continue
		if not v.fly or d.riding<0 or d.cars[d.riding]!=v: v.p=w.walkable(v.p,46.,false)
	if d.riding>=0: s.player=d.cars[d.riding].p
	for m in d.members:
		if m.shelter<0: m.p=w.walkable(m.p)
	for b in s.buildings:
		if not b.has("source_house"): b.p=w.walkable(b.p,42.)
	for item in s.boxes+s.nests: item.p=w.walkable(item.p,24.)
	if not s.pad.is_empty(): s.pad.p=w.walkable(s.pad.p)

func refresh_terrain():
	w.blocks=[]
	for i in terrain.size():
		if w.scenery[i].house.hp>0: w.blocks.append(terrain[i])
	w.blocks.append_array(w.city.rocks)
	w.cover_version+=1

func arm():
	for i in cfg.guns.size():
		if i not in d.guns: d.guns.append(i)
		if uses_ammo(i):
			d.reserve[i]=Catalog.sized(cfg.ammo.size(),180)
			d.reserve[i][0]=360
		d.clip[i]=0 if is_blade(i) else mag_for(i)
	a.bag=Catalog.goods(cfg,[900,600,75,65])
	for i in cfg.extra_items: a.bag[i]=int(cfg.stack[i])
	s.ammo=d.clip[d.weapon]
	s["reload"]=0.
	d.parts=500
	d.cash=2000
	d.grenades=16
	d.serum=10
	d.fuel=500.
	d.shells=90
	d.energy=900.
	d.armor=100
	s.supply=600

func model(i:int)->int:
	return cfg.guns[i].art

func skin(i:int)->Variant:
	if i<0 or i>=cfg.guns.size(): return -1
	var spec=cfg.guns[i]
	return spec.get("art_layers",spec.get("variant",-1))
func is_tool(i:int)->bool: return cfg.guns[i].kind=="tool"
func uses_ammo(i:int)->bool: return not is_tool(i) and not is_blade(i)
func skill_for(i:int)->String: return cfg.guns[i].skill if is_tool(i) else SPECIAL[model(i)]
func explain_for(i:int)->String: return cfg.guns[i].explain if is_tool(i) else Art.EXPLAIN[model(i)]
func is_firearm(i:int)->bool: return cfg.guns[i].kind=="gun"
func is_blade(i:int)->bool: return cfg.guns[i].kind=="melee"
func ammo_style(t:int)->int: return int(cfg.ammo[t].get("style",0))
func ammo_color(t:int)->Color: return cfg.ammo[t].get("trail_tint",Art.AMMO[ammo_style(t)])
func random_gun()->int: return cfg.loot[w.rng.randi_range(0,cfg.loot.size()-1)] if not cfg.loot.is_empty() else -1

func gear_stat(key:String)->float:
	var value=0.
	for id in d.worn.values():
		var i=cfg.index.items.get(id,-1)
		if i>=0: value+=cfg.goods[i].get(key,0.)
	return value

func wear(i:int)->bool:
	if i<0 or i>=cfg.goods.size() or cfg.goods[i].get("effect","")!="gear":return false
	var spec=cfg.goods[i]
	var old=d.worn.get(spec.slot,"")
	if old!=spec.id and a.bag[i]<1: return w.fail("背包内没有"+spec.name)
	if old!="":
		a.bag[cfg.index.items[old]]+=1
		d.worn.erase(spec.slot)
	if old!=spec.id:
		a.bag[i]-=1
		d.worn[spec.slot]=spec.id
	w.info(("已卸下 " if old==spec.id else "已穿戴 ")+spec.name)
	return true

func invalidate_mods(i:int):
	equipped_mods.erase(i)
	mod_totals.erase(i)
func installed(i:int)->Array:
	if not equipped_mods.has(i):
		var active=[]
		var stats={}
		for j in d.mods[i].size():
			if not d.mods[i][j]: continue
			active.append(j)
			var r=cfg.mods[j]
			for k in ["mag","rate","damage","reload","spread","velocity","noise"]:
				if r.has(k): stats[k]=stats.get(k,0.)+r[k]
		equipped_mods[i]=active
		mod_totals[i]=stats
	return equipped_mods[i]
func mod_stat(i:int,key:String)->float:
	if not mod_totals.has(i): installed(i)
	return mod_totals[i].get(key,0.)

func trait_event(i:int,trigger:String,ctx:Dictionary={}):
	Studio.event(self,i,trigger,ctx)

func bonus(i:int,key:String)->float:
	return Studio.stat(self,i,key)

func contact_damage(i:int,e:Dictionary,distance:float,t:int,amount:float)->float:
	if not cfg.get("has_contact",false): return amount
	var ctx={"target":e,"distance":distance,"ammo":t,"multiplier":1.}
	trait_event(i,"contact",ctx)
	return amount*maxf(0.,ctx.multiplier)

func on_impact(i:int,e:Dictionary,distance:float,t:int,old_hp:float):
	if cfg.traits.is_empty() or e.hp>=old_hp: return
	var ctx={"target":e,"distance":distance,"ammo":t}
	trait_event(i,"hit",ctx)
	if e.hp<=0: trait_event(i,"kill",ctx)

func charge(i:int)->int:
	return d.imprint.get(cfg.guns[i].key,0)

func phase(i:int)->int:
	return VoidWeapon.stage(charge(i))

func imbue(amount:int):
	var i:int=d.weapon
	if amount<=0 or d.unarmed or i not in d.guns:return
	var prior:=phase(i)
	if prior>=4:return
	d.imprint[cfg.guns[i].key]=mini(charge(i)+amount,VoidWeapon.rules.thresholds[4])
	var next:=phase(i)
	if next!=prior:
		w.info("%s   ·   %s异化   伤害 +%d%%"%[cfg.guns[i].name,VoidWeapon.LABEL[next],VoidWeapon.rules.damage_pct[next]])

func reclaim(item):
	var i:int=item.get("gun",item.get("handoff",-1))
	if i<0 or i>=cfg.guns.size() or cfg.guns[i].has("owner"):return
	if i not in d.guns:d.guns.append(i)
	# Only one copy of a key fits in this inventory. Keep the stronger imprint.
	if item.get("imprint",0)>charge(i):d.imprint[cfg.guns[i].key]=item.imprint

func gun()->Dictionary: return cfg.guns[d.weapon]
func mag_for(i:int)->int:
	if is_tool(i):return 0
	var multi=1.+(.2 if d.mastery>=2 else 0.)+(.3 if d.mastery>=7 else 0.)+(.4 if d.mods[i][0] else 0.)+mod_stat(i,"mag")
	return maxi(1,roundi(cfg.guns[i].get("mag",1)*multi)+a.stats.mag*5) if is_firearm(i) else 1
func mag()->int: return mag_for(d.weapon)

func reload_time()->float:
	return gun().get("reload",1.)*(.85 if d.mastery>=3 else 1.)*(.8 if d.mastery>=10 else 1.)/maxf(.1,1.+mod_stat(d.weapon,"reload")+bonus(d.weapon,"reload_speed"))
func reserve()->int: return reserve_for(d.weapon)

func add_ammo(i:int,t:int,n:int):
	if not uses_ammo(i):return
	var spec=cfg.guns[i]
	if spec.pool=="grenades": d.grenades+=n
	elif spec.item>=0 and t==0: a.bag[spec.item]+=n
	else: d.reserve[i][t]+=n

func supply(n:int): add_ammo(d.weapon,d.types[d.weapon],n)

func reserve_for(i:int)->int:
	var spec=cfg.guns[i]
	if not uses_ammo(i):return 0
	if spec.pool=="grenades": return d.grenades
	if spec.item>=0 and d.types[i]==0: return a.bag[spec.item]
	return d.reserve[i][d.types[i]]
func loaded(i:int)->int:
	return s.ammo if i==d.weapon else d.clip[i]
func ammo_label(i:int)->String:
	var spec=cfg.guns[i]
	if is_tool(i):return spec.type
	var label=cfg.items[spec.item] if spec.item>0 or spec.has("owner") else Art.CALIBER[model(i)]
	return label+("  ·  "+cfg.ammo[d.types[i]].name if is_firearm(i) else "")

func next_slot()->int:
	for j in range(1,d.slots.size()):
		var idx=(d.active_slot+j)%d.slots.size()
		if d.slots[idx]>=0: return idx
	return (d.active_slot+1)%d.slots.size()

func cease_punch():
	d.fist_pending=false
	d.fist_at=-10.

func holster(empty:bool):
	if d.unarmed==empty: return
	d.unarmed=empty
	d.stow_at=s.time
	d.swap_at=s.time
	s["reload"]=0.
	d.melee=0.
	d.fired_at=-1000.
	d.fired_id=-1
	s.attack=0.
	cease_punch()

func unarmed_step(strike:bool):
	if d.riding>=0 or d.inside>=0 or d.dash>0:
		cease_punch()
		return
	# Resolve once at extension, even if the player lets go during windup.
	if d.fist_pending and s.time-d.fist_at>=.115:
		d.fist_pending=false
		var target:Dictionary={}
		var best=72.*72.
		for e in w.crowd.units+[s.boss]:
			if e.hp<=0.: continue
			var delta:Vector2=e.p-s.player
			var dist=delta.length_squared()
			if dist>best or delta.normalized().dot(d.fist_dir)<.48 or not w.clear_line(s.player,e.p): continue
			best=dist
			target=e
		if not target.is_empty():
			var damage=12.+a.stats.damage*2.
			if target.has("tier"): damage*=1.-w.rift.ARMOR[target.tier]
			deal(target,damage)
			w.fx.emit("hit",target.p,w.iso(d.fist_dir))
			d.fist_hit=target.p
			d.fist_hit_at=s.time
	if strike and s.cd<=0. and s.time-d.stow_at>=.15:
		d.fist_combo=s.time-d.fist_at<.88
		d.fist_side=-d.fist_side if d.fist_combo else 1
		d.fist_at=s.time
		d.fist_pending=true
		d.fist_dir=Vector2.from_angle(s.face)
		s.cd=.36
		s.attack=.26
		s.combat=maxf(s.combat,1.25)

func select_slot(slot:int)->bool:
	if slot<0 or slot>=d.slots.size(): return false
	var item=d.slots[slot]
	if item not in d.guns: return w.fail("该槽为空，请在 K 面板选择武器")
	holster(false)
	if slot==d.active_slot and d.weapon==item: return true
	d.clip[d.weapon]=s.ammo
	d.times[d.weapon]={"buff":d.buff,"special":d.special}
	if d.special>0 or d.buff>0: hot_weapons[d.weapon]=true
	s["reload"]=0.
	d.active_slot=slot
	d.weapon=item
	if d.qa and cfg.guns[item].has("owner"):
		preload("res://hero/roster.gd").practice(w,cfg.guns[item].owner)
	d.buff=d.times[item].buff
	d.special=d.times[item].special
	s.ammo=d.clip[item]
	d.swap_at=s.time
	d.fired_at=-1000.
	d.fired_id=-1
	s.attack=0.
	trait_event(item,"equip")
	w.info("%s   ·   %s     %s"%[cfg.slot_names[slot],gun().name,ammo_label(item)])
	return true
func assign_slot(slot:int,i:int)->bool:
	if slot<0 or slot>=d.slots.size() or i not in d.guns: return false
	if i in d.slots and d.slots[slot]!=i: return w.fail("这把武器已在另一槽，请选择其它武器")
	d.slots[slot]=i
	return select_slot(slot)
func equip(i:int)->bool:
	if i<0 or i>=cfg.guns.size() or i not in d.guns: return false
	if i in d.slots: return select_slot(d.slots.find(i))
	return assign_slot(d.active_slot,i)
func switch_weapon()->bool:
	return select_slot(next_slot())
func swap_ammo():
	if d.unarmed: return w.fail("请先取出武器")
	if not is_firearm(d.weapon): return w.fail("当前武器没有可切换的弹种")
	supply(s.ammo)
	s.ammo=0
	d.clip[d.weapon]=0
	s["reload"]=0.
	d.types[d.weapon]=(d.types[d.weapon]+1)%cfg.ammo.size()
	w.info(ammo_label(d.weapon)+"   ·   库存 %d   %s"%[reserve(),"自动装填" if reserve()>0 or d.endless else "无备弹，Y 切换"])
	return true
func spend(parts:int)->bool:
	if parts<0:return false
	if d.free: return true
	if d.parts<parts: return w.fail("制造材料不足 · 搜刮建筑或拆解建材")
	d.parts-=parts
	return true
func refresh_magazine(i:int):
	invalidate_mods(i)
	var cap=mag_for(i)
	var remaining=loaded(i)
	if remaining>cap:
		add_ammo(i,d.types[i],remaining-cap)
		d.clip[i]=cap
		if i==d.weapon: s.ammo=cap

func fit_scope(tier:int)->bool:
	var i=d.weapon
	if not is_firearm(i) or tier<0 or tier>=cfg.scopes.size(): return w.fail("当前武器不支持这种瞄具")
	if tier==d.scopes[i]: return true
	if tier>0 and not spend(int(cfg.scopes[tier].get("cost",4))): return false
	d.scopes[i]=tier
	d.mods[i][1]=tier>0
	refresh_magazine(i)
	return true

func modify(n:int):
	var i=d.weapon
	if n<0 or n>cfg.mods.size(): return false
	if n==2: return fit_scope((d.scopes[i]+1)%cfg.scopes.size())
	if n==0:
		if d.level[i]>=10: return w.fail("已满级")
		if not spend(2+d.level[i]):return false
		d.level[i]+=1
	else:
		if not is_firearm(i): return w.fail("这件武器不支持枪械配件")
		if not d.mods[i][n-1] and not spend(int(cfg.mods[n-1].get("cost",4))): return false
		var socket=cfg.mods[n-1].get("mount","")
		if not d.mods[i][n-1] and socket!="":
			for j in cfg.mods.size():
				if d.mods[i][j] and cfg.mods[j].get("mount","")==socket:
					d.mods[i][j]=false
					if j==1: d.scopes[i]=0
					w.info("已替换"+cfg.mods[j].name+"  ·  "+socket)
		d.mods[i][n-1]=not d.mods[i][n-1]
		refresh_magazine(i)
	return true

func special():
	if d.unarmed: return w.fail("请先取出武器")
	if d.special>0: return w.fail("技能冷却中")
	if is_tool(d.weapon):return Instruments.special(w)
	d.buff=5.
	d.special=gun().cooldown_skill
	d.times[d.weapon]={"buff":d.buff,"special":d.special}
	trait_event(d.weapon,"skill")
	w.info(SPECIAL[model(d.weapon)]+"   ·   "+Art.EXPLAIN[model(d.weapon)]+"   5 秒")
	w.fx.emit("skill",s.player,Vector2.ZERO)
	return true
func dodge(dir:Vector2):
	if d.roll>0 or s.stamina<16 or d.inside>=0 or d.riding>=0 or s.air>0: return false
	cease_punch()
	d.roll=1.35
	d.inv=.32
	d.dash=DASH_TIME
	d.dash_dir=dir.normalized() if not dir.is_zero_approx() else Vector2.from_angle(s.face)
	s.stamina-=16
	s.vel=Vector2.ZERO
	s.land=0.
	s["reload"]=0.
	d.melee=0.
	w.fx.emit("slide",s.player,d.dash_dir)
	return true


func blast(p:Vector2,r:float,damage:float,delay:=.55,hostile:=false,style:="support",from:Vector2=Vector2.ZERO):
	d.blasts.append({"p":p,"r":r,"damage":damage,"left":delay,"total":delay,"hostile":hostile,"style":style,"origin":from,"height":s.height})
	if w.party and not hostile:d.blasts.back().owner=w.active_player

func throw_item(p:Vector2,damage:float,radius:float,rocket:=false,weapon_id:int=6):
	var flight=clampf(s.player.distance_to(p)/1300.,.18,.69) if rocket else .84
	blast(p,radius,damage,flight,false,"rocket" if rocket else "grenade",s.player)
	d.fire_vec=w.iso(p-s.player).normalized()
	d.blasts.back().born=s.tick
	d.blasts.back().gun=weapon_id
	d.blasts.back().phase=phase(weapon_id)
	if rocket:
		w.fx.emit("rocket",s.player,d.fire_vec)
	else:
		d.cast_at=s.time
		w.fx.emit("throw",s.player,d.fire_vec)
func grenade(p:Vector2):
	if d.inside>=0 or d.dash>0: return w.fail("离开建筑或结束闪避后再投掷")
	if s.cd>0: return w.fail("等待动作结束")
	if not d.endless:
		if d.grenades>0: d.grenades-=1
		elif loaded(6)>0:
			d.clip[6]=0
			if d.weapon==6: s.ammo=0
		else: return w.fail("手雷已用尽")
	s.cd=.55
	s.combat=5.
	throw_item(s.player+(p-s.player).limit_length(660),125.*VoidWeapon.multiplier(phase(6)),173.)
	return true

func shot(aim:Vector2,melee:bool):
	if not melee and is_tool(d.weapon):
		Instruments.perform(w,aim)
		return
	var id:int=8 if melee and not is_blade(d.weapon) else d.weapon
	var i=model(id)
	var spec=cfg.guns[id]
	w.shot_pick={}
	if i<6 and w.pick_enemy.is_valid():
		w.shot_pick=w.pick_enemy.call()
		s.focus_aim=not w.shot_pick.is_empty() and w.clear_line(s.player,w.shot_pick.unit.p)
	trait_event(id,"shot")
	var dir=Vector2.from_angle(s.face)
	var buff:bool=d.buff>0 and id==d.weapon
	var reach:float=122. if i==8 else spec.range*18.*(1.2 if d.mastery>=9 else 1.)*(1.+cfg.scopes[d.scopes[id]].get("reach",0.))
	if i==8: reach=(205. if buff else spec.get("reach_melee",122.))+mut("swift",1)*32
	reach*=maxf(.1,1.+bonus(id,"range"))
	if d.mastery>=6 and s.get("focus_aim",false): reach*=1.15
	if i==8:
		d.cut=(d.get("cut",0)+1)%3 if s.time-d.get("cut_time",-10.)<.86 else 0
		d.cut_time=s.time
		d.cut_dir=dir
		d.cut_range=reach
		d.cut_full=buff
	d.fired_at=s.time
	d.swap_at=-1000.
	d.fired_id=id
	d.fired_phase=phase(id)
	d.fire_type=d.types[id]
	s.attack=.13 if i==8 else .085
	d.melee=.22 if i==8 else 0.
	s.cd=spec.cooldown*(.9 if d.mastery>=5 else 1.)*(.54 if buff and i in [0,1,5] else 1.)
	s.combat=5.
	s.cd*=1./(1.+.01*mut("swift")) if i==8 else (1.-mut("quickdraw")*.01)
	s.cd/=maxf(.1,1.+mod_stat(id,"rate")+bonus(id,"rate"))
	if i!=8 and not d.endless:
		s.ammo-=1
		d.clip[id]=s.ammo
	var damage:float=spec.damage*(1.+gear_stat("damage")+mod_stat(id,"damage")+d.level[id]*.09+d.perks[5 if i==8 else 4]*.03)+a.stats.damage*3
	damage=maxf(0.,damage)*maxf(0.,1.+bonus(id,"damage"))*VoidWeapon.multiplier(d.fired_phase)
	if spec.get("crit",0.)>0. and w.rng.randf()<spec.crit: damage*=spec.get("critical",2.)
	if d.mods[id][2]: damage*=.9
	if d.mods[id][3] and d.energy>=1:
		d.energy-=1
		damage*=1.65
	if buff and i in [2,3,4,6,7,8]: damage*=2.
	if d.mastery>=4: damage*=1.10
	if d.mastery>=8: damage*=1.15
	if d.mastery>=10: damage*=1.25
	if d.riding>=0 and d.cars[d.riding].armed: damage*=1.55
	if i in [6,7]:
		var offset=aim if i==6 else aim+w.aim_offset
		var delta=w.ground_at(offset).limit_length(reach)
		var stop=Ballistics.obstruction(w,s.player,delta.normalized(),delta.length())
		var collision=Driving.first_hit(w,s.player,delta.normalized(),stop,d.riding)
		if not collision.is_empty(): stop=collision.distance
		throw_item(s.player+delta.limit_length(stop),damage,spec.radius*26,i==7,id)
		return
	if i!=8:
		Ballistics.launch(w,id,aim,dir,reach,damage,buff)
		w.shot_pick={}
		return
	var hits=[]
	for e in w.crowd.units+[s.portal,s.boss]+s.nests:
		if e.hp<=0: continue
		var delta=e.p-s.player
		if delta.length()>reach or (not buff and dir.dot(delta.normalized())<.18) or not w.clear_line(s.player,e.p): continue
		hits.append([delta.length(),e])
	hits.sort_custom(func(l,r):return l[0]<r[0])
	for j in mini(8 if buff else 1,hits.size()):
		var e=hits[j][1]
		var dmg=damage*(1.+mut("claws")*.01)
		if mut("crit")>0 and w.rng.randf()*100.<mut("crit"): dmg*=mut("crit",1)
		if e.has("raid") and mut("bleed")>0:
			e.bleed=mut("bleed")
			if w.party:
				e.bleed_owner=w.active_player
				e.bleed_damage=mut("bleed",1)
		if e.has("tier"): dmg*=1.-w.rift.ARMOR[e.tier]
		dmg=contact_damage(id,e,hits[j][0],0,dmg)
		var prior=e.hp
		deal(e,dmg)
		on_impact(id,e,hits[j][0],0,prior)
		if e.hp<=0:
			d.kill_timer=mut("combat_regen")
			s.hp=minf(w.life(),s.hp+mut("lifesteal")+mut("bloodthirst"))
		w.fx.emit("hit",e.p,w.iso(dir))
		w.impact_object=e
		w.impact.emit(e.p,id,0,dir)
		w.impact_object={}
	if hits.is_empty():
		var wall=Ballistics.obstruction(w,s.player,dir,reach)
		var contact=Driving.first_hit(w,s.player,dir,wall,d.riding)
		if not contact.is_empty():
			damage_car(contact.car,damage)
			w.impact.emit(s.player+dir*contact.distance,id,0,dir)
		elif wall<reach: strike_cover(s.player+dir*wall,damage,dir)
	w.fx.emit("slash",s.player,w.iso(dir))

func deal(e:Dictionary,n:float):
	if e.hp<=0: return
	if e.has("regen"): w.gate_hit(n)
	elif e.has("revive"):
		e.hp=maxf(0,e.hp-n)
		e.flash=.11
		if e.hp<=0:
			w.energy.spill(s,e.p,8)
			e.revive=cfg.revive
			e.warn=0
			e.count+=1
			s.portal.regen=false
			w.info("守门者倒下 · 重生前传送门暂停恢复")
	elif e.has("next"):
		e.hp-=n
		if e.hp<=0:
			s.nests.erase(e)
			w.Duty.dismiss(s,"nest",e.id)
			Skills.grant(a,45,"nest"+str(e.id))
			var earned:=Stock.energy(self,35.)
			if cfg.index.items.has("shard"):a.bag[cfg.index.items.shard]+=1
			w.info("能量点已永久清除 · 异能 +"+Stock.number(earned)+(" · 异界碎晶 +1" if cfg.index.items.has("shard") else ""))
	else: w.crowd.hit(e,n,w)

func spawn(p:Vector2,tier:int,raid:bool):
	w.rift.spawn(w,p,tier*3,raid)

func mob_attack(u):
	if d.riding>=0:
		var car=d.cars[d.riding]
		if not Driving.airborne(w,car): damage_car(car,u.get("damage",10.))
		return
	if d.inside>=0:
		damage_house(d.houses[d.inside],u.get("damage",10.))
		return
	var before=s.hp
	w.hurt(u.get("damage",4. if u.kind==0 else 13.))
	if s.hp<before and u.get("tier",0)>1:
		d.exposure=minf(100,d.exposure+9.)
		if u.tier>=6:
			var dest=s.player+u.p.direction_to(s.player)*72
			if not w.blocked(dest) and not Driving.obstructs(w,dest,Driving.WALKER) and w.clear_line(s.player,dest): s.player=dest

func mob_tick(u,dt:float):
	if u.get("bleed",0)>0:
		u.bleed-=dt
		if w.party:w.party.scorer=u.get("bleed_owner",0)
		w.crowd.hit(u,dt*(u.get("bleed_damage",0.) if w.party else mut("bleed",1)),w)
		if w.party:w.party.scorer=0
	if u.get("burn",0)>0:
		u.burn-=dt
		if w.party:w.party.scorer=u.get("burn_owner",0)
		w.crowd.hit(u,dt*19.,w)
		if w.party:w.party.scorer=0

func nearby_house()->int:
	if d.inside>=0: return d.inside
	var best:=309.
	var found:=-1
	for i in d.houses.size():
		var h=d.houses[i]
		var dist=h.p.distance_to(s.player)
		if h.hp>0 and dist<best:
			best=dist
			found=i
	return found
# A round only removes durability when it reaches the exterior wall. The actual
# footprint is used for radial damage too, including large corner buildings.
func strike_cover(point:Vector2,power:float,normal:Vector2)->bool:
	var contact=point+normal*.45
	for e in w.scenery:
		if e.house.hp<=0 or not e.bounds.grow(.5).has_point(contact): continue
		damage_house(e.house,power)
		return true
	return false

func blast_cover(center:Vector2,radius:float,power:float):
	for e in w.scenery:
		if e.house.hp<=0 or not e.bounds.grow(radius).has_point(center): continue
		var nearest=center.clamp(e.bounds.position,e.bounds.end)
		var distance=center.distance_to(nearest)
		if distance<radius: damage_house(e.house,power*lerpf(1.,.3,distance/radius))

func blast_cars(center:Vector2,radius:float,power:float):
	for car:Dictionary in d.cars:
		if car.hp<=0. or center.distance_squared_to(car.p)>pow(radius+180.,2.) or Driving.airborne(w,car): continue
		var distance=maxf(0.,Driving.clearance(car,center))
		if distance<radius: damage_car(car,power*lerpf(1.,.3,distance/radius))

func damage_house(h,amount:float):
	if h.hp<=0: return
	if h.claimed:
		var core=w.core()
		if not core.is_empty() and core.has("source_house") and d.houses[core.source_house].id==h.id:
			w.damage_building(core,amount)
			return
	h.hp=maxf(0,h.hp-amount)
	h.hit=s.time
	if h.hp<=0: ruin(h)

func sync_house(b:Dictionary):
	if not b.has("source_house"): return
	var h=d.houses[b.source_house]
	h.hp=b.hp
	h.max=b.max
	h.hit=s.time
	if h.hp<=0: ruin(h)

func ruin(h):
	h.claimed=false
	if w.party:w.party.evict(h.id)
	if d.inside>=0 and d.houses[d.inside].id==h.id: d.inside=-1
	if not d.task.is_empty() and d.houses[d.task.id].id==h.id: d.task={}
	for m in d.members:
		if m.shelter==h.id:
			m.shelter=-1
			m.job=0
	refresh_terrain()
	w.fx.emit("explosion",h.p,Vector2(135,0))
	w.info(h.title+" 已倒塌 · 可以穿过废墟")

func claim_house(index:int):
	var h=d.houses[index]
	if h.hp<=0: return w.fail("废墟不能作为营地")
	if not w.core().is_empty(): return w.fail("已有营地")
	if d.riding>=0: return w.fail("请先下车")
	var cost=int(cfg.builds[0][2])
	if not d.free and a.bag[1]<cost: return w.fail("占领建筑需要 %d 建材"%cost)
	if not d.free: a.bag[1]-=cost
	h.claimed=true
	var b={"id":s.next_id,"p":h.p,"kind":"core","cost":cost,"hp":h.hp,"max":h.get("max",1000.),"source_house":index,
		"footprint":terrain[h.id],"up":h.get("up",0),"cd":0.}
	s.buildings.append(b)
	s.next_id+=1
	s.camp_level=maxi(s.camp_level,1)
	d.radius=maxf(d.radius,390.)
	if not a.earned.has("core"): s.supply+=50
	Skills.grant(a,20,"core")
	power_grid(0.)
	w.info(SITES[h.kind]+"已设为营地核心   ·   X 管理营地    L 仓库")
	return true

func base_entry(b:Dictionary)->Vector2:
	if not b.has("footprint"): return b.p+Vector2(68.,0.)
	var rect:Rect2=b.footprint
	for axis in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		var point=b.p+axis*(rect.size.x*.5+63.)
		if not w.blocked(point): return point
	return s.player

func house_action(id:int,cmd:int):
	if id<0 or nearby_house()!=id: return w.fail("请靠近建筑外墙")
	var h=d.houses[id]
	if h.hp<=0: return false
	match cmd:
		0:
			if h.looted: return w.fail("本日已搜刮")
			d.task={"id":id,"t":2.5,"take":true,"start":s.player}
		1:
			if d.riding>=0: return w.fail("请先下车再藏匿")
			d.inside=-1 if d.inside>=0 else id
		2:
			if h.citizens<1: return w.fail("楼内已无人")
			if not uses_ammo(d.weapon):return w.fail("驱逐需要弹药，请切换备用武器")
			if s.ammo<1: return w.fail("驱逐需要一发弹药")
			s.ammo-=1
			for i in h.citizens: w.add_box(s.player+Vector2.from_angle(i*2.3)*46,"rescue",[])
			h.citizens=0
		3: d.task={"id":id,"t":3.,"take":false,"start":s.player}
		4: return claim_house(id)
		5:
			if h.citizens<1 or d.cash<20: return w.fail("需要 20 现金且楼内有人")
			h.citizens-=1
			d.cash-=20
			recruit(s.player)
		6:
			if h.kind!=4: return false
			if d.cash<12: return w.fail("需要 12 现金")
			d.cash-=12
			d.fuel+=30
		7:
			if h.kind!=7: return false
			if d.grid:return w.fail("已接入电网")
			if not spend(6):return false
			d.grid=true
			power_grid(0.)
		8:
			if h.kind==1 and (d.unarmed or not uses_ammo(d.weapon)):return w.fail("请先切换到需要补充弹药的武器")
			if d.cash<15: return w.fail("需要 15 现金")
			d.cash-=15
			if h.kind==1: supply(35 if is_firearm(d.weapon) else 2)
			elif h.kind==2: a.bag[3]+=1
			else: a.bag[2]+=2
	return true

func finish_task():
	var h=d.houses[d.task.id]
	if d.task.take:
		if h.looted:
			d.task={}
			w.info("这里的物资已被取走")
			return
		h.looted=true
		d.cash+=80 if h.kind==3 else 18
		d.parts+=6
		a.bag[1]+=2
		a.bag[2]+=2 if h.kind==0 else 1
		if h.kind==1: find_gun(random_gun())
		if h.kind==2: a.bag[3]+=2
		if h.kind==3 and not d.permit:
			d.bounty=2
			d.police=4.
		if h.kind==4: d.fuel+=30
		if h.kind==5: d.armor=100;d.permit=true
		if h.kind==6: d.parts+=15
		if h.kind==7: Stock.energy(self,20.)
		match h.kind:
			8,11,13: a.bag[2]+=2; d.cash+=12
			9: a.bag[2]+=4
			10: a.bag[3]+=1; d.fuel+=12
			12: Skills.grant(a,13,"read"+str(h.id))
			14: d.serum+=1; Stock.energy(self,8.)
			15: d.cash+=24; a.bag[1]+=2
			16: d.fuel+=24; d.parts+=6
			17: a.bag[2]+=1; a.bag[3]+=1
			18: a.bag[2]+=3; a.bag[3]+=1
			19: d.cash+=30; d.parts+=4
			20: Stock.energy(self,16.); d.parts+=9
			21: a.bag[3]+=3; d.serum+=1
			22: d.fuel+=21; d.parts+=8
			23: a.bag[1]+=6; a.bag[2]+=3
		Studio.drops(w,"house",s.player,a.bag)
		Studio.drops(w,"house_"+str(h.kind),s.player,a.bag)
		Skills.grant(a,14,"house"+str(h.id))
		w.info("搜刮完成 · 已获得现金、建材、制造材料及区域补给")
	else:
		damage_house(h,340)
		if d.riding>=0:
			var car=d.cars[d.riding]
			var take=mini(6,car.capacity-car.cargo)
			car.cargo+=take
			a.bag[1]+=6-take
		else: a.bag[1]+=6
		w.info("拆解完成 · 建材 +6")
	d.task={}

func find_gun(i:int):
	if i<0 or i>=cfg.guns.size() or cfg.guns[i].has("owner"): return
	if i not in d.guns: d.guns.append(i)
	if not is_blade(i): add_ammo(i,0,30 if is_firearm(i) else 3)
	w.info("已拾取 "+cfg.guns[i].name)
func recruit(at:Vector2):
	var k=d.members.size()
	var m={"id":k+1,"name":["林","方","柳","王","周","陈","苏"][k%7]+str(k+1).pad_zeros(2),"p":at,"job":2,"hp":100.,"cd":0.,"wait":0.,"dest":at,"shelter":-1,"seat":-1,"load":0,"trait":k%7}
	if not cfg.npcs.is_empty():
		var r=cfg.npcs[k%cfg.npcs.size()]
		m.profile=r.id
		m.name=r.name+str(k+1).pad_zeros(2)
		m.hp=r.get("hp",100.)
		m.base_hp=m.hp
		m.job=int(r.get("job",2))
		m.trait=int(r.get("trait",k%7))
		m.base_hit=r.get("damage",22.)
		m.reach=r.get("range",352.)
		m.shot_interval=r.get("cooldown",.6)
	if w.party:m.commander=w.active_player
	d.members.append(m)
	if m.job==2: s.workers+=1
	if m.job==1: s.guards+=1
	s.rescued+=1
func provisions():
	var lost=0
	for m in d.members:
		if m.hp<=0: continue
		if d.warehouse[2]>0: d.warehouse[2]-=1
		elif a.bag[2]>0: a.bag[2]-=1
		elif s.ration>0: s.ration-=1
		else:
			leave_gear(m)
			Boarding.clear_booking(m)
			m.hp=0
			m.left=true
			m.seat=-1
			lost+=1
	if lost>0:
		jobs()
		broadcast("缺少口粮，%d 位成员离队"%lost)

func leave_gear(m):
	if m.has("goods"):
		w.add_box(m.p,"cache",m.goods)
		m.erase("goods")
	if m.has("drop"):
		m.drop.p=m.p
		w.energy.add(s,m.drop)
		m.erase("drop")
	if m.get("gun",-1)<0 and m.get("vest",0)<=0: return
	w.energy.add(s,{"p":m.p,"xp":0,"handoff":m.get("gun",-1),"armor":m.get("vest",0),"imprint":m.get("imprint",0)})
	m.erase("imprint")
	m.gun=-1
	m.vest=0

func outfit(id:int,command:int)->bool:
	if id<0 or id>=d.members.size(): return false
	var m=d.members[id]
	if m.hp<=0: return w.fail("成员已经离开队伍")
	match command:
		0:
			if m.get("gun",-1)>=0: return w.fail("请先收回原来的武器")
			if not is_firearm(d.weapon) or d.guns.size()<2: return w.fail("请选中枪械并留一件备用武器")
			var item=d.weapon
			if cfg.guns[item].has("owner"):return w.fail("基金会专武与干员绑定，不能转交")
			var slot=d.active_slot
			var alternate=next_slot()
			if d.slots[alternate]<0:
				for key in d.guns:
					if key!=item:
						d.slots[alternate]=key
						break
			if not select_slot(alternate): return false
			d.guns.erase(item)
			d.slots[slot]=-1
			for key in d.guns:
				if key not in d.slots:
					d.slots[slot]=key
					break
			m.gun=item
			m.imprint=charge(item)
			d.imprint.erase(cfg.guns[item].key)
		1:
			if m.get("vest",0)>0 or d.armor<=0: return w.fail("需要一件防弹衣且对方尚未装备")
			m.vest=d.armor
			d.armor=0
			m.hp+=40
		2:
			if m.get("vest",0)>0:
				if d.armor>0: return w.fail("请先清空身上的护甲")
				d.armor=m.vest
				m.hp=maxf(1.,m.hp-40)
				m.vest=0
			if m.get("gun",-1)>=0:
				reclaim(m)
				m.erase("imprint")
				m.gun=-1
		3:
			if not Boarding.leave(w,m): return false
			Boarding.clear_booking(m)
			leave_gear(m)
			m.hp=0
			m.seat=-1
			m.left=true
			jobs()
	return true

func jobs():
	s.workers=0
	s.guards=0
	for m in d.members:
		if m.hp<=0: continue
		if m.job==1: s.guards+=1
		if m.job==2: s.workers+=1
func order(ids:Array,job:int,p:Vector2):
	if job==9: return Boarding.assign(w,ids,p)
	var changed=false
	for id in ids:
		if id<0 or id>=d.members.size(): continue
		var m=d.members[id]
		if m.hp<=0: continue
		if job==8 and nearby_house()<0: return w.fail("靠近建筑才能驻扎")
		if job==7 and not has("hmg"): return w.fail("请先建造重机枪")
		if not Boarding.leave(w,m): continue
		Boarding.clear_booking(m)
		changed=true
		m.dest=p
		if w.party:m.commander=w.active_player
		m.job=job
		m.erase("work_goal")
		m.erase("work_offset")
		m.shelter=-1
		m.seat=-1
		if job==8: m.shelter=d.houses[nearby_house()].id
	jobs()
	return changed
func crew(dt:float,work_period:=1):
	# Work decisions and enemy queries run at 5 Hz. Every body, including
	# followers, must simulate one actual physics step on every tick.
	if d.members.is_empty(): return
	var due=s.tick%work_period==0
	if due: worker_jobs()
	if d.members.size()>8:w.civilians.paths.prepare_crew(s.buildings)
	for m in d.members:
		if m.hp<=0 or m.job==8: continue
		if m.job!=9 and m.get("yield_until",0.)>s.time: continue
		if m.has("pending_car"):
			Boarding.approach(w,m,dt)
			continue
		if m.job==9:
			if m.seat<0 or m.seat>=d.cars.size() or m.seat==d.riding or d.cars[m.seat].hp<=0:
				Boarding.leave(w,m)
				continue
			var car=d.cars[m.seat]
			if car.hp>0 and car.fuel>0 and m.seat!=d.riding:
				var travel=Driving.drive_to(w,car,m.dest,dt*300.)
				if car.hp<=0.: continue
				car.fuel=maxf(0.,car.fuel-travel*.004)
				w.senses.driver(w,car,travel/maxf(.0001,dt))
			m.p=car.p
			continue
		var goal:Vector2=m.p
		match m.job:
			1,2,3,4,7:
				if m.has("work_offset"):
					var friend:Dictionary=w.party.commander(m) if w.party else {}
					goal=(s.player if friend.is_empty() else friend.body.player)+m.work_offset
				else:goal=m.get("work_goal",m.p)
			5: goal=follow_slot(m)
			6: goal=m.dest
		w.civilians.walk_member(w,m,goal,dt)
	w.civilians.paths.crew_obstacles=null
	# Keep recruitment order stable and spread large-team targeting across
	# the same 12-tick combat interval. Walking still updates every tick.
	if d.members.size()>16 and work_period>1:crew_combat(dt*work_period,work_period)
	elif due: crew_combat(dt*work_period)

func follow_slot(m:Dictionary)->Vector2:
	# The second and third original slots project to almost the same
	# horizontal pixel. Fill both flanks before filling the rear ranks.
	var slot:int=5 if m.id==2 else (2 if m.id==5 else m.id)
	var offset:=Vector2.from_angle(slot)*78.
	var anchor:Vector2=s.player
	var riding:int=d.riding
	if w.party:
		var commander:Dictionary=w.party.commander(m)
		if not commander.is_empty():
			anchor=commander.body.player
			riding=commander.kit.riding
	if riding>=0:
		var car=d.cars[riding]
		if not car.fly:
			var axis=Driving.axis(car.dir)
			offset=-axis*(Driving.size(car.model).x+49.)+axis.orthogonal()*offset.y
	var goal:Vector2=anchor+offset
	if w.blocked(goal,18.) or Driving.obstructs(w,goal,18.):
		# Keep the formation on the walkable side of a quay or doorway.
		for fraction in [.65,.35,0.]:
			goal=anchor+offset*fraction
			if not w.blocked(goal,18.) and not Driving.obstructs(w,goal,18.): return goal
		return m.p
	return goal

func worker_jobs():
	var c=w.core()
	var base=s.player if c.is_empty() else (base_entry(c) if c.has("footprint") else c.p)
	var hmg=[]
	for b in base_nodes:
		if b.kind=="hmg": hmg.append(b)
	var station=0
	for m in d.members:
		if m.hp<=0 or m.job not in [1,2,3,4,7]: continue
		var goal=m.p
		m.erase("work_offset")
		match m.job:
			1,2:
				var offset:=Vector2.from_angle(m.id*2.4)*90
				if c.is_empty(): m.work_offset=offset
				goal=base+offset
				if c.has("footprint") and w.blocked(goal): goal=base
			3,4:
				if m.load>0:
					goal=base
					if c.is_empty(): m.work_offset=Vector2.ZERO
					if m.p.distance_to(goal)<90:
						if m.has("goods"):
							for j in m.goods.size():
								var amount=mini(storage_left(),m.goods[j])
								d.warehouse[j]+=amount
								m.goods[j]-=amount
							if m.goods.count(0)==m.goods.size(): m.erase("goods");m.load=0
						elif m.has("drop"):
							collect(m.drop)
							m.erase("drop")
							m.load=0
						else: m.load=0
				else:
					var pool=s.boxes if m.job==3 else [w.energy.nearest(s,m.p)]
					var best=INF
					var pick={}
					for e in pool:
						if e.is_empty() or e.has("magnet") or e.get("used",false) or (m.job==3 and e.kind not in ["crate","cache"]): continue
						if e.p.distance_squared_to(m.p)<best:
							pick=e
							best=e.p.distance_squared_to(m.p)
					if not pick.is_empty():
						goal=pick.p
						if best<72*72:
							if m.job==3:
								m.goods=pick.goods.duplicate()
								w.claim_box(pick)
							else:
								m.drop=pick
								w.energy.take_ground(s,pick)
							m.load=1
			7:
				if station<hmg.size():
					var gun=hmg[station]
					station+=1
					goal=gun.p
					if m.p.distance_to(goal)<55: gun.staffed=true
		m.work_goal=goal

func crew_combat(dt:float,period:=1):
	for m in d.members:
		if period>1 and (int(m.id)+s.tick)%period!=0:continue
		if m.hp<=0 or m.job in [8,9]: continue
		m.cd-=dt
		if m.cd<=0 and m.job in [1,3,4,5,6]:
			var u=nearest_enemy(m.p,m.get("reach",352.))
			if not u.is_empty():
				if u.p.distance_to(m.p)<52:
					w.civilians.hit(w,m,u.get("damage",7),u.p)
					if m.hp<=0: continue
				var owner:int=m.get("commander",w.active_player)
				var donor:Dictionary=a if not w.party else (s.players[owner] if w.party.alive(owner) else {})
				if s.supply>0 or (m.job==5 and not donor.is_empty() and donor.bag[0]>0):
					if s.supply>0: s.supply-=1
					else: donor.bag[0]-=1
					var hit=m.get("base_hit",32 if m.trait==0 else 22)
					if m.get("gun",-1)>=0: hit+=roundi(cfg.guns[m.gun].damage*.65*VoidWeapon.multiplier(VoidWeapon.stage(m.get("imprint",0))))
					if w.party and m.job==5:w.party.scorer=owner
					w.crowd.hit(u,hit*(Instruments.MARK_BONUS if u.get("designated",0.)>s.time else 1.),w)
					if w.party:w.party.scorer=0
					w.civilians.shoot(w,m,u.p)
					w.fx.emit("ally_fire",m.p,w.iso(u.p-m.p))
			m.cd=m.get("shot_interval",.6)

const Driving=preload("res://city/driving.gd")
const Fleet=preload("res://city/fleet.gd")

func add_car(index:int,p:Vector2):
	var spec=cfg.cars[index]
	d.cars.append({"p":p,"model":index,"capacity":int(spec[2]),"cargo":0,"fuel":80.,"hp":Fleet.max_hp(index),"dir":Vector2.RIGHT,"armed":index in [12,13,14,16,17,18,19,20],"fly":index>=20})

func damage_car(car:Dictionary,amount:float):
	if car.hp<=0. or amount<=0.: return
	if s.time-car.get("hit_at",-2.)>.1: car.previous_hp=car.hp
	car.hp=maxf(0.,car.hp-amount)
	car.hit_at=s.time
	if car.hp>0.: return
	car.wreck_at=s.time
	if w.party:w.party.unseat(car)
	car.erase("bypass")
	var occupied=d.riding>=0 and is_same(d.cars[d.riding],car)
	if occupied: d.riding=-1
	for m:Dictionary in d.members:
		var pending:int=m.get("pending_car",-1)
		if pending>=0 and pending<d.cars.size() and is_same(d.cars[pending],car):
			Boarding.stop(w,m,m.p)
		if m.job==9 and m.seat>=0 and m.seat<d.cars.size() and is_same(d.cars[m.seat],car):
			Boarding.stop(w,m,w.walkable(car.p))
	if occupied:
		var exit=Driving.exit_point(w,car)
		seat_transition(exit if exit!=null else w.walkable(car.p))
		w.info("载具损毁，已下车")
	w.fx.emit("explosion",car.p,Vector2(clampf(Driving.size(car.model).x*1.32,118.,179.),car.model+1))

func seat_transition(destination:Vector2):
	# Keep the same world point under the camera when changing control
	# between the driver and the door. Normal follow then recenters it.
	w.look=(Vector2(640,390)-w.screen(destination)).limit_length(180.)
	s.player=destination
	s.vel=Vector2.ZERO

func board(id:int)->bool:
	if id<0 or id>=d.cars.size() or d.cars[id].hp<=0: return false
	if w.party and w.party.busy(id,w.active_player):return w.fail("队友正在驾驶这辆车")
	if not Boarding.takeover(w,id): return false
	cease_punch()
	w.gesture("enter",.43,s.player)
	d.riding=id
	last_steer_step=0.
	d.inside=-1
	d.dash=0.
	s.air=0.
	s.height=0.
	seat_transition(d.cars[id].p)
	d.cars[id].erase("steer")
	d.cars[id].erase("bypass")
	d.cars[id].erase("blocked_dir")
	return true

func nearest_car()->int:
	var best=INF
	var n=-1
	for i in d.cars.size():
		var car=d.cars[i]
		if car.hp<=0 or car.p.distance_squared_to(s.player)>265.*265.: continue
		var dist=s.player.distance_to(Driving.closest(car,s.player))
		if dist>=best or dist>88.: continue
		if Driving.accessible(w,car,s.player):
			best=dist
			n=i
	return n
func vehicle(action:int):
	var id=nearest_car() if d.riding<0 else d.riding
	if id<0: return w.fail("请先靠近载具")
	var car=d.cars[id]
	if w.party and w.party.busy(id,w.active_player):return w.fail("队友正在使用这辆车")
	match action:
		0:
			if d.riding<0:
				return board(id)
			else:
				var out=Driving.exit_point(w,car)
				if out==null: return w.fail("需在空地降落" if car.fly else "没有安全的下车位置")
				car.erase("landing")
				car.erase("bypass")
				car.erase("blocked_dir")
				d.riding=-1
				w.gesture("exit",.39,car.p)
				seat_transition(out)
		1:
			if car.fuel>=100:return w.fail("油箱已满")
			if d.fuel<=0:return w.fail("没有备用燃料")
			var amount=minf(d.fuel,100-car.fuel)
			d.fuel-=amount
			car.fuel+=amount
			if car.fuel>0.: car.erase("landing")
		2:
			if car.hp>=Fleet.max_hp(car.model): return w.fail("载具耐久已满")
			if not spend(3): return false
			car.hp=minf(Fleet.max_hp(car.model),car.hp+90)
			car.erase("hit_at")
		3:
			if car.capacity<=car.cargo:return w.fail("货舱已满")
			if a.bag[1]<=0:return w.fail("没有随身建材")
			var n=mini(car.capacity-car.cargo,a.bag[1])
			car.cargo+=n
			a.bag[1]-=n
		4:
			if car.cargo<1:return w.fail("货舱内没有建材")
			a.bag[1]+=car.cargo
			car.cargo=0
		5:
			var drained=minf(car.fuel,30.)
			if drained<=0: return w.fail("油箱已空")
			car.fuel-=drained
			d.fuel+=drained
	return true

# Match the original vehicle3d driver. Controls are local to the vehicle,
# independent of the isometric camera. A key chord keeps full throttle.
const CLASSIC_TOP:=30.
const CLASSIC_ACCEL:=24.
const CLASSIC_FRICTION:=22.
const CLASSIC_TURN:=4.8
var last_steer_step:=0.

# At full speed one 60 Hz steering tick is 4.58 degrees. Resolve the
# fraction the keyboard cannot select once when the key is released.
# Never change lanes, recenter the body or pull it toward another road.
func finish_street_turn(car:Dictionary,forward:Vector2):
	var target:=Vector2(roundf(forward.x),roundf(forward.y))
	if absf(target.x)+absf(target.y)!=1.: return
	var delta:=forward.angle_to(target)
	if delta==0. or absf(delta)>minf(.041,last_steer_step*.5+.00001): return
	for road:Rect2 in w.city.streets:
		if not road.has_point(car.p) or (road.size.x>road.size.y)!=(target.x!=0.): continue
		if Driving.fits(w,car,car.p,target) and not Driving.blocks_driver(w,car,car.p,target):
			var mid:=forward.rotated(delta*.5)
			if Driving.fits(w,car,car.p,mid) and not Driving.blocks_driver(w,car,car.p,mid):
				Driving.commit(w,car,car.p,target,0.)
		return

func drive(dt:float,controls:Vector2):
	var car:Dictionary=d.cars[d.riding]
	var top:=548. if car.fly else (260. if car.model in [12,18,19] else 377.)
	var forward:=Driving.axis(car.dir)
	# The signed projection also restores reverse gear from a saved velocity.
	# Discard pre-5.3.2 detours instead of resuming an automatic steering leg.
	if car.has("bypass"):
		car.erase("bypass")
		s.vel=Vector2.ZERO
	var speed:float=s.vel.dot(forward)
	var throttle:=clampf(-controls.y,-1.,1.)
	var steer:=clampf(controls.x,-1.,1.)
	var target:=top*throttle if car.fuel>0. and absf(throttle)>.1 else 0.
	var rate:=CLASSIC_ACCEL if absf(target)>absf(speed) else CLASSIC_FRICTION
	speed=move_toward(speed,target,rate*(top/CLASSIC_TOP)*dt)
	var turn:=steer*CLASSIC_TURN*clampf(absf(speed)/top,.25,1.)*dt
	if speed<0.: turn=-turn
	if turn==0. and last_steer_step>0. and not car.fly and absf(speed)>1.:
		finish_street_turn(car,forward)
	last_steer_step=absf(turn)
	if car.fly and car.fuel<=0. and d.fuel<=0.:
		s.vel=Vector2.ZERO
		Driving.glide(w,car,dt)
	else:
		if turn!=0.: Driving.steer(w,car,turn)
		forward=Driving.axis(car.dir)
		s.vel=forward*speed
		if speed!=0.:
			var travel:=Driving.move(w,car,s.vel*dt,forward,absf(speed))
			if d.riding<0: return
			if travel+.001<absf(speed)*dt: s.vel=Vector2.ZERO
			car.fuel=maxf(0.,car.fuel-travel*.006)
	s.player=car.p
	if car.fuel<=0 and d.fuel>0: vehicle(1)
	if w.near_base() and car.cargo>0:
		var amount=mini(storage_left(),car.cargo)
		d.warehouse[1]+=amount
		car.cargo-=amount

func collect(drop):
	imbue(drop.xp)
	Skills.grant(a,drop.xp)
	Resonance.absorb(self,drop.xp)
	Stock.energy(self,drop.xp*.6)
	a.bag[0]+=drop.get("ammo",0)
	if drop.has("gun"): find_gun(drop.gun)
	if drop.get("handoff",-1)>=0:reclaim(drop)
	if drop.get("armor",0)>0: d.armor=maxf(d.armor,drop.armor)

func nearest_enemy(p:Vector2,r:float)->Dictionary:
	# Under siege most targets stand within a few body lengths. Check that
	# neighborhood in the original array order. A miss or obstructed target
	# still receives the full-range test below.
	if w.crowd.units.size()>=140:
		var range_near:=minf(126.,r)
		var closest:=range_near*range_near
		var candidate:Dictionary={}
		var units:Array=w.crowd.units
		for idx in w.crowd.close_ids(p,range_near):
			var u:Dictionary=units[idx]
			if u.hp<=0.:continue
			var ds:=p.distance_squared_to(u.p)
			if ds<closest:
				candidate=u
				closest=ds
		if not candidate.is_empty() and w.clear_line(p,candidate.p):return candidate
	# Delay the line test until a candidate is actually nearest. Preserve
	# array tie order and exclude blocked candidates on a second pass.
	var limit:=r*r
	var denied:Dictionary={}
	while true:
		var best:=limit
		var target:Dictionary={}
		var nearest:=-1
		var index:=-1
		for u:Dictionary in w.crowd.units:
			index+=1
			if u.hp<=0: continue
			var pos:Vector2=u.p
			var ds:=p.distance_squared_to(pos)
			if ds<best and not denied.has(index):
				target=u
				best=ds
				nearest=index
		if nearest<0 or w.clear_line(p,target.p):return target
		denied[nearest]=true
		if denied.size()>=3:break
	var best:=limit
	var target:Dictionary={}
	for u:Dictionary in w.crowd.units:
		if u.hp<=0:continue
		var pos:Vector2=u.p
		var dist:=p.distance_squared_to(pos)
		if dist<best and w.clear_line(p,pos):
			target=u
			best=dist
	return target
func has(kind:String)->bool:
	for b in base_nodes:
		if b.kind==kind and b.hp>0: return true
	return false

func station_factor(kind:String)->float:
	return Resonance.factor(best_phase.get(kind,0))

func energy_limit()->int:
	return roundi(999.*station_factor("containment")) if has("containment") else 100

func power_grid(delta:float):
	best_phase.clear()
	var c=w.core()
	base_nodes=[]
	base_by_id.clear()
	grid=[]
	for site in d.stations:
		if site.state==1: grid.append(site)
	var towers=[]
	var generation=45. if d.grid else 0.
	var consumption=0
	if not c.is_empty():
		generation+=10.*Resonance.bonus(c)
	for b in s.buildings:
		if b.hp<=0: continue
		if b.kind=="tower": towers.append(b)
		if c.is_empty() or c.p.distance_to(b.p)>d.radius+20: continue
		base_nodes.append(b)
		if b.has("id"):base_by_id[b.id]=b
		var level:=Resonance.phase(b)
		var factor:=Resonance.factor(level)
		if level>best_phase.get(b.kind,0):best_phase[b.kind]=level
		match b.kind:
			"generator":
				if d.fuel>0:
					generation+=50.*factor
					d.fuel=maxf(0,d.fuel-delta*.03)
			"solar": generation+=0. if w.night() else [24.,18.,12.][d.weather]*factor
			"windmill": generation+=(13+6*sin(s.time*.07))*factor
			"anomaly_gen":
				if d.energy>0:
					generation+=30.*factor
					d.energy=maxf(0,d.energy-delta*.05)
			"gun","hmg": consumption+=3
			"lamp","radar": consumption+=2
			"workbench","converter","fabricator","food_synth","med_station","potion_brewer","lab": consumption+=4
	d.power=generation
	d.load=consumption
	# Only towers reachable from an existing source may extend its coverage.
	for link in towers.size():
		var added=false
		for i in range(towers.size()-1,-1,-1):
			for zone in grid:
				var p=towers[i].p
				if p.distance_to(zone.p)>zone.r+275: continue
				towers[i].r=540.*Resonance.bonus(towers[i])
				towers[i].factor=.8
				grid.append(towers[i])
				towers.remove_at(i)
				added=true
				break
		if not added: break

func active_tower(tower:Dictionary)->bool:
	return tower.get("state",1)==1 and tower.get("hp",1)>0 and grid.has(tower)

func signal_at(p:Vector2)->float:
	var power=0.
	for z in grid:
		if z.get("state",1)==1 and z.get("hp",1)>0 and p.distance_squared_to(z.p)<=z.r*z.r: power=maxf(power,z.factor)
	if power>0 and d.forced_signal>=0: return d.forced_signal
	if power>0 and has("radar") and d.power>=d.load: power=minf(1.,power+.15*station_factor("radar"))
	if p.distance_to(w.gate)<330: power*=.2
	return power
func capacity()->int:
	return 150+d.extra_storage+(roundi(100*station_factor("storage")) if has("storage") else 0)
func used_space()->int:
	return d.warehouse.reduce(func(total,n): return total+n,0)
func storage_left()->int:
	return maxi(0,capacity()-used_space())
func extend_storage()->bool:
	if not w.near_base() or d.warehouse[1]<15: return w.fail("请在核心附近操作，仓库需有 15 建材")
	d.warehouse[1]-=15
	d.extra_storage+=100
	return true
func fortify(id:int)->bool:
	if id<0 or id>=s.buildings.size(): return false
	var b=s.buildings[id]
	if not Resonance.nearby(b,s.player) or Resonance.level(b)>=Resonance.MAX_LEVEL:return false
	if not d.free and d.warehouse[1]<Resonance.MATERIALS:return w.fail("仓库缺少 %d 建材"%Resonance.MATERIALS)
	if not d.free:d.warehouse[1]-=Resonance.MATERIALS
	b.up=Resonance.level(b)+1
	b.hp+=Resonance.HP_PER_LEVEL
	b.max+=Resonance.HP_PER_LEVEL
	sync_house(b)
	if b.has("source_house"): d.houses[b.source_house].up=b.up
	if b.up==Resonance.UNLOCK:
		power_grid(0.)
		w.info("设施升至 3 级，已解锁异化")
	return true
func expand():
	if not w.near_base() or a.bag[1]<4 or d.radius>=680: return w.fail("需要靠近核心、4 建材，半径上限 680")
	a.bag[1]-=4
	d.radius=minf(680.,d.radius+70.)
	power_grid(0.)
	s.camp_level=mini(5,s.camp_level+1)
	return true
func dismantle(id:int):
	if id<0 or id>=s.buildings.size(): return
	var b=s.buildings[id]
	if b.hp<=0 or b.p.distance_to(s.player)>375: return
	if b.has("source_house"): d.houses[b.source_house].claimed=false
	b.dismantled=true
	b.hp=0
	a.bag[1]+=maxi(1,floori(b.get("cost",1)*.5))
	power_grid(0.)
func enqueue(index:int,amount:int):
	if index<0 or index>=cfg.plans.size() or amount<1: return false
	if index==3 and not uses_ammo(d.weapon): return w.fail("这件装备不消耗弹药")
	if not has(cfg.plans[index][0]): return w.fail("缺少对应的制作台")
	d.orders.append({"id":index,"count":maxi(amount,1),"elapsed":0.,"gun":d.weapon,"ammo":d.types[d.weapon],"state":"等待"})
	if w.party:
		d.orders.back().owner=w.active_player
		d.orders.back().ticket=w.party.next_ticket
		w.party.next_ticket+=1
	return true
func industry(dt:float):
	Production.tick(self,dt)

func support(index:int,p:Vector2):
	if d.support_cd>0: return w.fail("支援冷却中")
	if w.signal_power()<=0 or w.core().is_empty(): return w.fail("需要信号和营地")
	if index==2:
		if s.supply<30: return w.fail("营地缺少弹药")
		s.supply-=30
		w.add_box(s.player+Vector2(32,0),"cache",[30,0,0,0])
		d.support_cd=8.
		return true
	var cannon=index==1
	if not has("cannon" if cannon else "mortar") or d.shells<1: return w.fail("缺少火炮设施或炮弹")
	if p.distance_to(w.core().p)>(2400 if cannon else 1300): return w.fail("超出火力范围")
	if not d.endless: d.shells-=1
	# Pick one live battery, prioritising the existing phase bonus, then its hardware.
	var kind:String="cannon" if cannon else "mortar"
	var source:Dictionary={}
	for b in base_nodes:
		if b.kind!=kind or b.hp<=0:continue
		if source.is_empty() or Resonance.phase(b)>Resonance.phase(source) or (Resonance.phase(b)==Resonance.phase(source) and Resonance.level(b)>Resonance.level(source)):
			source=b
	var level:=Resonance.level(source)
	var phase:=Resonance.phase(source)
	var axis:Vector2=w.iso(p-source.p).normalized()
	if axis.is_zero_approx():axis=Vector2.RIGHT
	w.defense_shots[source.id]=[s.time,axis,w.screen(p)-w.screen(source.p),level,phase]
	w.fx.emit("defend",source.p,axis)
	blast(p,285 if cannon else 195,(220 if cannon else 148)*Resonance.factor(phase),2.,false,"support",source.p)
	# Persist a shot snapshot. Dismantling or upgrading the launcher must not change an airborne shell.
	var salvo:Dictionary=d.blasts.back()
	salvo.battery=22 if cannon else 5
	salvo.level=level
	salvo.phase=phase
	salvo.frame=roundi(atan2(axis.y*2.,axis.x)*16./PI)
	d.support_cd=8. if cannon else 6.
	return true
func field_step(dt:float,communal:=true):
	if not d.recovery.is_empty():Stock.tick(w,dt)
	Instruments.step(w)
	Ballistics.advance(w,dt)
	for i in hot_weapons.keys():
		if i==d.weapon:
			hot_weapons.erase(i)
			continue
		if d.times[i].special>0 or d.times[i].buff>0:
			d.times[i].buff=maxf(.0,d.times[i].buff-dt)
			d.times[i].special=maxf(.0,d.times[i].special-dt)
		else: hot_weapons.erase(i)
	for key in (["dash","roll","inv","buff","special","melee","slow","support_cd"] if communal else ["dash","roll","inv","buff","special","melee"]):
		if d[key]>0: d[key]=maxf(.0,d[key]-dt)
	d.times[d.weapon].buff=d.buff
	d.times[d.weapon].special=d.special
	if d.exposure>=100:
		d.toxin+=dt
		if d.toxin>=1.0:
			d.toxin=0.
			w.hurt(6.)
	if not d.task.is_empty():
		if s.player.distance_to(d.task.start)>46 or s.hurt>.42 or d.houses[d.task.id].hp<=0:
			w.info("操作已打断")
			d.task={}
		else:
			d.task.t-=dt
			if d.task.t<=0: finish_task()
	if communal:area_effects(dt)
	personal_step(dt)
	if communal:
		if w.party:w.party.scorer=0
		camp_step(dt)
		if w.party:w.party.scorer=-1

func area_effects(dt:float):
	for p in d.burn: spawn(p,0,true)
	d.burn.clear()
	for i in range(d.blasts.size()-1,-1,-1):
		var b=d.blasts[i]
		b.left-=dt
		if b.left>0: continue
		d.blasts.remove_at(i)
		if b.has("battery"):
			w.shell_burst.emit(b)
			# Keep positional sound and let the battery-specific effect own the flash.
			w.fx.emit("explosion",b.p,Vector2(b.r,-1.))
		else:w.fx.emit("explosion",b.p,Vector2(b.r,0))
		blast_cover(b.p,b.r,b.damage)
		var protected=d.riding>=0
		blast_cars(b.p,b.r,b.damage)
		if b.hostile:
			if w.party:w.party.hit_circle(b.p,b.r,b.damage,true)
			elif not protected and b.p.distance_to(s.player)<b.r:
				w.hurt(b.damage)
				if s.hurt>.4: d.exposure=minf(100,d.exposure+8)
		else:
			var restore:int=w.active_player
			if w.party:
				var owner:int=b.get("owner",0)
				w.party.scorer=owner
				if owner>0 and w.party.personal.has(owner):w.party.focus(owner)
			for e in w.crowd.units+[s.portal,s.boss]+s.nests:
				if e.hp<=0 or b.p.distance_squared_to(e.p)>=b.r*b.r: continue
				if not b.has("gun"):
					deal(e,b.damage)
					continue
				var prior=e.hp
				var distance=b.origin.distance_to(e.p)
				deal(e,contact_damage(b.gun,e,distance,0,b.damage))
				on_impact(b.gun,e,distance,0,prior)
			if w.party:
				w.party.focus(restore)
				w.party.scorer=-1

func personal_step(dt:float):
	if d.bounty>0:
		d.police-=dt
		if d.police<=0:
			d.police=5.
			if d.inside<0:
				w.hurt(8.)
				w.info("警戒中 · I 进入建筑避难或缴纳罚款")
			else: d.bounty=maxi(0,d.bounty-1)
	if not d.mut.is_empty():
		for key in ["wind","kill_timer","treat"]:
			d[key]=maxf(0.,d[key]-dt)
		if s.stamina<=0 and d.wind<=0 and mut("second_wind")>0:
			s.stamina+=mut("second_wind")
			d.wind=30.
		var heal=mut("self_heal") if s.combat<=0 else 0.
		if s.hp<w.life()*mut("regeneration")*.01: heal+=mut("regeneration",1)
		if d.kill_timer>0: heal+=mut("combat_regen",1)
		if d.treat>0: heal+=mut("serum")/8.
		if s.hp>0: s.hp=minf(w.life(),s.hp+heal*dt)
		if s.tick%3600==0:
			s.stamina=minf(endurance(),s.stamina+mut("nap"))
			if s.hp>0: s.hp=minf(w.life(),s.hp+mut("nap",1))

func camp_step(dt:float):
	if s.tick%12==0:
		for site in d.stations:
			if site.repair>0 and site.state==0:
				site.repair=maxf(.0,site.repair-dt*12)
				if site.repair==0:
					site.state=1
					broadcast(site.name+"已修复",site.p)
		power_grid(dt*12)
		for b in base_nodes:
			if b.kind=="hmg": b.staffed=false
	crew(dt,12)
	if s.tick%12!=0: return
	industry(dt*12)
	for b in base_nodes:
		if b.kind=="spikes":
			for u in w.crowd.units:
				if u.hp>0 and b.p.distance_squared_to(u.p)<65*65: w.crowd.hit(u,(7+3*b.get("up",0))*Resonance.bonus(b),w)
		if b.kind=="hmg" and b.get("staffed",false) and d.power>=d.load and s.supply>0:
			var u=nearest_enemy(b.p,480)
			if not u.is_empty():
				s.supply-=1
				w.crowd.hit(u,(22+a.stats.turret*9+8*b.get("up",0))*Resonance.bonus(b),w)
				w.defense_shots[b.id]=[s.time,w.iso(u.p-b.p).normalized(),w.screen(u.p)-w.screen(b.p)]
				w.fx.emit("defend",b.p,w.iso(u.p-b.p))
	if w.day()>=d.next_refresh:
		d.next_refresh=w.day()+1
		provisions()
		d.weather=w.rng.randi_range(0,2)
		for h in d.houses: h.looted=false
		if not s.nests.is_empty():
			var zone=cfg.facilities[w.rng.randi_range(0,cfg.facilities.size()-1)]
			var spot=Vector2(zone[1],zone[2])
			var supply_at=s.boxes.filter(func(e):return not e.used and e.kind=="crate" and e.p==spot)
			if supply_at.is_empty():
				w.add_box(spot,"crate",zone[3].duplicate())
			else:
				for i in zone[3].size(): supply_at[0].goods[i]+=zone[3][i]
			broadcast(zone[0]+"附近发现补给",Vector2(zone[1],zone[2]))

func mut(key:String,which:=0)->float:
	if not d.mut.has(key): return 0.
	var spec=cfg.mutations[key]
	return lerpf(spec.from[which],spec.to[which],(d.mut[key]-1.)/9.)
func endurance()->float:
	return 100+2*d.perks[1]+mut("robust")
func engrave(key:String)->bool:
	if not cfg.mutations.has(key) or d.mut.get(key,0)>=10: return false
	if not d.qa and a.credits<=0: return w.fail("需要 1 次升级机会")
	if not d.qa:
		if not a.options.is_empty(): return w.fail("先完成当前三选一")
		a.credits-=1
	var previous=w.life()
	d.mut[key]=d.mut.get(key,0)+1
	s.hp+=w.life()-previous
	return true

func broadcast(msg:String,p:Variant=null):
	d.news.push_front({"title":msg,"p":p,"time":s.time})
	if d.news.size()>18: d.news.pop_back()
	if p!=null: d.mark=p
	w.info(msg)
func operate_station(id:int,op:int)->bool:
	var site=d.stations[id]
	if site.p.distance_to(s.player)>198 or site.state<0: return w.fail("靠近未拆除的基站后操作")
	match op:
		0:
			if site.state==1 or not spend(2): return false
			site.state=1
			site.repair=0.
			broadcast(site.name+"重新上线",site.p)
		1:
			if site.state!=1: return false
			site.state=0
			site.repair=20.
			broadcast(site.name+"中断，工程组将在 20 秒内修复",site.p)
		2:
			site.state=-1
			site.repair=0.
			a.bag[1]+=3
			broadcast(site.name+"已拆除，建材 +3",site.p)
	power_grid(0.)
	return true
