extends RefCounted

# Public save state. All spatial data below is derived and can be discarded.
var units: Array = []
var health := 48.0
var speed := 64.0
var hit_damage := 4.0
var attack_interval := 1.35
var body_radius := 16.0
var building_radius := 22.0
var player_reach := 49.0
var simulation_hz := 20.0
var neighbor_limit := 8

# A padded grid provides both a spatial index and shared routes. Static
# footprints block routes; player walls can be attacked to open a route.
const SenseTiming=preload("res://tests/load_marks.gd")
const CITY=preload("res://city/layout.gd")
const Driving=preload("res://city/driving.gd")
const LIMIT := CITY.LIMIT+120.
const CELL := 40.0
const N := int(LIMIT*2./CELL)+2
const SIZE := N * N
const BUCKETS := (N+3)>>2
const STEPS := [-1, 1, -N, N]
const NEAR := [0, -1, 1, -N, N, -N-1, -N+1, N-1, N+1]
var serial:=0
var _indexed:=false
var _timer := 0.0
var batch_phase:=-1

# The interpolation offset is only needed during a flash / a strike.
func pose_age(u:Dictionary)->float:
	if batch_phase<0:return _timer
	return posmod(batch_phase-int(u.get("uid",0)),3)/60.
var _head := PackedInt32Array()
var _next := PackedInt32Array()
var _blocked := PackedByteArray()
var _touch:=PackedByteArray()
var _ready_radius:=-1.
var _geometry: Array = []
var _structures: Dictionary = {}
var _footprints: Dictionary = {}
var _vehicles: Dictionary = {}
var _static_cells:=PackedByteArray()
var _parked:=PackedVector2Array()
# Each destination holds its own resumable breadth-first frontier. Only search
# until the requesting agent's cell has a known distance. The next distant
# agent extends the same search. Geometry changes invalidate both frontiers.
class Route:
	var goal:=-1
	var shape:=Rect2()
	var first:=0
	var tail:=0
	var cost:=PackedInt32Array()
	var queue:=PackedInt32Array()

	func _init(size:int):
		cost.resize(size)
		queue.resize(size)

# Search targets are fixed evidence points. Reuse a limited set of
# frontiers for shared acoustics, separate from live-player routing.
var _trace_routes:Dictionary={}
func trace_route(goal:int)->Route:
	if _trace_routes.has(goal):return _trace_routes[goal]
	var route:Route
	if _trace_routes.size()>=16:
		var oldest:int=_trace_routes.keys()[0]
		route=_trace_routes[oldest]
		_trace_routes.erase(oldest)
	else:route=Route.new(SIZE)
	_seed(goal,route,Rect2())
	_trace_routes[goal]=route
	return route

var _player_route:=Route.new(SIZE)
var _camp_route:=Route.new(SIZE)
var _party_routes:Dictionary={}
var _ready_grid:=false
var _points:=PackedVector2Array()
var _cells:=PackedInt32Array()

func _init() -> void:
	_head.resize(SIZE)
	_blocked.resize(SIZE)
	_touch.resize(SIZE)

func spawn(pos: Vector2, kind: int, raid: bool) -> void:
	var idx := units.size()
	serial+=1
	_indexed=false
	units.append({"uid":serial,"spawn_pos":pos,"p": pos, "dir": Vector2.LEFT, "step":float(idx%4), "alert":0.0, "attack":0.0, "kind": kind, "raid": raid, "hp": health if kind==0 else health*1.8,
		"cd": 0.3 + (idx % 11) * 0.04, "flash": 0.0})

func hit(u: Dictionary, amount: float, m) -> void:
	if u.hp <= 0.0 or amount <= 0.0:
		return
	if u.has("species") and u.tier>=2:
		amount=m.rift.hit_amount(u,amount)
		if amount<=0:
			u.flash=.06
			return
	u.hp -= amount
	u.flash = 0.09
	if u.hp <= 0.0:
		m.rift.die(m,u)
		m.enemy_dead(u.p,u.kind,u.get("tier",0))

