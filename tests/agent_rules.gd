extends SceneTree
## Isolated simulations; no window, file profile or live server required.
const R=preload("res://hero/roster.gd")
const D=preload("res://hero/duty.gd")
const Ink=preload("res://hero/duty_ink.gd")
const World=preload("res://world.gd")
const Shots=preload("res://ballistics.gd")
const Make=preload("res://supply/production.gd")
const Archive=preload("res://coop/archive.gd")
const Orders=preload("res://coop/orders.gd")
var checks:=0
var errors:=0

func _initialize():call_deferred("test")
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(label)
func fresh(id:String,suit:=false):
	var w=World.new()
	w.configure(false,true)
	w.start(424,[0,1,2],[50,0,0,2])
	w.crowd.units.clear()
	w.s.field.pause_spawn=true
	w.s.player=Vector2(0.,300.)
	w.s.face=0.
	w.s.time=4.
	w.s.tick=240
	R.issue(w,R.chosen(id,suit))
	return w

func target(w,delta:=Vector2(96.,0.),health:=1000.)->Dictionary:
	w.rift.spawn(w,w.s.player+delta,0,false)
	var enemy:Dictionary=w.crowd.units.back()
	enemy.hp=health
	enemy.max_hp=health
	return enemy

func fire(w)->Dictionary:
	var q:Array=w.s.field.rounds
	q.clear()
	w.field.shot(w.iso(Vector2(333.,0.)),false)
	return q[0]

func test():
	roster()
	scout()
	breacher()
	medic()
	supplier()
	leader()
	survey()
	team()
	legacy()
	print("OPERATIVES ",checks," checks ",errors," errors")
	quit(int(errors>0))

func roster():
	var names:={}
	var positions:={}
	var signatures:={}
	for i in R.IDS.size():
		var id:String=R.IDS[i]
		var row:=R.read(id)
		check(row.age>=14 and row.age<=35 and not row.bio.is_empty() and not row.bond.is_empty(),id+" identity")
		names[row.name]=true
		positions[row.role]=true
		signatures[row.weapon.name]=true
		for suit in [false,true]:
			var w=fresh(id,suit)
			var s:Dictionary=w.s
			var d:Dictionary=s.field
			var gun:=R.assignment(w.cfg,id)
			check(R.tag(w.actor())==id and R.outfit(w.actor())==suit,id+" outfit")
			check(d.weapon==gun and d.guns.size()==3 and d.slots[0]==gun and d.slots[1]==0 and 8 in d.guns,id+" issue")
			check(w.field.gun().name==row.weapon.name and w.field.gun().owner==id and gun not in w.cfg.loot,id+" signature")
			var tool:bool=w.field.is_tool(gun)
			check(w.field.reserve()==(0 if tool else 50) and s.ammo==w.field.mag(),id+" ammo")
			w.field.recruit(s.player)
			check(not w.field.outfit(0,0) and d.weapon==gun,id+" nontransferable")
			d.free=true
			var other:=R.assignment(w.cfg,R.IDS[(i+1)%6])
			check(not Make.gunsmith(w.field,other,0) and other not in d.guns,id+" cannot craft another operator's weapon")
			w.field.reclaim({"gun":other})
			check(other not in d.guns,id+" no reclaim bypass")
			var e:=target(w)
			if tool:
				w.field.shot(w.iso(e.p-s.player),false)
				check(d.rounds.is_empty() and s.ammo==0,id+" no cartridge")
				if id=="polaris":
					s.time+=.55
					w.field.Instruments.step(w)
			else:
				var ray:=fire(w)
				check(ray.gun==gun and ray.type==0 and d.rounds.size()==int(row.weapon.get("pellets",1)),id+" ammunition type")
				Shots.damage(w,ray,e,96.)
			check(e.hp<e.max_hp,id+" actual damage")
			s.time=5.
			w.Radio.tick(w)
			check(s.radio.line.contains(row.call),id+" radio introduction")
			s.time=12.
			w.Radio.tick(w)
			check(s.radio.seen.has("rescued"),id+" early rescue still reported")
			s.time=283.
			w.Radio.tick(w)
			check(s.radio.who==row.call and s.radio.line==row.line,id+" radio reply")
			for beat in [590,1000,1413]:
				s.time=float(beat)
				w.Radio.tick(w)
				check(s.radio.who==row.call and s.radio.line==row.radio[str(beat)],id+" response "+str(beat))
			check(R.read(row.partner).partner==row.id and not row.contact.is_empty(),id+" team pairing")
			s.air=.2
			check(not D.activate(w) and w.actor().duty.ready==0.,id+" air reject")
			s.air=0.
			if id=="ratchet":d.clip[0]=0
			check(D.activate(w) and w.actor().duty.ready==s.time+row.recast,id+" cooldown")
			var loaded=World.new()
			loaded.restore(w.snapshot())
			check(loaded.actor().duty==w.actor().duty and loaded.actor().agent_id==id and loaded.actor().agent_suit==suit,id+" durable actor")
			check(loaded.field.gun().key=="fa_"+id and loaded.s.ammo==w.s.ammo,id+" durable gun")
			if id!="sparrow":check(not D.activate(loaded),id+" cooldown survived")
	check(names.size()==6 and positions.size()==6 and signatures.size()==6,"six separate roles and weapons")
	check(not R.valid({"agent_id":"open","agent_suit":false}) and not R.valid({"agent_id":"echo","agent_suit":1}),"invalid loadouts rejected")

