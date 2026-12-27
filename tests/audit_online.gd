extends Node
## Multi-process integration harness. Only targets loopback. Each participant
## runs the shipping tree, with its own save path. One rendered process measures
## display time; headless peers still run every physics tick of the same field.
const R=preload("res://hero/roster.gd")
const CREW={"host":"polaris","B":"rue","return":"sparrow","recover":"ratchet","late":"echo","C":"sparrow","D":"ratchet","E":"echo"}
const Meter=preload("res://tests/load_marks.gd")
const Orders=preload("res://coop/orders.gd")
const Camp=preload("res://tests/camp_load.gd")
var app
var net
var who:=""
var kind:=""
var render:=false
var stress:=false
var storm:=false
var least_mobs:=9999
var least_team:=9999
var least_built:=9999
var bright_frames:=0
var duration:=745
var frames:=[]
var timer:=-1
var peak:=0
var flight:=0
var status_at:=0
var wall:=0
var first_play:=0
var finished:=false
var reopened:=false
var seat:=0
var log_tick:=-1
var starts:=0
var stopped_at:=0
var sleeping_until:=0
var injected:=false
var checks:=0
var failed:=0
var previous:=-1
var captures:={}
var network_bad:=0
var end_sync:=0
var already:={}
var joins:=[]
var has_result:=false
var at_start:=0
var min_peers:=5
var max_wait:=50000
var disconnections:=0

func _ready():
	app=get_parent()
	var args:=OS.get_cmdline_user_args()
	who=args[1]
	kind=args[3]
	stress=kind in ["stress","dense","long","solo_bench"]
	storm=stress and args.has("--storm")
	if kind=="solo_bench":min_peers=1
	elif kind=="live":min_peers=4
	if stress:duration=1860 if kind=="long" else 540
	if args.size()>4:duration=clampi(int(args[4]),360,18000)
	max_wait=maxi(50000,duration*30+15000)
	render=DisplayServer.get_name()!="headless"
	Engine.max_fps=0 if render else 65
	if render:DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	else:
		app.hide()
		RenderingServer.render_loop_enabled=false
		app.view.muted=true
		app.view.use_rig=false
	app.testing_online=true
	app.open_network()
	net=app.link
	if not stress:net.preference=R.chosen(CREW.get(who,"sparrow"),who in ["host","return","late","C","E"])
	net.local_only=true
	net.opened.connect(on_field)
	net.ended.connect(on_disconnect)
	app.lobby.join_mode=who!="host"
	app.lobby.nick.text=who
	app.lobby.code.text="coop"
	app.lobby.port.text=args[2]
	app.lobby.ip.text="127.0.0.1"
	app.lobby.connect_room()
	wall=Time.get_ticks_msec()
	print("PEER ",who," ",net.phase," ",kind," ",net.rules," rendering=",render)

func on_disconnect(msg:String):
	disconnections+=1
	print("ENDED ",who," ",msg)
	if sleeping_until==0 and not finished:
		if has_result:finish()
		else:get_tree().quit(8)

func on_field(w):
	starts+=1
	joins.append(w.s.tick)
	if not seat:
		seat=net.party_id
		first_play=Time.get_ticks_msec()
	check(seat==net.party_id,"slot restored")
	if stress:
		if net.server and w.s.tick==0:prepare(w)
		w.testing=true
		if storm:w.cycle_offset=w.cfg.day*.683
		w.party.before_tick=fill
	else:
		w.party.before_tick=campaign
		var agent:Dictionary=w.actor(seat)
		check(R.tag(agent)==net.preference.agent_id and R.outfit(agent)==net.preference.agent_suit,"individual deployment")
		check(R.assignment(w.cfg,net.preference.agent_id) in w.party.personal[seat].kit.guns,"signature persists")
		if net.server and w.s.tick==0:
			w.s.field.warehouse.fill(0)
			w.s.field.warehouse[0]=1
			for slot in w.s.players.values():
				slot.bag[0]=2
				slot.bag[3]=3
				slot.bag[2]=5
			w.crowd.units.clear()
			w.s.field.pause_spawn=true
	print("FIELD ",who," seat=",seat," tick=",w.s.tick," submitted=",net.recovered," count=",net.count())

