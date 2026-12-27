extends SceneTree
const Channel=preload("res://coop/session.gd")
const Orders=preload("res://coop/orders.gd")
var net=Channel.new()
var role="host"
var port:=28771
var start:=0
var began:=0
var join_at:=-1
var last_log:=-1
var armed:=false
var resume_at:=0
var interrupt_once:=false
var at_end:=false
var started:=false
var ending:=""
var initial:=Vector2.ZERO
var jumped:=false
var last_phase:=""
var pack_error:=false
var max_count:=0
var traces:=0
var mode:="main"
var min_players:=5
var cut:=250
func _initialize():
	var args=OS.get_cmdline_user_args()
	role=args[0]
	port=int(args[1])
	mode=args[2] if args.size()>2 else "main"
	if mode=="quick":min_players=2
	start=Time.get_ticks_msec()
	net.opened.connect(_world)
	net.ended.connect(fail)
	net.changed.connect(lobby)
	Engine.max_fps=65
	net.local_only=true
	var res=net.host("A",port,"4256") if role=="host" else net.join("127.0.0.1",role,port,"8080" if role=="wrong" else "4256")
	print("PEER ",role," ",res," ",net.rules)
	if res!=OK:quit(3)

func _world(w):
	traces+=1
	began=Time.get_ticks_msec()
	if join_at<0:
		initial=w.s.player
		join_at=w.s.tick
	print("FIELD ",role," seat=",net.party_id," tick=",w.s.tick," count=",w.party.seat_order)
	started=true

func fail(msg):
	ending=msg
	print("ENDED ",role," ",msg)
	if role=="extra" or role=="wrong":
		quit(int(("房间已满" if role=="extra" else "口令不匹配") not in msg))
	elif not at_end and resume_at==0:
		if net.world and net.world.s.tick>=475 and role!="host":report()
		else:quit(4)

func lobby():
	max_count=maxi(max_count,net.count())
	if net.phase=="room":
		print("LOBBY ",role," count=",net.count()," own=",net.party_id)
		if not net.server and net.party_id in net.room and not net.room[net.party_id].ready:net.ready(true)

func _process(_delta):
	net.poll()
	var now=Time.get_ticks_msec()
	if now-start>36000:
		print("TIMEOUT ",role," ",net.phase," ",net.reason)
		quit(5);return false
	if resume_at and now>resume_at:
		resume_at=0
		net.join("127.0.0.1",role,port,"4256")
	if net.server and net.phase=="room" and net.count()==min_players and net.can_start() and now-start>1000:net.begin(839)
	if net.phase=="run" and net.world.s.tick>=540:
		if not at_end:report()
		if not net.server or net.world.s.tick>=584:
			net.stop("测试完成",true)
			quit(int(pack_error))
	return false

func _physics_process(_delta):
	if net.phase!="run" or not net.world:return false
	var t:int=net.world.s.tick
	if role=="rejoin" and t>=cut and not interrupt_once:
		interrupt_once=true
		resume_at=Time.get_ticks_msec()+800
		net.stop("",true)
		return false
	var slot:int=net.party_id
	var cmd={"aim":Vector2(262.,-30.),"move":Vector2.RIGHT.rotated(slot*PI*.5) if t<95 else Vector2.ZERO,"fire":t>=125 and t<200,"jump":t==7}
	if not armed and t>106:
		armed=true
		net.queue(Orders.request("switch"))
		net.queue(Orders.request("pull"))
		net.queue(Orders.request("ping",0,0,Vector2(81*slot,61)))
		net.say("标记已发出")
	net.step(cmd)
	if net.world and net.world.s.height>0:jumped=true
	if t/120!=last_log and net.world:
		last_log=t/120
		print("SYNC ",t," ",net.latest_digest," full=",net.recovered," names=",net.count())
	return false

func report():
	at_end=true
	var w=net.world
	var sum:int=w.party.imprint()
	var distance:float=w.s.player.distance_to(initial)
	var marks:int=w.party.markers.size()
	print("RESULT ",role," slot=",net.party_id," players=",max_count," start=",join_at," tick=",w.s.tick," sig=",sum," marks=",marks," weapon=",w.s.field.weapon," travel=",distance," joined=",traces," recover=",net.recovered," msg=",net.messages.size()," errors=",net.bad_packets," tx=",net.tx," rx=",net.rx," rtt=",net.rtt)
	pack_error=net.bad_packets>0 or net.recovered>0 or marks<min_players or max_count!=min_players or w.s.field.weapon!=0 or (role=="rejoin" and traces!=2)