func scout():
	var w=fresh("sparrow")
	var s:Dictionary=w.s
	var start:Vector2=s.player
	s.stamina=0.
	check(D.activate(w),"beacon")
	w._move(1./60.,{"move":Vector2.RIGHT,"sprint":true})
	check(not s.exhausted and s.stamina==0. and s.motion=="run","relay free sprint from exhausted")
	s.player=start+Vector2(550,0)
	check(not D.activate(w) and D.second(w.actor(),s.time),"out of reach")
	s.player=start+Vector2(110,0)
	s.buildings.append({"p":start+Vector2(53,0),"hp":100.})
	check(not D.activate(w) and s.player!=start,"wall in return path")
	s.buildings.clear()
	check(D.activate(w) and s.player==start and s.vel==Vector2.ZERO,"recall")
	check(not D.activate(w) and not D.second(w.actor(),s.time),"single recall")
	s.vel=Vector2(150,0)
	var ray:=fire(w)
	var e:=target(w)
	Shots.damage(w,ray,e,97.)
	check(ray.stride and s.stamina==2.,"running hit")
	Shots.damage(w,ray,e,97.)
	check(s.stamina==2.,"stamina rate limited")
	s.time+=.25
	Shots.damage(w,ray,e,97.)
	check(s.stamina==4.,"second hit")
	s.vel=Vector2.ZERO
	check(not fire(w).get("stride",false),"stand still")
	s.time+=20.
	check(D.activate(w),"relay ready again")
	s.time+=6.
	check(not D.activate(w) and not D.second(w.actor(),s.time),"return window expires")

func breacher():
	var w=fresh("flare")
	var rear:=target(w,Vector2(-48,0))
	var far:=target(w,Vector2(295,0))
	var flank:=target(w,Vector2(45,90))
	check(not D.activate(w) and w.actor().duty.ready==0.,"no cost for empty cone")
	var wave:Array=[]
	for i in 16:wave.append(target(w,Vector2(48+6*i,0)))
	check(D.activate(w),"sweep fired")
	check(rear.hp==1000. and far.hp==1000. and flank.hp==1000.,"direction and distance")
	check(wave[13].hp==915. and wave[14].hp==1000. and wave[15].hp==1000.,"fourteen nearest")
	var q:=fire(w)
	Shots.damage(w,q,wave[0],199.)
	check(wave[0].burn==2.,"close fire")
	Shots.damage(w,q,wave[1],201.)
	check(wave[1].get("burn",0.)==0.,"far fire")

func medic():
	var w=fresh("rue")
	var s:Dictionary=w.s
	s.hp=37.
	for r in [100.,155.,251.]:
		w.field.recruit(s.player+Vector2(r,0))
	var m:Array=s.field.members
	m[0].hp=21.
	m[1].hp=0.
	m[2].hp=50.
	check(D.activate(w) and s.hp==45. and m[0].hp==29.,"first pulse")
	s.player+=Vector2(300,0)
	for j in 5:
		s.time+=1.
		D.step(w,w.actor())
	check(m[0].hp==61. and s.hp==45. and w.actor().duty.pulse==5,"five pulses at fixed position")
	check(m[1].hp==0. and m[2].hp==50.,"no raising or out-of-circle healing")
	var e:=target(w)
	for i in 2:w.field.shot(w.iso(e.p-s.player),false)
	check(w.actor().instrument.pulses==2 and s.hp==45.,"electrode cycle")
	w.field.shot(w.iso(e.p-s.player),false)
	check(s.hp==51. and w.actor().instrument.pulses==0,"contact heals most injured")

