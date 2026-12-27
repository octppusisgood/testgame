extends RefCounted
## A simulation-owned stimulus bus. The renderer and the audio mixer may both
## be absent. Only impulses and player switches persist, never geometry lists.
const Cover=preload("res://senses/cover.gd")
const Lights=preload("res://senses/lights.gd")
const MAX_EVENTS:=32
const MAX_FLASHES:=14
const ROCK_RANGE:=480.
const ROCK_COOLDOWN:=7.
const CHANNELS=["无","视线","听觉","震动","异能","受击"]
const PHASES=["巡逻","警觉","调查","追击","搜索","返回","攻营"]
const COLORS=["98beb9","efd174","ffb457","ff5c4d","cb9bf5","87afe0","fa6959"]
const OFF:=0
const SIGNAL:=1
const CHECK:=2
const HUNT:=3
const SWEEP:=4
const BACK:=5
const RAID:=6
static var profiles:Array=[]
var cover:=Cover.new()
var lights:=Lights.new()
var people:Array=[]
var player_by_id:Dictionary={}
var sound_cache:Dictionary={}
class Wave:
	var id:int
	var p:Vector2
	var sound:float
	var ground:float
	var ether:float
	var lure:bool
	var revision:=-1
	var boxes:Array[Rect2]=[]
	func _init(e:Dictionary):
		id=e.id
		p=e.p
		sound=e.r
		ground=e.v
		ether=e.e
		lure=e.tag=="rock"

var waves:Array[Wave]=[]
var last_frame:=-1
var notices:Array=[]
var view_count:=0
var ai_checks:=0

class Person:
	var id:int
	var p:Vector2
	var facing:Vector2
	var car:int
	var torch:bool
	var contrast:float
	var glow:float
	var quiet:bool
	var moving:bool
	var hide:bool
	var shell:Array[Rect2]
	var flash:bool
	var boost:float

static func init_profiles():
	if not profiles.is_empty():return
	profiles=JSON.parse_string(FileAccess.get_file_as_string("res://data/perception.json"))
	for spec:Dictionary in profiles:
		spec.edge=cos(deg_to_rad(float(spec.fov)*.5))
		spec.pursuit=cos(deg_to_rad(minf(137.,float(spec.fov)*.5+37.)))

static func traits(u:Dictionary)->Dictionary:
	return profiles[clampi(int(u.get("species",u.kind)),0,profiles.size()-1)]

func reset(w):
	init_profiles()
	last_frame=-1
	people.clear()
	player_by_id.clear()
	sound_cache.clear()
	waves.clear()
	notices.clear()
	cover.reset()
	lights.reset(w)
	if not w.s.has("sensory"):
		w.s.sensory={"seq":0,"events":[],"flashes":[],"stones":[]}
		# Legacy pursuits did not contain a last seen point or a target.
		# Start from the old encounter location, never grant global tracking.
		for u:Dictionary in w.crowd.units:
			if u.alert<=0.:continue
			u.alert=0.
			u.mind=SWEEP
			u.trace=u.p
			u.patience=1.8
	for id in w.s.players:
		personal(w.s.players[id])

static func personal(a:Dictionary)->Dictionary:
	if not a.has("sense"):
		a.sense={"torch":false,"stone":0.,"loud":0.,"fade":-5.,"quiet":false,"drive":0.,"next_step":0.,"flash":-1.,"wave":-500}
	return a.sense

static func local_actor(w,id:int):
	return w.s if w.active_player==id or not w.party else w.party.personal[id].body

func toggle(w)->bool:
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	if s.hp<=0. or s.outcome!="" or d.inside>=0:return false
	var a:=personal(w.actor())
	if d.riding>=0:
		var c:Dictionary=d.cars[d.riding]
		if c.fly or c.hp<=0. or Lights.Fleet.Wear.level(c.hp/Lights.Fleet.max_hp(c.model))>=3:return w.fail("当前载具无法照明")
		c.headlights=not Lights.car_lit(w,c)
		w.info("车灯   ·   "+("开启" if c.headlights else "关闭"))
	else:
		a.torch=not a.torch
		w.info("手电   ·   "+("开启，正面更容易暴露" if a.torch else "关闭"))
	w.fx.emit("switch_lamp",s.player,Vector2.ZERO)
	return true

