extends SceneTree
## Exercise actual pickup, fabrication, storage, consumable, profile and projection paths.
const World=preload("res://world.gd")
const Cases=preload("res://cases.gd")
const Profile=preload("res://progress.gd")
const Stock=preload("res://supply/resources.gd")
const Factory=preload("res://supply/production.gd")
var checks:=0
var errors:=0
var w=World.new()
var f
var a
var c
var d
func expect(test:bool,what:String):
	checks+=1
	if not test:
		if errors<20:push_error(what)
		errors+=1

func _initialize():
	w.start(333,[0],[0,0,0,0])
	f=w.field
	a=w.actor()
	d=w.s.field
	c=w.cfg
	Cases.camp(w)
	w.s.player=w.core().p+Vector2.UP*73
	Cases.stations(w)
	Cases.structure(w,3,Vector2.RIGHT*140.)
	d.grid=true
	d.free=false
	f.power_grid(0.)
	reachability()
	fabricate()
	weapons()
	inventory()
	trading()
	print("SUPPLY_CYCLE checks=",checks," errors=",errors," items=",c.items.size()," recipes=",c.plans.size())
	quit(int(errors>0))

func reachability():
	var known:Dictionary={0:true,1:true,2:true,3:true}
	for k in c.crate_pool:known[k]=true
	for drop in c.drops:
		expect(drop.chance>0 and drop.maximum>=drop.minimum and drop.minimum>0,"drop "+drop.id)
		if drop.chance>0:known[c.index.items[drop.item]]=true
	var previous:=-1
	while previous!=known.size():
		previous=known.size()
		for j in c.outputs:
			var ready:=true
			for i in c.ingredients.get(j,{}):
				if not known.has(i):ready=false
			if ready:known[c.outputs[j].item]=true
	for i in c.items.size():
		var row=c.goods[i]
		expect(known.has(i),"no field source for "+row.id)
		expect(c.origins[i].size()>0 and Factory.item_hint(f,i).contains(row.name),"missing source "+row.id)
		expect(not row.has("buy") or row.buy>=c.stack[i]*c.sell[i],"instant arbitrage "+row.id)
		if row.get("effect","")=="" and i>=4:
			expect(c.used_by.has(i) and row.get("salvage",0)>0,"unused material "+row.id)
	for j in c.guns.size():
		if not f.uses_ammo(j):
			expect(Factory.output(f,3,j,0)==["",0] and f.reserve_for(j)==0,"no ammunition output "+c.guns[j].key)
			continue
		for t in (c.ammo.size() if f.is_firearm(j) else 1):
			var out:=Factory.output(f,3,j,t)
			var old_type=d.types[j]
			d.types[j]=t
			var before=f.reserve_for(j)
			var task={"id":3,"gun":j,"ammo":t}
			d.parts=5
			Factory.finish_batch(f,task,out)
			if out[0] is int or out[0] is float:Stock.move(w,int(out[0]),false,int(out[1]))
			expect(f.reserve_for(j)==before+out[1],"incompatible cartridge "+str([j,t,out]))
			d.types[j]=old_type

