extends RefCounted
## One authoritative city, one simulation tick for the whole party. A slot owns
## only its personal records. Systems that operate on the current player see
## exactly that slot; no copy of a shared container or building is made.
const MAX_PLAYERS:=5
const CLOCK:=1./60.
const COLORS=[Color("ffcf68"),Color("58ead7"),Color("91beff"),Color("ffa99d"),Color("d5a6ff")]
const BODY=["player","face","vel","motion","phase","duck","stamina","exhausted","air","height","land","aiming","focus_aim","ammo","reload","cd","hurt","combat","attack","pitch","hp","hunger","hungry_tick","pad","pull_tick"]
const KIT=["mark","guns","slots","weapon","clip","reserve","types","level","mods","special","buff","cash","parts","armor","grenades","serum","exposure","roll","inv","melee","toxin","inside","task","riding","target","perks","mastery","mut","mut_cache","wind","kill_timer","treat","bounty","police","permit","charges","supply_ready","recovery","imprint","worn","unarmed","stow_at","fist_at","fist_side","fist_dir","fist_pending","fist_hit","fist_hit_at","fist_combo","scopes","rounds","fired_at","fired_id","fired_phase","fire_type","fire_vec","aim","aim_set","cast_at","swap_at","dash","dash_dir","times","active_slot","snared","blind","rift_tools","cut_dir","cut","cut_time","cut_range","cut_full","trigger_state","proc_note","proc_until"]
var wref:WeakRef
var world:
	get:return wref.get_ref()
var personal:Dictionary={}
var template:Dictionary={}
var names:={}
var local_id:=1
var view_id:=1
var next_ticket:=1
var actors:Array=[]
var tick_input:Dictionary={}
var ends:Dictionary={}
var markers:Dictionary={}
var spectator:=0
var snapshot_id:=0
var advancing:=false
# -1 credits the focused combatant, 0 credits only the shared camp.
var scorer:=-1
var before_tick:Callable
var seat_order:Array=[]
var supplies:Dictionary={}
var order_handler:Callable=preload("res://coop/orders.gd").apply
var party_seed:=0

func bind(w,seat:=1):
	wref=weakref(w)
	w.party=self
	w.active_player=1
	w.pick_enemy=pick
	local_id=seat
	view_id=seat
	party_seed=w.s.id
	personal={1:_slot(1)}
	seat_order=[1]
	_default_keys(w)
	record()
	template=personal[1].duplicate(true)
	refresh()

func _default_keys(w):
	if not w.s.has("pull_tick"):w.s.pull_tick=-w.energy.RECAST_TICKS
	if not w.s.has("focus_aim"):w.s.focus_aim=false
	var d=w.s.field
	for pair in [["cut",0],["cut_time",-10.],["cut_range",0.],["cut_full",false],["trigger_state",{}],["proc_note",""],["proc_until",0.],["cut_dir",Vector2.ZERO],["fist_combo",false],["fist_hit",Vector2.ZERO],["fist_hit_at",-10.],["fired_phase",0]]:
		if not d.has(pair[0]):d[pair[0]]=pair[1]

func _slot(id:int)->Dictionary:
	return {"id":id,"body":{},"kit":{},"look":Vector2.ZERO,"noise":0.,"note":"","note_time":0.,"gesture":{},"stride":Vector2.ZERO,"step":-1,"steer":0.,"hot":{},"totals":{},"equipped":{},"scan":-999,"sensed":[],"offline_since":-1,"kills":0,"joined":0}

func record():
	var w=world
	var seat:Dictionary=personal[w.active_player]
	var state:Dictionary=w.s
	var data:Dictionary=state.field
	var b:Dictionary=seat.body
	var d:Dictionary=seat.kit
	for k in BODY:b[k]=state[k]
	for k in KIT:d[k]=data[k]
	seat.look=w.look
	seat.noise=w.noise
	seat.note=w.note
	seat.note_time=w.note_time
	seat.gesture=w.performance_cue
	seat.stride=w.stride_velocity
	seat.step=w.stride_tick
	seat.steer=w.field.last_steer_step
	seat.hot=w.field.hot_weapons
	seat.totals=w.field.mod_totals
	seat.equipped=w.field.equipped_mods
	seat.scan=w.energy.scan_tick
	seat.sensed=w.energy.sensed

func focus(id:int):
	if id==world.active_player:return
	record()
	_restore(id)