func prepare(w):
	var team=w.party
	w.crowd.units.clear()
	w.s.player=Vector2(0,290)
	w.s.supply=99999
	Camp.prepare(w)
	if storm:
		w.s.field.weather=2
		w.s.field.next_refresh=20
	for i in 500:
		w.rift.spawn(w,Vector2(-90,230)+Vector2.from_angle(i*2.39996)*sqrt(i+1)*15,i%6,i%2==0)
	if kind!="dense":
		for j in 500:w.energy.spill(w.s,w.s.player+Vector2.from_angle(j*2.39996)*(474.+float(j%120)),0)
	team.record()

func fill(w):
	var t:int=w.s.tick+1
	var current:int=w.active_player
	var team=w.party
	for slot in team.actors:
		team.focus(slot.id)
		w.s.hp=100.
		w.s.ammo=30
	team.focus(1)
	for b in w.s.buildings:b.hp=b.max
	Camp.replenish(w,500,t)
	if net.server:
		least_mobs=mini(least_mobs,w.crowd.units.size())
		least_team=mini(least_team,w.s.field.members.size())
		least_built=mini(least_built,w.s.buildings.size())
		if storm and t>1 and (w.senses.lights.daylight>.001 or w.s.field.weather!=2):bright_frames+=1
	if kind!="dense" and t%240==100:
		for j in 250:
			w.energy.spill(w.s,w.s.player+Vector2.from_angle(j*2.39996)*(95.+float(j%210)),0)
	team.focus(current)
	peak=maxi(peak,w.s.drops.size())
	flight=maxi(flight,w.energy.flight.size())

func campaign(w):
	# A small live exercise after reconnect and client-state recovery.
	# Generate the same targets on every peer. Only actual client actions
	# can charge the electrodes, release the strike or repair the car.
	if w.s.tick==439 and duration>=660:
		var view:int=w.active_player
		var center:=Vector2(0.,300.)
		w.s.field.cars.clear()
		w.s.field.freeze=true
		for id in w.party.seat_order:
			w.party.focus(id)
			w.s.player=center+Vector2(0,id*4.)
			if R.tag(w.actor())=="rue":w.s.hp=49.
		w.party.focus(view)
		w.field.add_car(0,center+Vector2(-109.,89.))
		w.s.field.cars.back().hp=33.
		for j in 4:
			w.rift.spawn(w,center+Vector2(86.+j*5.,-60.+j*16.),0,false)
			w.crowd.units.back().hp=9999.
	if w.s.tick==556 and duration>=660:
		# Check immediately, before the last sidearm sweep can damage it again.
		var car:Dictionary=w.s.field.cars.back()
		var cap:float=w.field.Fleet.max_hp(car.model)
		print("TOOL REPAIR tick=",w.s.tick," before=33 after=",car.hp," cap=",cap)
		check(is_equal_approx(car.hp,33.+ceilf(cap*.25)),"quarter car repaired")
	if w.s.tick==duration+30:w.s.portal.hp=0.

func check(valid:bool,tag:String):
	checks+=1
	if not valid:
		failed+=1
		push_error(who+" "+tag)

func once(key:String,t:int,bound:int)->bool:
	if t<bound or already.has(key):return false
	already[key]=true
	return true

