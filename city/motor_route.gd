extends RefCounted
## Runtime-only 8-heading search for one crew vehicle. The body's swept
## rectangle includes bumpers through the whole leg, including a turn at
## its start. Saved crew orders only need the destination and current pose.
const L=preload("res://city/layout.gd")
const Fleet=preload("res://city/fleet.gd")
const DIR:=[Vector2.RIGHT,Vector2(1,1),Vector2.DOWN,Vector2(-1,1),Vector2.LEFT,Vector2(-1,-1),Vector2.UP,Vector2(1,-1)]
const SECTOR:=288.
const PER_STEP:=85
const CLEARANCE:=1.
const KEY_BITS:=20
const KEY_MASK:=(1<<KEY_BITS)-1

var vehicle:Dictionary
var request:=Vector2.INF
var expected:=Vector2.INF
var expected_origin:=Vector2.ZERO
var target:=Vector2.INF
var half:=Vector2.ZERO
var axes:=[Vector2.RIGHT,Vector2(1,1).normalized(),Vector2.DOWN,Vector2(-1,1).normalized()]
var solids:Array[Rect2]=[]
var sectors:Dictionary={}
var path:=PackedVector2Array()
var cursor:=0
var retry:=0.
var yield_for:=0.
var pending:=false
var parked:=false
var base:=Vector2.ZERO
var stride:=0.
var width:=0
var prev:=PackedInt32Array()
var costs:=PackedFloat32Array()
var closed:=PackedByteArray()
var lanes_x:=PackedByteArray()
var lanes_y:=PackedByteArray()
var heap:=PackedInt64Array()
var options:=PackedInt32Array()
var best:=-1
var best_gap:=INF
var inspected:=0
var revision:=-1

# Keep navigation scratch space off the serialized car dictionary. An old
# slot from a reloaded game must never retain the previous vehicle's path.
static func for_car(w,car:Dictionary):
	if not w.has_meta(&"_motor_routes"): w.set_meta(&"_motor_routes",{})
	var routes:Dictionary=w.get_meta(&"_motor_routes")
	var id:int=w.s.field.cars.find(car)
	if not routes.has(id) or not is_same(routes[id].vehicle,car):
		var pilot=new()
		pilot.vehicle=car
		routes[id]=pilot
	return routes[id]

func _mark(p:Vector2,r:float):
	# Existing overlap is allowed to unwind by the live contact solver.
	var f:=Vector2(vehicle.dir).normalized()
	var d:Vector2=p-vehicle.p
	if absf(d.dot(f))<half.x+r and absf(d.cross(f))<half.y+r: return
	solids.append(Rect2(p-Vector2.ONE*r,Vector2.ONE*r*2.))

func _collect(w,airborne:Callable):
	solids.clear()
	sectors.clear()
	solids.append_array(w.blocks)
	solids.append_array(w.city.water)
	solids.append_array(w.city.sea)
	for posts in w.city.vehicle_posts.values(): solids.append_array(posts)
	for obj:Dictionary in w.s.buildings:
		if obj.hp<=0. or obj.has("source_house"): continue
		var r:=39. if obj.kind in ["wall","barricade"] else 22.
		solids.append(Rect2(obj.p-Vector2.ONE*r,Vector2.ONE*r*2.))
	var d:Dictionary=w.s.field
	for z:Dictionary in d.stations:
		if z.state>=0: solids.append(Rect2(z.p-Vector2.ONE*23.,Vector2.ONE*46.))
	for other:Dictionary in d.cars:
		if other.hp<=0. or is_same(other,vehicle) or airborne.call(w,other): continue
		var model:int=other.model
		var f:=Vector2(other.dir).normalized()
		var r:Vector2=f.abs()*Fleet.BODY[model]*Fleet.PPM[model]*.5+f.orthogonal().abs()*Fleet.radius(model)
		solids.append(Rect2(other.p-r,r*2.))
	if d.riding<0: _mark(w.s.player,20.)
	# Other actors yield only after the hull commits a valid move.
	revision=w.cover_version

func _bucket():
	# Every short search edge only needs to consult its midpoint sector.
	var radius:float=half.length()+64.+CLEARANCE
	for box:Rect2 in solids:
		var a:=Vector2i(((box.position-Vector2.ONE*radius)/SECTOR).floor())
		var b:=Vector2i(((box.end+Vector2.ONE*radius)/SECTOR).floor())
		for y in range(a.y,b.y+1):
			for x in range(a.x,b.x+1):
				var k:=Vector2i(x,y)
				if not sectors.has(k): sectors[k]=[]
				sectors[k].append(box)