func lure(w,aim:Vector2)->bool:
	var s:Dictionary=w.s
	var a:=personal(w.actor())
	if s.hp<=0. or s.outcome!="" or s.field.inside>=0 or s.field.riding>=0 or not aim.is_finite():return false
	if s.time<a.stone:return w.fail("投石   ·   %.1f 秒后可用"%(a.stone-s.time))
	var start:Vector2=s.player
	var rel:Vector2=(aim-start).limit_length(ROCK_RANGE)
	if rel.length()<36.:return w.fail("请指向远一点的地面")
	var axis:=rel.normalized()
	cover.sync(w)
	var at:Vector2=start+axis*minf(rel.length(),Cover.ray(start,axis,rel.length()+12.,cover.local(w,start,ROCK_RANGE))-9.)
	if start.distance_to(at)<34. or maxf(absf(at.x),absf(at.y))>w.City.LIMIT or w.city.water_blocked(at,0.):
		return w.fail("投石落点受阻")
	var fly:=.16+start.distance_to(at)*.00075
	s.sensory.stones.append({"p":at,"from":start,"time":s.time,"flight":fly,"owner":w.active_player})
	a.stone=s.time+ROCK_COOLDOWN
	w.fx.emit("toss",start,Vector2.ZERO)
	return true

func flash(w,p:Vector2,kind:int,radius:float,life:float,peak:float):
	var lights_now:Array=w.s.sensory.flashes
	if lights_now.size()>=MAX_FLASHES:lights_now.pop_front()
	lights_now.append({"time":w.s.time,"p":p,"kind":kind,"radius":radius,"life":life,"peak":peak})

func impulse(w,p:Vector2,tag:String,hearing:float,ground:=0.,ether:=0.,owner:=0):
	if maxf(hearing,maxf(ground,ether))<1.:return
	var s:Dictionary=w.s
	var state:Dictionary=s.sensory
	var list:Array=state.events
	if owner>0 and s.players.has(owner):
		var k:=personal(s.players[owner])
		if k.fade<=s.time or k.loud<=hearing:
			k.loud=hearing
			k.fade=s.time+.39
		if w.active_player==owner:w.noise=maxf(w.noise,hearing)
	# Bursts and volleys from the same location share one physical impulse.
	# Do not merge different players or allow a later sound to move an old one.
	var volley:bool=tag=="defense"
	var reach:=94.*94. if volley else 36.*36.
	var span:=.146 if volley else .095
	for i in range(list.size()-1,-1,-1):
		var prev:Dictionary=list[i]
		if s.time-prev.time>span:break
		if prev.tag==tag and prev.who==owner and prev.p.distance_squared_to(p)<reach and prev.r==hearing:return
	state.seq+=1
	if list.size()>=MAX_EVENTS:
		# Evict redundant battle chatter before a player's solitary cue.
		var victim:=0
		for i in list.size():
			if list[i].tag in ["defense","foot","hurt","motor","device"]:
				victim=i
				break
		sound_cache.erase(list[victim].id)
		list.remove_at(victim)
	list.append({"id":state.seq,"time":s.time,"p":p,"tag":tag,"r":hearing,"v":ground,"e":ether,"who":owner})

static func hush(w)->float:
	return maxf(.18,(1.-w.field.mut("silent_step")*.01)/(1.+.12*w.actor().stats.quiet))

