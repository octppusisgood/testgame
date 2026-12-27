extends Node
## The mixer is presentation-only. It never creates AI stimuli and never
## advances gameplay RNG. A pool, three buses and a few submixed beds serve
## an entire battle. No audio nodes live on creatures or buildings.
const Cover=preload("res://senses/cover.gd")
const Rules=preload("res://senses/field.gd")
const CENTER:=Vector2(640,360)
const BED=["wind","water","rain","night","burn","engine","rotor"]
const BANK=["pebble","toss","switch_lamp","resonance","servo","ally_fire","rustle","splash","rockstep","gravel","thunder"]
const REPORT=["pistol","smg","shotgun","rifle","sniper","lmg","throw","rocket","slash"]
const LIMIT:=26
const RADIUS={"explosion":1610.,"tool_strike":1390.,"rocket":1190.,"shot":1100.,"ally_fire":875.,"defend":960.,"throw":410.,"slash":343.,"jump":184.,"slide":350.,"land":380.,"step":320.,"notice":774.,"creature":680.,"rustle":420.,"pebble":838.,"toss":116.,"switch_lamp":90.,"resonance":490.,"vehicle_hit":880.,"thunder":2000.,"gate_call":970.,"gate_pulse":1120.}
const INTERVAL={"notice":.48,"creature":.24,"rustle":.42,"ally_fire":.16,"defend":.136,"explosion":.081,"xp":.076,"kill":.085,"hit":.068,"shot":.035,"step":.107}
var bank:Dictionary={}
var buses:Array[StringName]=[]
var voices:Array[AudioStreamPlayer2D]=[]
var priority:=PackedFloat32Array()
var beds:Dictionary={}
var goals:Dictionary={}
var gains:Dictionary={}
var limits:Dictionary={}
var rng:=RandomNumberGenerator.new()
var interval:=0.
var last_tick:=-1
var weather_mark:=-1
var next_roll:=-1.
var live:=false
var played:=0
var clipped:=0
var softened:=0
var loop_peak:=0
var max_active:=0
var calls:=0
var signals:Dictionary={}

func read_clip(id:String)->AudioStreamWAV:
	return load("res://senses/bank/"+id+".wav")

func boot(pools:Dictionary):
	rng.seed=901035
	for key in pools:
		bank[key]=pools[key][0].stream
	for key in BANK:bank[key]=read_clip(key)
	Rules.init_profiles()
	for data:Dictionary in Rules.profiles:
		for role in ["call_","strike_"]:
			var key:String=role+"%02d"%data.id
			bank[key]=read_clip(key)
	# Filter before the common output limiter. A private name avoids changing
	# another game's buses or those of a second local presentation.
	for i in 3:
		var index:=AudioServer.bus_count
		var name_id:=StringName("Field_%s_%s"%[get_instance_id(),i])
		AudioServer.add_bus()
		AudioServer.set_bus_name(index,name_id)
		AudioServer.set_bus_send(index,"Master" if i==0 else buses[0])
		buses.append(name_id)
		if i==0:
			var limiter:=AudioEffectLimiter.new()
			limiter.ceiling_db=-1.5
			limiter.threshold_db=-2.5
			AudioServer.add_bus_effect(index,limiter)
		else:
			var filter:=AudioEffectLowPassFilter.new()
			filter.cutoff_hz=2860. if i==1 else 1040.
			filter.resonance=.17
			AudioServer.add_bus_effect(index,filter)
	priority.resize(LIMIT)
	for i in LIMIT:voices.append(make_voice())
	for role in BED:
		var stream:AudioStreamWAV=read_clip(role).duplicate()
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=roundi(stream.get_length()*stream.mix_rate)
		var bed:=make_voice()
		bed.stream=stream
		bed.volume_db=-64.
		beds[role]=bed
		goals[role]=0.
		gains[role]=0.

func make_voice()->AudioStreamPlayer2D:
	var out:=AudioStreamPlayer2D.new()
	out.max_distance=1000000.
	out.attenuation=.01
	out.panning_strength=1.43
	out.bus=buses[0]
	out.position=CENTER
	add_child(out)
	return out

func _exit_tree():
	silence()
	for i in range(buses.size()-1,-1,-1):
		var idx:=AudioServer.get_bus_index(buses[i])
		if idx>0:AudioServer.remove_bus(idx)
	buses.clear()

