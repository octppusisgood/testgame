extends "res://tests/audit_base.gd"
## In-engine audit of the actual live or staged pack. No writes to campaign data.
const C=preload("res://catalog.gd")
const World=preload("res://world.gd")
const Cases=preload("res://cases.gd")
var count=0
var errors=0
func expect(ok,where:String):
	count+=1
	if not ok:
		errors+=1
		push_error("STUDIO "+where)
func city(c):
	var w=World.new()
	w.cfg=c
	w.start(537,[1],C.goods(c))
	w.crowd.units.clear()
	w.field.arm()
	w.s.field.safe=true
	w.s.field.free=true
	w.s.field.pause_spawn=true
	return w
func _initialize():
	var c=C.rules()
	if not C.valid:
		push_error(C.diagnostic)
		quit(1)
		return
	check_catalog(c)
	check_triggers()
	check_sources()
	check_drops()
	# Keep the authoring count comparable with the workbook and validate
	# appended assignments independently. Both catalogs underwent live fire.
	var keys:=[]
	for spec in c.guns:
		if not spec.has("owner"):continue
		keys.append(spec.key)
		expect(spec.key==C.Roster.PREFIX+spec.owner and spec.owner in C.Roster.IDS,"专武归属 "+spec.key)
		expect(spec.key not in C.cache.index.weapons and c.index.weapons[spec.key] not in c.loot,"专武编号与掉落 "+spec.key)
	expect(keys.size()==C.Roster.IDS.size(),"配发数量")
	expect(c.guns.size()==C.cache.guns.size()+keys.size(),"武器总数")
	print("STUDIO_RESULT ",JSON.stringify({"checks":count,"errors":errors,"custom_art":c.art_cache.size(),"guns":C.cache.guns.size(),"signature_keys":keys,"total_guns":c.guns.size(),"items":c.items.size(),"traits":c.traits.size(),"recipes":c.plans.size(),"mods":c.mods.size(),"npcs":c.npcs.size(),"ammo":c.ammo.size(),"scopes":c.scopes.size(),"drops":c.drops.size()}))
	quit(errors)