func fabricate():
	for i in c.plans.size():
		d.warehouse.fill(0)
		a.bag.fill(0)
		d.armor=0.
		d.energy=0.
		d.parts=c.plans[i][3]
		var before=d.duplicate(false)
		var inputs=c.ingredients.get(i,{})
		for j in inputs:d.warehouse[j]=inputs[j]
		var output=Factory.output(f,i,d.weapon,d.types[d.weapon])
		expect(Factory.recipe_hint(f,i,d.weapon,d.types[d.weapon],2).contains("2 批"),"recipe hint "+str(i))
		expect(f.enqueue(i,1) and d.orders.size()==1,"queue "+str(i))
		f.industry(c.plans[i][2]+.01)
		expect(d.orders.is_empty() and d.parts==0,"completion "+str(i)+str(d.orders))
		for j in inputs:expect(d.warehouse[j]==0,"input removed "+str(i))
		var at=output[0]
		if at is int or at is float:expect(d.warehouse[int(at)]==output[1],"warehouse output "+str(i))
		elif at=="reserve":expect(f.reserve()>=output[1],"reserve output")
		else:expect(d[at]==before[at]+output[1],"direct output "+str(i))
	var id=c.index.recipes.make_cells
	var wire=c.index.items.wire
	var cells=c.index.items.cells
	var pos=w.s.player
	d.warehouse.fill(0)
	d.parts=9
	w.s.player+=Vector2.ONE*900
	a.bag[wire]=1
	expect(not f.enqueue(id,0) and f.enqueue(id,2),"positive batch count")
	f.industry(8.)
	expect(d.orders[0].state=="原料未入库" and a.bag[wire]==1,"no remote bag access")
	w.s.player=pos
	d.power=0
	f.industry(8.)
	expect(d.orders[0].state=="缺电" and d.parts==9,"power pause")
	f.power_grid(0.)
	var site=f.base_nodes.filter(func(b):return b.kind=="converter")[0]
	site.hp=0.
	f.power_grid(0.)
	f.industry(8.)
	expect(d.orders[0].state=="缺工作台","broken site")
	site.hp=site.max
	f.power_grid(0.)
	d.warehouse[0]=f.capacity()-2
	f.industry(8.)
	expect(d.orders[0].state=="满仓" and d.parts==9,"no output overflow")
	expect(Stock.deposit_materials(w)==1 and a.bag[wire]==0,"bulk transfer")
	d.warehouse[0]-=1
	f.industry(c.plans[id][2]+.01)
	expect(d.warehouse[cells]==3 and f.storage_left()==0 and d.parts==5,"net volume frees input space")
	f.industry(4.)
	expect(d.orders[0].state.begins_with("缺") and d.parts==5 and d.orders[0].count==1,"next batch suspended")
	d.warehouse[0]-=10
	d.warehouse[wire]=1
	expect(f.enqueue(id,1),"second competing order")
	f.industry(1.)
	expect(d.orders[1].state=="排队","one site one active order")
	Cases.structure(w,17,Vector2(160.,0.))
	f.power_grid(0.)
	f.industry(c.plans[id][2])
	expect(d.orders.size()==1 and d.warehouse[cells]==6 and d.warehouse[wire]==0 and d.parts==1,"two machines one ingredient")
	d.orders.clear()
	d.armor=100.
	d.energy=f.energy_limit()
	d.parts=10
	f.enqueue(0,1)
	f.enqueue(4,1)
	f.industry(20.)
	expect(d.parts==10 and d.orders.size()==2,"full resource pools pause")
	d.orders.clear()
	for j in c.index.items.values():
		if Stock.group(c.goods[j])!=2: continue
		a.bag[j]=1
	d.warehouse.fill(0)
	var n=Stock.deposit_materials(w)
	expect(a.bag[1]==1 and n==f.used_space() and n>=12 and Stock.deposit_materials(w)==0,"keep building supplies")
	expect(Stock.move(w,wire,false,-1)==0 and Stock.move(w,-1,true,1)==0,"invalid moves")
	expect(Stock.move(w,c.index.items.fabric,false,25)==1 and Stock.salvage(w,c.index.items.fabric) and d.parts==11,"salvage into usable currency")

func inventory():
	var id=c.index.items.salve
	w.s.hp=w.life()
	a.bag.fill(0)
	a.bag[id]=2
	a.bag[3]=1
	expect(not w.item(id) and a.bag[id]==2 and d.recovery.is_empty(),"full health protected")
	w.s.hp=18.
	expect(w.item(id) and w.s.hp==34. and a.bag[id]==1,"immediate dose")
	expect(not w.item(3) and a.bag[3]==1,"shared lockout")
	Stock.tick(w,2.)
	expect(is_equal_approx(w.s.hp,42.),"timed healing")
	var snap=w.snapshot()
	var fresh=World.new()
	fresh.restore(snap)
	expect(not fresh.item(3) and fresh.s.field.recovery.size()==1,"load mid dose")
	Stock.tick(fresh,8.)
	fresh.s.time+=9.
	expect(is_equal_approx(fresh.s.hp,70.) and fresh.s.field.recovery.is_empty() and fresh.item(3),"finite recovery after load")
	snap.state.field.erase("recovery")
	snap.state.field.erase("supply_ready")
	fresh.restore(snap)
	expect(fresh.s.field.recovery.is_empty() and fresh.item(3),"pre-dose save")
	for i in c.items.size():
		var row=c.goods[i]
		if row.get("effect","")=="gear":
			a.bag[i]=2
			expect(w.item(i) and d.worn[row.slot]==row.id and a.bag[i]==1,"equip "+row.id)
			expect(Stock.salvage(w,i) and a.bag[i]==0 and not Stock.salvage(w,i) and d.worn[row.slot]==row.id,"salvage spare only "+row.id)
			expect(w.item(i) and a.bag[i]==1 and not d.worn.has(row.slot),"unequip "+row.id)
		if row.get("effect","")=="energy":
			d.energy=f.energy_limit()-1.
			a.bag[i]=1
			expect(not w.item(i) and a.bag[i]==1,"no partial energy loss")
			Stock.energy(f,9000.)
			expect(d.energy==f.energy_limit(),"energy cap")
	a.bag[0]=250
	f.grid=[{"p":w.s.player,"r":600.,"factor":1.}]
	d.forced_signal=1.
	w.s.combat=0.
	expect(w.project([180,0,0,0]),"signal slots")
	w.s.combat=1.
	w._transfer(.25)
	expect(w.s.pad.left==c.extraction and not w.s.pad.reason.is_empty(),"live signal capacity")
	w.cancel_pad()
	expect(w.s.boxes.back().goods[0]==180 and a.bag[0]==70,"cancel leaves cargo in field")