func motion(w,stealth:bool,fast:bool):
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var k:=personal(w.actor())
	k.quiet=stealth
	var t:float=s.time
	var id:int=w.active_player
	var speed:float=s.vel.length() if d.riding>=0 else w.stride_velocity.length()
	var step:=0.
	if d.riding>=0:
		var car:Dictionary=d.cars[d.riding]
		var factor:=clampf(speed/365.,0.,1.)
		step=(126.+845.*factor if car.fuel>0 else 460.*factor)
		if t>=k.drive:
			k.drive=t+.24
			impulse(w,s.player,"motor",step,0. if car.fly else 490.*factor,0.,id)
	elif d.inside<0 and d.dash<=0. and s.air<=0. and speed>8.:
		step=(36. if stealth else (358. if fast else 164.))*hush(w)
		if t>=k.next_step:
			k.next_step=t+(.36 if stealth else (.165 if fast else .29))
			impulse(w,s.player,"foot",step,0. if stealth else (315. if fast else 108.),0.,id)
			if not stealth:w.fx.emit("step",s.player,Vector2.ZERO)
	else:k.next_step=t
	if s.get("pull_tick",-3000)>k.wave:
		k.wave=s.pull_tick
		if s.tick-s.pull_tick<=1:
			impulse(w,s.player,"energy",48.,0.,610.,id)
			w.fx.emit("resonance",s.player,Vector2.ZERO)
	w.noise=maxf(step,k.loud if t<k.fade else 0.)

func driver(w,car:Dictionary,speed:float):
	car.motor_speed=speed
	if w.s.time<car.get("next_motor",-1.):return
	car.next_motor=w.s.time+.32
	var k:=clampf(speed/365.,0.,1.)
	impulse(w,car.p,"motor",126.+845.*k,0. if car.fly else 490.*k)

func power(w):
	impulse(w,w.s.player,"power",86.,0.,424.,w.active_player)
	w.fx.emit("resonance",w.s.player,Vector2.ZERO)

func event(w,key:String,p:Vector2,delta:Vector2):
	var s:Dictionary=w.s
	if not s.has("sensory"):return
	var d:Dictionary=s.field
	var who:int=w.active_player
	match key:
		"shot","rocket":
			var i:int=d.fired_id if d.fired_id>=0 else d.weapon
			var item:Dictionary=w.cfg.guns[i]
			var silenced:bool=d.mods[i][2]
			var radius:=810.*float(item.get("noise",1.))*maxf(0.,1.+w.field.mod_stat(i,"noise"))*hush(w)*(.4 if silenced else 1.)
			impulse(w,p,"gun",radius,34. if silenced else 66.,(245.+d.fired_phase*50. if d.get("fired_phase",0)>0 else 0.),who)
			personal(w.actor()).flash=s.time+(.09 if silenced else .19)
			var heading:=Vector2.from_angle(s.face)
			var origin:=p+heading*minf(27.,maxf(0.,Cover.ray(p,heading,28.,cover.local(w,p,32.))-1.))
			flash(w,origin,Lights.FLASH,72. if silenced else 188.,.14,.41 if silenced else 1.12)
		"slash":impulse(w,p,key,104.*hush(w),32.,0.,who)
		"hurt":impulse(w,p,key,98.,0.,0.,who)
		"reload":impulse(w,p,key,66.*hush(w),0.,0.,who)
		"land","slide":impulse(w,p,key,211.*hush(w),279. if key=="land" else 181.,0.,who)
		"jump","throw":impulse(w,p,key,71.*hush(w),39.,0.,who)
		"skill":power(w)
		"explosion","tool_strike":
			var r:=clampf(delta.x,75.,320.)
			impulse(w,p,"blast",820.+r*1.9,366.+r,0.)
			flash(w,p,Lights.BLAST,r*1.76,.46,1.22)
		"gate_pulse":
			flash(w,p,Lights.BLAST,227.,.52,1.05)
		"vehicle_hit":
			impulse(w,p,"crash",614.+delta.x*.65,376.)
		"defend","ally_fire":
			impulse(w,p,"defense",730. if key=="defend" else 525.,45.)
			flash(w,p,Lights.FLASH,157.,.13,.79)
		_:
			if key.begins_with("tool_"):impulse(w,p,"device",138.,42.,225.,who)

