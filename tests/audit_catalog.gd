extends "res://tests/audit_base.gd"
const Catalog=preload("res://catalog.gd")
const World=preload("res://world.gd")
const Profile=preload("res://progress.gd")
var checks=0
var failures=0
func test(ok,label):
	checks+=1
	if not ok:
		push_error(label)
		failures+=1
func city(c):
	var w=World.new()
	w.cfg=c
	return w
func _initialize():
	var live=Catalog.rules()
	print("Live content ",live.items.size()," items / ",live.guns.size()," weapons")
	var pack=JSON.parse_string(FileAccess.get_file_as_string("res://data/content_demo.json"))
	var base=Catalog.build({})
	var c=Catalog.build(pack)
	test(c.items.size()==8 and c.guns.size()==12 and c.mods.size()==5,"additions")
	for malformed in [{"items":[{}]},{"items":[{"id":"wood","name":"dup","stack":1,"sell":2}]},{"weapons":[{"id":"broken","name":"bad","template":"missing"}]},{"items":[{"id":"zero","name":"bad","stack":0,"sell":1}]},{"slots":false}]:
		test(Catalog.build(malformed).is_empty(),"invalid catalog")
	var old=city(base)
	old.start(364,[0],[11,4,3,2])
	old.field.arm()
	old.s.field.warehouse[3]=987
	var legacy=old.snapshot()
	legacy.erase("catalog")
	legacy.state.field.erase("worn")
	var w=city(c)
	w.restore(legacy)
	test(w.s.field.slots==[1,0,-1] and w.s.field.warehouse==[0,0,0,987,0,0,0,0],"legacy inventory")
	test(w.s.field.clip.size()==12 and w.s.field.mods[11].size()==5 and w.s.field.reserve[11].size()==4,"legacy weapons")
	w.field.arm()
	var d=w.s.field
	test(w.field.assign_slot(2,9) and w.field.model(9)==3,"new weapon in third slot")
	test(w.field.modify(5) and w.field.fit_scope(5) and w.field.modify(0),"extended attachments")
	test(w.field.special() and d.times[9].special>0.,"ability")
	test(w.item(5) and w.item(6) and is_equal_approx(w.field.gear_stat("speed"),.12),"independent gear slots")
	test(w.actor().bag[5]==0 and w.item(5) and w.actor().bag[5]==1 and w.item(5),"unequip")
	w.s.hp=5
	test(w.item(4) and w.s.hp>5,"medicine")
	test(w.field.equip(10) and w.field.reserve()==20,"shared reserve")
	w.field.supply(5)
	test(w.actor().bag[7]==25 and w.field.equip(9) and w.s.ammo==18 and d.buff>0,"independent state")
	w.field.swap_ammo()
	w.field.swap_ammo()
	w.field.swap_ammo()
	w.s.ammo=11
	w.field.shot(Vector2.RIGHT*260,false)
	test(d.rounds.back().type==3 and d.rounds.back().gun==9 and w.s.ammo==10,"projectile")
	d.orders.append({"gun":9,"ammo":3,"elapsed":1.,"count":3,"id":3})
	w.s.drops.append({"handoff":10,"xp":0,"p":Vector2.ZERO})
	d.warehouse[7]=500003
	w.field.recruit(w.s.player)
	d.members.back().gun=11
	d.members.back().goods=w.actor().bag.duplicate()
	for section in ["items","weapons"]:
		pack[section].reverse()
	for section in ["mods","ammo","scopes"]:
		pack[section].push_front({"id":"new","name":"first"})
	pack.slots.push_front("new_slot")
	var c2=Catalog.build(pack)
	var copy=city(c2)
	copy.restore(w.snapshot())
	var b=copy.s.field
	test(copy.s.ammo==10 and b.weapon==11 and b.fired_id==11 and b.slots[3]==11 and b.active_slot==3,"equipped weapon survived reordering")
	test(b.level[11]==1 and b.mods[11][5] and b.scopes[11]==6 and b.types[11]==4 and b.times[11].special>0,"mods / scope / type / timers")
	test(b.rounds.back().gun==11 and b.rounds.back().type==4 and b.orders.back().gun==11 and b.orders.back().ammo==4,"projectiles and queued crafting")
	test(b.warehouse[4]==500003 and b.members.back().gun==9 and b.members.back().goods[4]==25 and copy.actor().bag[4]==25,"warehouse and NPC")
	test(copy.item(6) and copy.actor().bag[6]==1 and not b.worn.has("feet"),"gear after reordering")
	test(not Catalog.compatible(base,c.ids),"missing dependency")
	for mode in ["normal","hardcore"]:
		var path="user://catalog_checks/"+str(Time.get_ticks_usec())
		var db=Profile.new()
		db.catalog=c
		test(db.open(mode,path),"open "+mode)
		db.data.points=400
		test(db.trade("buy_item",4,c) and db.trade("buy_item",5,c) and db.trade("sell",5,c),"commerce")
		var cargo=Catalog.goods(c)
		cargo[4]=3
		var a=city(c)
		test(db.start(a,[1],cargo) and a.actor().bag[4]==3,"deploy")
		test(db.save(a,true)==(mode=="normal"),"manual save")
		a.field.grid.append({"p":a.s.player,"r":500.,"factor":1.})
		test(a.project(cargo) and a.actor().bag[4]==0 and db.save(a),"project")
		var db2=Profile.new()
		db2.catalog=c2
		test(db2.open(mode,path) and db2.data.stock[7]==3,"reopen")
		var restored=city(c2)
		restored.restore(db2.data.active)
		test(restored.s.pad.goods[7]==3,"pad after migration")
		restored.finish("extract")
		test(db2.seal(restored),"seal")
		test(not db.open(mode,path),"cannot silently downgrade")
		var reordered=pack.duplicate(true)
		reordered.items.reverse()
		db.catalog=Catalog.build(reordered)
		test(db.open(mode,path) and db.data.pending.cargo[4]==3,"pending")
		cargo[4]=1
		test(db.settle(cargo,c.sell) and db.data.stock[4]==5,"settle")
		var missing=Profile.new()
		missing.catalog=base
		test(not missing.open(mode,path),"refuse incomplete catalog")
	var many={"items":[],"weapons":[],"mods":[],"scopes":[],"ammo":[],"slots":[]}
	for i in 128:
		var id="more_"+str(i)
		many.items.append({"id":id,"name":id,"stack":100,"sell":3})
		many.weapons.append({"id":id,"name":id,"template":"pistol"})
		for section in ["mods","scopes","ammo"]: many[section].append({"id":id,"name":id})
		many.slots.append(id)
	var big=city(Catalog.build(many))
	big.start(1,[1],[])
	big.field.arm()
	test(big.actor().bag[131]==100 and big.field.assign_slot(129,136) and big.field.modify(132) and big.field.fit_scope(132),"128 extra per category")
	big.s.field.types[136]=130
	big.field.shot(Vector2.RIGHT*240,false)
	test(big.s.field.rounds.back().type==130,"large catalog shot")
	print("CATALOG checks ",checks," failures ",failures)
	quit(failures)

