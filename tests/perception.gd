extends SceneTree
## Deterministic isolated stimuli and full world stepping. No viewport,
## mixer or renderer, so lighting and alert logic also run on a server.
const World=preload("res://world.gd")
const Rules=preload("res://senses/field.gd")
const Cover=preload("res://senses/cover.gd")
const Light=preload("res://senses/lights.gd")
const Archive=preload("res://coop/archive.gd")
const Orders=preload("res://coop/orders.gd")
const AT:=Vector2(0,300)
const WALL:=Rect2(68,140,17,330)
var w
var f
var s:Dictionary
var d:Dictionary
var errors:=0
var count:=0
var scenarios:=0
var rows:Array=[]
var id:=""
var pristine_cars:Array=[]
var saved_road:Array=[]
func _initialize():call_deferred("run")

func ok(passed:bool,label:String):
	count+=1
	if not passed:
		errors+=1
		if errors<=28:push_error("PERCEPTION "+id+" / "+label)

func outcome(label:String,passed:bool,detail:String):
	scenarios+=1
	ok(passed,label+" "+detail)
	rows.append([id,label,"PASS" if passed else "FAIL",detail])

func scene(dark:=false,rain:=false):
	s.player=AT
	s.vel=Vector2.ZERO
	s.face=0.
	s.motion="idle"
	s.hp=100.
	s.air=0.
	s.outcome=""
	s.time=w.cfg.day*(.75 if dark else .31)
	s.tick=roundi(s.time*60.)
	d.weather=2 if rain else 0
	d.riding=-1
	d.inside=-1
	d.cars=[]
	d.members.clear()
	s.buildings.clear()
	w.field.base_nodes.clear()
	w.blocks.clear()
	w.cover_version+=1
	w.crowd.units.clear()
	w.actor().erase("sense")
	Rules.personal(w.actor())
	s.sensory={"seq":0,"events":[],"stones":[],"flashes":[]}
	f.sound_cache.clear()
	f.lights.roads.clear()
	f.lights.beacons.clear()
	f.notices.clear()
	w.noise=0.
	w.stride_velocity=Vector2.ZERO

func mob(i:int,offset:Vector2,face:=Vector2.LEFT,raid:=false)->Dictionary:
	w.rift.spawn(w,AT+offset,i,raid)
	var u:Dictionary=w.crowd.units.back()
	u.dir=face
	f.prepare_mind(u,s)
	u.sense_wait=0.
	return u

func think(u:Dictionary,n:=1,has_base:=false)->int:
	var result:=0
	for j in n:
		s.tick+=3
		s.time=s.tick/60.
		f.frame(w)
		result=f.decide(w,u,.05,has_base)
	return result

