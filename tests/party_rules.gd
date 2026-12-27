extends SceneTree
const Party=preload("res://coop/party.gd")
const World=preload("res://world.gd")
var checks:=0
var errors:=0
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(label)
func _initialize():call_deferred("test")
func setup(count:=5,id:=1):
	var w=World.new()
	w.configure(false,true)
	w.start(4356,[0,1,2],[20,8,3,1])
	w.art_scale=w.City.FIGURE
	var team=Party.new()
	team.bind(w,id)
	for seat in range(2,count+1):
		check(team.join(seat,[20,8,3,1]),"add member")
	team.focus(id)
	return w
func test():
	var w=setup()
	var p=w.party
	check(not p.join(6),"at most five")
	p.focus(4)
	w.s.ammo=3
	w.s.hp=25
	w.actor().bag[3]=9
	w.s.field.parts=91
	p.focus(3)
	check(w.s.ammo!=3 and w.s.hp==100 and w.actor().bag[3]==1 and w.s.field.parts==8,"separate")
	p.focus(4)
	check(w.s.ammo==3 and w.s.hp==25 and w.actor().bag[3]==9 and w.s.field.parts==91,"switch")
	var start=w.s.player
	for i in 60:
		p.advance({4:{"move":Vector2.RIGHT}})
	p.focus(4)
	check(start.distance_to(w.s.player)>60 and w.s.tick==60,"movement and one shared tick")
	combat()
	shared()
	owner_checks()
	print("PARTY checks=",checks," errors=",errors," checksum=",p.imprint())
	quit(int(errors>0))

func combat():
	var w=setup(3)
	var t=w.party
	var s=w.s
	w.crowd.units.clear()
	w.s.field.pause_spawn=true
	for i in 3:
		t.focus(i+1)
		s.player=Vector2(0,300)+Vector2(-630+i*550,0)
		s.hp=100.
	t.focus(2)
	var aim:Vector2=s.player
	t.focus(1)
	w.rift.spawn(w,aim+Vector2(25,0),0,true)
	w.crowd.units.back().cd=0.
	var hp=s.hp
	for i in 3:t.advance({})
	check(t.personal[2].body.hp<100 and t.personal[3].body.hp==100 and s.hp==hp,"monster attacks a guest")
	t.focus(3)
	s.player=aim+Vector2(45,0)
	t.focus(2)
	s.hurt=0.
	t.focus(1)
	w.rift.strike(w,w.crowd.units[0],{"mode":"wave2","at":aim,"end":aim,"r":79.})
	t.record()
	check(t.personal[2].body.hp<95 and t.personal[3].body.hp<100 and s.hp==hp and w.active_player==1,"zone damage all in radius")
	t.focus(2)
	s.hurt=0.
	s.hp=1.
	w.hurt(20.)
	t.advance({})
	check(t.ends[2].outcome=="dead" and s.outcome=="","individual death")
	t.focus(3)
	s.hp=0.
	t.focus(1)
	s.hp=0.
	t.advance({})
	check(s.outcome=="dead","party wipe")
	var q=setup(2)
	q.party.focus(2)
	q.gate_hit(q.s.portal.hp)
	q.party.advance({})
	check(q.s.outcome=="gate" and q.party.ends.size()==2 and q.party.ends[1].outcome=="gate","shared win without camp")

func shared():
	var w=setup(3)
	var t=w.party
	var s=w.s
	w.crowd.units.clear()
	s.field.pause_spawn=true
	s.field.freeze=true
	t.focus(2)
	var id:int=0
	var car:Dictionary=s.field.cars[0]
	check(w.field.board(id),"driver")
	t.focus(1)
	check(not w.field.board(id),"one driver per car")
	w.field.damage_car(car,9999.)
	check(t.personal[2].kit.riding<0,"remote driver leaves wreck")
	var h:Dictionary=s.field.houses[1]
	for seat in [1,2]:
		t.focus(seat)
		s.player=h.p
		s.field.task={"id":1,"t":.001,"take":true,"start":s.player}
	t.advance({})
	t.record()
	check(t.personal[1].kit.cash+t.personal[2].kit.cash==18 and h.looted,"loot once")
	var n:=w.actor(3).xp as int
	t.focus(3)
	s.player=Vector2(0.,300.)
	w.energy.spill(s,s.player,0)
	for i in 36:t.advance({})
	check(w.actor(3).xp>n and s.drops.is_empty(),"remote energy")
	t.focus(3)
	s.pad={"p":s.player,"goods":w.Catalog.goods(w.cfg,[2]),"left":.001,"reason":"","cap":3}
	t.advance({})
	check(t.ends.has(3) and t.ends[3].outcome=="extract" and t.ends[3].cargo[0]==2 and s.outcome=="","individual extraction")


func owner_checks():
	var w=setup(3)
	var t=w.party
	var s=w.s
	var f=w.field
	s.field.pause_spawn=true
	w.crowd.units.clear()
	s.field.members.clear()
	t.focus(2)
	var from:Vector2=s.player
	s.field.trigger_state["unique"]={"stacks":5}
	s.field.cut=2
	s.field.cut_time=15.
	s.field.proc_note="solo"
	w.crowd.spawn(from+Vector2(89,0),0,false)
	var u:Dictionary=w.crowd.units.back()
	u.hp=1.
	f.blast(u.p,18.,160.,.01,false,"grenade",from)
	t.focus(1)
	check(s.field.cut==0 and s.field.cut_time<0. and s.field.proc_note.is_empty() and not s.field.trigger_state.has("unique"),"separate combo and gun effects")
	f.area_effects(.12)
	check(w.active_player==1 and t.personal[2].kills==1 and t.personal[1].kills==0 and s.kills==1,"explosion belongs to shooter")
	w.crowd.units.clear()
	w.crowd.spawn(from+Vector2(74.,0),0,false)
	w.crowd.units.back().hp=1.
	s.supply=0
	f.recruit(from)
	var m:Dictionary=s.field.members.back()
	m.job=5
	m.cd=0.
	m.commander=3
	var ammo1:int=w.actor(1).bag[0]
	var ammo3:int=w.actor(3).bag[0]
	t.scorer=0
	f.crew_combat(.11)
	check(w.actor(1).bag[0]==ammo1 and w.actor(3).bag[0]==ammo3-1 and t.personal[3].kills==1,"follower uses commander ammo")
	w.crowd.spawn(from+Vector2(75.,0),0,false)
	m.cd=0.
	w.actor(3).bag[0]=0
	f.crew_combat(.11)
	check(w.actor(1).bag[0]==ammo1 and w.crowd.units.back().hp==w.crowd.health,"empty follower cannot raid others' bags")
	var burning:Dictionary=w.crowd.units.back()
	burning.burn_owner=3
	burning.burn=.7
	burning.hp=.2
	f.mob_tick(burning,.1)
	check(t.personal[3].kills==2 and t.personal[1].kills==0 and s.kills==3,"burn belongs to its original weapon")
	t.focus(2)
	check(s.field.trigger_state.unique.stacks==5 and s.field.cut==2 and s.field.proc_note=="solo","state retained")