func silence():
	for voice in voices:
		if is_instance_valid(voice) and voice.playing:voice.stop()
	for id in beds:
		if is_instance_valid(beds[id]) and beds[id].playing:beds[id].stop()
		goals[id]=0.
		gains[id]=0.
	live=false
	interval=0.
	last_tick=-1
	weather_mark=-1
	limits.clear()

static func listener(w)->Vector2:
	if w.party and w.party.view_id!=w.active_player and w.party.personal.has(w.party.view_id):
		return w.party.personal[w.party.view_id].body.player
	return w.s.player

# Project to the real horizontal axis in the isometric view. Nearby sounds
# retain some direction, without hard-panning a step at the player's feet.
static func pan(offset:Vector2)->float:
	return clampf((offset.x-offset.y)*.70710678/(122.+offset.length()*.83),-.975,.975)

static func gain(distance:float,radius:float,transmission:float)->float:
	var u:=clampf(distance/radius,0.,1.)
	return (1.-smoothstep(.31,1.,u))*transmission/(1.+2.38*u*u)

static func channel(amount:float)->int:
	return 2 if amount<.53 else (1 if amount<.96 else 0)

func emit(key:String,level:float,side:float,filter:int,score:float,pitch:=1.)->bool:
	if level<.024 or not bank.has(key):return false
	var chosen:=-1
	var lowest:=score
	var count:=0
	for i in LIMIT:
		if not voices[i].playing:
			chosen=i
			break
		count+=1
		if priority[i]<lowest:
			lowest=priority[i]
			chosen=i
	max_active=maxi(max_active,mini(LIMIT,count+1))
	if chosen<0:
		clipped+=1
		return false
	var v:=voices[chosen]
	if v.playing:v.stop()
	v.stream=bank[key]
	v.position=CENTER+Vector2.RIGHT*minf(610.,absf(side)*560.)*signf(side)
	v.bus=buses[filter]
	v.volume_db=linear_to_db(level)
	v.pitch_scale=pitch*rng.randf_range(.957,1.041)
	priority[chosen]=score
	v.play()
	played+=1
	if filter>0:softened+=1
	return true

func event(w,key:String,p:Vector2,direction:Vector2):
	var s:Dictionary=w.s
	if s.is_empty() or not s.has("field"):return
	var d:Dictionary=s.field
	var at:=listener(w)
	var delta:=p-at
	var ds:=delta.length_squared()
	var reach:float=RADIUS.get(key,624.)
	if ds>reach*reach:return
	var here:bool=ds<32.*32.
	var player:bool=not w.party or w.party.view_id==w.active_player
	if key=="xp" and not player:return
	var weight:=1.
	var pitch:=1.
	var sample:=key
	match key:
		"shot":
			var index:int=d.fired_id if d.fired_id>=0 else d.weapon
			sample=REPORT[clampi(int(w.field.model(index)),0,REPORT.size()-1)]
			if d.mods[index][2]:
				weight=.39
				reach*=.45
				pitch=.89
			else:reach*=maxf(.54,minf(1.52,w.cfg.guns[index].get("noise",1.)))
		"notice","creature":
			var id:int=Rules.profiles[clampi(int(direction.x),0,Rules.profiles.size()-1)].id
			sample=("call_" if key=="notice" else "strike_")+"%02d"%id
			weight=.98 if key=="notice" else .76
		"gate_call":sample="call_30";pitch=.77
		"gate_pulse":sample="strike_30";pitch=.72
		"defend":sample="servo";weight=.74
		"ally_fire":weight=.68
		"vehicle_hit":sample="servo";pitch=.57
		"rustle":weight=.53
		"step":
			sample="splash" if d.weather==2 else ("gravel" if maxf(absf(p.x),absf(p.y))>w.City.TOWN else "rockstep")
			weight=.93 if s.motion=="run" else .67
			reach=415. if s.motion=="run" else 236.
			pitch=1.12 if s.motion=="run" else .95
		"xp":weight=.68
	if not bank.has(sample):return
	calls+=1
	var cooldown:float=INTERVAL.get(key,.026)
	var own:bool=here and player and key in ["step","shot","rocket","hurt","xp","jump","throw","slash","land","reload"]
	var slot:=key+("_own" if own else ("_near" if ds<290.*290. else "_far"))
	if not own and ds>290.*290.:cooldown*=1.45
	if limits.get(slot,-1.)>s.time:return
	var transmission:=1.
	if not here:
		var walls:Array=w.senses.cover.local(w,at,sqrt(ds)+1.)
		transmission=Cover.transmission(at,p,walls)
		if d.weather==2 and key!="thunder":weight*=.83
	var volume:=weight*gain(sqrt(ds),reach,transmission)
	var score:=volume+(1.2 if own else (1. if key in ["notice","hurt","pebble","resonance","toss"] else (.49 if key=="creature" else 0.)))
	if emit(sample,volume,pan(delta),channel(transmission),score,pitch):
		limits[slot]=s.time+cooldown
		signals[key]=signals.get(key,0)+1

