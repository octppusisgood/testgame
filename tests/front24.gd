extends SceneTree
const World=preload("res://world.gd")
var errors=0

func verify(ok:bool,label:String):
	if not ok:
		errors+=1
		printerr("FAIL: ", label)

func level(i:int):
	var w=World.new()
	w.configure(false,true)
	w.start(i,[0,1,2],[])
	return w

func seek(w,t):
	w.s.tick=roundi(60*t)
	w.s.time=w.s.tick/60.
	w._spawn()

func _initialize():
	var w=level(1)
	print("sites ",w.s.nests.map(func(n):return [n.title,n.zone,n.p])," guards ",w.crowd.units.size()," supplies ",w.s.boxes.size())
	verify(w.max_time==1440 and w.s.nests.size()==10 and not w.s.field.qa and not w.s.field.safe,"duration & rules")
	verify(not w.pedestrian_blocked(w.gate,40.) and not w.pedestrian_blocked(w.s.boss.p,20.),"gate")
	var nearest=1e6
	for i in range(1,16):
		if i>1: w=level(i)
		var pop={}
		for n in w.s.nests:
			verify(not w.pedestrian_blocked(n.p,24.) and n.p.distance_to(w.Front.SITES[n.id][1])<250.,n.title)
			pop[n.id]=0
		for b in w.s.boxes:
			verify(not w.pedestrian_blocked(b.p,24.) and b.p!=w.s.player,"box "+str(b.id))
		for u in w.crowd.units:
			pop[u.source]+=1
			nearest=minf(nearest,u.p.distance_to(w.s.player))
			verify(not u.raid and not w.pedestrian_blocked(u.p,23.) and u.p.distance_to(w.s.player)>=420.,"guard")
		for id in pop: verify(pop[id]>=4,"garrison "+str(id))
	print("nearest across 15 starts ",nearest)
	var counts=[]
	var last=0
	for sec in range(1,1440):
		seek(w,sec)
		if w.s.wave==last:continue
		last=w.s.wave
		var sent=w.crowd.units.filter(func(u):return u.raid)
		var row=w.Front.PLAN[last-1]
		verify(sec==row[0] and sent.size()==row[1].size()*row[2],"wave %d count %d"%[last,sent.size()])
		counts.append(sent.size())
		for u in sent: verify(u.source in row[1] and not w.pedestrian_blocked(u.p,23.) and u.p.distance_to(w.s.player)>=420.,"raid")
		w.crowd.units=w.crowd.units.filter(func(u):return not u.raid)
	verify(last==21 and w.Front.next_order(w.s).is_empty(),"timeline")
	print("scheduled ",counts)
	w.s.tick=86398
	w.advance(1./60.,{})
	verify(w.s.outcome=="","23:59")
	w.advance(1./60.,{})
	verify(w.s.outcome=="survive" and w.s.time==1440.,"24:00")
	w=level(22)
	w.field.deal(w.s.nests[0],200.)
	for sec in range(1,143):seek(w,sec)
	verify(w.s.wave==0 and w.s.order==1 and w.s.warning==1,"skip removed")
	var other=World.new()
	other.restore(w.snapshot())
	for item in [w,other]:
		seek(item,150)
		verify(item.front24 and item.s.wave==1 and item.gate==item.s.portal.p and item.s.nests.size()==9 and item.s.order==2,"save")
	verify(w.crowd.units.back().p==other.crowd.units.back().p,"rng")
	for n in w.s.nests.duplicate(): w.field.deal(n,180.)
	var initial=w.crowd.serial
	for sec in range(151,1440): seek(w,sec)
	verify(w.crowd.serial==initial,"all clear")
	w.gate_hit(2000.)
	w.advance(1./60.,{})
	verify(w.s.outcome=="gate" and w.s.boss.hp>0 and w.core().is_empty(),"portal")
	other.s.hp=0.
	other.advance(1./60.,{})
	verify(other.s.outcome=="dead","defeat")
	w=level(31)
	verify(w.project(w.Catalog.goods(w.cfg)),"start extraction")
	for j in 1810: w.advance(1./60.,{})
	verify(w.s.outcome=="extract","extraction")
	for long_mode in [false,true]:
		var old=World.new()
		old.configure(long_mode)
		old.start(1,[0],[])
		other.restore(old.snapshot())
		verify(not other.front24 and other.s.nests.size()==old.s.nests.size() and other.max_time==old.max_time and other.gate==old.gate,"legacy")
	print("FRONT24 failures=",errors)
	quit(int(errors>0))

