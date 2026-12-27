extends RefCounted
## Shared pedestrian grid, rebuilt on a route request only. The only durable
## state is the order on a member. Paths are disposable after a load, a change
## in collision geometry or a new job. Resident IDs occupy the negative range.
const City=preload("res://city/layout.gd")
const Driving=preload("res://city/driving.gd")
const BODY:=18.
const CELL:=35.
const WALL:=39.+BODY
const DEVICE:=22.+BODY
const STATION:=23.+BODY
const GAP:=BODY*2.
const POST_PAD:=Vector2.ONE*(55.+BODY)
const ORIGIN:=Vector2(-City.LIMIT,-City.LIMIT)
const COUNT:=int(City.LIMIT*2./CELL)+1
const INVALID:=Vector2i(-1,-1)
var grid:AStarGrid2D
var routes:Dictionary={}
var revision:=-1
var builds:=0
var searches:=0
var obstacle_key:=-1
# Only walls and barriers block recruited crew. Filter the shared list once
# for a batch of movement steps, never across construction or damage ticks.
var crew_obstacles:Variant=null
func prepare_crew(buildings:Array):
	crew_obstacles=[]
	for part:Dictionary in buildings:
		if _padding(part,false)>0.:crew_obstacles.append(part)


static func _padding(b:Dictionary,street:bool)->float:
	if b.hp<=0 or b.has("source_house"): return 0.
	if b.kind in ["wall","barricade"]: return WALL
	# Recruited workers have to operate emplacement and production stations.
	return DEVICE if street else 0.

static func _entered(at:Vector2,q:Vector2,pos:Vector2,pad:float)->bool:
	var side:=maxf(absf(q.x-pos.x),absf(q.y-pos.y))
	return side<pad and side<=maxf(absf(at.x-pos.x),absf(at.y-pos.y))

# Only visit the street sectors this leg can reach. If a restored actor
# overlaps a bench or pole they may walk out, never deeper into the object.
static func _hits_fixture(w,a:Vector2,b:Vector2,step:=false)->bool:
	var lo:=Vector2i(((a.min(b)-POST_PAD)/City.CELL_SIZE).floor())
	var hi:=Vector2i(((a.max(b)+POST_PAD)/City.CELL_SIZE).floor())
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			var posts=w.city.vehicle_posts.get(Vector2i(x,y))
			if posts==null: continue
			for r:Rect2 in posts:
				var box:=r.grow(BODY)
				if not step:
					if _cuts(a,b,box): return true
					continue
				if not box.has_point(b): continue
				if not box.has_point(a): return true
				var depth_a:=(a-box.get_center()).abs()-box.size*.5
				var depth_b:=(b-box.get_center()).abs()-box.size*.5
				if maxf(depth_b.x,depth_b.y)<=maxf(depth_a.x,depth_a.y): return true
	return false

static func step_clear(w,at:Vector2,q:Vector2,street:=false)->bool:
	if w.blocked(q,BODY) or Driving.obstructs(w,q,BODY,at): return false
	if _hits_fixture(w,at,q,true): return false
	var filtered=w.civilians.paths.crew_obstacles if not street else null
	for b:Dictionary in (w.s.buildings if filtered==null else filtered):
		var pad:=_padding(b,street)
		if pad>0. and _entered(at,q,b.p,pad): return false
	for tower:Dictionary in w.s.field.stations:
		if tower.state>=0 and _entered(at,q,tower.p,STATION): return false
	return true

# Segment versus expanded box, with a cheap rejection for streets outside
# this leg. Used for path smoothing and occasional shortcuts, never for crowds.
static func _cuts(a:Vector2,b:Vector2,r:Rect2)->bool:
	if maxf(a.x,b.x)<r.position.x or minf(a.x,b.x)>r.end.x or maxf(a.y,b.y)<r.position.y or minf(a.y,b.y)>r.end.y: return false
	var d:=b-a
	if d.x==0. or d.y==0.: return true
	var t:=(r.position-a)/d
	var u:=(r.end-a)/d
	return maxf(minf(t.x,u.x),minf(t.y,u.y))<=minf(maxf(t.x,u.x),maxf(t.y,u.y))

