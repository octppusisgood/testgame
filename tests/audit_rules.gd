extends "res://tests/audit_base.gd"
const World=preload("res://world.gd")
const Profile=preload("res://progress.gd")
const Skills=preload("res://talents.gd")
const DT=1.0/60
var errors=0
var total=0
func expect(ok:bool,title:String):
	total+=1
	if not ok:
		push_error(title)
		errors+=1

func new_run():
	var w=World.new()
	w.start(4,[0,1,2],[120,20,4,3])
	return w

func _initialize():
	var w=new_run()
	for c in ["quiet","normal","sprint","side","back"]:
		var st=new_run()
		for i in 35:
			st.advance(DT,{"move":Vector2.RIGHT,"quiet":c=="quiet","sprint":c=="sprint","aiming":c in ["side","back"],"aim":Vector2(0,210) if c=="side" else Vector2(-230 if c=="back" else 230,-54)})
		expect(st.s.motion=={"quiet":"sneak","normal":"walk","sprint":"run","side":"side","back":"back"}[c],c)
		print(c,"  ",st.s.motion," ",st.s.vel.length()," noise ",st.noise)
	var a=w.actor()
	var other=Skills.fresh([1],[0,0,0,0],5)
	Skills.grant(a,102)
	expect(Skills.roll(a,0,w.cfg) and a.options.size()==3 and a.options[0]!=a.options[1] and a.options[0]!=a.options[2] and a.options[1]!=a.options[2],"random")
	expect(other.credits==0 and other.options.is_empty(),"multiplayer")
	var w2=World.new()
	w2.restore(w.snapshot())
	expect(w2.actor().options==a.options and Skills.choose(a,1) and a.credits==1,"restore options")
	var core=Vector2(-130,300)
	for camp in 4:
		for boss in 2:
			w=new_run()
			if camp>0: expect(w.build(0,core),"build core")
			if camp==2 or camp==3: w.damage_building(w.core(),600)
			if camp==3: expect(w.build(0,core) and w.s.camp_level==1,"rebuild")
			if boss: w.s.boss.hp=0;w.s.boss.revive=.01
			w.gate_hit(500)
			w.advance(DT,{})
			expect(w.s.outcome=="gate" and w.s.boss.revive==0,"gate priority")
	w=new_run()
	var b=w.s.boss
	var origin=b.p
	w.gate_hit(100)
	w.advance(DT,{})
	expect(b.mode=="回防" and origin.distance_to(b.p)<7 and b.p.distance_to(w.gate)<origin.distance_to(w.gate),"return")
	w2.restore(w.snapshot())
	for i in 550:
		w.advance(DT,{})
		w2.advance(DT,{})
	expect(w.s.portal.hp>360 and w.s.boss.p==w2.s.boss.p,"regen & deterministic")
	b.hp=0
	b.revive=2
	var gh=w.s.portal.hp
	for i in 100: w.advance(DT,{})
	expect(w.s.portal.hp==gh and w.s.outcome=="","frozen")
	for i in 30:w.advance(DT,{})
	expect(b.hp>0 and w.s.portal.hp>gh,"revive")
	w=new_run()
	w.s.player=w.gate+Vector2(0,355)
	for i in 500:
		w.advance(DT,{"aim":w.iso(w.gate-w.s.player)-Vector2(0,60),"fire":true})
	print("direct attack ",w.s.outcome,"  hp ",w.s.hp," portal ",w.s.portal.hp," boss ",w.s.boss.hp)
	expect(w.s.outcome=="gate" and w.s.boss.hp>0,"real attack")
	w=new_run()
	w.s.nests.clear()
	w.crowd.units.clear()
	w.build(0,core)
	w.build(2,Vector2(5,115))
	w.s.player=Vector2(1010,1220)
	for i in 7: w.crowd.spawn(Vector2(0,715+15*i),0,true)
	for i in 900:w.advance(DT,{})
	print("offscreen supply ",w.s.supply," kills ",w.s.kills)
	expect(w.s.supply<50 and w.s.kills>0,"offscreen")
	w=new_run()
	w.s.nests.clear()
	w.crowd.units.clear()
	w.interact()
	w.build(0,core)
	w.build(3,Vector2(5,115))
	w.s.workers=1
	for i in 86401:w.advance(DT,{})
	print("survival ",w.s.outcome,"  food ",w.s.ration,"  hp ",w.s.hp)
	expect(w.s.outcome=="survive" and w.crowd.units.is_empty() and w.s.ration>0,"survival")
	w=new_run()
	w.s.player=Vector2(980,-530)
	expect(w.capacity()==6,"signal")
	w.s.combat=4
	expect(w.capacity()==3 and w.slots([31,0,0,0])==2,"combat capacity")
	expect(not w.project([91,0,0,0]) and w.project([31,0,0,0]),"slots")
	w.s.player=Vector2.ZERO
	w.advance(DT,{})
	expect(w.s.pad.left==30,"left pad")
	w.cancel_pad()
	expect(w.nearest().is_empty() or w.nearest().kind!="cache","no dupe")
	var root_dir="user://checks/"+str(Time.get_ticks_usec())
	for mode in ["normal","hardcore"]:
		var db=Profile.new()
		w=World.new()
		expect(db.open(mode,root_dir) and db.data.stock[0]==0,"profile")
		expect(db.start(w,[0,1],[0,0,0,0]),"empty entry")
		w.interact()
		expect(w.actor().bag[0]==90,"loot")
		expect(db.save(w,true)==(mode=="normal"),"mode manual")
		expect(w.project([60,0,1,0]),"start pad")
		for i in 900:w.advance(DT,{})
		expect(db.save(w) and db.open(mode,root_dir),"save")
		w2.restore(db.data.active)
		for i in 905:w2.advance(DT,{})
		expect(w2.s.outcome=="extract" and db.seal(w2),"extract")
		expect(db.open(mode,root_dir) and not db.data.pending.is_empty(),"pending")
		expect(db.settle(w.Catalog.goods(w.cfg,[30]),w.cfg.sell) and db.data.stock==w.Catalog.goods(w.cfg,[30,0,1]) and db.data.points==30 and db.data.awards==0,"stock")
		expect(not db.settle(w.Catalog.goods(w.cfg),w.cfg.sell) and db.data.manual.is_empty(),"duplicate")
		expect(db.start(w,[5],[30,0,0,0]) and db.data.stock[0]==0,"next")
		db.save(w,true)
		w.s.hp=0
		w.advance(DT,{})
		expect(w.s.outcome=="dead" and db.seal(w) and db.settle(w.Catalog.goods(w.cfg),w.cfg.sell),"death")
		expect(db.open(mode,root_dir) and db.data.active.is_empty() and db.restore_manual()==(mode=="normal"),"death reload")
		if mode=="normal":
			w.restore(db.data.active)
			w.gate_hit(999)
			w.advance(DT,{})
			expect(db.seal(w) and db.settle(w.Catalog.goods(w.cfg),w.cfg.sell) and db.data.awards==1,"win")
	print("TOTAL ",total," ERRORS ",errors)
	quit(errors)