func reindex_ids():
	_indexed=false
	for u in units: serial=maxi(serial,u.get("uid",0))
	for u in units:
		if not u.has("uid"):
			serial+=1
			u.uid=serial

# Bullets and defenders can ask for targets between AI movement ticks.
# Rebuild on demand after a spawn or a swap-removal, once for all callers.
func index_units():
	_indexed=true
	_points.resize(units.size())
	_cells.resize(units.size())
	_head.fill(-1)
	_next.resize(units.size())
	for id in units.size():
		var point:Vector2=units[id].p
		_points[id]=point
		var i:=_cell(point)
		_cells[id]=i
		_next[id]=_head[i]
		_head[i]=id

func close_ids(p:Vector2,reach:float)->PackedInt32Array:
	if not _indexed or _next.size()!=units.size():index_units()
	var ids:=PackedInt32Array()
	var pad:=Vector2.ONE*(reach+20.)
	var lo:=_cell(p-pad)
	var hi:=_cell(p+pad)
	for y in range(int(lo/N),int(hi/N)+1):
		for x in range(lo%N,hi%N+1):
			var j:=_head[x+y*N]
			while j!=-1:
				ids.append(j)
				j=_next[j]
	ids.sort()
	return ids

func near_path(a:Vector2,b:Vector2)->Array:
	if units.size()<50:return units
	if not _indexed or _next.size()!=units.size():index_units()
	var box=Rect2(a,b-a).abs().grow(80.)
	var lo=_cell(box.position)
	var hi=_cell(box.end)
	var result=[]
	for y in range(int(lo/N),int(hi/N)+1):
		for x in range(lo%N,hi%N+1):
			var idx=_head[x+y*N]
			while idx!=-1:
				result.append(units[idx])
				idx=_next[idx]
	return result

func _cell(p: Vector2) -> int:
	return clampi(int((p.x + LIMIT) / CELL), 0, N - 3) + 1 + N * (clampi(int((p.y + LIMIT) / CELL), 0, N - 3) + 1)

func _center(i: int) -> Vector2:
	return Vector2(i % N, int(i / N)) * CELL - Vector2.ONE * (LIMIT + CELL * 0.5)

func _index(map: Dictionary, bounds: Rect2, data: Variant) -> void:
	var a := _cell(bounds.position)
	var b := _cell(bounds.end)
	for y in range(int(a / N), int(b / N) + 1):
		for x in range(a % N, b % N + 1):
			var i: int = x + y * N
			if not map.has(i):
				map[i] = []
			map[i].append(data)

# Buckets collect large footprints separately from the finer pursuit field.
# There is no per-cell allocation for solid interiors or open road.
func _bucket(cell:int)->int:
	return ((cell%N)>>2)+(((cell/N)>>2)*BUCKETS)