func matrix():
	var flavors:={}
	for k in w.rift.book.size():
		var info:Dictionary=w.rift.book[k]
		var pr:Dictionary=Rules.profiles[k]
		id="%02d %s"%[info.id,info.name]
		ok(info.name==pr.name and info.id==pr.id,"catalog order")
		ok(pr.fov>20 and pr.fov<240 and pr.sight>100 and pr.night<=1 and pr.memory<=12 and pr.hearing>0,"ranges")
		flavors[pr.mode]=true
		var reach:float=pr.sight*.9*.90
		scene()
		var u:=mob(k,Vector2(reach,0))
		var first:=think(u)
		var sees:=think(u,9)
		outcome("日间正面",first==-3 and sees==1 and u.seen and u.mind==Rules.HUNT,"先警觉再追击")
		scene()
		u=mob(k,Vector2(reach,0),Vector2.RIGHT)
		think(u,12)
		outcome("背后潜行",u.mind==Rules.OFF and not u.seen,"背对目标")
		scene(true)
		u=mob(k,Vector2(reach,0))
		think(u,12)
		var nocturnal:bool=pr.mode=="夜视"
		outcome("暗巷辨认",u.seen==nocturnal and (u.mind==Rules.HUNT if nocturnal else u.mind==Rules.OFF),"夜视" if nocturnal else "未发现")
		# The standing target's lamp points at the observer.
		f.toggle(w)
		think(u,12)
		outcome("正面手电",u.seen and u.mind==Rules.HUNT,"被灯光暴露")
		scene()
		w.blocks.append(WALL)
		u=mob(k,Vector2(135,0))
		think(u,12)
		outcome("墙后遮挡",u.mind==Rules.OFF and not f.contact(1,u.p),"不可直视或近战")
		scene()
		u=mob(k,Vector2(reach,0))
		think(u,12)
		var seen:Vector2=u.trace
		w.blocks.append(WALL)
		s.player=AT-Vector2(240,51)
		think(u,5)
		outcome("丢失视野",u.mind==Rules.SWEEP and not u.seen and u.trace==seen and u.trace!=s.player,"仅保留最后目击位置")
		think(u,ceili(pr.memory/.05)+8)
		outcome("搜索超时",u.mind==Rules.OFF and u.watch_id==0 and not u.seen,"回到原任务")
		scene()
		var distance:float=pr.hearing*300.*.84
		u=mob(k,Vector2(distance,0),Vector2.RIGHT)
		s.player=AT+Vector2(-1100,380)
		f.impulse(w,AT,"gun",300.)
		think(u,8)
		outcome("寻声",u.mind==Rules.CHECK and u.evidence==2 and u.trace==AT and not u.seen,"嘈杂声引向固定位置")
		scene(false,true)
		u=mob(k,Vector2(distance,0),Vector2.RIGHT)
		f.impulse(w,AT,"gun",300.)
		think(u,11)
		outcome("暴雨掩声",u.mind==Rules.OFF and not u.seen,"相同距离同一声响未触发")
		scene()
		u=mob(k,Vector2(distance,0),Vector2.RIGHT)
		w.blocks.append(WALL)
		f.impulse(w,AT,"gun",300.)
		think(u,10)
		outcome("隔墙衰减",u.mind==Rules.OFF,"实墙降低空气传声")
		scene()
		u=mob(k,Vector2(235,0),Vector2.RIGHT)
		w.blocks.append(WALL)
		f.impulse(w,AT,"ground",0.,280.)
		think(u,7)
		outcome("地面震动",bool(u.evidence==3)==(pr.mode=="震动") and not u.seen,"感应" if u.evidence else "未感应")
		scene()
		u=mob(k,Vector2(340,0),Vector2.RIGHT)
		w.blocks.append(WALL)
		f.impulse(w,AT,"energy",0.,0.,370.)
		think(u,7)
		outcome("能量波动",bool(u.evidence==4)==(pr.ether*370.>340.) and not u.seen,"感应" if u.evidence else "未感应")
		scene()
		u=mob(k,Vector2(151,0),Vector2.RIGHT)
		s.player=AT+Vector2(-327,11)
		var launched:bool=f.lure(w,AT)
		think(u,4)
		var waiting:bool=u.mind==Rules.OFF
		s.player=AT+Vector2(-1400,496)
		think(u,16)
		outcome("投石诱敌",launched and waiting and u.mind==Rules.CHECK and u.trace.is_equal_approx(AT) and u.evidence==(3 if pr.tremor*174.>pr.hearing*612. else 2) and not u.seen,"先落地，再调查，不锁定投掷者")
		scene()
		u=mob(k,Vector2(150,0),Vector2.RIGHT,true)
		s.player=AT+Vector2(-1300,120)
		think(u,5,true)
		var assigned:bool=u.mind==Rules.RAID
		f.impulse(w,AT,"rock",612.,174.)
		think(u,10,true)
		var distracted:bool=u.mind==Rules.CHECK
		think(u,160,true)
		outcome("恢复攻营",assigned and distracted and u.mind==Rules.RAID and not u.seen,"分心后恢复攻营")
	ok(flavors.size()==5,"five principal channels")