func process_stones(w):
	var s:Dictionary=w.s
	var stones:Array=s.sensory.stones
	for i in range(stones.size()-1,-1,-1):
		var b:Dictionary=stones[i]
		var t:float=s.time-b.time-b.flight
		if t<0.:continue
		if not b.get("hit",false):
			b.hit=true
			# A decoy has a location and no owner to reveal.
			impulse(w,b.p,"rock",612.,174.)
			w.fx.emit("pebble",b.p,Vector2.ZERO)
		if t>.92:stones.remove_at(i)

func frame(w):
	last_frame=w.s.tick
	var s:Dictionary=w.s
	var state:Dictionary=s.sensory
	process_stones(w)
	cover.sync(w)
	for i in range(state.flashes.size()-1,-1,-1):
		var flash_row:Dictionary=state.flashes[i]
		if s.time>=flash_row.time+flash_row.life:state.flashes.remove_at(i)
	people.clear()
	var seats:Array=w.party.seat_order if w.party else [1]
	for id:int in seats:
		if w.party and not w.party.alive(id):continue
		var body:Dictionary=local_actor(w,id)
		if body.hp<=0.:continue
		var item:Dictionary=s.field if id==w.active_player else w.party.personal[id].kit
		var k:=personal(s.players[id])
		var v:Person=player_by_id.get(id)
		if v==null:
			v=Person.new()
			v.id=id
			player_by_id[id]=v
		v.p=body.player
		v.car=item.riding
		v.facing=Vector2.from_angle(body.face)
		v.hide=item.inside>=0
		v.quiet=k.quiet
		v.moving=body.vel.length_squared()>32.*32.
		v.torch=k.torch and not v.hide and v.car<0
		v.flash=s.time<k.flash
		v.boost=1.31 if v.car>=0 else (1.14 if body.motion=="run" else (.72 if v.quiet else (1. if v.moving else .90)))
		v.shell=cover.local(w,v.p,1030.)
		people.append(v)
	lights.refresh(w,people)
	for v:Person in people:
		v.glow=lights.at(v.p,v.shell,v.id)
		if v.torch or (v.car>=0 and Lights.car_lit(w,s.field.cars[v.car])):v.glow=maxf(v.glow,.73)
		if v.flash:v.glow=1.
		v.contrast=v.boost*lights.fog
	# Dense encounters use a maximum of 32 coalesced impulses. Each wave
	# is read at most once per observer, regardless of the rendered rate.
	while not state.events.is_empty() and s.time-state.events.front().time>.56:
		sound_cache.erase(state.events.pop_front().id)
	waves.clear()
	for e:Dictionary in state.events:
		var wave:Wave=sound_cache.get(e.id)
		if wave==null:
			wave=Wave.new(e)
			sound_cache[e.id]=wave
		waves.append(wave)
	for i in range(notices.size()-1,-1,-1):
		if s.time-notices[i][0]>.91:notices.remove_at(i)
	view_count=0
	ai_checks=0

func wave_walls(w,e:Wave)->Array[Rect2]:
	if e.revision!=cover.revision:
		e.boxes=cover.local(w,e.p,minf(e.sound*1.76,2800.))
		e.revision=cover.revision
	return e.boxes

static func joined_ground(w,a:Vector2,b:Vector2)->bool:
	var xlo:=minf(a.x,b.x)
	var xhi:=maxf(a.x,b.x)
	if xhi>=w.City.WEST and xlo<=w.City.EAST and not Cover.clear(a,b,w.city.water):return false
	if maxf(a.y,b.y)>3480.:
		if w.city.water_blocked(a,0.) or w.city.water_blocked(b,0.):return false
		return Cover.clear(a,b,w.city.sea)
	return true

func prepare_mind(u:Dictionary,s:Dictionary):
	u.mind=u.get("mind",OFF)
	u.trace=u.get("trace",u.p)
	u.base_post=u.get("post",u.get("spawn_pos",u.p))
	u.evidence=0
	u.watch_id=0
	u.seen=false
	u.suspicion=0.
	u.sense_wait=float(u.uid%4)*.05
	u.patience=u.get("patience",0.)
	u.last_wave=0
	u.heard_at=-10.
	u.search_time=0.
	u.alerted_at=-20.
	u.invested=0.
	u.chase_time=0.
	# An assault party knows its objective at deployment. If no camp
	# exists it can only investigate a fixed rally point, not a live GPS.
	if u.raid and not u.has("rally"):u.rally=s.player