func _clear(a:Vector2,b:Vector2,f:Vector2)->bool:
	var mid:=(a+b)*.5
	var length:=a.distance_to(b)
	var reach:=half.x+length*.5+CLEARANCE
	var beam:=half.y+CLEARANCE
	var span:=f.abs()*reach+f.orthogonal().abs()*beam
	if absf(mid.x)+span.x>L.LIMIT or absf(mid.y)+span.y>L.LIMIT: return false
	var bounds:=Rect2(mid-span,span*2.)
	var nearby:Array=solids
	if length<=124. and not sectors.is_empty():
		var key:=Vector2i((mid/SECTOR).floor())
		if not sectors.has(key): return true
		nearby=sectors[key]
	var straight:=absf(f.x*f.y)<.00001
	for rect:Rect2 in nearby:
		if not bounds.intersects(rect): continue
		if straight: return false
		var delta:=mid-rect.get_center()
		var radius:=rect.size.dot(f.abs())*.5
		if absf(delta.dot(f))<reach+radius and absf(delta.cross(f))<beam+radius: return false
	return true

func _link(a:Vector2,b:Vector2,f:Vector2)->PackedVector2Array:
	var delta:=b-a
	var slant:=delta.sign()*minf(absf(delta.x),absf(delta.y))
	var line:=delta-slant
	var both:=[line,slant]
	if slant.normalized().dot(f)>.999 or (line.normalized().dot(f)<.999 and slant.length_squared()>line.length_squared()):
		both.reverse()
	if slant.length_squared()>.0001 and line.length_squared()>.0001:
		both.append(Vector2(delta.x,0))
		both.append(Vector2(0,delta.y))
	for leg:Vector2 in both:
		if leg.length_squared()<.0001: continue
		var p:=a+leg
		if not _clear(a,p,leg.normalized()): continue
		if p.distance_squared_to(b)<.0001: return PackedVector2Array([b])
		if _clear(p,b,p.direction_to(b)): return PackedVector2Array([p,b])
	return PackedVector2Array()

func _can_stop(p:Vector2)->bool:
	for f:Vector2 in axes:
		if _clear(p,p,f): return true
	return false

func _stop(p:Vector2)->Vector2:
	if _can_stop(p): return p
	# A click on a pier railing, river or building means pull up nearby.
	# Test the near side first when equivalent parking spots are available.
	var near:=p.direction_to(vehicle.p).angle()
	for ring in range(1,28):
		for turn in 16:
			var theta:float=near+float((turn+1)/2)*(1. if turn%2==1 else -1.)*TAU/16.
			var q:=p+Vector2.from_angle(theta)*ring*32.
			if _can_stop(q): return q
	return vehicle.p

static func _distance(delta:Vector2)->float:
	var d:=delta.abs()
	return maxf(d.x,d.y)+minf(d.x,d.y)*.41421356

func _score(p:Vector2)->float:
	# river cut: pull the search toward real bridge decks, never a straight
	# line through the water. These are just search priorities; each edge
	# still undergoes the same physical clearance test on the street.
	if (p.x<L.WEST and target.x>L.EAST) or (p.x>L.EAST and target.x<L.WEST):
		var low:=INF
		for bridge in L.BRIDGES:
			var via:=Vector2(L.MID,bridge[0])
			low=minf(low,_distance(p-via)+_distance(target-via))
		return low
	return _distance(target-p)

func _push(id:int,priority:float):
	var key:=(roundi(priority*8.)<<KEY_BITS)|id
	var i:=heap.size()
	heap.append(key)
	while i>0:
		var up:=(i-1)>>1
		if heap[up]<=key: break
		heap[i]=heap[up]
		i=up
	heap[i]=key

func _pop()->int:
	var next:=heap[0]&KEY_MASK
	var n:=heap.size()-1
	var key:=heap[n]
	heap.resize(n)
	if n==0: return next
	var i:=0
	while i*2+1<n:
		var child:=i*2+1
		if child+1<n and heap[child+1]<heap[child]: child+=1
		if heap[child]>=key: break
		heap[i]=heap[child]
		i=child
	heap[i]=key
	return next

func _begin(step:float):
	stride=step
	width=ceili(2.*L.LIMIT/stride)+3
	var start:Vector2=vehicle.p
	var cell:=Vector2i(((start+Vector2.ONE*L.LIMIT)/stride).floor())+Vector2i.ONE
	base=start-Vector2(cell)*stride
	var root:=cell.x+cell.y*width
	var n:=width*width
	prev.resize(n)
	costs.resize(n)
	costs.fill(INF)
	closed.resize(n)
	closed.fill(0)
	lanes_x.resize(width)
	lanes_y.resize(width)
	lanes_x.fill(0)
	lanes_y.fill(0)
	for i in width:
		for x in L.XS:
			if absf(base.x+stride*i-x)<=98.: lanes_x[i]=1;break
		for y in L.YS:
			if absf(base.y+stride*i-y)<=98.: lanes_y[i]=1;break
	options=PackedInt32Array([1,width+1,width,width-1,-1,-width-1,-width,-width+1])
	heap.clear()
	costs[root]=0.
	prev[root]=-1
	best=root
	best_gap=start.distance_squared_to(target)
	_push(root,0.)
	pending=true
	inspected=0