func run():
	w=World.new()
	w.start(72,[0,1,2],[80,10,0,2])
	f=w.senses
	s=w.s
	d=s.field
	pristine_cars=d.cars.duplicate(true)
	saved_road=f.lights.roads.duplicate()
	matrix()
	geometry()
	stimuli()
	persistent()
	online()
	warden()
	for a:String in OS.get_cmdline_user_args():
		if a.begins_with("--atlas="):preload("res://tests/alert_atlas.gd").export_samples(self,a.trim_prefix("--atlas="))
		if a.begins_with("--matrix="):
			var out:=FileAccess.open(a.trim_prefix("--matrix="),FileAccess.WRITE)
			if out:
				out.store_string("\ufeff")
				out.store_csv_line(["异种","场景","结果","判定"])
				for row in rows:out.store_csv_line(row)
				out.close()
	print("PERCEPTION checks=",count," scenarios=",scenarios," species=",w.rift.book.size()," failed=",errors)
	quit(0 if errors==0 else 1)
func geometry():
	id="遮挡与光源"
	scene(true)
	var test:=[Rect2(0.,0.,42.,74.)]
	ok(Cover.clear(Vector2(-13,-9),Vector2(1,-4),test),"miss")
	ok(not Cover.clear(Vector2(-3,1),Vector2(100,1),test),"through")
	ok(not Cover.clear(Vector2(-3,0),Vector2(88,0),test),"grazing")
	ok(is_equal_approx(Cover.ray(Vector2(-5,6),Vector2.RIGHT,50.,test),5.),"nearest wall")
	var local_rng:=RandomNumberGenerator.new()
	local_rng.seed=5274
	for i in 256:
		var start:=Vector2.from_angle(local_rng.randf()*TAU)*180.+Vector2(21,37)
		var target:=Vector2.from_angle(local_rng.randf()*TAU)*180.+Vector2(21,37)
		var r:float=start.distance_to(target)
		var blocked:bool=Cover.ray(start,start.direction_to(target),r,test)<r-.0001
		ok(blocked==(not Cover.clear(start,target,test)),"fan / LoS %s"%i)
	ok(Rules.joined_ground(w,Vector2(460.,300.),Vector2(1040.,300.)),"bridge carries tremors")
	ok(not Rules.joined_ground(w,Vector2(460.,780.),Vector2(1040.,780.)),"open river interrupts tremors")
	var road:=Light.beam(Light.ROAD,AT,200.,.76)
	f.lights.roads.append(road)
	f.frame(w)
	ok(f.people[0].glow>.78,"standing under light")
	s.player=AT+Vector2(105,0)
	f.frame(w)
	ok(f.people[0].glow>.33,"street light falloff")
	w.blocks.append(WALL)
	f.frame(w)
	ok(f.people[0].glow<.11,"occluded")
	w.blocks.clear()
	s.player=AT
	f.lights.roads.clear()
	ok(f.toggle(w),"torch on")
	f.frame(w)
	ok(f.lights.at(AT+Vector2(102,0),[])>.78,"forward cone")
	ok(f.lights.at(AT-Vector2(102,0),[])<.13,"behind cone")
	w.blocks.append(WALL)
	f.frame(w)
	ok(f.lights.at(AT+Vector2(102,0),w.blocks)<.12,"blocked beam")
	w.blocks.clear()
	f.toggle(w)
	var house:Dictionary=d.houses[0]
	var prior:float=house.hp
	house.hp=prior*.55
	f.frame(w)
	ok(kinds(Light.FIRE)>0 and not f.lights.burning.is_empty(),"building fire")
	house.hp=prior
	f.frame(w)
	ok(kinds(Light.FIRE)==0,"repaired building")
	var core={"id":1181,"kind":"core","p":AT+Vector2(-182,50),"hp":300.,"max":300.,"cd":0.,"cost":3}
	var lamp={"id":1182,"kind":"lamp","p":AT,"hp":100.,"max":100.,"cd":0.,"cost":2}
	s.buildings=[core,lamp]
	w.field.power_grid(0.)
	f.frame(w)
	ok(kinds(Light.CAMP)==1 and kinds(Light.BEACON)==1,"powered floodlight")
	var axis:Vector2=f.lights.sources.back().axis
	s.time+=2.
	f.frame(w)
	ok(axis.distance_squared_to(f.lights.sources.back().axis)>.2,"scanning")
	d.load=d.power+2.
	f.frame(w)
	ok(kinds(Light.CAMP)==0 and kinds(Light.BEACON)==0,"blackout")
	d.load=0.
	lamp.hp=0.
	f.frame(w)
	ok(kinds(Light.CAMP)==0 and kinds(Light.BEACON)==0,"destroyed light")
	scene(true)
	d.cars=pristine_cars.duplicate(true)
	d.riding=0
	var c:Dictionary=d.cars[0]
	c.p=AT
	c.dir=Vector2.RIGHT
	c.hp=w.field.Fleet.max_hp(c.model)
	f.frame(w)
	ok(kinds(Light.CAR)==2,"night headlights")
	ok(f.toggle(w),"lights toggle")
	f.frame(w)
	ok(kinds(Light.CAR)==0 and not c.headlights,"headlights off")
	c.hp*=.12
	f.frame(w)
	ok(not f.toggle(w) and kinds(Light.FIRE)>0,"damaged vehicle")
	c.hp=0.
	f.frame(w)
	ok(kinds(Light.CAR)==0,"wreck")
	scene(true)
	d.cars=[pristine_cars[0].duplicate(true)]
	d.cars[0].p=AT+Vector2(108,0)
	var u:=mob(6,Vector2(215,0))
	think(u,12)
	ok(not u.seen,"parked vehicle occludes")
	d.cars[0].p.y+=280.
	think(u,12)
	ok(u.seen,"vehicle moved out of sight")
	scene()
	var a:=mob(2,Vector2(187,0))
	s.buildings.append({"hp":54.,"kind":"wall","p":AT+Vector2(97,0)})
	think(a,12)
	ok(not a.seen,"camp wall")
	s.buildings[0].hp=0.
	think(a,12)
	ok(a.seen,"collapsed wall")
	scene(true)
	w.fx.emit("explosion",AT+Vector2(15,0),Vector2(130,1))
	f.frame(w)
	ok(f.people[0].glow==1. and kinds(Light.BLAST)==1,"explosive exposure")
	s.time+=.51
	f.frame(w)
	ok(f.people[0].glow<.11 and kinds(Light.BLAST)==0,"flash expiry")