func change(w,u:Dictionary,mode:int,why:int):
	if mode!=u.mind:
		u.mind=mode
		u.alerted_at=w.s.time
		if mode in [SIGNAL,HUNT,SWEEP]:
			if notices.size()>=20:notices.pop_front()
			notices.append([w.s.time,u.p,mode,why,u])
			if mode==HUNT:w.fx.emit("notice",u.p,Vector2(u.get("species",0),0.))
			elif mode==SIGNAL:w.fx.emit("rustle",u.p,Vector2(u.get("species",0),0.))
	u.evidence=why

static func reach(u:Dictionary,pr:Dictionary,v:Person,known:bool)->float:
	var factor:float=lerpf(pr.night,1.,v.glow)*v.contrast
	var radius:float=pr.sight*factor*(1.16 if known else 1.)
	if v.torch:
		var delta:Vector2=u.p-v.p
		if v.facing.dot(delta)>delta.length()*.82:radius=maxf(radius,pr.sight*1.31)
	if v.flash:radius=maxf(radius,pr.sight*1.18)
	return radius

func sight(w,u:Dictionary,pr:Dictionary)->int:
	var choice:=0
	var best:=INF
	var searching:bool=u.mind in [SIGNAL,CHECK,SWEEP]
	for v:Person in people:
		if v.hide:continue
		var delta:Vector2=v.p-u.p
		var ds:=delta.length_squared()
		var known:bool=u.watch_id==v.id and (u.seen or u.mind==SWEEP)
		var radius:=reach(u,pr,v,known)
		# A close encounter keeps its collision safety radius even in
		# darkness. A wall or vehicle still has the last word.
		var near:float=128. if v.car>=0 else (59. if v.quiet else 76.)
		if ds>near*near:
			if ds>radius*radius:continue
			var cone:float=pr.pursuit if known or searching else pr.edge
			if u.flash<=0. and u.dir.dot(delta)<sqrt(ds)*cone:continue
		var score:float=ds*(.55 if known else 1.)
		if score>=best:continue
		view_count+=1
		if not Cover.clear(v.p,u.p,v.shell):continue
		best=score
		choice=v.id
	return choice

func listen(w,u:Dictionary,pr:Dictionary)->int:
	if u.last_wave==w.s.sensory.seq:return 0
	var hearing:float=pr.hearing*(.71 if w.s.field.weather==2 else 1.)
	var tremor:float=pr.tremor
	var energy:float=pr.ether
	var high:=0.
	var cause:=0
	var point:Vector2
	var p:Vector2=u.p
	for j in range(waves.size()-1,-1,-1):
		var e:Wave=waves[j]
		if e.id<=u.last_wave:break
		var ds:=p.distance_squared_to(e.p)
		var sound:float=hearing*e.sound
		var ground:float=tremor*e.ground
		var ether:float=energy*e.ether
		var reach:=maxf(sound,maxf(ground,ether))
		if reach*reach<=ds:continue
		# The physical origin is never a live pointer to the emitter.
		# Rain masks airborne sound. Ground and ether follow their own paths.
		if sound*sound>ds:
			sound*=Cover.transmission(p,e.p,wave_walls(w,e))
		if ground*ground>ds and not joined_ground(w,p,e.p):ground=0.
		reach=maxf(sound,maxf(ground,ether))
		if reach*reach<=ds:continue
		var strength:float=(1.-sqrt(ds)/reach)*.72+minf(reach,1300.)*.00027
		if e.lure:strength+=.43
		if strength<=high:continue
		high=strength
		point=e.p
		cause=4 if reach==ether else (3 if reach==ground else 2)
	u.last_wave=w.s.sensory.seq
	if cause!=0 and (high>.08 or u.mind in [OFF,BACK]):
		u.trace=point
		u.heard_at=w.s.time
		return cause
	return 0