func update_environment(w):
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var at:=listener(w)
	var weather:int=d.weather
	var mix:float=w.senses.lights.night_mix
	var inside:float=.27 if d.inside>=0 else 1.
	var river:=maxf(0.,absf(at.x-w.City.MID)-(w.City.EAST-w.City.WEST)*.5)
	var coast:=maxf(0.,w.City.coast_y(at.x)-at.y)
	goals.wind=(.30+weather*.078+.17*smoothstep(2700.,3900.,-at.x))*inside
	goals.water=.54*(1.-smoothstep(20.,412.,minf(river,coast)))*inside
	goals.rain=.62*inside if weather==2 else 0.
	goals.night=.57*mix*inside if weather!=2 else 0.
	if weather!=weather_mark:
		weather_mark=weather
		next_roll=s.time+4.8
	if weather==2 and s.time>=next_roll:
		emit("thunder",.53*inside,rng.randf_range(-.88,.88),1,.23,.93)
		next_roll=s.time+rng.randf_range(14.,27.)
	var closest:=INF
	var burning:Vector2
	for pos:Vector2 in w.senses.lights.burning:
		var ds:=at.distance_squared_to(pos)
		if ds>=closest or ds>468.*468.:continue
		closest=ds
		burning=pos
	for car:Dictionary in d.cars:
		if car.hp>0. or s.time-car.get("wreck_at",-99.)>3.2:continue
		var ds:=at.distance_squared_to(car.p)
		if ds>=closest or ds>468.*468.:continue
		closest=ds
		burning=car.p
	goals.burn=0.
	if closest<INF:
		var transmission:=Cover.transmission(at,burning,w.senses.cover.local(w,at,470.))
		goals.burn=.71*gain(sqrt(closest),468.,transmission)
		beds.burn.position=CENTER+Vector2.RIGHT*pan(burning-at)*540.
		beds.burn.bus=buses[channel(transmission)]
	goals.engine=0.
	goals.rotor=0.
	# One nearest running motor of each type. The physical pulse bus still
	# contains every driver even when a more prominent sound wins this mix.
	for index in w.senses.lights.drivers:
		if index<0 or index>=d.cars.size():continue
		var c:Dictionary=d.cars[index]
		var offset:Vector2=c.p-at
		if c.hp<=0. or c.fuel<=0. or offset.length_squared()>996.*996.:continue
		var speed:float=0.
		if d.riding==index:speed=s.vel.length()
		elif w.party:
			for person in w.senses.people:
				if person.car==index:
					speed=Rules.local_actor(w,person.id).vel.length()
					break
		if speed<.1 and d.riding!=index:speed=c.get("motor_speed",0.)
		var ratio:=clampf(speed/390.,0.,1.)
		var transmission:=Cover.transmission(at,c.p,w.senses.cover.local(w,at,997.)) if offset.length_squared()>4. else 1.
		var power:float=(.34+.46*ratio)*gain(offset.length(),996.,transmission)
		var role:="rotor" if c.fly else "engine"
		if power<=goals[role]:continue
		goals[role]=power
		beds[role].pitch_scale=.89+ratio*(.32 if c.fly else 1.12)
		beds[role].position=CENTER+Vector2.RIGHT*pan(offset)*540.
		beds[role].bus=buses[channel(transmission)]

func step(w,dt:float,enabled:bool):
	if not enabled or w.s.is_empty():
		if live:silence()
		return
	if w.s.tick<last_tick:silence()
	last_tick=w.s.tick
	live=true
	interval-=dt
	if interval<=0.:
		interval=.081
		update_environment(w)
	var playing:=0
	for tag in beds:
		var bed:AudioStreamPlayer2D=beds[tag]
		var value:float=move_toward(gains[tag],goals[tag],dt*(2.5 if tag in ["engine","rotor"] else .86))
		gains[tag]=value
		if value>.003:
			bed.volume_db=linear_to_db(value)
			if not bed.playing:bed.play()
			playing+=1
		elif bed.playing:bed.stop()
	loop_peak=maxi(loop_peak,playing)
