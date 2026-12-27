extends SceneTree
## Every tick of Three Nights, local authority plus a second simulation that
## repeatedly reloads the latest periodic checkpoint. QA food, ammunition and
## immunity deliberately remove combat balance as a reason to end the test.
const Session=preload("res://coop/session.gd")
const Archive=preload("res://coop/archive.gd")
const Office=preload("res://coop/office.gd")
const Orders=preload("res://coop/orders.gd")
const LENGTH=86400
var errors:=0
var checks:=0
var peak:=0
var load_count:=0
var per_count:=0
var started:=0
var fast:=false

func _initialize():call_deferred("test")
func prove(ok:bool,tag:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(tag)

func restock(w):
	var t=w.party
	var current:int=w.active_player
	for slot in t.actors:
		t.focus(slot.id)
		w.s.hunger=90.
		w.s.ammo=30
	t.focus(current)
	t.record()

func test():
	started=Time.get_ticks_msec()
	fast="--quick" in OS.get_cmdline_user_args()
	var seats:=[1,2,3,4,5]
	var host=Session.new()
	host.server=true
	host.party_id=1
	host.mode=1
	host.phase="room"
	host.office=Office.new()
	host.office.setup(host,preload("res://catalog.gd").rules(),"user://checks/expedition_"+str(OS.get_process_id())+"_"+str(Time.get_ticks_usec()))
	for seat in seats:
		host._member(seat,"Raid"+str(seat))
		host.tokens[seat]=host.identity if seat==1 else "Seat%d"%seat
		host.room[seat].ready=true
	host.office.prepare(host)
	var w=host.office.deploy(host,56642)
	prove(w!=null,"campaign opened")
	if errors:quit(1);return
	host.world=w
	host.phase="run"
	w.s.field.safe=true
	w.actor(5).bag[1]=2
	w.party.focus(5)
	prove(w.capacity()>0,"start in a signal area")
	var cargo=w.Catalog.goods(w.cfg,[0,2])
	w.party.focus(1)
	var replica=Archive.restore(Archive.decode(Archive.serialize(Archive.checkpoint(w))),3)
	prove(replica!=null and w.party.imprint()==replica.party.imprint(),"initial snapshot")
	if errors:quit(1);return
	var next:=1
	var aim:={}
	var pulled:={}
	for i in (3800 if fast else LENGTH):
		var orders:=[]
		var cmd:={}
		if i%60==0:
			restock(w)
			restock(replica)
		if i==1:orders.append(Orders.accept(5,Orders.request("launch",0,0,Vector2.ZERO,cargo),w.cfg.items.size()))
		if i==2221 or i==41104:orders.append([2,"lost"])
		if i==2738 or i==43302:orders.append([2,"back"])
		for id in [1,2,3,4]:
			if i%18==0:
				var here:Vector2=w.party.personal[id].body.player
				var best:float=710.*710.
				var direction:=Vector2.ZERO
				for enemy:Dictionary in w.crowd.units:
					var dist:=here.distance_squared_to(enemy.p)
					if enemy.hp>0. and dist<best:
						direction=enemy.p-here
						best=dist
				aim[id]=w.iso(direction)
			var delta:Vector2=aim[id]
			cmd[id]=Orders.input(Orders.encode({"aim":delta,"fire":delta!=Vector2.ZERO,"jump":i%600==id*7}))
			if i%712==140*id:orders.append(Orders.accept(id,Orders.request("pull"),w.cfg.items.size()))
			if i%1800==111*id:orders.append(Orders.accept(id,Orders.request("ping",0,0,Vector2(10*id,75)),w.cfg.items.size()))
		w.party.advance(cmd,orders)
		replica.party.advance(cmd,orders)
		peak=maxi(peak,w.crowd.units.size())
		if i%120==0 or i==LENGTH-1:
			prove(w.party.imprint()==replica.party.imprint(),"simulation drift at %d"%i)
			if errors:break
		if i==1888:
			prove(w.party.ends.has(5) and w.party.ends[5].outcome=="extract" and w.s.outcome=="","fifth seat extraction")
			prove(host.persist() and host.office.status(host,5)[0][1]==2,"secure extraction")
			if errors:break
		if w.s.wave==next:
			print("WAVE ",next," tick=",w.s.tick," monsters=",w.crowd.units.size()," kills=",w.s.kills," elapsed_ms=",Time.get_ticks_msec()-started)
			next+=1
		if i%1800==1799 and w.s.outcome=="":
			prove(host.persist(true) and host.office.flush(),"periodic save at %d"%i)
			per_count+=1
			if per_count%6==1 or i==3599:
				var db=Office.read_record(host.office.file)
				var frame=Archive.decode(db.active[host.office.current].bytes)
				replica=Archive.restore(frame,3)
				load_count+=1
				prove(replica!=null and replica.party.imprint()==w.party.imprint(),"restored at %d"%i)
			if errors:break
		if w.s.outcome!="":break
	if not fast and errors==0:
		prove(w.s.tick==LENGTH and w.s.wave==21 and w.s.outcome=="survive","end of third night")
		prove(host.persist() and host.persist(),"repeat final commit")
		prove(host.office.data.active.is_empty(),"no stale active round")
		for id in seats:
			var row=host.office.status(host,id)
			prove(row[2]==(0 if id==5 else 1) and row[3]==0,"correct survival awards")
			prove(row[0][1]==(2 if id==5 else 0),"personal goods once")
	print("EXPEDITION checks=",checks," errors=",errors," tick=",w.s.tick," waves=",w.s.wave," outcome=",w.s.outcome," peak=",peak," kills=",w.s.kills," saves=",per_count," restored=",load_count," elapsed_ms=",Time.get_ticks_msec()-started)
	quit(int(errors>0))