static func straight(w,a:Vector2,b:Vector2,street:=false)->bool:
	if maxf(absf(b.x),absf(b.y))>City.LIMIT-BODY: return false
	for r:Rect2 in w.blocks:
		if _cuts(a,b,r.grow(BODY)): return false
	var water:Array=w.city.navigation_water if maxf(a.y,b.y)>3450. else w.city.water
	for r:Rect2 in water:
		if _cuts(a,b,r.grow(BODY)): return false
	if _hits_fixture(w,a,b): return false
	for part:Dictionary in w.s.buildings:
		var pad:=_padding(part,street)
		if pad>0. and _cuts(a,b,Rect2(part.p,Vector2.ZERO).grow(pad)): return false
	for tower:Dictionary in w.s.field.stations:
		if tower.state>=0 and _cuts(a,b,Rect2(tower.p,Vector2.ZERO).grow(STATION)): return false
	for car:Dictionary in w.s.field.cars:
		if car.hp<=0. or Driving.airborne(w,car): continue
		var dir:=Driving.axis(car.dir)
		var half:=Driving.size(car.model)+Vector2.ONE*BODY
		if _cuts(Driving.local(a-car.p,dir),Driving.local(b-car.p,dir),Rect2(-half,2.*half)): return false
	return true

static func _region(r:Rect2)->Rect2i:
	var start:=Vector2i(((r.position-ORIGIN)/CELL).ceil())
	var end:=Vector2i(((r.end-ORIGIN)/CELL).floor())
	return Rect2i(start,end-start+Vector2i.ONE).intersection(Rect2i(0,0,COUNT,COUNT))

func _stamp(r:Rect2):
	var area:=_region(r.grow(BODY+3.))
	if area.has_area(): grid.fill_solid_region(area,true)

func _refresh(w,street:bool):
	# A group command and a returning formation usually share all obstacles.
	# Only rasterise again on a changed footprint, including a car turning,
	# landing or disappearing. Position/heading of people never enter the key.
	var stamp:=[w.cover_version,hash(w.blocks)]
	for part:Dictionary in w.s.buildings:
		var pad:=_padding(part,street)
		if pad>0.: stamp.append(Rect2(part.p,Vector2.ONE*pad))
	for tower:Dictionary in w.s.field.stations:
		if tower.state>=0: stamp.append(Rect2(tower.p,Vector2.ONE*STATION))
	for car:Dictionary in w.s.field.cars:
		if car.hp<=0. or Driving.airborne(w,car): continue
		stamp.append(car.p)
		stamp.append(car.model)
		stamp.append(Driving.axis(car.dir))
	var key:=hash(stamp)
	if grid!=null and key==obstacle_key: return
	obstacle_key=key
	builds+=1
	if grid==null:
		grid=AStarGrid2D.new()
		grid.region=Rect2i(0,0,COUNT,COUNT)
		grid.cell_size=Vector2.ONE*CELL
		grid.offset=ORIGIN
		grid.default_compute_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		grid.default_estimate_heuristic=AStarGrid2D.HEURISTIC_OCTILE
		grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.jumping_enabled=true
		grid.update()
	else: grid.fill_solid_region(grid.region,false)
	for edge in [0,COUNT-1]:
		grid.fill_solid_region(Rect2i(edge,0,1,COUNT),true)
		grid.fill_solid_region(Rect2i(0,edge,COUNT,1),true)
	for r:Rect2 in w.blocks: _stamp(r)
	for r:Rect2 in w.city.navigation_water: _stamp(r)
	for sector:Array in w.city.vehicle_posts.values():
		for r:Rect2 in sector: _stamp(r)
	for b:Dictionary in w.s.buildings:
		var pad:=_padding(b,street)
		if pad>0.: _stamp(Rect2(b.p,Vector2.ZERO).grow(pad-BODY))
	for tower:Dictionary in w.s.field.stations:
		if tower.state>=0: _stamp(Rect2(tower.p,Vector2.ZERO).grow(STATION-BODY))
	for car:Dictionary in w.s.field.cars:
		if car.hp<=0. or Driving.airborne(w,car): continue
		var dir:=Driving.axis(car.dir)
		var half:=Driving.size(car.model)
		var ext:=Driving.extent(dir,half)
		var box:=Rect2(car.p-ext,2.*ext)
		if absf(dir.x*dir.y)<.001:
			_stamp(box)
			continue
		var area:=_region(box.grow(BODY+CELL*.5))
		for x in range(area.position.x,area.end.x):
			for y in range(area.position.y,area.end.y):
				var idx:=Vector2i(x,y)
				if Driving.gap(grid.get_point_position(idx)-car.p,dir,half)<BODY+CELL*.5:
					grid.set_point_solid(idx,true)