func actions(t:int):
	# Use the same order queue as real clients, including late arrival and
	# restoration. Turn alternate lights off a second time to catch leaks.
	if once("lamp",t,64+seat*3):
		net.queue(Orders.request("light"))
		net.queue(Orders.request("lure",0,0,Vector2(-308.,300.)))
	if seat%2==0 and once("lamp_off",t,150+seat*3):
		net.queue(Orders.request("light"))
	if stress:
		var dir:=Vector2.from_angle(t*.026+seat*1.7)
		app.forced_cmd={"aim":Vector2(-210,-72) if seat==1 else dir*244.,"move":Vector2.from_angle(t*.025) if seat==1 else Vector2.ZERO,"fire":true}
		if kind!="dense" and once("pull",t,90+seat*13):app.action("pull")
		return
	var step:=t%220
	app.forced_cmd={"aim":Vector2.RIGHT.rotated(float(seat)*1.3+t*.037)*271.,"move":Vector2.RIGHT.rotated(seat*1.3) if step<48 else Vector2.ZERO,"fire":step>=33 and step<79,"jump":step==21,"reload":step==97}
	if once("pack",t,16):
		app.action("drop",0)
		app.action("use",2)
		app.action("arm_slot",1)
		app.action("mod",0)
		app.action("pull")
		net.say("就位 "+str(seat))
	if once("duty",t,128):app.action("agent_cast")
	if once("ping",t,148):
		net.queue(Orders.request("ping",0,0,Vector2(230*seat,125)))
	if once("burst",t,170):
		net.queue(Orders.request("grenade",0,0,Vector2(261.,-275.)))
	if once("back",t,199):app.action("arm_slot",0)
	if who=="return" and once("return",t,242):
		sleeping_until=Time.get_ticks_msec()+590
		net.stop("",true)
		return
	if who=="recover" and once("test",t,382):
		injected=true
		net.world.actor().bag[3]+=120
		print("DRIFT INJECTED ",t)
	if once("ping2",t,510):
		net.queue(Orders.request("ping",0,0,Vector2(91*seat,-172)))
	if duration>=660 and t>=435 and t<568:
		app.forced_cmd={"aim":Vector2(105,-19),"move":Vector2.ZERO,"fire":t>=450}
		if net.preference.agent_id!="sparrow" and once("instrument",t,517):app.action("skill_now")
	if once("reload",t,574):app.action("arm_slot",1)

func _physics_process(_dt):
	if net.phase!="run":return
	var tick:int=net.world.s.tick
	if tick==previous:return
	previous=tick
	actions(tick)
	if not net.world or net.phase!="run":return
	if tick/120>log_tick:
		log_tick=tick/120
		print("SYNC ",tick," ",net.latest_digest," seats=",net.count()," reset=",net.recovered)
	if tick>=duration and not has_result:report()
	if stress and tick>=duration+(54 if net.server else 4):finish()

