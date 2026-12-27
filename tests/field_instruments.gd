extends SceneTree
## Integration tests for abilities, tool economics, spillover and save versions.
const Tools=preload("res://hero/instruments.gd")
const World=preload("res://world.gd")
const R=preload("res://hero/roster.gd")
const D=preload("res://hero/duty.gd")
const A=preload("res://coop/archive.gd")
const Fleet=preload("res://city/fleet.gd")
const Void=preload("res://void_weapon.gd")
const Roles=["rue","ratchet","polaris","echo"]
const DT=1./60.
var checks:=0
var faults:=0

func _initialize():call_deferred("run")

func verify(ok:bool,why:String):
	checks+=1
	if not ok:
		push_error("Tool check failed "+why)
		faults+=1

func fresh(id:String):
	var w=World.new()
	w.start(4242,[0,1,2],[50,25,0,2])
	w.crowd.units.clear()
	w.s.field.cars.clear()
	w.s.field.members.clear()
	w.s.field.pause_spawn=true
	w.s.field.freeze=true
	w.s.player=Vector2(0.,300.)
	w.s.face=0.
	w.s.time=4.
	w.s.tick=240
	w.blocks.clear()
	R.issue(w,R.chosen(id,true))
	return w

func target(w,p:=Vector2.RIGHT*87.,hp:=1500.)->Dictionary:
	w.rift.spawn(w,w.s.player+p,0,false)
	var e:Dictionary=w.crowd.units.back()
	e.p=w.s.player+p
	e.hp=hp
	e.max_hp=hp
	return e

func fire(w,p:=Vector2.RIGHT*87.):
	w.field.shot(w.iso(p),false)

func sets():
	for id in Roles:
		var w=fresh(id)
		var a:Dictionary=w.actor()
		var s:Dictionary=w.s
		var f=w.field
		var d:Dictionary=s.field
		var i:int=d.weapon
		var spec:Dictionary=f.gun()
		var goods:Array=a.bag.duplicate()
		var hp:float=s.hp
		verify(spec.kind=="tool" and spec.item<0 and spec.pool=="" and f.mag()==0 and f.reserve()==0,id+" tool policy")
		verify(not f.fit_scope(1) and not f.modify(1) and not f.swap_ammo() and not f.enqueue(3,1),id+" no ammo or sights")
		verify(not f.special() and d.special==0. and s.hp==hp and a.duty.stock==2,id+" no cost on miss")
		var e:=target(w)
		s.field.endless=true
		var input:={"fire":true,"reload":true,"aim":w.iso(e.p-s.player)-(Vector2.ZERO if id=="polaris" else w.aim_offset)}
		for j in 7:w.advance(DT,input)
		verify(a.has("instrument") and a.instrument.primary.at<4.05 and s.cd>0.,id+" held trigger cooldown")
		verify(s.ammo==0 and d.rounds.is_empty() and s["reload"]<=0. and a.bag==goods,id+" no ammo, reload or trails")
		for j in 32:w.advance(DT,{})
		verify(e.hp<e.max_hp,id+" live input hits")
		var before:float=Tools.strength(w,i)
		verify(f.modify(0) and Tools.strength(w,i)>before,id+" levels")
		before=Tools.strength(w,i)
		for n in range(1,5):
			d.imprint[spec.key]=Void.rules.thresholds[n]
			verify(f.phase(i)==n and Tools.strength(w,i)>before,id+" mutation "+str(n))
			before=Tools.strength(w,i)
		d.endless=false
		verify(f.switch_weapon() and d.weapon==0 and s.ammo>0,id+" backup")
		var clip:int=s.ammo
		fire(w)
		verify(s.ammo==clip-1 and not d.rounds.is_empty(),id+" sidearm still live")
		verify(f.select_slot(0) and s.ammo==0 and d.weapon==i and s["reload"]==0.,id+" swap back")
		var ct:int=d.rounds.size()
		f.shot(w.iso(Vector2.RIGHT*87.),true)
		verify(d.melee>0. and d.rounds.size()==ct and d.fired_id==8,id+" independent blade")
		f.holster(true)
		verify(not f.special(),id+" holstered special locked")
		w=fresh(id)
		var enemy:=target(w)
		w.blocks.append(Rect2(w.s.player+Vector2(35,-66),Vector2(9,145)))
		fire(w)
		w.s.time+=1.
		Tools.step(w)
		verify(enemy.hp==enemy.max_hp and not enemy.has("radar_until") and not enemy.has("designated"),id+" full cover")
		w=fresh(id)
		var gate:Dictionary=w.s.portal
		gate.p=w.s.player+Vector2.RIGHT*87.
		gate.hp=1.
		fire(w)
		w.s.time+=.56
		Tools.step(w)
		verify(gate.hp==0.,id+" portal damage")