func check_catalog(c):
	var w=city(c)
	var d=w.s.field
	var f=w.field
	var pick=f.random_gun()
	expect(pick==-1 if c.loot.is_empty() else pick in c.loot,"武器抽取结果与掉落表不符")
	for id in c.guns.size():
		var spec=c.guns[id]
		var label=spec.key
		expect(f.equip(id) and d.weapon==id,label+" equip")
		if f.is_tool(id):
			C.Roster.issue(w,C.Roster.chosen(spec.owner,false),false)
			w.s.hp=47.
			w.s.face=0.
			w.blocks.clear()
			d.cars.clear()
			w.crowd.units.clear()
			w.crowd.spawn(w.s.player+Vector2(75,0),0,false)
			w.crowd.units[0].hp=500.
			if spec.owner=="ratchet":
				f.add_car(1,w.s.player+Vector2(-106,0))
				d.cars.back().hp=5.
			expect(f.mag_for(id)==0 and f.reserve_for(id)==0 and spec.skill!="" and spec.primary!="",label+" instrument policy")
		else:expect(f.mag_for(id)>0 and f.reload_time()>0,label+" magazine")
		var firearm=f.is_firearm(id)
		for t in (c.ammo.size() if firearm else 1):
			d.types[id]=t
			w.s.cd=0.
			w.s.tick+=1
			w.s.time=w.s.tick/60.
			w.s.ammo=f.mag()
			d.rounds.clear()
			d.blasts.clear()
			f.shot(Vector2(292,0),false)
			expect(d.fired_id==id and w.s.cd>0,label+" shot")
			if firearm:
				expect(w.s.ammo==f.mag()-1,label+" consumed")
				expect(not d.rounds.is_empty() and d.rounds.back().gun==id and d.rounds.back().type==t,label+" projectiles")
				if not d.rounds.is_empty():
					var q=d.rounds.back()
					expect(q.speed>0. and q.power>=0. and q.reach>0. and is_finite(q.power),label+" ballistics")
					w.crowd.spawn(w.s.player+Vector2(85,0),0,false)
					var enemy=w.crowd.units.back()
					enemy.hp=1.
					f.Ballistics.damage(w,q,enemy,85.)
					w.crowd.units.clear()
			elif f.is_tool(id):
				expect(d.rounds.is_empty() and d.blasts.is_empty() and w.actor().instrument.primary.id==spec.owner,label+" tool feedback")
			elif not f.is_blade(id): expect(not d.blasts.is_empty(),label+" blast")
		if firearm:
			d.types[id]=0
			w.s.ammo=0
			w.s["reload"]=.001
			f.supply(f.mag())
			w._move(1./60.,{"move":Vector2.ZERO,"aim":Vector2.RIGHT})
			expect(w.s.ammo==f.mag(),label+" reload")
		d.special=0.
		if f.is_tool(id):
			expect(f.special() and d.buff==0. and d.special>0. and w.actor().instrument.secondary.id==spec.owner,label+" active instrument")
			expect(not f.modify(1) and not f.swap_ammo(),label+" no firearm conversion")
		else:expect(f.special() and d.buff>0.,label+" ability")
	f.equip(3)
	for j in c.mods.size():
		if j==1: continue
		var was=d.mods[3][j]
		expect(f.modify(j+1) and d.mods[3][j]!=was,"install "+c.mods[j].id)
		expect(f.modify(j+1) and d.mods[3][j]==was,"remove "+c.mods[j].id)
	for j in c.scopes.size(): expect(f.fit_scope(j) and d.scopes[3]==j,"scope "+str(j))
	for i in c.goods.size():
		var spec=c.goods[i]
		expect(c.stack[i]>=1 and c.sell[i]>=0,spec.id+" stack")
		if spec.has("buy"): expect(spec.buy>=c.stack[i]*c.sell[i],spec.id+" arbitrage")
		w.actor().bag[i]=c.stack[i]
		if spec.get("effect","")=="gear":
			expect(w.item(i) and d.worn.get(spec.slot,"")==spec.id,spec.id+" wear")
			expect(w.item(i) and w.actor().bag[i]==c.stack[i],spec.id+" unequip")
		elif spec.get("effect","")!="":
			d.energy=0.
			d.supply_ready.clear()
			w.s.hp=2.
			w.s.stamina=5.
			w.s.hunger=2.
			d.armor=5.
			d.exposure=60.
			expect(w.item(i) and w.actor().bag[i]==c.stack[i]-1,spec.id+" use")
	for j in c.npcs.size():
		f.recruit(w.s.player)
		expect(d.members.back().profile==c.npcs[j].id,"recruit "+str(j))
	for j in w.rift.book.size():
		w.rift.spawn(w,w.s.player+Vector2(980,0),j,false)
		var u=w.crowd.units.back()
		expect(u.hp>0 and u.interval>0 and u.damage>=0 and u.speed>=0,"invader "+str(j))
	w.crowd.units.clear()
	Cases.camp(w)
	Cases.stations(w)
	for j in c.outputs:
		var out=c.outputs[j]
		var idx=c.builds.map(func(b): return b[0]).find(c.plans[j][0])
		expect(idx>=0,"workstation "+str(j))
		if idx<0: continue
		if not f.has(c.plans[j][0]): Cases.structure(w,idx,Vector2(170,0))
		f.power_grid(0.)
		d.power=10000.
		d.warehouse=C.goods(c)
		d.extra_storage=out.count
		expect(f.enqueue(j,1),"enqueue "+str(j))
		f.industry(c.plans[j][2]+.1)
		expect(d.warehouse[out.item]==out.count and d.orders.is_empty(),"craft "+str(j))
	w.s.hp=w.life()
	var snap=w.snapshot()
	var fresh=World.new()
	fresh.cfg=c
	fresh.restore(snap)
	expect(fresh.s.field.mods==d.mods and fresh.s.field.types==d.types and fresh.s.field.slots==d.slots,"restore arsenal")
	expect(fresh.actor().bag==w.actor().bag and fresh.s.field.warehouse==d.warehouse,"restore inventory")
	expect(fresh.s.field.get("trigger_state",{})==d.get("trigger_state",{}),"restore triggers")