func _restore(id:int):
	var w=world
	var seat:Dictionary=personal[id]
	w.active_player=id
	w.s.merge(seat.body,true)
	w.s.field.merge(seat.kit,true)
	w.field.a=w.s.players[id]
	w.look=seat.look
	w.noise=seat.noise
	w.note=seat.note
	w.note_time=seat.note_time
	w.performance_cue=seat.gesture
	w.stride_velocity=seat.stride
	w.stride_tick=seat.step
	w.field.last_steer_step=seat.steer
	w.field.hot_weapons=seat.hot
	w.field.mod_totals=seat.totals
	w.field.equipped_mods=seat.equipped
	w.energy.scan_tick=seat.scan
	w.energy.sensed=seat.sensed

func deploy_position(id:int,origin:Vector2)->Vector2:
	var w=world
	var sweep:Vector2=[Vector2(-147,17),Vector2(148,17),Vector2(-81,-67),Vector2(81,-67)][id-2]
	var best:=origin
	var score:=-INF
	for i in 20:
		var off:Vector2=sweep if i==0 else Vector2.from_angle((i+id*5)*2.399963)*Vector2(164,92)
		var at:Vector2=w.walkable(origin+w.ground(off),21.)
		var pixel:Vector2=w.iso(at-origin)
		var gain:float=-pixel.distance_to(sweep)*.28
		for actor in actors:
			var dp:Vector2=w.iso(at-actor.body.player).abs()
			if dp.x<70. and dp.y<101.:gain-=122.-maxf(dp.x,dp.y)
		for enemy in w.crowd.units:
			if enemy.hp>0. and at.distance_squared_to(enemy.p)<85.*85.:gain-=110.
		if gain>score:
			best=at
			score=gain
			if score>-.1:break
	return best

func commander(m:Dictionary)->Dictionary:
	var id:int=m.get("commander",0)
	if id==0 or id==world.active_player or not alive(id):return {}
	return personal[id]

func join(id:int,goods:=[],skills:=[0,1,2],loadout:Dictionary={})->bool:
	if id<2 or id>MAX_PLAYERS or personal.has(id):return false
	var w=world
	var pos:=Vector2(0,300)
	var anchor:int=first_alive()
	if anchor>0:pos=w.s.player if anchor==w.active_player else personal[anchor].body.player
	var slot:=template.duplicate(true)
	slot.id=id
	slot.joined=w.s.tick
	slot.body.player=deploy_position(id,pos)
	slot.note="已接入队伍 · 战场与营地共享"
	slot.note_time=3.2
	personal[id]=slot
	w.s.players[id]=w.Skills.fresh(skills,w.Catalog.goods(w.cfg,goods),party_seed*971+id*431)
	seat_order.append(id)
	seat_order.sort()
	var last:int=w.active_player
	focus(id)
	w.s.hp=w.life()
	if w.Catalog.Roster.valid(loadout):w.Catalog.Roster.issue(w,loadout)
	focus(last)
	refresh()
	return true

func alive(id:int)->bool:
	if not personal.has(id) or ends.has(id):return false
	return world.s.hp>0. if world.active_player==id else personal[id].body.hp>0.

func first_alive()->int:
	for id in seat_order:
		if alive(id):return id
	return 0

func refresh():
	record()
	actors.clear()
	for id in seat_order:
		if alive(id):actors.append(personal[id])
	if not alive(local_id) and not actors.is_empty():
		if not alive(spectator):spectator=actors.front().id
		view_id=spectator
	else:view_id=local_id

func spectate():
	refresh()
	if actors.is_empty() or alive(local_id):return
	for i in actors.size():
		if actors[i].id==spectator:
			spectator=actors[(i+1)%actors.size()].id
			view_id=spectator
			focus(view_id)
			break

func pick()->Dictionary:
	var w=world
	var cmd:Dictionary=tick_input
	var wanted:int=cmd.get("pick",0)
	if wanted<=0:return {}
	var aim:Vector2=cmd.get("aim",Vector2.ZERO)
	var offset:Vector2=cmd.get("offset",Vector2.ZERO)
	if offset.length_squared()>192.*192.:return {}
	for u:Dictionary in w.crowd.units:
		if u.uid!=wanted or u.hp<=0:continue
		var actual:Vector2=w.screen(u.p)-w.screen(w.s.player)
		var height:float=w.rift.HEIGHT[clampi(u.get("tier",0),0,8)]
		if (aim-actual-offset).length_squared()>52.*52. or offset.length()>height*1.7+18.:return {}
		return {"unit":u,"offset":offset}
	return {}

