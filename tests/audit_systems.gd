extends "res://tests/audit_base.gd"
const World=preload("res://world.gd")
const Cases=preload("res://cases.gd")
const Profile=preload("res://progress.gd")
var total=0
var failed=0
var app
func check(cond:bool,name:String):
	total+=1
	if cond: return
	failed+=1
	push_error("FAIL "+name)
func scene(key:String):
	var w=World.new()
	w.start(123,[0,1,2],[0,0,0,0])
	Cases.preset(w,key)
	return w
func tick(w,n:int):
	for i in n: w.advance(1./60,{})
func _initialize():
	call_deferred("run")
func run():
	var w=scene("guns")
	var f=w.field
	var d=w.s.field
	w.crowd.units.clear()
	for i in 9:
		f.equip(i)
		f.spawn(w.s.player+Vector2(85,0),8,false)
		d.freeze=true
		w.s.ammo=f.mag()
		w.s.face=0.
		w.s.cd=0.
		var enemy=w.crowd.units.back()
		w.advance(1./60,{"fire":true,"aim":w.iso(Vector2(85,0))-Vector2(0,54)})
		tick(w,55)
		check(enemy.hp<3000 and d.weapon==i,"weapon "+str(i))
		w.crowd.units.clear()
		if i<6:
			var ammo=f.reserve()+w.s.ammo
			for j in w.cfg.ammo.size(): f.swap_ammo()
			check(ammo==f.reserve()+w.s.ammo,"ammo conservation "+str(i))
			f.modify(0)
			for j in range(1,5): f.modify(j)
			check(d.level[i]==1 and f.mag()>0 and d.mods[i].count(true)==4,"gear")
	check(f.special() and not f.special(),"cooldown")
	for key in w.cfg.mutations:
		for i in 10: f.engrave(key)
		check(is_equal_approx(f.mut(key),float(w.cfg.mutations[key].to[0])) and not f.engrave(key),"mutation "+key)
	w.s.hp=35
	w.s.stamina=0
	tick(w,63)
	check(w.s.hp>35 and w.s.stamina>0,"recovery")
	w=scene("search")
	f=w.field
	check(f.house_action(0,0),"start search")
	w.s.player.x+=55
	tick(w,1)
	check(f.d.task.is_empty() and not f.d.houses[0].looted,"cancel search")
	f.house_action(0,0)
	tick(w,154)
	check(f.d.houses[0].looted and not f.house_action(0,0),"one search")
	check(f.house_action(0,2) and f.d.houses[0].citizens==0,"evict")
	check(f.house_action(0,4) and not w.core().is_empty(),"occupy")
	f.house_action(0,1)
	var hp=w.s.hp
	f.mob_attack({"kind":0})
	check(w.s.hp==hp and f.d.houses[0].hp<1000,"shelter")
	f.damage_house(f.d.houses[0],1100)
	check(f.d.inside==-1 and w.core().is_empty() and not w.blocked(f.d.houses[0].p),"ruin")
	w=scene("bank")
	f=w.field
	f.house_action(3,0)
	tick(w,155)
	check(f.d.bounty==2,"bounty")
	f.house_action(3,1)
	tick(w,565)
	check(f.d.bounty==0,"hide from alarm")
	w=scene("station")
	check(w.field.house_action(7,7) and w.s.field.grid,"grid")
	w=scene("fuelshop")
	check(w.field.house_action(4,6) and w.s.field.fuel==530,"fuel trade")
	w=scene("fuel")
	f=w.field
	f.vehicle(1)
	f.vehicle(2)
	f.vehicle(3)
	f.vehicle(0)
	w.advance(1./60,{"move":Vector2.RIGHT})
	check(f.d.cars[0].fuel>0 and f.d.cars[0].hp>50 and f.d.warehouse[1]>0,"car repair and unload")
	for i in w.cfg.cars.size():
		# One vehicle at a time. W supplies throttle, D only steers.
		f.d.cars.clear()
		f.add_car(i,Vector2(0,300))
		f.d.riding=f.d.cars.size()-1
		w.s.player=Vector2(0,300)
		w.s.vel=Vector2.ZERO
		w.advance(1./60,{"move":Vector2.UP})
		check(w.s.player!=Vector2(0,300) and f.d.cars.back().fuel<80,"car "+str(i))
	w=scene("short")
	tick(w,250)
	check(w.s.field.orders[0].elapsed==0 and w.s.field.orders[0].state=="缺料","pause when unfunded")
	w.s.field.parts=60
	tick(w,240)
	check(w.s.field.warehouse[2]>0,"automatic resume")
	w=scene("power")
	tick(w,80)
	check(w.s.field.orders[0].state=="缺电","blackout")
	Cases.structure(w,11,Vector2(0,-172))
	tick(w,260)
	check(w.s.field.warehouse[2]>0,"powered")
	w=scene("craft")
	for i in 6: check(w.field.enqueue(i,2),"order "+str(i))
	tick(w,810)
	check(w.s.field.orders.is_empty() and w.s.field.warehouse[0]==60 and w.s.field.serum==12,"all recipes")
	w=scene("gunsentry")
	check(w.s.buildings[1].get("staffed",false)==false,"unmanned")
	w.damage_building(w.s.buildings[2],500)
	var stock=w.s.supply
	tick(w,20)
	check(w.s.supply==stock,"operator required for heavy gun")
	w.field.order([0],7,w.s.player)
	tick(w,140)
	check(w.s.buildings[1].staffed and w.s.supply<stock,"operator")
	w=scene("orders")
	f=w.field
	f.order([0,1],8,w.s.player)
	check(f.d.members[0].shelter>=0 and f.d.members[1].job==8,"garrison")
	f.order([0,1],5,w.s.player)
	check(f.d.members[0].shelter<0 and f.d.members[1].job==5,"release")
	var before:Vector2=f.d.members[0].p
	check(f.order([0],9,w.s.player+Vector2(60,0)),"remote driver order")
	tick(w,30)
	check(f.d.members[0].job==6 and f.d.members[0].p!=before and f.d.cars.back().fuel==80.,"walking to driver seat")
	tick(w,210)
	check(f.d.members[0].job==9 and f.d.cars.back().fuel<80,"driver")
	w=scene("artillery")
	check(w.field.support(0,w.crowd.units[0].p) and not w.field.support(0,w.s.player),"artillery")
	tick(w,125)
	check(w.s.kills>0 and w.s.field.shells==89,"blast")
	w=scene("gridtest")
	var count=w.field.grid.size()
	w.field.dismantle(1)
	check(w.field.grid.size()<count,"tower disconnect")
	w=scene("relay")
	var station=w.s.field.stations[2]
	Cases.place(w,station.p)
	check(w.field.operate_station(2,0) and station.state==1,"online")
	check(w.field.operate_station(2,1) and station.state==0,"down")
	tick(w,1224)
	check(station.state==1 and w.s.field.news.size()>=3,"restoration")
	check(w.field.operate_station(2,2) and station.state<0 and not w.field.operate_station(2,0),"station removed")
	w=scene("snap")
	check(w.build(9,Vector2(-77,428)),"snap")
	check(w.s.buildings.back().p.distance_to(w.s.buildings[1].p)==87,"snapped length")
	w=scene("dodge")
	w.field.dodge(Vector2.RIGHT)
	w.hurt(20)
	check(w.s.field.slow>0 and w.s.hp==100,"dodge")
	w=scene("tiers")
	check(w.crowd.units.size()==9,"tiers")
	w.s.field.freeze=false
	tick(w,120)
	check(w.crowd.units.any(func(u):return u.get("phase",0)>0),"invader skill cycle")
	w=scene("save")
	var save=w.snapshot()
	var restored=World.new()
	restored.restore(save)
	tick(w,61)
	tick(restored,61)
	check(w.s==restored.s,"restore scenario")
	var db=Profile.new()
	check(db.open("normal","user://qa_trade/"+str(Time.get_ticks_usec())),"trade open")
	db.data.dna=["柳03"]
	db.data.points=2000
	for i in 8: check(db.trade("buy",i,w.cfg),"buy "+str(i))
	for i in 10: check(db.trade("tree",0,w.cfg),"gun upgrade")
	check(db.trade("hire",0,w.cfg) and db.trade("body",0,w.cfg) and db.trade("sell",1,w.cfg),"other trade")
	w=World.new()
	check(db.start(w,[6,7],[0,0,0,0]) and w.field.d.members[0].name=="柳03" and w.s.hp==102,"permanent")
	app=preload("res://check.gd").new()
	app.test_root="user://regression_f/"
	app.profile_root="user://regression_f/test"
	root.add_child(app)
	app.set_physics_process(false)
	app.view.muted=true
	for i in 48:
		app.group_id=0
		app.pick=0
		app.start_case()
		app.go("tools")
		if i==37: app.tool(36)
		app.action("test",i)
		for j in 2: app._physics_process(1./60)
		check(app.page!="error","test cmd "+str(i))
	for group in [4,5,6,7]:
		app.group_id=group
		app.pick=4
		app.start_case()
		check(app.page!="error","open")
	app.group_id=3
	app.pick=5
	app.start_case()
	app.go("city")
	app.action("weather",2)
	app.action("select_site",0)
	app.action("operate",1)
	check(app.sim.s.field.weather==2 and app.sim.s.field.stations[0].state==0,"weather and sabotage")
	app.go("desk")
	app.start_case(true)
	check(app.page=="play" and app.sim.s.field.stations[0].state==0 and app.sim.s.field.weather==2,"continue qa")
	w=scene("optics")
	for j in [1,2,3,4]:
		check(w.field.fit_scope(j) and w.s.field.scopes[1]==j,"mount "+str(j))
	w.field.equip(8)
	check(not w.field.fit_scope(2),"no melee scope")
	var optics=World.new()
	optics.restore(w.snapshot())
	optics.field.equip(1)
	check(optics.s.field.scopes[1]==4,"save scope")
	w=scene("fortify")
	check(w.field.fortify(1) and w.field.fortify(1),"upgrade twice")
	check(w.s.buildings[1].max==320 and w.s.field.warehouse[1]==45,"upgrade cost")
	for step in range(3,6):check(w.field.fortify(1) and w.s.buildings[1].up==step,"fortify "+str(step))
	check(w.s.field.warehouse[1]==0 and w.s.buildings[1].max==560,"max upgrade cost")
	w.s.field.free=true
	check(not w.field.fortify(1),"max upgrade enforced")
	w=scene("siphon")
	check(w.field.vehicle(5) and w.s.field.fuel==30 and w.s.field.cars[0].fuel==50,"siphon")
	check(w.field.vehicle(1) and w.s.field.fuel==0 and w.s.field.cars[0].fuel==80,"refuel")
	w=scene("rations")
	tick(w,744)
	check(w.s.field.members[2].get("left",false) and w.s.workers==2 and w.s.field.warehouse[2]==0 and w.actor().bag[2]==0,"rations")
	w=scene("loadout")
	var hp_before_vest=w.s.field.members[0].hp
	check(w.field.outfit(0,0) and w.s.field.weapon!=1 and not 1 in w.s.field.guns,"handoff")
	check(w.field.outfit(0,1) and w.s.field.members[0].hp==hp_before_vest+40 and w.s.field.armor==0,"give vest")
	check(w.field.outfit(0,2) and 1 in w.s.field.guns and w.s.field.armor==100 and w.s.field.members[0].hp==hp_before_vest,"return gear")
	w.field.equip(1)
	w.field.outfit(0,0)
	w.field.outfit(0,1)
	check(w.field.outfit(0,3) and w.s.drops.size()==1,"release gear")
	w.s.player=w.s.field.members[0].p
	tick(w,2)
	check(w.s.field.armor==100 and 1 in w.s.field.guns and w.s.drops.size()==0,"recover dropped gear")
	app.group_id=9
	app.pick=3
	app.start_case()
	app.action("move_item",0)
	check(app.sim.s.field.warehouse[0]==120 and app.sim.field.storage_left()==0,"capacity")
	app.action("extend_store")
	app.action("move_item",0)
	check(app.sim.s.field.warehouse[0]==121 and app.sim.field.storage_left()==114,"extension")
	app.go("desk")
	app.action("legacy")
	app.filter_legacy("399")
	check(app.legacy.size()==399 and app.subset.size()==1 and app.note_id()=="classic_399","classic search")
	app.action("related",55)
	check(app.page=="desk" and app.entry()[0]=="optics" and app.note_id()=="optics","related case")
	preload("res://tests/r2_suite.gd").new().run(self)
	preload("res://tests/ui_suite.gd").new().run(self)
	preload("res://tests/follow_suite.gd").new().run(self)
	preload("res://tests/depth_suite.gd").new().run(self)
	var vehicles=preload("res://tests/vehicle_suite.gd").new()
	await vehicles.run(root)
	total+=vehicles.checks
	failed+=vehicles.fails
	print("systems ",total," failures ",failed)
	quit(1 if failed else 0)