# A moving car should never invalidate the city-wide routing field. Broad
# phase is shared by all enemies and rebuilt only at the swarm tick rate.
func _index_vehicles(m):
	_vehicles.clear()
	var d:Dictionary=m.s.field
	var moving:Dictionary={d.riding:true}
	if m.party:
		for slot in m.party.actors:moving[slot.kit.riding]=true
	for actor:Dictionary in d.members:
		if actor.job==9 and actor.hp>0.: moving[actor.seat]=true
	var parked:=PackedVector2Array()
	for id in d.cars.size():
		var car:Dictionary=d.cars[id]
		if car.hp<=0. or Driving.airborne(m,car): continue
		var f:=Driving.axis(car.dir)
		var half:=Driving.size(car.model)
		var span:=Driving.extent(f,half)+Vector2.ONE*(player_reach+CELL)
		var a:=_bucket(_cell(car.p-span))
		var b:=_bucket(_cell(car.p+span))
		var entry=[car,f,half,moving.has(id)]
		if not entry[3]:
			parked.append(car.p)
			parked.append(f)
			parked.append(half)
		for row in range(a/BUCKETS,b/BUCKETS+1):
			for key in range(row*BUCKETS+a%BUCKETS,row*BUCKETS+b%BUCKETS+1):
				if not _vehicles.has(key): _vehicles[key]=[]
				_vehicles[key].append(entry)
	# Only a change of parked footprint (including boarding and destruction)
	# requires a new path field. Moving actors stay in the local buckets.
	if parked==_parked: return
	_parked=parked
	_blocked=_static_cells.duplicate()
	for step in range(0,parked.size(),3):
		var center:=parked[step]
		var axis:=parked[step+1]
		var box:=parked[step+2]
		var span:=Driving.extent(axis,box)+Vector2.ONE*(body_radius+CELL)
		var lo:=_cell(center-span)
		var hi:=_cell(center+span)
		for row in range(lo/N,hi/N+1):
			for j in range(row*N+lo%N,row*N+hi%N+1):
				if Driving.gap(_center(j)-center,axis,box)<body_radius+5.: _blocked[j]=1
	_player_route.goal=-1
	_camp_route.goal=-1
	_party_routes.clear()
	_trace_routes.clear()

func _vehicle_contact(nearby:Array,p:Vector2,q:Vector2)->bool:
	for body in nearby:
		var car:Dictionary=body[0]
		if car.hp<=0.: continue
		var dist:=Driving.gap(q-car.p,body[1],body[2])
		if dist<body_radius and dist<=Driving.gap(p-car.p,body[1],body[2]): return true
	return false

func _vehicle_target(nearby:Array,p:Vector2,goal:Vector2,dir:Vector2)->Dictionary:
	var chosen:Dictionary={}
	var best:=minf(player_reach,p.distance_to(goal))
	for body in nearby:
		var car:Dictionary=body[0]
		if car.hp<=0.: continue
		var distance:=Driving.gap(p-car.p,body[1],body[2])
		if distance>best: continue
		# Measure melee range to the nearest panel, never the chassis center.
		# Prefer routing around parked cover. Attack it if the target is
		# taking cover immediately behind it, or riding in it.
		if goal!=car.p and (p.distance_squared_to(goal)>player_reach*player_reach or Driving.ray_distance(car,p,dir,player_reach)==INF): continue
		chosen=car
		best=distance
	return chosen

func _rebuild(blocks: Array, river:Array) -> void:
	_geometry = blocks.duplicate()
	_ready_radius=body_radius
	_blocked.fill(0)
	_touch.fill(0)
	_footprints.clear()
	# Padding serves queries only. Excluding it here prevents routes around
	# the map edge that would hit the actual movement clamp.
	var pad:=ceili((LIMIT-CITY.LIMIT+body_radius)/CELL+.5)
	for r in pad:
		for i in N:
			_blocked[r*N+i]=1
			_blocked[SIZE-1-r*N-i]=1
			_blocked[i*N+r]=1
			_blocked[i*N+N-1-r]=1
	for rect: Rect2 in blocks+river:
		var grown:=rect.grow(body_radius)
		# One extra unit keeps routes off exact tangencies where a diagonal
		# approach can converge just short of the edge due to rounding.
		var clear:=grown.grow(1.)
		var x0:=clampi(ceili((clear.position.x+LIMIT)/CELL+.5),1,N-1)
		var x1:=clampi(ceili((clear.end.x+LIMIT)/CELL+.5),1,N-1)
		var y0:=clampi(ceili((clear.position.y+LIMIT)/CELL+.5),1,N-1)
		var y1:=clampi(ceili((clear.end.y+LIMIT)/CELL+.5),1,N-1)
		for y in range(y0,y1):
			for k in range(y*N+x0,y*N+x1): _blocked[k]=1
		# Register the exact rect near its edge for sliding and cornering.
		var a:=_cell(grown.position-Vector2.ONE*CELL)
		var b:=_cell(grown.end+Vector2.ONE*CELL)
		for y in range(a/N,b/N+1):
			for k in range(y*N+a%N,y*N+b%N+1): _touch[k]=1
		var lo:=_bucket(a)
		var hi:=_bucket(b)
		for y in range(lo/BUCKETS,hi/BUCKETS+1):
			for k in range(y*BUCKETS+lo%BUCKETS,y*BUCKETS+hi%BUCKETS+1):
				if not _footprints.has(k): _footprints[k]=[]
				_footprints[k].append(grown)
	_player_route.goal=-1
	_camp_route.goal=-1
	_party_routes.clear()
	_trace_routes.clear()
	_static_cells=_blocked.duplicate()
	_parked.clear()
	_ready_grid=true