func kinds(kind:int)->int:
	var n:=0
	for src in f.lights.sources:
		if src.kind==kind:n+=1
	return n

func last_event(tag:String)->Dictionary:
	for i in range(s.sensory.events.size()-1,-1,-1):
		var pulse:Dictionary=s.sensory.events[i]
		if pulse.tag==tag:return pulse
	return {}

func stimuli():
	id="脚步与声源"
	scene()
	for motion in [{},{"move":Vector2.RIGHT,"quiet":true},{"move":Vector2.RIGHT},{"move":Vector2.RIGHT,"sprint":true}]:
		scene()
		w._move(1./60.,motion)
		var foot:=last_event("foot")
		if motion.is_empty():ok(foot.is_empty() and w.noise==0.,"idle")
		elif motion.get("quiet",false):ok(foot.r<48. and foot.v==0.,"quiet")
		elif motion.get("sprint",false):ok(foot.r>=350. and foot.v>=300.,"sprint")
		else:ok(foot.r>130. and foot.r<185. and foot.v>90.,"walk")
	scene()
	w._move(1./60.,{"move":Vector2.RIGHT,"jump":true})
	ok(last_event("foot").is_empty() and not last_event("jump").is_empty(),"airborne")
	for i in 46:
		s.tick+=1
		s.time=s.tick/60.
		w._move(1./60.,{})
	ok(last_event("land").v>=270.,"landing vibration")
	scene()
	d.cars=[pristine_cars[0].duplicate(true)]
	d.riding=0
	d.cars[0].p=s.player
	f.motion(w,false,false)
	ok(last_event("motor").v==0. and last_event("motor").r<150.,"idle motor")
	s.time+=.26
	s.vel=Vector2(380,0)
	f.motion(w,false,false)
	ok(last_event("motor").v>400. and last_event("motor").r>900.,"moving motor")
	d.riding=-1
	s.time+=.38
	d.cars[0].p=AT+Vector2(260,0)
	f.driver(w,d.cars[0],250.)
	ok(last_event("motor").who==0 and last_event("motor").p==d.cars[0].p,"crew driver")
	w.fx.emit("vehicle_hit",AT+Vector2(271,0),Vector2(260,0))
	ok(last_event("crash").who==0 and last_event("crash").p!=s.player,"crash point")
	scene()
	s.combat=5.
	f.motion(w,false,false)
	ok(s.sensory.events.is_empty(),"combat status is not sound")
	w.fx.emit("hurt",AT,Vector2.ZERO)
	w.fx.emit("slash",AT,Vector2.ZERO)
	ok(last_event("hurt").r==98. and last_event("slash").r<=105.,"quiet impact")
	scene()
	d.fired_id=d.weapon
	d.mods[d.weapon][2]=0
	d.fired_phase=0
	w.fx.emit("shot",AT,Vector2.RIGHT)
	var unmodified:float=last_event("gun").r
	ok(unmodified>500. and last_event("gun").e==0.,"normal shot")
	s.time+=.21
	d.mods[d.weapon][2]=1
	d.fired_phase=3
	w.fx.emit("shot",AT,Vector2.RIGHT)
	ok(last_event("gun").r<unmodified*.45 and last_event("gun").e>350.,"suppressed altered shot")
	ok(s.sensory.flashes.back().radius<s.sensory.flashes[0].radius,"suppression flash")
	d.fired_phase=0
	d.mods[d.weapon][2]=0
	scene()
	w.fx.emit("explosion",Vector2(700,420),Vector2(123,0))
	w.fx.emit("ally_fire",Vector2(-600,510),Vector2.RIGHT)
	ok(last_event("blast").who==0 and last_event("blast").p==Vector2(700,420),"remote blast")
	ok(last_event("defense").who==0 and last_event("defense").p==Vector2(-600,510),"remote ally")
	ok(Rules.personal(w.actor()).loud==0.,"an ally does not expose the player")
	scene()
	s.pull_tick=-w.energy.RECAST_TICKS
	ok(w.energy.trigger(s),"energy pull")
	f.motion(w,false,false)
	ok(last_event("energy").e>=600.,"pull creates energy pulse")
	var seq:int=s.sensory.seq
	s.tick+=2
	s.time=s.tick/60.
	w.energy.trigger(s)
	f.motion(w,false,false)
	ok(s.sensory.seq==seq,"cooldown scan does not emit pull")
	scene()
	w.blocks.append(WALL)
	ok(not f.lure(w,Vector2.INF) and not f.lure(w,AT),"invalid lure")
	ok(f.lure(w,AT+Vector2(600,0)) and not f.lure(w,AT+Vector2(300,0)),"lure cooldown")
	var stone:Dictionary=s.sensory.stones[0]
	ok(stone.p.x>35. and stone.p.x<68. and last_event("rock").is_empty(),"stone stops before a wall")
	s.time+=.36
	f.frame(w)
	ok(last_event("rock").who==0 and last_event("rock").p==stone.p,"impact hides thrower")
	s.time+=1.2
	f.frame(w)
	ok(s.sensory.stones.is_empty() and s.sensory.events.is_empty(),"expired stone")
	scene()
	for i in 230:
		f.impulse(w,AT+Vector2(i*12,0),"burst",578.)
		f.flash(w,AT,Light.FLASH,114.,.16,.93)
	ok(s.sensory.events.size()==Rules.MAX_EVENTS and s.sensory.flashes.size()==Rules.MAX_FLASHES,"burst budgets")
	ok(s.sensory.seq<120,"coalescing")
	s.time+=1.
	f.frame(w)
	ok(f.waves.is_empty() and s.sensory.flashes.is_empty() and f.sound_cache.is_empty(),"stimulus expiry")