func check_triggers():
	var pack={"weapons":[{"id":"probe","name":"试验","template":"rifle","damage":100,"traits":["spin","hot","refund","kill","cold","step","pulse"],"attrs":{"spin_scale":.12}}],
		"traits":[
		{"id":"spin","trigger":"shot","effect":"damage","amount":.02,"scale_field":"spin_scale","duration":1.,"stacks":3},
		{"id":"hot","trigger":"hit","condition":"near","threshold":90.,"effect":"burn","amount":2.},
		{"id":"cold","trigger":"hurt","effect":"armor","amount":7.,"interval":1.},
		{"id":"kill","trigger":"kill","effect":"heal","amount":9.},
		{"id":"step","trigger":"equip","effect":"stamina","amount":2.},
		{"id":"pulse","trigger":"skill","effect":"cooldown","amount":3.},
		{"id":"refund","trigger":"reload","effect":"surplus","amount":8,"attrs":{"refund_cap":3}}]}
	for rule in pack.traits: rule.name=rule.id
	var c=C.build(pack)
	var w=city(c)
	var f=w.field
	var d=w.s.field
	w.s.stamina=10.
	f.equip(9)
	expect(is_equal_approx(w.s.stamina,12.),"equip trigger")
	for i in 5:
		w.s.time=i*.1
		w.s.tick=i*6
		f.shot(Vector2(200,0),false)
		expect(is_equal_approx(d.rounds.back().power,100.*(1.+.12*mini(i+1,3))),"stacks, attribute and cap "+str(i))
	w.s.time=2.
	w.s.tick=120
	expect(f.bonus(9,"damage")==0.,"effect expiry")
	f.shot(Vector2(200,0),false)
	expect(is_equal_approx(d.rounds.back().power,112.),"stack reset")
	f.special()
	expect(is_equal_approx(d.special,c.guns[9].cooldown_skill-3.),"skill event")
	var old=f.reserve()
	f.trait_event(9,"reload")
	expect(f.reserve()==old+3,"custom handler")
	w.s.hp=30.
	d.armor=0
	f.trait_event(9,"hurt")
	f.trait_event(9,"hurt")
	expect(d.armor==7,"internal cooldown")
	w.crowd.spawn(w.s.player+Vector2(50,0),0,false)
	var target=w.crowd.units.back()
	target.hp=200.
	f.Ballistics.damage(w,d.rounds.back(),target,100.)
	expect(not target.has("burn"),"distance excluded")
	target.hp=200.
	f.Ballistics.damage(w,d.rounds.back(),target,55.)
	expect(target.get("burn",0.)==2.,"conditional effect")
	f.Ballistics.damage(w,d.rounds.back(),target,55.)
	expect(w.s.hp==39.,"kill event")

func fire_round(w,aiming:bool,moving:bool):
	var s=w.s
	s.time+=1./60.
	s.tick+=1
	s.cd=0.
	s.vel=Vector2.ZERO
	s.field.rounds.clear()
	w._move(1./60.,{"aiming":aiming,"move":Vector2.RIGHT if moving else Vector2.ZERO,"fire":true,"aim":Vector2(240,0)})
	if s.field.rounds.is_empty():
		expect(false,"test shot produced no round")
		return {"power":0.,"speed":0.,"pierce":0}
	return s.field.rounds.back()