func return_to_post(w,u:Dictionary,has_base:bool):
	u.watch_id=0
	u.seen=false
	u.suspicion=0.
	u.alert=0.
	u.patience=0.
	u.chase_time=0.
	u.trace=u.base_post
	change(w,u,RAID if u.raid and has_base else BACK,0)

func inspect_target(w,u:Dictionary,pr:Dictionary,has_base:bool):
	ai_checks+=1
	var seen_id:=sight(w,u,pr)
	if seen_id>0:
		var v:Person=player_by_id[seen_id]
		var dist:=v.p.distance_squared_to(u.p)
		var firm:bool=dist<(138.*138. if v.car>=0 else 79.*79.) or u.flash>0.
		if u.watch_id!=seen_id:
			u.suspicion=0.
			u.invested=0.
		u.watch_id=seen_id
		u.trace=v.p
		u.last_wave=w.s.sensory.seq
		u.suspicion+=.65 if v.moving or v.torch or v.flash else (.34 if v.quiet else .48)
		u.seen=firm or u.suspicion>=1.
		if u.seen:
			u.suspicion=1.
			u.alert=pr.memory
			change(w,u,HUNT,1)
		else:
			u.patience=1.8
			change(w,u,SIGNAL,1)
		return
	if u.seen:
		# The unit can only travel to its last confirmed sighting. Do not
		# follow an unseen player or switch to an undetected co-op seat.
		u.seen=false
		u.search_time=0.
		u.patience=u.alert
		change(w,u,SWEEP,1)
	u.suspicion=maxf(0.,u.suspicion-.34)
	if u.mind!=SWEEP:u.watch_id=0
	var sense:=listen(w,u,pr)
	if sense!=0:
		var quick:bool=u.mind in [SIGNAL,CHECK,SWEEP]
		if not quick:
			u.invested=0.
			change(w,u,SIGNAL,sense)
		elif u.mind==SWEEP or u.invested>=.26:change(w,u,CHECK,sense)
		else:u.evidence=sense
		u.patience=clampf(pr.memory*.87,2.9,7.1)
		u.alert=0.
		u.search_time=0.
	elif u.flash>0. and u.mind in [OFF,BACK,RAID]:
		u.trace=u.wound_from if w.s.time-u.get("wound_at",-2.)<=.15 else u.p-u.dir*62.
		u.patience=pr.memory
		u.invested=0.
		change(w,u,SIGNAL,5)