# A person can start a step tight against a corner, or even inside a newly
# parked car. Only use an entry node they can actually step out towards.
static func _connect(w,a:Vector2,b:Vector2,street:bool)->bool:
	var n:=maxi(1,ceili(a.distance_to(b)/6.))
	var prev:=a
	for j in range(1,n+1):
		var next:=a.lerp(b,float(j)/n)
		if not step_clear(w,prev,next,street): return false
		prev=next
	return true

func _nearest(w,p:Vector2,street:bool,entry:bool)->Vector2i:
	var base:=Vector2i(((p-ORIGIN)/CELL).round()).clampi(1,COUNT-2)
	var choice:=INVALID
	var best:=INF
	for ring in (9 if entry else 32):
		for x in range(-ring,ring+1):
			for y in range(-ring,ring+1):
				if maxi(absi(x),absi(y))!=ring: continue
				var idx:=base+Vector2i(x,y)
				if not grid.is_in_boundsv(idx) or grid.is_point_solid(idx): continue
				var cell:=grid.get_point_position(idx)
				var dist:=p.distance_squared_to(cell)
				if dist>=best: continue
				if entry and not _connect(w,p,cell,street): continue
				if not entry and not step_clear(w,cell,cell,street): continue
				best=dist
				choice=idx
		if best<=pow((ring+.5)*CELL,2.): break
	return choice

func plan(w,at:Vector2,goal:Vector2,street:=false)->PackedVector2Array:
	if straight(w,at,goal,street): return PackedVector2Array([goal])
	searches+=1
	_refresh(w,street)
	var start:=_nearest(w,at,street,true)
	var end:=_nearest(w,goal,street,false)
	if start==INVALID or end==INVALID: return PackedVector2Array()
	var raw:=grid.get_point_path(start,end)
	if raw.is_empty(): return raw
	if not raw[-1].is_equal_approx(goal) and _connect(w,raw[-1],goal,street): raw.append(goal)
	var path:=PackedVector2Array()
	var from:=at
	var i:=0
	while i<raw.size():
		# Skip collinear jump nodes, then trim corners only with a clear view.
		var next:=i
		while next+1<raw.size():
			var probe:=next+1
			var delta:=raw[probe]-raw[next]
			while probe+1<raw.size() and delta.cross(raw[probe+1]-raw[probe])==0.:
				probe+=1
			if not straight(w,from,raw[probe],street): break
			next=probe
		if not from.is_equal_approx(raw[next]): path.append(raw[next])
		from=raw[next]
		i=next+1
	return path

# For one squad command, reuse a nearby teammate's verified middle legs.
# Each member still needs a legal approach and an individual destination.
static func join_route(w,at:Vector2,goal:Vector2,lead:PackedVector2Array)->PackedVector2Array:
	var path:=PackedVector2Array()
	if lead.size()<3 or at.distance_squared_to(lead[0])>360.*360. or goal.distance_squared_to(lead[-1])>360.*360.: return path
	if straight(w,at,goal): return PackedVector2Array([goal])
	var first:=1 if straight(w,at,lead[1]) else 0
	if first==0 and not straight(w,at,lead[0]): return path
	var last:=lead.size()-2
	if not straight(w,lead[last],goal):
		if not straight(w,lead[-1],goal): return path
		last+=1
	for i in range(first,last+1):
		if not at.is_equal_approx(lead[i]): path.append(lead[i])
	if path.is_empty() or path[-1]!=goal: path.append(goal)
	return path