func check_sources():
	var pack={
		"weapons":[{"id":"tester","name":"枪械试验","template":"smg","damage":100.,"mag":10,"velocity":1000.,"penetrate":1,"traits":["aim","pulse","zero"]}],
		"traits":[
			{"id":"aim","trigger":"shot","condition":"aim","also":"still","effect":"damage","amount":.25},
			{"id":"pulse","trigger":"shot","every":3,"effect":"pierce","amount":1},
			{"id":"zero","trigger":"shot","chance":0.,"effect":"damage","amount":2.},
			{"id":"critical","trigger":"contact","condition":"elite","also":"far","threshold2":100,"effect":"impact_damage","amount":.5},
			{"id":"gear","trigger":"shot","effect":"damage","amount":.15},
			{"id":"round","trigger":"shot","effect":"velocity","amount":.5},
			{"id":"lens","trigger":"shot","effect":"pierce","amount":2},
			{"id":"gain","trigger":"reload","effect":"rate","duration":2.,"amount":.5}],
		"items":[{"id":"band","name":"臂章","effect":"gear","slot":"左肩","sell":1,"stack":1,"traits":["gear","aim"]}],
		"mods":[{"id":"drum","name":"弹鼓","mount":"供弹","mag":.5,"traits":["gear","critical"]},{"id":"strip","name":"快拔","mount":"供弹","mag":-.2,"traits":["gain"]}],
		"scopes":[{"id":"lens","name":"透镜","traits":["lens","aim"]}],
		"ammo":[{"id":"fast","name":"快弹","style":0,"traits":["round"]}],
		"tuning":{"mods":[{"id":"sight","name":"瞄具","mount":"瞄具","mag":.2}]}}
	for t in pack.traits: t.name=t.id
	var c=C.build(pack)
	expect(not c.is_empty(),"custom rule pack · "+C.Guard.failure)
	if c.is_empty(): return
	var w=city(c)
	var f=w.field
	var d=w.s.field
	var id=c.index.weapons.tester
	expect(f.equip(id),"activate custom weapon")
	var q=fire_round(w,false,false)
	expect(is_equal_approx(q.power,100.) and q.pierce==1,"hip fire does not count as aim")
	q=fire_round(w,true,false)
	expect(is_equal_approx(q.power,125.) and q.pierce==1,"aim plus stationary")
	q=fire_round(w,true,true)
	expect(is_equal_approx(q.power,100.) and q.pierce==2,"moving aim and every third shot")
	expect(w.item(c.index.items.band),"activate gear")
	expect(f.modify(c.index.mods.drum+1) and f.mag()==15,"apply magazine modifier")
	expect(f.fit_scope(c.index.scopes.lens) and f.mag()==17,"optic modifier")
	w.s.ammo=17
	d.clip[id]=17
	var before=f.reserve()
	q=fire_round(w,true,false)
	expect(is_equal_approx(q.power,140.) and q.pierce==3,"deduplicate traits across gear, weapon, sight and mod")
	expect(is_equal_approx(f.contact_damage(id,{"tier":2},100.,0,100.),150.),"elite at lower bound")
	expect(is_equal_approx(f.contact_damage(id,{"tier":1},100.,0,100.),100.),"non-elite fails first condition")
	expect(is_equal_approx(f.contact_damage(id,{"tier":2},99.,0,100.),100.),"close enemy fails second condition")
	expect(f.fit_scope(0) and f.mag()==15 and w.s.ammo==15 and f.reserve()==before+1,"remove sight and recover round")
	expect(f.modify(c.index.mods.strip+1) and not d.mods[id][c.index.mods.drum] and f.mag()==8 and w.s.ammo==8 and d.clip[id]==8 and f.reserve()==before+8,"replace mounted magazine and recover rounds")
	expect(is_equal_approx(f.contact_damage(id,{"tier":2},121.,0,100.),100.),"removed attachment stops contributing")
	w.item(c.index.items.band)
	d.types[id]=c.index.ammo.fast
	q=fire_round(w,true,false)
	expect(is_equal_approx(q.power,125.) and is_equal_approx(q.speed,1500.) and q.pierce==1,"remove gear and apply special ammo")
	f.trait_event(id,"reload")
	expect(is_equal_approx(f.bonus(id,"rate"),.5),"positive duration becomes active")
	var snap=w.snapshot()
	var update=pack.duplicate(true)
	update.weapons[0].mag=5
	update.traits.back().effect="damage"
	var fresh=World.new()
	fresh.cfg=C.build(update)
	fresh.restore(snap)
	expect(fresh.s.ammo==4 and fresh.field.reserve()==f.reserve()+3,"lower mag limit after content revision")
	expect(is_equal_approx(fresh.field.bonus(id,"damage"),.25),"stale bonus cannot change effect after update")
	q=fire_round(fresh,false,false)
	expect(q.pierce==2 and is_equal_approx(q.power,100.),"every N persists after save and reload")
	fresh.field.trait_event(id,"reload")
	expect(is_equal_approx(fresh.field.bonus(id,"damage"),.5),"updated effect works after next trigger")

