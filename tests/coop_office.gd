extends SceneTree
const Office=preload("res://coop/office.gd")
const Channel=preload("res://coop/session.gd")
const World=preload("res://world.gd")
var count:=0
var failures:=0
var root_dir:="user://office_test_"+str(Time.get_ticks_usec())
var cfg=World.new().cfg
func prove(ok:bool,what:String):
	count+=1
	if not ok:
		push_error(what)
		failures+=1
func _initialize():call_deferred("trial")
func open():
	var ch=Channel.new()
	var vault=Office.new()
	vault.setup(ch,cfg,root_dir)
	ch.office=vault
	ch.server=true
	ch.phase="room"
	ch.party_id=1
	ch._member(1,"南风")
	ch.tokens[1]=ch.identity
	vault.prepare(ch)
	return ch

func trial():
	var host=open()
	var bank=host.office
	prove(bank.readable and not host.resuming,"initial")
	host.tokens[2]="two"
	host._member(2,"东风")
	host.room[2].ready=true
	var w=bank.deploy(host,6782)
	prove(w!=null and w.party.actors.size()==2,"first entry")
	if not w:quit(2);return
	host.world=w
	var selected=bank.current
	for i in 14:w.party.advance({1:{"move":Vector2(1,0)}})
	var at_save:int=w.s.tick
	prove(host.persist(true) and bank.writer!=null,"periodic checkpoint in progress")
	for i in 6:w.party.advance({1:{"move":Vector2(0,-1)}})
	prove(bank.flush() and bank.stamp==at_save and bank.pending_tick<0,"completed checkpoint tick")
	var frozen=Office.Archive.decode(bank.data.active[bank.current].bytes)
	prove(frozen.state.tick==at_save and frozen.state.tick!=w.s.tick,"snapshot isolation")
	prove(host.persist(true) and host.persist() and not bank.writer and bank.stamp==w.s.tick,"manual save waits and supersedes")
	var kit=w.Catalog.goods(cfg)
	kit[0]=int(cfg.stack[0])*5
	kit[3]=4
	prove(host.persist(true),"background save before receipt")
	w.party.focus(2)
	w.s.pad={"goods":kit,"reason":"","left":0.}
	w.party.close_slot(2,"extract")
	w.party.refresh()
	w.party.focus(1)
	prove(host.persist(),"personal extraction")
	prove(host.persist(),"repeat no pay")
	prove(bank.status(host,2)[0][0]==kit[0],"extraction credit once")
	prove(bank.status(host,1)[0][0]==0,"no sharing")
	var again=open()
	prove(again.resuming and again.identity==host.identity and again.office.selected==selected,"reattach host")
	prove(not again.room[2].online and again.tokens[2]=="two","reserved guest")
	again.world=again.office.deploy(again,1546)
	var resumed=again.world
	prove(resumed and resumed.s.tick==w.s.tick and resumed.party.ends[2].outcome=="extract","resume exact")
	prove(not again.office.pack(again,1,0,1),"no extra goods to resumed world")
	resumed.s.portal.hp=0.
	resumed.party.advance({})
	prove(resumed.s.outcome=="gate","destroyed gate")
	prove(again.persist() and again.persist(),"settlement")
	prove(again.office.status(again,1)[2]==1 and again.office.status(again,1)[3]==1,"gate exactly once")
	prove(again.office.status(again,2)[2]==0 and again.office.status(again,2)[0][0]==kit[0],"extracted did not receive gate")
	var third=open()
	prove(not third.resuming,"finished field not offered")
	third._member(2,"东风")
	third.tokens[2]="two"
	var storage=third.office
	prove(storage.pack(third,2,0,kit[0]),"withdraw item")
	prove(storage.slots(storage.carry[2])==3 and not storage.pack(third,2,3,1),"three stacks")
	prove(storage.pack(third,2,0,-int(cfg.stack[0])) and storage.pack(third,2,3,1),"change choice")
	third.room[2].ready=true
	prove(not storage.pack(third,2,0,-1),"readied loadout frozen")
	third.world=storage.deploy(third,3414)
	prove(third.world.s.players[2].bag[3]==1 and storage.status(third,2)[0][3]==3,"spend once")
	var fourth=open()
	fourth.world=fourth.office.deploy(fourth,560)
	prove(fourth.world.s.players[2].bag[3]==1 and fourth.office.status(fourth,2)[0][3]==3,"no second debit")
	fourth.world.party.focus(2)
	fourth.world.s.hp=0.
	fourth.world.party.advance({})
	prove(fourth.persist() and fourth.office.status(fourth,2)[0][3]==3,"death loses carried supplies")
	var alt=open()
	alt.office.selected=""
	alt.office.prepare(alt)
	alt.room.erase(2)
	alt.tokens.erase(2)
	alt.names.erase(2)
	alt.world=alt.office.deploy(alt,512)
	prove(alt.office.data.active.size()==2,"multiple campaigns remain")
	var problem=FileAccess.open(alt.office.file,FileAccess.WRITE)
	problem.store_32(12)
	problem.close()
	var backup=open()
	prove(backup.office.readable and backup.resuming and backup.office.data.active.size()==1,"backup recovery")
	print("COOP OFFICE ",count," checks ",failures," failures")
	quit(int(failures!=0))