func _sync(w):
	if revision!=w.cover_version:
		revision=w.cover_version
		routes.clear()

func remember(w,key:int,job:int,goal:Vector2,path:PackedVector2Array):
	_sync(w)
	routes[key]={"goal":goal,"job":job,"path":path,"next":0,"retry":.8,"shortcut":.22}

func waypoint(w,key:int,job:int,at:Vector2,goal:Vector2,dt:float,blocked:=false)->Vector2:
	_sync(w)
	var r:Dictionary=routes.get(key,{})
	var street:=key<0
	if not r.is_empty() and (r.job!=job or (job==6 and not goal.is_equal_approx(r.goal))):
		routes.erase(key)
		r={}
	if not blocked and r.is_empty() and job!=6: return goal
	if not r.is_empty():
		r.retry-=dt
		r.shortcut-=dt
		while r.next<r.path.size() and at.distance_squared_to(r.path[r.next])<.000001: r.next+=1
		if r.next>=r.path.size() and r.retry>0.:
			if r.goal==goal: return at
			if straight(w,at,goal,street):
				routes.erase(key)
				return goal
			if r.retry>.55: return at
		if blocked and r.get("stalled",Vector2.INF)==at and r.retry>.54:
			# A moving car can invalidate even the connector out of a tight
			# spot. Never spend a full route search on every blocked tick.
			return at
		if not blocked and r.next<r.path.size():
			if r.path.size()==1 and r.path[0]==goal: return goal
			if r.shortcut<=0.:
				r.shortcut=.22
				if straight(w,at,goal,street):
					if job==6: remember(w,key,job,goal,PackedVector2Array([goal]))
					else: routes.erase(key)
					return goal
			if r.goal.distance_squared_to(goal)<96.*96. or r.retry>.55: return r.path[r.next]
	var path:=plan(w,at,goal,street)
	remember(w,key,job,goal,path)
	if blocked: routes[key].stalled=at
	return at if path.is_empty() else path[0]

# Walk a shared detour in single file. The closest actor to the same turn
# leads, with stable ID as the tie-breaker for a group spawned on one spot.
# Independent routes, following the player and the final fan-out stay free.
func file_step(w,m:Dictionary,turn:Vector2,step:float)->float:
	var at:Vector2=m.p
	var left:=at.distance_squared_to(turn)
	for other:Dictionary in w.s.field.members:
		if other.job!=6 or other.id==m.id or other.hp<=0: continue
		var gap:=at.distance_squared_to(other.p)
		if gap>=(GAP+step)*(GAP+step): continue
		var r:Dictionary=routes.get(other.id,{})
		if r.is_empty() or r.job!=6 or r.goal!=other.dest or r.next>=r.path.size() or r.path[r.next]!=turn: continue
		var ahead:float=other.p.distance_squared_to(turn)
		if ahead>left or (ahead==left and other.id>m.id): continue
		step=minf(step,maxf(0.,sqrt(gap)-GAP))
		if step<.001: return 0.
	return step

func waiting(m:Dictionary)->bool:
	if m.hp<=0 or m.job!=6 or m.p.is_equal_approx(m.dest): return false
	var r:Dictionary=routes.get(m.id,{})
	return not r.is_empty() and r.job==m.job and r.goal==m.dest and r.next>=r.path.size()

func remaining(m:Dictionary)->PackedVector2Array:
	var path:=PackedVector2Array()
	if m.hp<=0 or m.job!=6: return path
	var r:Dictionary=routes.get(m.id,{})
	if r.is_empty() or r.job!=m.job or r.goal!=m.dest: return path
	path.append(m.p)
	for i in range(r.next,r.path.size()): path.append(r.path[i])
	return path