func trading():
	var root_dir="user://checks/supply_"+str(Time.get_ticks_usec())
	for mode in ["normal","hardcore"]:
		var db=Profile.new()
		var fresh=World.new()
		expect(db.open(mode,root_dir),"profile "+mode)
		db.data.points=500
		var cloth=int(c.index.items.fabric)
		expect(db.trade("buy_item",cloth,c),"buy "+mode)
		var pack=fresh.Catalog.goods(c)
		for x in [-1,.7,INF,NAN,"2",false]:
			pack[cloth]=x
			expect(not db.start(fresh,[0],pack) and db.data.active.is_empty(),"bad cargo")
		pack[cloth]=1
		expect(db.start(fresh,[0],pack),"start")
		fresh.field.grid=[{"p":fresh.s.player,"r":600.,"factor":1.}]
		for x in [-1,.7,INF,NAN,"2",false]:
			pack[cloth]=x
			expect(not fresh.project(pack) and fresh.actor().bag[cloth]==1,"bad projection")
		pack[cloth]=1
		expect(fresh.project(pack),"valid cargo")
		fresh.finish("gate")
		expect(db.seal(fresh) and db.data.pending.cargo[cloth]==0,"uncompleted projection not banked on win")
		expect(not db.settle(pack,c.sell),"cannot sell missing goods")
		pack[cloth]=0
		expect(db.settle(pack,c.sell) and db.data.gate_marks==1 and db.data.awards==1,"separate victory reward")
		pack[cloth]=2
		expect(db.start(fresh,[0],pack),"re-entry")
		fresh.field.grid=[{"p":fresh.s.player,"r":600.,"factor":1.}]
		expect(fresh.project(pack),"paid projection")
		fresh.s.pad.left=0.
		fresh.finish("extract")
		expect(db.seal(fresh) and db.data.pending.cargo[cloth]==2,"extracted")
		var wrong=c.sell.duplicate()
		wrong[cloth]+=50
		expect(not db.settle(pack,wrong),"stale prices")
		pack[cloth]=.5
		expect(not db.settle(pack,c.sell),"fractional sale denied")
		pack[cloth]=1
		var before=db.data.points
		expect(db.settle(pack,c.sell) and db.data.points==before+c.sell[cloth] and db.data.stock[cloth]==c.stack[cloth]-2,"sell one, keep one")
		expect(not db.settle(pack,c.sell),"no duplicate payment")

func weapons():
	var totals=[0,0,0]
	for i in c.guns.size():
		var gun=c.guns[i]
		if gun.has("owner"):
			d.guns.erase(i)
			var held=d.parts
			expect(not Factory.gunsmith(f,i,0) and d.parts==held and i not in d.guns,"assigned weapon "+gun.key)
			continue
		var input=c.arm_inputs.get(i,{})
		var tier=Factory.grade(c,input)
		totals[tier]+=1
		if gun.key in ["pistol","smg","shotgun","rifle","grenade","melee"]:expect(input.is_empty(),"entry guns "+gun.key)
		a.bag.fill(0)
		d.warehouse.fill(0)
		d.guns.erase(i)
		for j in d.slots.size():
			if d.slots[j]==i:d.slots[j]=-1
		d.parts=gun.cost
		if input.size()>0:
			var required=input.keys().back()
			for j in input:d.warehouse[j]=input[j]
			d.warehouse[required]-=1
			var before=d.warehouse.duplicate()
			expect(not Factory.gunsmith(f,i,0) and d.parts==gun.cost and before==d.warehouse and i not in d.guns,"missing last ingredient "+gun.key)
			a.bag[required]=1
		expect(Factory.gunsmith(f,i,0) and d.parts==0 and i in d.guns and d.weapon==i,"craft "+gun.key)
		for j in input:expect(d.warehouse[j]+a.bag[j]==0,"exact input debit "+gun.key)
		expect(Factory.gunsmith(f,i,0) and d.parts==0,"equip without repeat debit "+gun.key)
		expect(Factory.gun_hint(f,i).contains(Factory.TIER[tier]),"tier label "+gun.key)
		if i==c.index.weapons.night_array:
			var old=w.s.player
			w.s.player+=Vector2.ONE*900.
			d.guns.erase(i)
			d.slots[0]=-1
			d.parts=gun.cost
			for j in input:d.warehouse[j]=input[j]
			expect(not Factory.gunsmith(f,i,0),"no distant withdrawal")
			w.s.player=old
			expect(Factory.gunsmith(f,i,0),"nearby components accessible")
	expect(totals==[12,13,8],"weapon progression "+str(totals))
	var counts=[0,0,0]
	for i in c.plans.size():counts[Factory.grade(c,c.ingredients.get(i,{}))]+=1
	expect(counts==[13,18,16],"recipe progression "+str(counts))
	for key in ["food","medkit","ammo","make_gauze","make_helmet","make_boots","make_rice","make_water"]:
		expect(not c.ingredients.has(c.index.recipes[key]),"no early dependency "+key)