func persistent():
	id="单人存档"
	var game=World.new()
	game.start(2027,[0,1,2],[105,23,4,2])
	game.s.field.pause_spawn=true
	game.crowd.units.clear()
	game.rift.spawn(game,game.s.player+Vector2(212.,0.),2,false)
	game.senses.toggle(game)
	game.senses.lure(game,game.s.player+Vector2(347,0))
	for i in 11:game.advance(1./60.,{})
	var copy=World.new()
	copy.restore(game.snapshot())
	ok(copy.actor().sense.torch and copy.s.sensory.stones.size()==1,"midair stone")
	ok(copy.crowd.units[0].mind==game.crowd.units[0].mind,"partial recognition")
	for i in 73:
		game.advance(1./60.,{})
		copy.advance(1./60.,{})
	ok(copy.s.sensory==game.s.sensory and copy.actor().sense==game.actor().sense,"continuation")
	ok(copy.crowd.units[0].p.is_equal_approx(game.crowd.units[0].p) and copy.crowd.units[0].watch_id==game.crowd.units[0].watch_id,"retained observer")
	var old:Dictionary=game.snapshot()
	old.state.erase("sensory")
	old.state.players[1].erase("sense")
	var legacy:Dictionary=old.crowd[0]
	for k in ["sense_wait","seen","trace","patience","mind","last_wave","script_target"]:legacy.erase(k)
	legacy.alert=99999.
	copy.restore(old)
	ok(copy.crowd.units[0].mind==Rules.SWEEP and copy.crowd.units[0].alert==0. and not copy.actor().sense.torch,"old global pursuit migration")
	copy.advance(1./60.,{})
	ok(copy.crowd.units[0].get("script_target",false)==false,"legacy pursuit expires")