# >0 is a confirmed co-op seat. 0 patrols, -1 assaults a core, -2
# investigates a fixed position, -3 pauses to look around.
func decide(w,u:Dictionary,dt:float,has_base:bool)->int:
	if not u.has("sense_wait"):prepare_mind(u,w.s)
	if u.alert>20. or u.get("script_target",false):
		# Explicit short-lived target locks used by the isolated training
		# and authored demonstration scenes. Never produced by normal AI.
		u.alert=maxf(0.,u.alert-dt)
		u.script_target=u.alert>0.
		return w.active_player
	u.alert=maxf(0.,u.alert-dt)
	# A diversion buys time against a siege column. Repeated footsteps or
	# a gun emplacement must not hold it forever outside melee range.
	if u.raid and has_base:
		if u.chase_time<0.:
			u.chase_time=minf(0.,u.chase_time+dt)
			u.last_wave=w.s.sensory.seq
			return -1
		if u.mind in [SIGNAL,CHECK,HUNT,SWEEP]:
			u.chase_time+=dt
			if u.chase_time>=5.5+.25*float(u.uid%4):
				return_to_post(w,u,true)
				u.chase_time= -8.25-.4*float(u.uid%4)
				return -1
	elif u.chase_time!=0.:u.chase_time=0.
	u.sense_wait-=dt
	if u.sense_wait<.0001 or u.flash>0.:
		inspect_target(w,u,traits(u),has_base)
		u.sense_wait=.15 if u.mind in [SIGNAL,HUNT] else .2
	if u.seen:
		var id:int=u.watch_id
		if id>0 and (not w.party or w.party.alive(id)):return id
		u.seen=false
		u.patience=u.alert
		change(w,u,SWEEP,1)
	if u.mind in [SIGNAL,CHECK,SWEEP]:
		u.invested+=dt
		u.patience-=dt
		if u.patience<=0.:return_to_post(w,u,has_base)
		else:
			var rel:Vector2=u.trace-u.p
			if u.mind==SIGNAL:
				if rel.length_squared()>.1:u.dir=rel.normalized()
				if u.invested>=.26:change(w,u,CHECK,u.evidence)
				return -3
			if rel.length_squared()<=39.*39.:
				if u.mind!=SWEEP:
					change(w,u,SWEEP,u.evidence)
					u.patience=minf(u.patience,2.3)
				u.dir=u.dir.rotated(dt*2.65)
				u.search_time+=dt
				return -3
			return -2
	if u.raid and has_base:
		if u.mind!=RAID:change(w,u,RAID,0)
		return -1
	if u.mind==RAID:change(w,u,BACK,0)
	if u.mind==BACK:
		u.trace=u.base_post
		if u.p.distance_squared_to(u.trace)>81.*81.:return -2
		change(w,u,OFF,0)
	if u.raid and not u.get("arrived",false):
		u.trace=u.rally
		if u.p.distance_squared_to(u.trace)>92.*92.:return -2
		u.arrived=true
		u.base_post=u.p
	return 0

func contact(id:int,p:Vector2)->bool:
	var v:Person=player_by_id.get(id)
	return v!=null and not v.hide and Cover.clear(v.p,p,v.shell)

func attack_sound(w,u:Dictionary):
	w.fx.emit("creature",u.p,Vector2(u.get("species",0),0.))


# The guardian never leaves the portal's territory. A portal hit always
# commands an immediate return. An unrelated sound only supplies a point
# to inspect. An aimed strike still requires a confirmed unobstructed seat.
const WARDEN={
	"hearing":1.12,"tremor":.63,"ether":1.42,
	"sight":765.,"night":.78,"edge":-.258819,"pursuit":-.906308
}
func guard(w,b:Dictionary)->int:
	var now:float=w.s.time
	var target:=0
	var best:=INF
	if not b.has("last_wave"):
		b.last_wave=0
		b.watch_id=0
		b.trace=w.gate
		b.trail_until=-1.
		b.listen_at=-1.
		b.evidence=0
	for v:Person in people:
		if v.hide or v.p.distance_squared_to(w.gate)>700.*700.:continue
		var delta:Vector2=v.p-b.p
		var ds:=delta.length_squared()
		var held:bool=b.watch_id==v.id
		var reach:float=WARDEN.sight*lerpf(WARDEN.night,1.,v.glow)*v.contrast
		if v.flash or v.torch:reach=maxf(reach,795.)
		var exposed:bool=b.flash>0. or now-w.s.portal.hit<1.4
		if ds>145.*145.:
			if ds>reach*reach:continue
			if not exposed and b.dir.dot(delta)<sqrt(ds)*(WARDEN.pursuit if held else WARDEN.edge):continue
		var score:=ds*(.74 if held else 1.)
		if score>=best or not Cover.clear(v.p,b.p,v.shell):continue
		best=score
		target=v.id
	if target:
		if not b.watch_id:w.fx.emit("gate_call",b.p,Vector2.ZERO)
		b.last_wave=w.s.sensory.seq
		b.trace=player_by_id[target].p
		b.trail_until=now+4.1
		b.evidence=1
	elif now>=b.listen_at:
		b.listen_at=now+.15
		b.mind=CHECK if b.trail_until>now else OFF
		var previous:Vector2=b.trace
		var channel:=listen(w,b,WARDEN)
		if channel and b.trace.distance_squared_to(w.gate)<790.*790.:
			b.evidence=channel
			b.trail_until=now+3.6
		else:b.trace=previous
	b.watch_id=target
	return target