func limits():
	for id in Roles:
		var w=fresh(id)
		var r:Dictionary=w.field.gun()
		var rear:=target(w,Vector2.LEFT*135.)
		var far:=target(w,Vector2.RIGHT*(r.reach+200.))
		var grp:=[]
		for j in 21:grp.append(target(w,Vector2(81+j%8,j*.56)))
		for j in 74:target(w,Vector2(700+j*3,110.))
		fire(w)
		w.s.time+=.55
		Tools.step(w)
		verify(grp.filter(func(x):return x.hp<x.max_hp).size()==int(r.targets),id+" bounded hits with grid")
		verify(rear.hp==rear.max_hp and far.hp==far.max_hp,id+" reach and angle")

func medic():
	var w=fresh("rue")
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	s.hp=49.
	w.field.recruit(s.player+Vector2(-35,15))
	var ally:Dictionary=d.members[0]
	ally.hp=17.
	for j in 3:target(w)
	for j in 2:fire(w)
	verify(ally.hp==17. and w.actor().instrument.pulses==2,"one charge per volley")
	fire(w)
	verify(ally.hp==23. and s.hp==49.,"lowest ratio ally healed")
	verify(w.field.special() and ally.hp==45. and d.special==12.,"one patient")
	verify(not w.field.special() and ally.hp==45.,"no double activation")
	var v=World.new()
	v.restore(w.snapshot())
	verify(v.s.field.special==12. and v.actor().instrument==w.actor().instrument,"saved medical cooldown and cycle")
	v.field.select_slot(1)
	v.field.field_step(.35,false)
	v.field.select_slot(0)
	verify(is_equal_approx(v.s.field.special,11.65),"background cooldown")
	ally.hp=0.
	d.special=0.
	verify(w.field.special() and s.hp==71. and ally.hp==0.,"treat self without reviving")

func mechanic():
	var w=fresh("ratchet")
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var k:Dictionary=w.actor().duty
	w.field.add_car(1,s.player+Vector2(0,135))
	var car:Dictionary=d.cars.back()
	var max_hp:float=Fleet.max_hp(car.model)
	car.hp=.22*max_hp
	var building:={"p":s.player+Vector2(-97,0),"kind":"wall","hp":70.,"max":200.}
	s.buildings.append(building)
	verify(w.field.special() and k.stock==1 and is_equal_approx(car.hp,.22*max_hp+ceilf(max_hp*.25)) and building.hp==70.,"repair weakest by ratio")
	verify(not w.field.special() and k.stock==1,"repair cooldown")
	d.special=0.
	verify(w.field.special() and k.stock==0 and building.hp==120.,"repair fortification")
	d.special=0.
	verify(not w.field.special() and d.special==0.,"no free repair")
	var enemy:Dictionary
	for j in 3:enemy=target(w,Vector2.RIGHT*52.,1.)
	fire(w)
	verify(enemy.hp<=0. and k.stock==1 and k.progress==0,"mechanic rebuilds one part")
	building.hp=0.
	car.hp=0.
	verify(not w.field.special() and k.stock==1 and car.hp==0. and building.hp==0.,"no resurrection")
	d.clip[0]=0
	verify(D.activate(w) and k.stock==0 and s.ammo==0 and d.clip[0]==ceili(.5*w.field.mag_for(0)),"emergency backup")

func sandbox():
	var w=fresh("sparrow")
	var d:Dictionary=w.s.field
	w.field.arm()
	d.qa=true
	w.field.equip(R.assignment(w.cfg,"ratchet"))
	verify(w.actor().agent_id=="ratchet" and w.actor().agent_suit,"sandbox mounts operator")
	w.field.add_car(0,w.s.player+Vector2.RIGHT*110.)
	d.cars[0].hp=31.
	verify(w.field.special() and w.actor().duty.stock==1,"sandbox repairs vehicle")
	w.field.equip(R.assignment(w.cfg,"rue"))
	w.s.hp=48.
	verify(w.field.special() and w.s.hp==70.,"sandbox triage")
	w.field.equip(R.assignment(w.cfg,"ratchet"))
	verify(w.actor().duty.stock==1 and d.special>0.,"sandbox restores role stock and cooldown")