func online():
	id="多目标与联机"
	var game=Archive.start(117,0,[1,2,3,4,5],1)
	var t=game.party
	var state:Dictionary=game.s
	var field=game.senses
	state.field.pause_spawn=true
	game.crowd.units.clear()
	for n in range(1,6):
		t.focus(n)
		state.player=AT+[Vector2(123,0),Vector2(-210,0),Vector2(1145,0),Vector2(0,1158),Vector2(900,910)][n-1]
		state.hp=100.
		state.vel=Vector2.ZERO
		state.face=0.
	t.focus(1)
	t.record()
	var keep:Array=game.blocks.duplicate()
	game.blocks.clear()
	game.cover_version+=1
	var cars:Array=state.field.cars
	state.field.cars=[]
	game.rift.spawn(game,AT,2,false)
	var u:Dictionary=game.crowd.units.back()
	u.dir=Vector2.LEFT
	field.prepare_mind(u,state)
	field.frame(game)
	var source:int=field.sight(game,u,Rules.traits(u))
	ok(source==2,"select visible source over nearer hidden seat")
	for j in 4:field.inspect_target(game,u,Rules.traits(u),false)
	ok(u.watch_id==2 and u.seen,"confirm visible player")
	var trace:Vector2=u.trace
	game.blocks.append(Rect2(-130.,161.,28.,333.))
	game.cover_version+=1
	t.focus(2)
	state.player=AT+Vector2(-422,46)
	t.focus(1)
	field.frame(game)
	field.inspect_target(game,u,Rules.traits(u),false)
	ok(not u.seen and u.trace==trace and u.mind==Rules.SWEEP,"occluded player no longer tracked")
	game.blocks.assign(keep)
	game.cover_version+=1
	state.field.cars=cars
	for n in range(1,6):
		t.focus(n)
		state.player=AT+Vector2(0,(n-3)*19)
	t.focus(1)
	t.record()
	var order_a:=Orders.accept(3,Orders.request("light"),game.cfg.goods.size())
	var order_b:=Orders.accept(4,Orders.request("lure",0,0,AT+Vector2(-322.,12.)),game.cfg.goods.size())
	ok(not order_a.is_empty() and not order_b.is_empty(),"accepted input")
	t.advance({},[order_a,order_b])
	ok(state.players[3].sense.torch and not state.players[1].sense.torch,"lamp isolated")
	ok(state.players[4].sense.stone>state.time and state.players[1].sense.stone==0.,"cooldown isolated")
	ok(state.sensory.stones.size()==1 and state.sensory.stones[0].owner==4,"thrower identity")
	var packet:=Archive.serialize(Archive.checkpoint(game))
	var restored=Archive.restore(Archive.decode(packet),5)
	ok(restored!=null and t.imprint()==restored.party.imprint(),"late join, different view")
	if not restored:return
	for i in 110:
		var cmd:={1:{"quiet":true,"move":Vector2.LEFT},2:{"sprint":true,"move":Vector2.UP},3:{"aim":Vector2(170,40)},4:{"jump":i==11}}
		t.advance(cmd)
		restored.party.advance(cmd)
		if i in [1,25,47,109]:
			ok(t.imprint()==restored.party.imprint(),"determinism at %d"%i)
	ok(not state.sensory.stones.size() and state.sensory.seq>1,"one delayed impact")
	var old:=Archive.checkpoint(game).duplicate(true)
	old.ver=8
	old.state.erase("sensory")
	for role in old.state.players.values():role.erase("sense")
	var legacy:=Archive.serialize(old)
	ok(Archive.restore(Archive.decode(legacy),2)==null,"different live protocol refused")
	var update=Archive.restore(Archive.decode(legacy,true),1)
	ok(update!=null and update.s.has("sensory") and update.s.players[5].has("sense"),"migrate old local host with five seats")
	var code:=Archive.fingerprint()
	ok(Archive.matches_save("8/"+code.get_slice("/",1)+"/"+code.get_slice("/",2),code) and not Archive.matches_save("8/other/data",code),"legacy content identity")