func check_drops():
	var pack={"items":[{"id":"diode","name":"二极管","stack":5,"sell":1,"crate":false}],"drops":[],"tuning":{"weapons":[]}}
	for i in 6:
		var id=C.LEGACY.weapons[i]
		pack.tuning.weapons.append({"id":id,"name":id,"template":id,"loot":false})
	for name in ["crate","house","house_2","kill","kill","kill"]:
		var i=pack.drops.size()
		pack.drops.append({"id":"test"+str(i),"name":"drop","source":name,"item":"diode","minimum":i+1,"maximum":i+1,"chance":0. if i==5 else 1.})
	var c=C.build(pack)
	expect(not c.is_empty(),"custom drop pack · "+C.Guard.failure)
	if c.is_empty(): return
	var w=city(c)
	var i=c.index.items.diode
	expect(w.field.random_gun()==-1 and c.loot.is_empty(),"no weapon loot pool")
	expect(c.crate_pool.is_empty() and w.s.boxes[0].goods[i]==1,"explicit crate drop works without random supply pool")
	var goods=C.goods(c)
	C.Studio.drops(w,"house",Vector2.ZERO,goods)
	C.Studio.drops(w,"house_2",Vector2.ZERO,goods)
	C.Studio.drops(w,"house_3",Vector2.ZERO,goods)
	expect(goods[i]==5,"general and location-specific loot stack")
	var initial=w.s.boxes.size()
	var place=w.s.player
	for j in 50: w.enemy_dead(place,0)
	expect(w.s.boxes.size()==initial+1 and w.s.boxes.back().goods[i]==450,"50 kills merge all loot without loss")
	expect(w.s.drops.all(func(x):return not x.has("gun")),"no guns spawned from empty pool")
	var fresh=World.new()
	fresh.cfg=c
	fresh.restore(w.snapshot())
	fresh.enemy_dead(place,0)
	expect(fresh.s.boxes.size()==initial+1 and fresh.s.boxes.back().goods[i]==459,"rebuild pickup index after restore")
	var stock=fresh.actor().bag[i]
	fresh.interact()
	expect(fresh.s.boxes.size()==initial and fresh.actor().bag[i]==stock+459,"claim all merged drops once")
	fresh.enemy_dead(place,0)
	expect(fresh.s.boxes.size()==initial+1 and fresh.s.boxes.back().goods[i]==9,"claimed pickup cannot be reused")
	for patch in [{"effect":"surplus","amount":-1},{"trigger":"hit","effect":"burn","amount":-1},{"condition":"near"},{"condition":"still","also":"moving"},{"condition":"low_hp","threshold":2.}]:
		var rule={"id":"bad","name":"bad","trigger":"shot","effect":"damage","amount":1.}
		rule.merge(patch,true)
		expect(C.build({"traits":[rule]}).is_empty(),"invalid trait blocked · "+str(patch))
	var typed={"traits":[{"id":"bad","name":"bad","trigger":"shot","effect":"pierce","amount":1,"scale_field":"x"}],"weapons":[{"id":"test","name":"test","template":"rifle","attrs":{"x":.57}}]}
	expect(C.build(typed).is_empty(),"fractional integer field blocked in runtime")