func _process(_dt):
	var now:=Time.get_ticks_msec()
	if finished:return
	if now-wall>max_wait:
		print("TIMEOUT ",who," ",net.phase," ",net.reason," ",previous)
		get_tree().quit(6)
		return
	if sleeping_until and now>=sleeping_until:
		sleeping_until=0
		app.lobby.connect_room()
	if net.phase=="room":
		if not net.server:
			if net.party_id and not net.room[net.party_id].ready and now-status_at>=250:
				net.ready(true)
				status_at=now
		elif net.count()==min_peers and net.can_start() and now-wall>600:
			app.action("net_begin")
	if net.phase=="run":
		if render:
			# Count fully drawn world frames, including at rates above 60 Hz.
			app.view.queue_redraw()
			app.queue_redraw()
		var t:int=net.world.s.tick
		if render and 60<=t and t<duration:
			if "--trace" in OS.get_cmdline_user_args():
				Meter.active=true
				app.view.profile_render=true
				for label in app.view.draw_stats:Meter.sample(label,app.view.draw_stats[label])
				Meter.sample("calls",int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
				Meter.sample("tri",int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
			var usec:=Time.get_ticks_usec()
			if timer>=0:
				frames.append(float(usec-timer)/1000.)
				if usec-timer>32000:print("LONG_FRAME tick=",t," us=",usec-timer)
			timer=usec
	elif net.phase=="result" and not stress:
		if not stopped_at:
			stopped_at=now
			print("SEALED ",who," ",net.world.s.outcome," seats=",net.world.party.ends.size()," saved=",not net.save_failed)
			check(net.world.s.outcome=="gate" and net.world.party.ends.size()==5,"settled result")
			check(not net.save_failed,"saved")
		if now-stopped_at>(720 if net.server else 120):finish()

func report():
	has_result=true
	var w=net.world
	print("RESULT ",who," tick=",w.s.tick," slots=",net.count()," checksum=",net.latest_digest," marks=",w.party.markers.size()," starts=",starts," joins=",joins," resync=",net.recovered," bad=",net.bad_packets," rtt=",net.rtt," rx=",net.rx," tx=",net.tx)
	check(net.count()==(min_peers if stress else 5),"full party")
	check(net.bad_packets==0,"valid")
	var lighting:=[]
	for id in w.s.players:
		var a:Dictionary=w.s.players[id].sense
		check(a.torch==(int(id)%2==1),"individual flashlight "+str(id))
		check(a.stone>0.,"stone thrown "+str(id))
		lighting.append([id,a.torch,snappedf(a.stone,.01)])
	print("SENSES seat, lamp, lure_ready_at ",lighting)
	if stress:
		check(net.recovered==0,"no recovery")
		if net.server:
			Camp.report(w)
			print("DENSITY min_before_step=",least_mobs,"/",least_team,"/",least_built," storm=",storm," daylight_or_dry_steps=",bright_frames)
			check(least_mobs>=500 and least_team>=50 and least_built>=50,"saturated")
			if storm:check(bright_frames==0,"dark rain")
		if render:measure(w)
	else:
		check(w.party.markers.size()==5 and w.s.field.weapon==0,"actions")
		var signatures:={}
		var count:=0
		for id in w.s.players:
			var a:Dictionary=w.s.players[id]
			signatures[R.tag(a)]=true
			if a.has("duty") and a.duty.cast>=0:count+=1
			check(R.assignment(w.cfg,R.tag(a)) in w.party.personal[id].kit.guns,"signature shared")
			if duration>=660 and R.tag(a) in ["rue","ratchet","polaris","echo"]:
				var instrument:Dictionary=a.get("instrument",{})
				check(instrument.get("primary",{}).get("id")==R.tag(a),"instrument action "+R.tag(a))
				check(instrument.get("secondary",{}).get("id")==R.tag(a),"instrument skill "+R.tag(a))
				if R.tag(a)=="polaris":check(instrument.has("strike"),"delayed order confirmed")
		if duration>=660:
			print("INSTRUMENTS four actions and four Z skills, vehicle after final sidearm sweep=",w.s.field.cars.back().hp)
		check(signatures.size()==5,"distinct operatives")
		check(count==5,"five authoritative skills")
		print("ROSTER ",signatures.keys()," skills=",count)
		if who=="return":check(starts>=2 and joins.any(func(t):return t>242),"reconnect")
		elif who=="recover":check(injected and net.recovered==2 and w.actor().bag[3]<100,"repair")
		elif who=="late":check(joins[0]>0 and net.recovered==0,"late")
		elif who!="host":check(net.recovered==1,"roster resync only")
		for id in w.party.seat_order:check(w.party.personal[id].kit.level[0]==1,"upgraded once "+str(id))

func measure(w):
	Meter.show()
	Camp.rolling(frames)
	var n:=frames.size()
	if not n:check(false,"measurements");return
	var elapsed:float=frames.reduce(func(x,y):return x+y)
	var over=frames.filter(func(x):return x>1000./60.).size()
	frames.sort()
	print("STATS frames_over_16.67ms=",over," of ",n," over_pct=",snappedf(100.*over/n,.01)," p50=",frames[n/2]," ticks=",w.s.tick," measured_ms=",roundi(elapsed))
	print("BENCH seats=",net.count()," player=",who," samples=",n," fps=",snappedf(1000*n/elapsed,.1)," vram_MB=",snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576,.1)," p95=",frames[int(.95*n)]," p99=",frames[int(.99*n)]," max=",frames.back()," kills=",w.s.kills," peak_orbs=",peak," peak_flight=",flight," resolution=",get_viewport().size)

func finish():
	if finished:return
	finished=true
	print("CHECK ",who," ",checks," fails=",failed)
	if net.peer:net.stop("结束测试",true)
	app.view.muted=true
	app.audio.silence()
	await get_tree().create_timer(.17).timeout
	get_tree().quit(int(failed!=0 or not has_result))