func supplier():
	var w=fresh("ratchet")
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var k:Dictionary=w.actor().duty
	check(not D.activate(w) and k.stock==2 and k.ready==0.,"no empty subsidy")
	d.types[0]=1
	d.clip[0]=0
	check(not D.activate(w) and k.stock==2,"no premium rounds")
	d.types[0]=0
	check(D.activate(w) and k.stock==1 and s.ammo==0 and d.clip[0]==mini(24,ceili(.5*w.field.mag_for(0))),"half magazine")
	s.time+=25.
	d.clip[0]=0
	check(D.activate(w) and k.stock==0,"second ration")
	s.time+=25.
	d.clip[0]=0
	check(not D.activate(w),"no free third use")
	for j in 3:target(w,Vector2(45,0),1.)
	w.field.shot(w.iso(Vector2(45,0)),false)
	check(k.stock==1 and k.progress==0,"triple wrench kills")
	w.field.equip(0)
	var q:=fire(w)
	for j in 6:Shots.damage(w,q,target(w,Vector2(85,0),1.),85.)
	check(k.stock==2 and k.progress==0,"six regular firearm kills")
	k.stock=4
	Shots.damage(w,q,target(w,Vector2(85,0),1.),85.)
	check(k.stock==4 and k.progress==0,"stock cap")

func leader():
	var w=fresh("polaris")
	var s:Dictionary=w.s
	var f=w.field
	var d:Dictionary=s.field
	var e:=target(w)
	w.field.shot(w.iso(e.p-s.player),false)
	s.time+=.55
	w.field.Instruments.step(w)
	var base:float=1000.-e.hp
	s.time+=1.
	w.field.shot(w.iso(e.p-s.player),false)
	s.time+=.55
	w.field.Instruments.step(w)
	check(e.designated==s.time+4 and is_equal_approx(1000.-e.hp,base*2.2),"designation buff applies after first hit")
	d.free=true
	var b:={"hp":100.,"kind":w.cfg.plans[0][0],"p":s.player}
	f.base_nodes.append(b)
	var job:={"id":0,"gun":d.weapon,"ammo":0,"count":1,"elapsed":0.,"state":""}
	d.orders.append(job)
	Make.tick(f,.01)
	var progress:float=job.elapsed
	check(progress>0.,"progress baseline")
	check(D.activate(w),"command")
	Make.tick(f,.01)
	check(is_equal_approx(job.elapsed,progress*3.),"production double")
	w.hurt(25.)
	check(is_equal_approx(s.hp,w.life()-20.),"protection")
	w.damage_building(b,20.)
	check(b.hp==90.,"cover fortifications")
	s.time+=9.
	s.hurt=0.
	w.hurt(25.)
	w.damage_building(b,20.)
	check(s.hp==w.life()-45. and b.hp==70.,"no permanent protection")

func survey():
	var w=fresh("echo")
	var s:Dictionary=w.s
	var e:=target(w)
	var near:=target(w,Vector2(134,0))
	var remote:=target(w,Vector2(1150,0))
	w.field.shot(w.iso(e.p-s.player),false)
	check(near.radar_until==s.time+4. and not remote.has("radar_until"),"weapon ping")
	s.time+=.5
	check(near.radar_until==s.time+3.5 and e.slow==2.,"directed wave slow")
	s.boxes.clear()
	for i in 15:w.add_box(s.player+Vector2(i*7,0),"crate",[])
	w.add_box(s.player+Vector2(35,12),"rescue",[])
	w.add_box(s.player+Vector2(1150,0),"rescue",[])
	s.nests[0].p=s.player+Vector2(65,0)
	check(D.activate(w),"survey")
	var picks:Array=Ink.contacts(s)
	check(picks.filter(func(x):return x.kind=="crate").size()==12 and near.radar_until==s.time+10.,"nearest 12")
	check(not remote.has("radar_until") and picks.all(func(x):return x.p.distance_to(s.player)<=1100.),"no distant contact")
	w.claim_box(s.boxes[1])
	check(Ink.contacts(s).size()==picks.size()-1,"claimed supply no longer highlighted")
	w.field.deal(s.nests[0],10000.)
	check(Ink.contacts(s).size()==picks.size()-2,"destroyed nest no longer highlighted")
	s.time+=10.
	check(Ink.contacts(s).is_empty(),"survey expires")