func busy(id:int,ignore:=-1)->bool:
	if id<0:return false
	var w=world
	for slot in actors:
		if slot.id==ignore:continue
		var seat:int=w.s.field.riding if w.active_player==slot.id else slot.kit.riding
		if seat==id:return true
	return false

func unseat(car:Dictionary):
	var w=world
	var d:Dictionary=w.s.field
	var from:int=w.active_player
	for slot in actors:
		if slot.id==from or slot.kit.riding<0:continue
		if not is_same(d.cars[slot.kit.riding],car):continue
		focus(slot.id)
		d.riding=-1
		var exit=w.Driving.exit_point(w,car)
		w.field.seat_transition(exit if exit!=null else w.walkable(car.p))
		w.info("载具被击毁，已下车")
		focus(from)
		return

func evict(house:int):
	for slot in actors:
		if slot.id==world.active_player:continue
		if slot.kit.inside==house:slot.kit.inside=-1
		if slot.kit.task.get("id",-1)==house:slot.kit.task={}

func hit_circle(at:Vector2,r:float,amount:float,expose:bool):
	var w=world
	var prev:int=w.active_player
	for slot in actors:
		var p:Vector2=w.s.player if w.active_player==slot.id else slot.body.player
		if p.distance_squared_to(at)>=r*r:continue
		focus(slot.id)
		if w.s.field.riding>=0:continue
		w.hurt(amount)
		if expose and w.s.hurt>.4:w.s.field.exposure=minf(100.,w.s.field.exposure+8.)
	focus(prev)

func nearest(at:Vector2)->int:
	var id:=0
	var best:=INF
	var w=world
	for slot in actors:
		if not alive(slot.id):continue
		var p:Vector2=w.s.player if slot.id==w.active_player else slot.body.player
		var ds:=at.distance_squared_to(p)
		if ds<best:
			best=ds
			id=slot.id
	return id

func under(at:Vector2,r:float)->bool:
	for slot in actors:
		if at.distance_squared_to(slot.body.player)<r*r:return true
	return false


func disconnect_slot(id:int):
	if personal.has(id) and alive(id):personal[id].offline_since=world.s.tick
func reconnect_slot(id:int):
	if personal.has(id):personal[id].offline_since=-1

func close_slot(id:int,result:String):
	if ends.has(id) or not personal.has(id):return
	var w=world
	focus(id)
	var s:Dictionary=w.s
	var saved:Array=w.Catalog.goods(w.cfg)
	if result=="extract" and not s.pad.is_empty() and s.pad.left<=0. and s.pad.reason.is_empty(): saved=s.pad.goods.duplicate()
	ends[id]={"outcome":result,"tick":s.tick,"cargo":saved,"kills":personal[id].kills}
	s.pad={}
	s.field.riding=-1
	s.field.inside=-1
	s.field.task={}
	s.field.rounds.clear()
	s.field.orders=s.field.orders.filter(func(order):return order.get("owner",0)!=id)
	w.energy.release_owner(s,id)
	markers.erase(id)
	record()

func resolve():
	var w=world
	var s:Dictionary=w.s
	for id in seat_order:
		if not ends.has(id) and not alive(id):close_slot(id,"dead")
	var victory:="gate" if s.portal.hp<=0 else ("survive" if s.time>=w.max_time else "")
	for slot in actors:
		if not alive(slot.id):continue
		focus(slot.id)
		if victory!="":
			var completed:bool=not s.pad.is_empty() and s.pad.left<=0. and s.pad.reason==""
			var cargo:Array=s.pad.goods.duplicate() if completed else []
			close_slot(slot.id,victory)
			if completed:ends[slot.id].cargo=cargo
		elif not s.pad.is_empty() and s.pad.left<=0.:
			close_slot(slot.id,"extract")
	if first_alive()==0:
		var outcome:="dead"
		for row in ends.values():
			if row.outcome in ["gate","survive"]:outcome=row.outcome;break
			if row.outcome=="extract":outcome="extract"
		w.finish(outcome)
	refresh()
	focus(view_id)