func _seed(goal:int,route:Route,exterior:Rect2) -> void:
	route.goal=goal
	route.shape=exterior
	route.first=0
	var flow:=route.cost
	var queue:=route.queue
	flow.fill(-1)
	var tail:=0
	if exterior.has_area():
		# An occupied building is solid. Route to its accessible perimeter.
		var border:=exterior.grow(body_radius+CELL)
		var a:=_cell(border.position)
		var b:=_cell(border.end)
		for y in range(int(a / N), int(b / N) + 1):
			for x in range(a % N, b % N + 1):
				var idx:=x+y*N
				if _blocked[idx]!=0 or not border.has_point(_center(idx)): continue
				flow[idx]=0
				queue[tail]=idx
				tail+=1
	if tail==0:
		# A flyer can be over water. Seed the nearest actual shore, rather
		# than leaving a search trapped in the middle of a blocked footprint.
		var seed:=goal
		if _blocked[seed]!=0:
			var best:=INF
			var gx:=goal%N
			var gy:=int(goal/N)
			for r in range(1,N):
				if r*r>best: break
				for y in range(maxi(1,gy-r),mini(N-2,gy+r)+1):
					for x in range(maxi(1,gx-r),mini(N-2,gx+r)+1):
						if abs(x-gx)!=r and abs(y-gy)!=r: continue
						var dist:=(x-gx)*(x-gx)+(y-gy)*(y-gy)
						if dist<best and _blocked[x+y*N]==0:
							seed=x+y*N
							best=dist
		flow[seed]=0
		queue[0]=seed
		tail=1
	route.tail=tail

func _flood(target:int,route:Route) -> void:
	if SenseTiming.active:SenseTiming.start("path")
	var first:=route.first
	var tail:=route.tail
	var flow:=route.cost
	var queue:=route.queue
	# All neighbours of a popped cell are processed before yielding. That
	# keeps equal-cost ties independent of the order of requesting units.
	while first<tail and flow[target]<0:
		var i:=queue[first]
		first+=1
		var cost:=flow[i]+1
		var j:=i-1
		if _blocked[j]==0 and flow[j]<0:
			flow[j]=cost
			queue[tail]=j
			tail+=1
		j=i+1
		if _blocked[j]==0 and flow[j]<0:
			flow[j]=cost
			queue[tail]=j
			tail+=1
		j=i-N
		if _blocked[j]==0 and flow[j]<0:
			flow[j]=cost
			queue[tail]=j
			tail+=1
		j=i+N
		if _blocked[j]==0 and flow[j]<0:
			flow[j]=cost
			queue[tail]=j
			tail+=1
	route.first=first
	route.tail=tail
	if SenseTiming.active:SenseTiming.stop("path")

# A bank may bisect an otherwise legal cell. Its centre cannot carry a
# distance. Enter a neighbouring walkable cell before following the field.
func _leave_edge(p:Vector2,i:int,goal:Vector2)->Vector2:
	var best:=INF
	var choice:=goal
	for offset:int in NEAR:
		var j:=i+offset
		if _blocked[j]!=0: continue
		var centre:=_center(j)
		var score:=p.distance_squared_to(centre)+centre.distance_to(goal)*.05
		if score<best:
			choice=centre
			best=score
	return p.direction_to(choice)