func _point(k:int)->Vector2:
	return base+Vector2(k%width,k/width)*stride

func _finish(last:int,tail:PackedVector2Array):
	var backward:=PackedVector2Array()
	var k:=last
	var previous:=-1
	while prev[k]>=0:
		var leg:=k-prev[k]
		if leg!=previous: backward.append(_point(k))
		previous=leg
		k=prev[k]
	backward.reverse()
	path=backward
	path.append_array(tail)
	cursor=0
	pending=false
	solids.clear()
	sectors.clear()
	heap.clear()
	costs.clear()
	prev.clear()
	closed.clear()

func _expand():
	for visit in PER_STEP:
		if heap.is_empty() or inspected>=3200:
			if stride>45.:
				_begin(40.)
				return
			_finish(best,PackedVector2Array())
			retry=460.
			return
		var k:=_pop()
		if closed[k]!=0: continue
		closed[k]=1
		inspected+=1
		var p:=_point(k)
		var gap:=p.distance_squared_to(target)
		if gap<best_gap: best=k;best_gap=gap
		if gap<stride*stride*5.:
			var tail:=_link(p,target,vehicle.dir if prev[k]<0 else _point(prev[k]).direction_to(p))
			if not tail.is_empty() or gap<.0001:
				_finish(k,tail)
				return
		for i in 8:
			var j:=k+options[i]
			if closed[j]!=0: continue
			var weight:=stride*(1.41421356 if i%2 else 1.)
			if lanes_x[j%width]==0 and lanes_y[j/width]==0: weight*=1.16
			if prev[k]>=0 and (k-prev[k])!=options[i]: weight+=34.
			var score:=costs[k]+weight
			if score>=costs[j]-.001: continue
			var q:Vector2=p+DIR[i]*stride
			if not _clear(p,q,axes[i%4]): continue
			prev[j]=k
			costs[j]=score
			_push(j,score+_score(q)*1.25)

func _plan(w,goal:Vector2,sizing:Vector2,airborne:Callable):
	cursor=0
	pending=false
	retry=0.
	parked=false
	request=goal
	expected=vehicle.p
	expected_origin=vehicle.p
	half=sizing
	if goal.distance_squared_to(vehicle.p)<.0001:
		path.clear()
		parked=true
		return
	_collect(w,airborne)
	target=goal.clampf(-L.LIMIT,L.LIMIT)
	path=_link(vehicle.p,target,vehicle.dir)
	if not path.is_empty():
		solids.clear()
		return
	_bucket()
	target=_stop(target)
	if target!=goal:
		path=_link(vehicle.p,target,vehicle.dir)
		if not path.is_empty() or target.distance_squared_to(vehicle.p)<.0001:
			solids.clear()
			sectors.clear()
			retry=460.
			return
	_begin(80.)

func update(w,goal:Vector2,budget:float,sizing:Vector2,airborne:Callable)->Vector2:
	if yield_for>0.:
		# Give a passing pedestrian a moment to clear the lane. A changed
		# command or externally moved vehicle takes precedence immediately.
		yield_for-=budget
		if yield_for>0. and request==goal and vehicle.p==expected: return Vector2.ZERO
		yield_for=0.
		request=Vector2.INF
	if vehicle.p!=expected or request!=goal or half!=sizing:
		_plan(w,goal,sizing,airborne)
	if parked: return Vector2.ZERO
	if pending:
		_expand()
		if pending: return Vector2.ZERO
	while cursor<path.size() and path[cursor].distance_squared_to(vehicle.p)<.000001:
		cursor+=1
	if cursor==path.size():
		if vehicle.p.distance_squared_to(request)<.0001:
			parked=true
		else:
			if retry<=0.: retry=460.
			retry-=budget
			if retry<=0. or revision!=w.cover_version: request=Vector2.INF
		return Vector2.ZERO
	var leg:Vector2=path[cursor]-vehicle.p
	# Slow on approach and recover out of a turn. v² = v_corner² + 2as,
	# expressed as a fraction of the 300 ground-units/s cruise speed.
	var ratio2:=1.
	var f:=leg.normalized()
	if cursor+1<path.size():
		var next:=path[cursor].direction_to(path[cursor+1])
		var dot:=f.dot(next)
		if dot<.995:
			ratio2=minf(ratio2,(.2 if dot>.5 else .14)+leg.length()*.008)
	if cursor>0:
		var previous:=path[cursor-1]
		var before:=expected_origin if cursor==1 else path[cursor-2]
		var dot:=f.dot(before.direction_to(previous))
		if dot<.995:
			ratio2=minf(ratio2,(.2 if dot>.5 else .14)+previous.distance_to(vehicle.p)*.008)
	return leg.limit_length(budget*sqrt(ratio2))

func commit(distance:float):
	expected=vehicle.p
	if distance<=.00001:
		# Live steering always runs the current physical test. A new car,
		# survivor or wall can invalidate a route since it was computed.
		yield_for=36.