func team():
	var choices:={}
	for i in 5:choices[i+1]=R.chosen(R.IDS[i+1],i%2==0)
	var w=Archive.start(9001,1,[1,2,3,4],1,{},{},choices)
	var t=w.party
	check(t.join(5,[],[0,1,2],choices[5]),"late operative joins")
	var s:Dictionary=w.s
	w.crowd.units.clear()
	s.field.pause_spawn=true
	for id in 5:
		t.focus(id+1)
		check(R.tag(w.actor())==R.IDS[id+1] and w.field.gun().owner==R.IDS[id+1],"separate loads")
		s.hp=50.
		s.ammo=0
		s.field.clip[0]=0
		s.player=Vector2(0,300)+Vector2(0,15.*id)
	t.focus(2)
	check(D.activate(w) and s.hp==58. and t.personal[1].body.hp==58.,"team healing")
	t.focus(3)
	check(D.activate(w) and w.active_player==3,"supply retains caster")
	for id in range(1,6):
		t.focus(id)
		var index:int=0 if w.field.is_tool(s.field.weapon) else s.field.weapon
		check(w.field.loaded(index)==mini(24,ceili(w.field.mag_for(index)*.5)),"teammate ammunition")
	t.focus(4)
	check(D.activate(w),"command issued")
	t.focus(5)
	w.hurt(10.)
	check(s.hp==50.,"ally protection")
	t.focus(4)
	var e:=target(w)
	check(w.field.special(),"co-op mark")
	t.focus(5)
	w.field.select_slot(1)
	var enemy:=target(w)
	var q:=fire(w)
	var before:float=e.hp
	Shots.damage(w,q,enemy,96.)
	Shots.damage(w,q,e,96.)
	check(is_equal_approx(before-e.hp,(1000.-enemy.hp)*1.2),"ally firing at designation")
	t.advance({},[Orders.accept(5,Orders.request("duty"),w.cfg.items.size())])
	check(s.players[5].duty.stop>s.time,"order applied")
	var blob:=Archive.serialize(Archive.checkpoint(w))
	var data:=Archive.decode(blob)
	var v=Archive.restore(data,5)
	check(v!=null and w.party.imprint()==v.party.imprint(),"state after joining with active skills")
	for i in 66:
		t.advance({})
		v.party.advance({})
	check(w.party.imprint()==v.party.imprint(),"deterministic status after load")

func legacy():
	var w=World.new()
	w.cfg=World.Catalog.rules(false)
	w.start(726,[],[80,6])
	w.s.ammo=3
	var modern=World.new()
	modern.restore(w.snapshot())
	check(modern.actor().agent_id=="sparrow" and modern.s.field.weapon==1 and modern.s.ammo==3,"solo existing gear")
	check(R.assignment(modern.cfg,"sparrow") in modern.s.field.guns,"solo retroactive signature")
	var clone=Archive.start(6633,1,[1,2],1)
	var data:=Archive.checkpoint(clone)
	var fingerprint:=Archive.fingerprint()
	check(Archive.matches_save("6/"+fingerprint.get_slice("/",1),fingerprint),"legacy rules recognized")
	data.ver=6
	for slot in data.slots.values():
		for key in ["clip","reserve","types","level","scopes","mods","times"]:
			var arr:Array=slot.kit[key]
			arr.resize(arr.size()-6)
	var packet:=Archive.serialize(data)
	check(Archive.decode(packet).is_empty(),"protocol 6 not accepted on wire")
	var saved:=Archive.decode(packet,true)
	check(saved.get("migrated",false),"migration for disk only")
	var v=Archive.restore(saved,2)
	check(v!=null and v.s.players[1].agent_id=="sparrow" and v.s.players[2].agent_id=="sparrow","restored old seats")
	check(v.s.field.weapon==1 and v.s.field.mods.size()==v.cfg.guns.size(),"legacy weapon arrays")