func worksite():
	var w=fresh("ratchet")
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var k:Dictionary=w.actor().duty
	var rect:=Rect2(s.player+Vector2(180,-130),Vector2(300,260))
	var b:={"p":rect.get_center(),"hp":60.,"max":400.,"kind":"core","source_house":0,"footprint":rect}
	s.buildings.append(b)
	d.houses[0].hp=b.hp
	w.blocks.append(rect)
	w.blocks.append(Rect2(s.player+Vector2(38,-15),Vector2(10,30)))
	verify(not w.field.special() and b.hp==60. and k.stock==2,"solid obstruction in front of a claimed base")
	w.blocks.pop_back()
	s.player.x-=17.
	verify(not w.field.special() and k.stock==2,"repair distance measured to wall")
	s.player.x+=17.
	verify(w.field.special() and b.hp==160. and d.houses[0].hp==b.hp and k.stock==1,"sync repair from outside claimed base")
	verify(w.actor().instrument.secondary.targets[0].is_equal_approx(s.player+Vector2.RIGHT*179.),"repair contact on near wall")
	w=fresh("ratchet")
	d=w.s.field
	for x in [86.,185.]:w.field.add_car(0,w.s.player+Vector2.RIGHT*x)
	d.cars[1].hp=27.
	verify(not w.field.special() and d.cars[1].hp==27.,"no repair through a parked car")
	d.cars[0].p.y+=120.
	verify(w.field.special() and d.cars[1].hp>27.,"repair unobstructed car")

func commander():
	var w=fresh("polaris")
	var s:Dictionary=w.s
	var primary:=target(w)
	var alternate:=target(w,Vector2(235.,0.))
	var mark:=target(w,Vector2(0.,400.))
	verify(w.field.special() and primary.designated==10. and not mark.has("designated"),"designation radius")
	var center:Vector2=primary.p
	fire(w)
	verify(primary.hp==primary.max_hp and w.actor().instrument.pending.p.is_equal_approx(center),"telegraph")
	s.time+=.5
	Tools.step(w)
	verify(primary.hp==primary.max_hp,"no premature strike")
	alternate.p=center
	primary.p+=Vector2(210,0)
	w.field.select_slot(1)
	var copy=World.new()
	copy.restore(w.snapshot())
	s.time+=.03
	Tools.step(w)
	verify(primary.hp==primary.max_hp and alternate.hp<alternate.max_hp,"ground locked after swap")
	var value:float=alternate.hp
	Tools.step(w)
	verify(alternate.hp==value and not w.actor().instrument.has("pending"),"once only")
	copy.s.time+=.03
	Tools.step(copy)
	verify(is_equal_approx(copy.crowd.units[1].hp,value),"ground strike survives reload")
	w=fresh("polaris")
	mark=target(w)
	fire(w)
	w.s.hp=0.
	w.s.time+=2.
	Tools.step(w)
	verify(mark.hp==mark.max_hp,"no strikes after failure")

	# Hitting the upper pixels of a tall sprite is distinct from an empty
	# ground click. Reticle results are snapped to the monster's feet.
	w=fresh("polaris")
	var high:=target(w)
	w.pick_enemy=func():return {"unit":high,"offset":Vector2(0,-86)}
	w.advance(DT,{"fire":true,"aim":w.iso(high.p-w.s.player)-Vector2(0,86)})
	verify(w.actor().instrument.pending.p.is_equal_approx(high.p),"sprite assisted landing spot")
	w.s.time+=.53
	Tools.step(w)
	verify(high.hp<high.max_hp,"sprite assisted strike")

func scout():
	var w=fresh("echo")
	var s:Dictionary=w.s
	var e:=target(w)
	var behind:=target(w,Vector2.LEFT*120.)
	var outside:=target(w,Vector2.LEFT*520.)
	fire(w)
	verify(e.radar_until==s.time+4. and e.slow==2. and not behind.has("radar_until"),"scan cone")
	var dmg:float=e.max_hp-e.hp
	verify(w.field.special() and is_equal_approx(e.max_hp-e.hp,4.*dmg),"resonance damage")
	verify(behind.hp==behind.max_hp,"tracked only")
	s.field.special=0.
	s.time+=4.1
	verify(not w.field.special() and s.field.special==0.,"expired track")
	verify(D.activate(w) and behind.radar_until>s.time and outside.radar_until>s.time,"survey includes rear and far")
	verify(w.field.special() and behind.hp<behind.max_hp and outside.hp==outside.max_hp,"survey link and range")