func _direction(p: Vector2, i: int, goal: Vector2, flow: PackedInt32Array) -> Vector2:
	var delta := goal - p
	var cost := flow[i]
	if cost <= 1:
		return delta.normalized()
	# Keep the desired heading in open streets. Steer to a free cell
	# centre near obstacles to stop agents sticking to corners.
	var next := -1
	var score := -INF
	# Pick a consistent side even when directly facing the center of a
	# parked vehicle. Scoring against the moving point would flip the tie
	# every tick and leave the pursuer oscillating in its current cell.
	var toward:=goal-_center(i)
	for offset: int in STEPS:
		var j := i + offset
		if flow[j] == cost - 1:
			var s := toward.dot(_center(j) - p)
			if s > score:
				next = j
				score = s
	if next < 0:
		return delta.normalized()
	return (_center(next) - p).normalized()

func _avoid(i: int, p: Vector2, id: int) -> Vector2:
	var force := Vector2.ZERO
	var diameter := body_radius * 2.0
	var remaining := neighbor_limit
	for offset: int in NEAR:
		var j := _head[i + offset]
		while j != -1:
			if j != id:
				var d: Vector2 = p - _points[j]
				var ds := d.length_squared()
				if ds < diameter * diameter:
					if ds < 0.0001:
						force += Vector2.from_angle((id - j) * 2.4)
					else:
						force += d * (1.0 / sqrt(ds) - 1.0 / diameter)
				remaining -= 1
				if remaining <= 0:
					return force
			j = _next[j]
	return force