func advance(inputs:Dictionary,orders:Array=[]):
	var w=world
	var s:Dictionary=w.s
	if s.outcome!="":return
	advancing=true
	if before_tick.is_valid():before_tick.call(w)
	# Commands have already been ordered by the host. Every action is checked
	# again against the state left by its predecessor on this exact tick.
	for order in orders:
		var id:int=order[0]
		if not personal.has(id):continue
		if order[1]=="lost":disconnect_slot(id);continue
		if order[1]=="back":reconnect_slot(id);continue
		if not alive(id):continue
		focus(id)
		if order[1]=="leave":close_slot(id,"abandon")
		elif order_handler.is_valid():order_handler.call(self,order)
	refresh()
	var leader:=first_alive()
	if leader==0:resolve();advancing=false;return
	s.tick+=1
	s.time=s.tick/60.
	for slot in actors:
		var id:int=slot.id
		focus(id)
		w.note_time-=CLOCK
		tick_input=inputs.get(id,{}) if slot.offline_since<0 else {}
		w._move(CLOCK,tick_input)
		if s.tick%30==1 or not slot.has("life"):slot.life=w.life()
		w._step_status(CLOCK)
	tick_input={}
	focus(leader)
	w.civilians.tick(w,CLOCK)
	w._step_fallen(CLOCK)
	if s.portal.hp>0:
		# Personal weapon timers run once per avatar. Camp jobs, vehicles,
		# backing supplies, hostile casts, day cycle and crowd run only once.
		for slot in actors:
			if slot.id==leader:continue
			focus(slot.id)
			w.field.field_step(CLOCK,false)
			w._survival(CLOCK)
			if s.hunger<34 and s.ration>0:
				var base:Dictionary=w.core()
				if not base.is_empty() and s.player.distance_to(base.p)<340:
					s.ration-=1
					s.hunger+=56
		focus(leader)
		w.field.field_step(CLOCK,true)
		record()
		scorer=0
		w._shared_step(CLOCK)
		scorer=-1
		for i in actors.size():
			# Rotate tie order. A contested drop is consumed once, by the
			# avatar that actually launched its flight, never by all players.
			var id:int=actors[(s.tick+i)%actors.size()].id
			if not alive(id):continue
			focus(id)
			w.pickups(CLOCK)
			w._transfer(CLOCK)
			if personal[id].offline_since>=0 and s.tick-personal[id].offline_since>=5400:
				close_slot(id,"abandon")
		w.energy.advance_air(w,CLOCK,true)
	resolve()
	advancing=false

func imprint()->int:
	# Lightweight consistency check; visual effects and per-screen camera
	# offsets are deliberately excluded from the authoritative state.
	record()
	var w=world
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	var audit:=[s.tick,s.kills,s.rescued,s.outcome,s.portal.hp,s.boss.p,s.boss.hp,w.rng.state,s.nests.size(),d.warehouse,d.orders,d.energy,d.fuel,d.shells,s.supply,s.drops.size(),s.boxes.size(),d.members.size(),s.buildings.size(),w.crowd.units.size()]
	for slot in personal.values():
		var a:Dictionary=w.s.players[slot.id]
		var b:Dictionary=slot.body
		var k:Dictionary=slot.kit
		audit.append([slot.id,b.player,b.hp,b.hunger,b.stamina,b.ammo,k.armor,k.parts,k.cash,k.weapon,k.inside,k.riding,k.task,k.exposure,a.bag,a.level,a.xp,a.credits,ends.has(slot.id),a.get("agent_id"),a.get("agent_suit"),a.get("duty"),a.get("instrument"),a.get("sense"),k.special,k.clip])
	for row in s.buildings:audit.append([row.id,row.p,row.hp,row.get("up",0),row.get("imprint",0)])
	for car in d.cars:audit.append([car.p,car.hp,car.fuel,car.cargo,car.get("headlights")])
	for h in d.houses:audit.append([h.hp,h.looted,h.claimed,h.citizens])
	for m in d.members:audit.append([m.id,m.hp,m.p,m.job])
	for u in w.crowd.units:audit.append([u.uid,u.p,u.hp,u.get("designated",0.),u.get("radar_until",0.),u.get("slow",0.),u.get("mind",0),u.get("watch_id",0),u.get("trace"),u.get("patience",0.),u.get("last_wave",0),u.get("chase_time",0.),u.get("suspicion",0.),u.get("sense_wait",0.)])
	audit.append([s.get("sensory"),s.boss.get("watch_id",0),s.boss.get("trace"),s.boss.warn,s.boss.mark])
	audit.append(s.get("command_until",0.))
	return hash(audit)