func legacy_config(w):
	var d:Dictionary=w.s.field
	var i:int=d.weapon
	w.s.ammo=8
	w.s["reload"]=.58
	d.clip[i]=8
	d.types[i]=0
	d.reserve[i][1]=11
	d.level[i]=5
	d.mods[i][0]=true
	d.imprint[w.field.gun().key]=Void.rules.thresholds[3]
	d.orders.append({"id":3,"gun":i,"ammo":0,"elapsed":0.,"count":2})
	d.rounds.append({"gun":i})
	d.buff=1.2
	d.special=2.
	d.times[i].buff=1.2

func migrated(w,parts:int,bag:int,n:int):
	var d:Dictionary=w.s.field
	var i:int=d.weapon
	verify(w.field.is_tool(i) and d.level[i]==5 and w.field.phase(i)==3,"legacy enhancement and imprint")
	verify(w.s.ammo==0 and d.clip[i]==0 and w.s["reload"]==0. and d.special==0.,"obsolete loaded state cleared")
	verify(d.parts==parts+int(w.cfg.mods[0].get("cost",4)) and not d.mods[i][0],"mod refund")
	verify(w.actor().bag[w.cfg.index.items.ammo]==bag+8 and d.reserve[0][1]==n+11,"magazine and reserve refund")
	verify(d.orders.all(func(task):return task.gun==1) and d.rounds.is_empty(),"legacy ammunition orders and shots")

func migration():
	for id in Roles:
		var w=fresh(id)
		var parts:int=w.s.field.parts
		var goods:int=w.actor().bag[w.cfg.index.items.ammo]
		var extra:int=w.s.field.reserve[0][1]
		legacy_config(w)
		var a=World.new()
		a.restore(w.snapshot())
		migrated(a,parts,goods,extra)
		var b=World.new()
		b.restore(a.snapshot())
		migrated(b,parts,goods,extra)
	var choices:={1:R.chosen("echo",true),2:R.chosen("ratchet",false)}
	var room=A.start(92,1,[1,2],1,{},{},choices)
	var original:={}
	for id in [1,2]:
		room.party.focus(id)
		original[id]=[room.s.field.parts,room.actor().bag[room.cfg.index.items.ammo],room.s.field.reserve[0][1]]
		legacy_config(room)
	var data:=A.checkpoint(room)
	data.ver=7
	var packet:=A.serialize(data)
	var now:=A.fingerprint()
	var old:="7/"+now.get_slice("/",1)+"/"+A.LEGACY_SEVEN
	verify(A.matches_save(old,now) and not A.matches_save(old+"a",now),"fingerprint-bounded migration")
	verify(A.decode(packet).is_empty(),"no mixed wire versions")
	var restored=A.restore(A.decode(packet,true),2)
	verify(restored!=null,"legacy disk admitted")
	for id in [1,2]:
		restored.party.focus(id)
		migrated(restored,original[id][0],original[id][1],original[id][2])

func multiplayer():
	var choices:={}
	for i in 5:choices[i+1]=R.chosen(R.IDS[i+1],false)
	var w=A.start(2244,1,[1,2,3,4,5],1,{},{},choices)
	var t=w.party
	var s:Dictionary=w.s
	s.field.pause_spawn=true
	s.field.freeze=true
	w.crowd.units.clear()
	for i in range(1,6):
		t.focus(i)
		s.hp=100.
		s.player=Vector2(0,300)+Vector2(0,i*4)
		s.face=0.
		s.field.clip[0]=0
	t.focus(5)
	s.hp=24.
	t.focus(2)
	verify(w.field.special() and t.personal[5].body.hp==46. and s.hp==100.,"network triage targets only seat 5")
	t.focus(3)
	verify(D.activate(w) and s.ammo==0 and t.personal[4].kit.clip[0]>0,"network resupply of backup")
	var e:=target(w)
	t.focus(4)
	verify(w.field.special(),"seat four order")
	fire(w)
	t.focus(5)
	fire(w)
	verify(w.field.special(),"seat five tracks")
	t.focus(3)
	fire(w)
	var reload=A.restore(A.decode(A.serialize(A.checkpoint(w))),5)
	verify(t.imprint()==reload.party.imprint(),"team checksum after join")
	for j in 48:
		t.advance({})
		reload.party.advance({})
	verify(t.imprint()==reload.party.imprint(),"late strike after join")
	verify(not s.players[4].instrument.has("pending") and s.players[4].instrument.has("strike"),"independent delayed strike")
	verify(e.hp<e.max_hp,"co-op actual damage")

func run():
	sets()
	limits()
	medic()
	mechanic()
	worksite()
	sandbox()
	commander()
	scout()
	migration()
	multiplayer()
	print("FIELD INSTRUMENTS ",checks," checks ",faults," failures")
	quit(int(faults>0))