func warden():
	id="守门者"
	scene()
	var original:Vector2=w.gate
	w.gate=AT+Vector2(145,0)
	var b:Dictionary=s.boss
	b.p=w.gate
	b.dir=Vector2.LEFT
	b.cd=0.
	b.mode="巡逻"
	b.warn=0.
	b.dest=b.p+Vector2.UP*120.
	w.blocks.append(WALL)
	f.frame(w)
	w._gate(1./60.)
	ok(b.warn<=0. and b.watch_id==0,"hidden behind real wall")
	w.blocks.clear()
	f.frame(w)
	w._gate(1./60.)
	ok(b.watch_id==1 and b.mode=="拦截" and b.warn>0.,"visible target")
	var mark:Vector2=b.mark
	w.blocks.append(WALL)
	s.player=AT+Vector2(-92,15)
	f.frame(w)
	w._gate(1./60.)
	ok(b.watch_id==0 and b.mode=="搜索" and b.mark==mark and b.trace==mark,"does not retarget windup")
	b.p=AT+Vector2(382,0)
	var old:float=b.p.distance_to(w.gate)
	w.gate_hit(1)
	w._gate(1./60.)
	ok(b.mode=="回防" and old>b.p.distance_to(w.gate),"alarm always recalls guardian")
	w.gate=original

