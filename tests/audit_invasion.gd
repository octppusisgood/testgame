extends "res://tests/audit_base.gd"
const World=preload("res://world.gd")
var total=0
var bad=0
func expect(ok,label):
	total+=1
	if not ok:
		push_error("FAIL "+str(label))
		bad+=1
func arena():
	var w=World.new()
	w.start(817,[],[0,0,0,0])
	w.s.player=Vector2(-1100,280)
	w.s.field.safe=true
	w.s.field.pause_spawn=true
	w.crowd.units.clear()
	return w
func _initialize():
	var w=arena()
	for spec in w.rift.book:
		var texture=load("res://rift/art/"+spec.sheet+".png")
		expect(texture is Texture2D and texture.get_width()>1000,"texture "+spec.name)
	var loc=w.s.player+Vector2(147,0)
	for i in 27:
		w=arena()
		w.rift.spawn(w,loc,i,false)
		var u=w.crowd.units.back()
		u.alert=99999.
		var spec=w.rift.book[i]
		expect(spec.level==u.tier+1 and spec.frames.size()==(1 if i<6 else 6),spec.name)
		for frame in 120: w.advance(1./60,{})
		if i<6: expect(not u.has("ability"),"basic")
		else: expect(u.phase>0,"ability "+spec.name)
		var copy=World.new()
		copy.restore(w.snapshot())
		for frame in 190:
			w.advance(1./60,{})
			copy.advance(1./60,{})
		expect(w.crowd.units==copy.crowd.units,"restored "+spec.name)
		if i>=18:
			expect(u.marks.size()==3,"anchors")
			if i>=24:
				var hp=u.hp
				w.crowd.hit(u,1e6,w)
				expect(u.hp==hp and spec.origin=="本体穿门","seal")
			for n in w.rift.ORDER[i%3]:
				w.s.player=u.marks[n]
				if i==25 and u.done==1:
					u.cast=0.
					expect(not w.rift.interact(w),"wait for overlap")
					u.cast=.8
				if i==26 and u.done==1:
					expect(not w.rift.interact(w),"moving pan")
					w.s.vel=Vector2.RIGHT*100
				else: w.s.vel=Vector2.ZERO
				expect(w.rift.interact(w),"mark "+spec.name)
			if i>=24:
				w.s.player=u.p
				w.s.field.parts=0
				expect(not w.rift.interact(w) and u.open<=0,"insufficient")
				w.s.field.parts=4
				expect(w.rift.interact(w) and w.s.field.parts==0 and u.open>0,"tool")
			if u.tier==6: expect(u.growth==0,"clear")
			else: expect(u.open>0,"window")
		w.crowd.hit(u,1e6,w)
		expect(u.hp<=0,"kill")
	for i in range(12,18):
		w=arena()
		w.rift.spawn(w,loc,i,false)
		var u=w.crowd.units[0]
		for j in 7: w.rift.spawn(w,loc+Vector2(20,20),j%3,false)
		for k in 500:
			w.s.time+=.05
			w.rift.feed(w,u,.05)
		expect(u.growth==(3 if i<15 else 5),"cap")
	for i in [21,22,23,24,25,26]:
		w=arena()
		w.rift.spawn(w,loc,i,false)
		var u=w.crowd.units[0]
		var hp=u.hp
		w.s.time=3600.
		w.rift.grow(w,u)
		expect(u.hp>hp and u.growth==40,"infinite")
		if i<24:
			w.crowd.hit(u,1e6,w)
			expect(u.hp<=0,"bypass")
	w=arena()
	var n=w.s.nests[0]
	for sample in [[2,1],[6,0],[7,2]]:
		n.p=w.s.field.houses[sample[0]].p
		w.rift.district(w,n)
		w.rift.emit(w,n,loc,false,6)
		var u=w.crowd.units.back()
		expect(u.species==20 and u.skin==sample[1],"district")
	w.s.field.pause_spawn=false
	w.s.nests.clear()
	w.crowd.units.clear()
	w.s.next_wave=0.
	w._spawn()
	expect(w.crowd.units.is_empty(),"no respawn")
	for long_game in [true,false]:
		w=World.new()
		w.configure(long_game)
		w.start(111,[],[0,0,0,0])
		for rank in 9:
			w.crowd.units.clear()
			w.s.time=w.max_time*[0.,.03,.06,.12,.21,.34,.48,.66,.91][rank]
			w.s.next_wave=w.s.time
			w._spawn()
			expect(w.crowd.units.any(func(u): return u.tier==rank),"wave "+str(rank))
			expect(w.crowd.units.all(func(u):return u.tier<8 or w.rift.book[u.species].origin=="本体穿门"),"direct")
	print("INVASION ",total," checks  ",bad," failures")
	quit(1 if bad else 0)