func tick(dt: float, m) -> void:
	for id in range(units.size() - 1, -1, -1):
		if units[id].hp <= 0.0:
			_indexed=false
			units[id] = units.back()
			units.pop_back()
	if units.is_empty():
		return
	# Spread a busy 20 Hz swarm evenly over the 60 Hz physics clock. Use a
	# persistent id rather than the array index (swap-removal must not cause
	# two attacks in a row). Slowed time and arbitrary test steps use the
	# original whole-swarm accumulator. Collision queries still see all mobs.
	var spread:=units.size()>=240 and is_equal_approx(simulation_hz,20.) and absf(dt-1./60.)<.000001
	batch_phase=-1
	_timer += dt
	if spread:
		var slice:=roundi(_timer*60.)
		if absf(_timer*60.-slice)<.0001:
			batch_phase=slice%3
			if batch_phase==0:_timer=0.
			dt=1./20.
	if batch_phase<0:
		if _timer + 0.000001 < 1.0 / simulation_hz:return
		dt = _timer
		_timer = 0.0
	var blocks: Array = m.blocks
	if not _ready_grid or _ready_radius!=body_radius or _geometry != blocks:
		_rebuild(blocks,m.city.navigation_water)
	var player: Vector2 = m.s.player
	var camp := player
	var has_base := false
	var shape:=Rect2()
	_structures.clear()
	_index_vehicles(m)
	var reach := body_radius + building_radius + 2.0
	for b: Dictionary in m.s.buildings:
		if b.hp <= 0.0:
			continue
		if b.kind == "core":
			camp = b.p
			has_base = true
			shape=b.get("footprint",Rect2())
		var footprint:Rect2=b.get("footprint",Rect2(b.p, Vector2.ZERO))
		_index(_structures,footprint.grow(reach + 4.0), b)
	var pc := _cell(player)
	var primary:int=m.active_player
	var senses=m.senses
	if senses.last_frame!=m.s.tick or (m.s.tick==0 and not m.party):
		senses.frame(m)
	var cc:=_cell(camp)
	var night:bool=m.night()
	var mark:=SenseTiming.active
	var sense_time:=0
	index_units()
	for id in units.size():
		var u: Dictionary = units[id]
		if batch_phase>=0 and int(u.uid)%3!=batch_phase:continue
		var p:=_points[id]
		if u.has("burn") or u.has("bleed"): m.field.mob_tick(u,dt)
		if u.hp<=0: continue
		var i:=_cells[id]
		var nearby=_vehicles.get(_bucket(i))
		u.cd = maxf(0.0, u.cd - dt)
		u.flash = maxf(0.0, u.flash - dt)
		u.attack=maxf(0,u.attack-dt)
		var start:int=Time.get_ticks_usec() if mark else 0
		var who:int=senses.decide(m,u,dt,has_base)
		if mark:sense_time+=Time.get_ticks_usec()-start
		var raid:bool=who==-1
		var investigating:bool=who==-2
		var attacking:bool=who>0 or raid
		if not attacking and u.get("tier",0)>=2 and (u.cast>0. or not u.zones.is_empty()):
			if m.rift.tick(m,u,dt,u.trace,false):continue
		if who==-3:continue
		if who==0:
			if not night or u.get("tier",0)>=2:
				var guard:Vector2=u.base_post
				if p.distance_squared_to(guard)>275.*275. and u.dir.dot(p-guard)>0.:
					u.dir=p.direction_to(guard).rotated(.42)
				var dest=p+u.dir*dt*(23. if night else 29.)
				if maxf(absf(dest.x),absf(dest.y))>CITY.LIMIT-20. or (_touch[i]!=0 and m.blocked(dest)) or (nearby!=null and _vehicle_contact(nearby,p,dest)): u.dir=u.dir.rotated(1.95)
				else:
					u.p=dest
					_points[id]=dest
					u.step+=dt*3
			continue
		var goal:Vector2=camp if raid else u.trace
		var seated:=false
		var player_d2:=INF
		if who>0:
			if who==primary:
				goal=player
				seated=m.s.field.riding>=0
			else:
				goal=m.party.personal[who].body.player
				seated=m.party.personal[who].kit.riding>=0
			player_d2=p.distance_squared_to(goal)
		if attacking and u.get("tier",0)>=2:
			var cast_ok:bool=raid or senses.contact(who,p)
			if m.rift.tick(m,u,dt,goal,cast_ok): continue
		var route:Route
		if raid:route=_camp_route
		elif who==primary:route=_player_route
		elif who>0:
			if not _party_routes.has(who):_party_routes[who]=Route.new(SIZE)
			route=_party_routes[who]
		var dir := (goal - p).normalized()
		var target: Dictionary = {}
		var best := reach * reach
		if attacking and _structures.has(i):
			for b: Dictionary in _structures[i]:
				if b.hp <= 0.0:
					continue
				var ds := p.distance_squared_to(b.p)
				if b.has("footprint"):
					var bounds:Rect2=b.footprint
					ds=p.distance_squared_to(p.clamp(bounds.position,bounds.end))
				if ds <= best:
					target = b
					best = ds
		var vehicle:Dictionary=_vehicle_target(nearby,p,goal,dir) if attacking and nearby!=null else {}
		var near_player:bool=who>0 and not seated and player_d2<=player_reach*player_reach and (who!=primary or player.distance_squared_to(m.s.player)<1.) and (u.cd>0. or senses.contact(who,p))
		if near_player or not target.is_empty() or not vehicle.is_empty():
			if u.cd <= 0.0:
				u.attack=.28
				senses.attack_sound(m,u)
				u.cd = u.get("interval",attack_interval)
				if not vehicle.is_empty():
					u.dir=p.direction_to(vehicle.p)
					m.field.damage_car(vehicle,u.get("damage",10.))
				elif near_player:
					u.dir=dir
					if who!=primary:m.party.focus(who)
					m.field.mob_attack(u)
					if who!=primary:m.party.focus(primary)
				else:
					var contact:Vector2=target.p
					if target.has("footprint"): contact=p.clamp(target.footprint.position,target.footprint.end)
					u.dir=p.direction_to(contact)
					m.damage_building(target, u.get("damage",hit_damage if u.kind==0 else 12.0))
				if u.has("species") and player_d2<1250.*1250.:
					m.invader_strike.emit(u.species,p,u.dir,u.skin,{})
			dir = Vector2.ZERO
		elif raid and shape.has_area() and shape.grow(reach+CELL).has_point(p):
			# A corner can be closer than the next walkable cell. Finish
			# against its actual surface, not a quantized perimeter.
			dir=p.direction_to(p.clamp(shape.position,shape.end))
		elif not investigating or _touch[i]!=0 or nearby!=null:
			if investigating:
				route=trace_route(_cell(goal))
			elif raid:
				if cc!=route.goal or route.shape!=shape: _seed(cc,route,shape)
			else:
				var dest_cell:=pc if who==primary else _cell(goal)
				if dest_cell!=route.goal:_seed(dest_cell,route,Rect2())
			if _blocked[i]!=0: dir=_leave_edge(p,i,goal)
			else:
				if route.cost[i]<0: _flood(i,route)
				if _touch[i]!=0 or nearby!=null or route.cost[i] > 4 + int((absf(p.x - goal.x) + absf(p.y - goal.y)) / CELL):
					dir = _direction(p, i, goal, route.cost)
		if dir.length_squared()>.01:
			u.dir=dir
			u.step+=dt*(7.0 if u.kind==0 else 5.0)
		var motion:Vector2= (dir + _avoid(i, p, id) * 1.6).limit_length() * u.get("speed",speed*1.65 if u.kind==0 else speed) * dt
		if u.get("slow",0.)>0.:
			motion*=.5
			u.slow=maxf(0.,u.slow-dt)
		if _touch[i]!=0:
			for rect: Rect2 in _footprints[_bucket(i)]:
				if rect.has_point(p):
					continue
				if rect.has_point(p + Vector2(motion.x, 0)):
					motion.x = 0
				if rect.has_point(p + motion):
					motion.y = 0
		var q := p + motion
		if _structures.has(i):
			for b: Dictionary in _structures[i]:
				if b.has("footprint"): continue # Handled by static wall collision above.
				var v: Vector2 = q - b.p
				if b.hp > 0.0 and v.length_squared() < (reach - 2.0) * (reach - 2.0):
					q = b.p + (v.normalized() if v != Vector2.ZERO else Vector2.UP) * (reach - 2.0)
		# The coastal routing strips approximate a continuous shore. Check
		# the actual waterline after separation, including the ends of piers.
		if q.y>3470. and m.city.water_blocked(q,body_radius):
			var slide:=Vector2(q.x,p.y)
			if m.city.water_blocked(slide,body_radius): slide=Vector2(p.x,q.y)
			q=p if m.city.water_blocked(slide,body_radius) else slide
		if nearby!=null and _vehicle_contact(nearby,p,q):
			# Follow the longer clear component around a bumper. A legal
			# route cell can still contain a rounded corner at one edge.
			var along_x:=Vector2(q.x,p.y)
			var along_y:=Vector2(p.x,q.y)
			var first:=along_x if absf(q.x-p.x)>absf(q.y-p.y) else along_y
			var second:=along_y if first==along_x else along_x
			q=p
			for slide in [first,second]:
				if slide==p or _vehicle_contact(nearby,p,slide): continue
				if (_touch[i]!=0 or slide.y>3470.) and m.blocked(slide,body_radius): continue
				q=slide
				break
		_points[id]=q.clampf(-CITY.LIMIT + body_radius, CITY.LIMIT - body_radius)
		u.p=_points[id]
	if mark:SenseTiming.sample("mind",sense_time)
	_indexed=false
