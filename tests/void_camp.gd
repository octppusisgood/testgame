extends SceneTree
const Growth=preload("res://camp/imprint.gd")
const Cases=preload("res://cases.gd")
var checks:=0
var errors:=0
func expect(ok:bool,desc:String):
	checks+=1
	if not ok:
		if errors<10:push_error(desc)
		errors+=1
func _initialize():
	var w=preload("res://world.gd").new()
	w.start(304,[0,1,2],[0,0,0,0])
	var f=w.field
	var s=w.s
	var d=s.field
	d.radius=600.
	d.fuel=200.
	d.energy=0.
	s.player=Vector2(-130,300)
	var near=[]
	for i in w.cfg.builds.size():
		var b=Cases.structure(w,i,Vector2.from_angle(.745*i)*130. if i else Vector2.ZERO)
		near.append(b)
		expect(Growth.phase(b)==0 and Growth.EFFECT.has(b.kind),"old format / "+b.kind)
	d.energy=95.
	d.warehouse[1]=24*5*15
	for i in near.size():
		var b=near[i]
		var hp:float=b.max
		b.hp-=7
		for lv in 3:
			expect(Growth.level(b)==lv and not Growth.unlocked(b) and not Growth.add(b,900) and Growth.cost(b,d.energy)==0,"locked "+str(lv))
			expect(not Growth.transfer(f,i) and d.energy==95.,"no transfer")
			expect(f.fortify(i),"upgrade "+str(lv))
		expect(b.hp==hp+233 and b.max==hp+240 and Growth.unlocked(b),"kept damage")
		expect(not b.has("imprint"),"no early charge")
	var far=Cases.structure(w,2,Vector2(390,0))
	far.up=3
	var dead=Cases.structure(w,2,Vector2(20,0))
	dead.hp=0.
	dead.up=5
	d.energy=0.
	f.power_grid(0.)
	var old_power=d.power
	var old=w.snapshot()
	expect(not Growth.transfer(f,0) and not Growth.transfer(f,-1),"empty and invalid")
	for n in range(1,5):
		f.collect({"xp":int(Growth.Rules.rules.thresholds[n]-Growth.Rules.rules.thresholds[n-1])})
		for b in near:
			expect(Growth.phase(b)==n and is_equal_approx(Growth.bonus(b),1.+.05*n),"per-unit "+b.kind)
		expect(is_equal_approx(d.power,(old_power+30.)*(1.+n*.05)),"power "+str(n))
		expect(f.capacity()==250+n*5 and f.energy_limit()==roundi(999.*(1.+.05*n)),"capacity")
		expect(f.phase(1)==n,"weapon unaffected")
	expect(Growth.phase(far)==0 and Growth.phase(dead)==0,"no charge outside or destroyed")
	var balance=d.energy
	expect(not Growth.transfer(f,0) and not Growth.transfer(f,24) and not Growth.transfer(f,25) and d.energy==balance,"rejected transfer")
	expect(f.station_factor("gun")==1.2 and Growth.bonus(far)==1.,"same type separate")
	for i in [1,9]:
		var hp=near[i].hp
		w.damage_building(near[i],50.)
		expect(is_equal_approx(near[i].hp,hp-40),"reduction")
	for i in near.size():
		var b=near[i]
		for lv in [4,5]:
			expect(f.fortify(i) and b.up==lv and Growth.phase(b)==4 and b.imprint==1800,"independent upgrade")
	expect(d.warehouse[1]==0,"full materials")
	s.field.free=true
	for i in near.size():expect(not f.fortify(i),"max level")

	for i in 6:expect(f.enqueue(i,1),"queue")
	f.industry(.1)
	for task in d.orders:expect(is_equal_approx(task.elapsed,.12),"production "+str(task.id))
	s.field.stations[0].p=s.player
	s.field.stations[0].state=1
	f.power_grid(0.)
	expect(f.active_tower(near[4]) and is_equal_approx(near[4].r,648.),"coverage")
	for site in d.stations:site.state=0
	f.power_grid(0.)
	expect(not f.active_tower(near[4]),"cannot create disconnected signal")
	d.forced_signal=1.
	d.stations[0].state=1
	f.power_grid(0.)
	for i in 2:
		d.support_cd=0.
		expect(f.support(i,s.player) and is_equal_approx(d.blasts.back().damage,1.2*(148 if i==0 else 220)),"support damage")
	w.restore(w.snapshot())
	expect(Growth.phase(w.core())==4 and Growth.phase(w.s.buildings[24])==0 and w.field.capacity()==270,"save restore")
	w.restore(old)
	expect(Growth.phase(w.core())==0 and f.capacity()==250,"legacy restore")
	d=w.s.field
	d.energy=19.
	expect(Growth.transfer(f,0) and d.energy==7. and Growth.phase(w.core())==1,"manual threshold")
	expect(Growth.transfer(f,0) and d.energy==0. and w.core().imprint==95,"partial transfer")
	expect(Growth.phase(w.s.buildings[1])==0 and f.charge(1)==0,"no spill")
	f.dismantle(1)
	f.collect({"xp":5000})
	expect(Growth.phase(w.s.buildings[1])==0 and w.core().imprint==1800,"cap and dismantle")
	w.damage_building(w.core(),999999.)
	expect(w.core().is_empty() and f.capacity()==150 and f.energy_limit()==100,"lost core")
	var replacement=Cases.structure(w,0,Vector2.ZERO)
	f.power_grid(0.)
	expect(Growth.phase(replacement)==0 and Growth.phase(w.s.buildings[9])==4,"rebuild resets only destroyed unit")
	var legacy=w.snapshot()
	var base=legacy.state.buildings.back()
	base.up=2
	base.imprint=740
	w.restore(legacy)
	base=w.core()
	f.collect({"xp":91})
	expect(base.imprint==740 and Growth.phase(base)==0 and Growth.bonus(base)==1.,"dormant legacy")
	w.s.field.free=true
	expect(f.fortify(w.s.buildings.size()-1) and Growth.phase(base)==3 and base.imprint==740,"resume on unlock")
	f.collect({"xp":10})
	expect(base.imprint==750,"continue")
	for lv in [4,5]:
		expect(f.fortify(w.s.buildings.size()-1) and base.imprint==750 and Growth.phase(base)==3,"partial progress")
	w.restore(w.snapshot())
	expect(w.core().up==5 and w.core().imprint==750 and Growth.phase(w.core())==3,"persistence")
	print("CAMP_VOID checks=",checks," errors=",errors)
	quit(1 if errors else 0)

