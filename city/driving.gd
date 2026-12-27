extends RefCounted
## Ground-plane collisions follow the continuous vehicle heading. The
## renderer alone selects the nearest of the eight painted views.
const Fleet=preload("res://city/fleet.gd")
const MotorRoute=preload("res://city/motor_route.gd")
const Layout=preload("res://city/layout.gd")
const STEP:=14.
const EXIT_MARGIN:=32.
const WALKER:=20.
const HEADINGS:=[Vector2.RIGHT,Vector2(.70710678,.70710678),Vector2.DOWN,
	Vector2(-.70710678,.70710678),Vector2.LEFT,Vector2(-.70710678,-.70710678),
	Vector2.UP,Vector2(.70710678,-.70710678)]

static func axis(dir:Vector2)->Vector2:
	if dir.is_zero_approx(): return Vector2.RIGHT
	return dir if dir.is_normalized() else dir.normalized()

static func size(model:int)->Vector2:
	return Vector2(Fleet.BODY[model]*Fleet.PPM[model]*.5,Fleet.radius(model))

static func extent(f:Vector2,half:Vector2)->Vector2:
	return f.abs()*half.x+f.orthogonal().abs()*half.y

# The atlas, the SAT below, foot traffic, projectiles and the swarm all use
# the same ground-plane rectangle. A rotor disc never blocks the street.
static func airborne(w,car:Dictionary)->bool:
	if not car.fly: return false
	var d=w.s.field
	if d.riding>=0 and is_same(d.cars[d.riding],car): return true
	if w.party:
		for slot in w.party.actors:
			if slot.id!=w.active_player and slot.kit.riding>=0 and is_same(d.cars[slot.kit.riding],car):return true
	for m:Dictionary in d.members:
		if m.job==9 and m.hp>0 and m.seat>=0 and is_same(d.cars[m.seat],car): return true
	return false

static func local(p:Vector2,f:Vector2)->Vector2:
	return Vector2(p.dot(f),f.cross(p))

# Signed distance from a point to an oriented vehicle. A negative result
# allows an actor from an old save to walk out, but never further inside.
static func gap(delta:Vector2,f:Vector2,half:Vector2)->float:
	var q:=local(delta,f).abs()-half
	if q.x>0. and q.y>0.: return q.length()
	return maxf(q.x,q.y)

static func clearance(car:Dictionary,p:Vector2)->float:
	return gap(p-car.p,axis(car.dir),size(car.model))

static func obstructs(w,p:Vector2,radius:float,previous:=Vector2.INF)->bool:
	if not w.s.has("field"): return false
	return obstructs_in(w,w.s.field.cars,p,radius,previous)

static func obstructs_in(w,cars:Array,p:Vector2,radius:float,previous:=Vector2.INF)->bool:
	var reach:=180.+radius
	for car:Dictionary in cars:
		if car.hp<=0. or p.distance_squared_to(car.p)>reach*reach or airborne(w,car): continue
		var distance:=clearance(car,p)
		if distance>=radius-.0005: continue
		if previous.is_finite() and distance>clearance(car,previous)+.0001: continue
		return true
	return false

# Used by the garage, the QA fleet tool and emergency landing. A spawned
# body has no old pose from which to "recover" an existing intersection.
static func clear_spawn(w,car:Dictionary,p:Vector2,include_player:=false)->bool:
	if not fits(w,car,p,car.dir): return false
	var f:=axis(car.dir)
	var half:=size(car.model)
	if include_player and w.s.field.riding<0 and gap(w.s.player-p,f,half)<WALKER: return false
	for m:Dictionary in w.s.field.members:
		if m.hp>0. and m.job not in [8,9] and gap(m.p-p,f,half)<18.: return false
	for person in w.s.field.get("citizens",{}).values():
		if not person.used and person.hp>0. and gap(person.p-p,f,half)<18.: return false
	if w.s.boss.hp>0. and gap(w.s.boss.p-p,f,half)<36.: return false
	if not w.crowd.units.is_empty():
		var span:Vector2=extent(f,half)+Vector2.ONE*w.crowd.body_radius
		for u:Dictionary in w.crowd.near_path(p-span,p+span):
			if u.hp>0. and gap(u.p-p,f,half)<w.crowd.body_radius: return false
	return true

static func parking(w,car:Dictionary,origin:Vector2,include_player:=false)->Variant:
	for ring in range(10):
		for turn in (1 if ring==0 else 16):
			var p:=origin+Vector2.from_angle(turn*TAU/16.)*ring*64.
			if clear_spawn(w,car,p,include_player): return p
	return null

# Before these bays were realigned the ambulance and the port lorry could
# be trapped between two curb fixtures. Move only untouched parked poses,
# leaving drivers, wrecks, fuel, cargo and any intentional repositioning alone.
static func restore_parking(w):
	var d:Dictionary=w.s.field
	for pair in [[8,Vector2(143,-171)],[31,Vector2(2840,980)]]:
		var slot:int=pair[0]
		if slot>=d.cars.size() or d.riding==slot: continue
		var car:Dictionary=d.cars[slot]
		var bay:Array=Layout.PARKED[slot]
		if car.hp<=0. or car.model!=bay[0] or car.p!=pair[1] or not axis(car.dir).is_equal_approx(HEADINGS[bay[3]]): continue
		var occupied:=false
		for m:Dictionary in d.members:
			if m.job==9 and m.seat==slot and m.hp>0.: occupied=true;break
		var p:=Vector2(bay[1],bay[2])
		if not occupied and clear_spawn(w,car,p,true): car.p=p

static func blocks_placement(w,p:Vector2,pad:float)->bool:
	for car:Dictionary in w.s.field.cars:
		if car.hp<=0. or p.distance_squared_to(car.p)>260.*260. or airborne(w,car): continue
		if overlap(p-car.p,axis(car.dir),size(car.model),Vector2.ONE*pad)>0.: return true
	return false

# Clip the actual segment in the vehicle's frame. Return a distance along
# a unit direction; INF means there is no contact before the segment ends.
static func ray_distance(car:Dictionary,start:Vector2,dir:Vector2,limit:float)->float:
	var f:=axis(car.dir)
	var half:=size(car.model)
	var p:=local(start-car.p,f)
	var v:=local(dir,f)
	var lo:=0.
	var hi:=limit
	for k in 2:
		if absf(v[k])<.000001:
			if absf(p[k])>half[k]: return INF
		else:
			var near:=(-half[k]-p[k])/v[k]
			var far:=(half[k]-p[k])/v[k]
			lo=maxf(lo,minf(near,far))
			hi=minf(hi,maxf(near,far))
			if lo>hi: return INF
	return lo

static func first_hit(w,start:Vector2,dir:Vector2,limit:float,ignore:=-1)->Dictionary:
	if limit<=0. or not w.s.has("field"): return {}
	var cars:Array=w.s.field.cars
	var bounds:=Rect2(start,dir*limit).abs().grow(180.)
	var found:Dictionary={}
	for i in cars.size():
		var car:Dictionary=cars[i]
		if i==ignore or car.hp<=0. or not bounds.has_point(car.p) or airborne(w,car): continue
		var hit:=ray_distance(car,start,dir,limit)
		if hit==INF: continue
		found={"car":car,"distance":hit}
		limit=hit
	return found

# Separating axes of a vehicle and a world-aligned footprint. A positive
# return value is penetration; zero or less means the two are disjoint.
static func overlap(delta:Vector2,f:Vector2,half:Vector2,box:Vector2)->float:
	var reach:=extent(f,half)+box-delta.abs()
	if reach.x<=0. or reach.y<=0.: return 0.
	var side:=f.orthogonal()
	var forward:=half.x+box.dot(f.abs())-absf(delta.dot(f))
	var lateral:=half.y+box.dot(side.abs())-absf(delta.dot(side))
	return minf(minf(forward,lateral),minf(reach.x,reach.y))

static func hits(rect:Rect2,p:Vector2,f:Vector2,half:Vector2,car:Dictionary,recover:bool)->bool:
	var d:=rect.get_center()
	var depth:=overlap(d-p,f,half,rect.size*.5)
	if depth<=0.: return false
	# A migrated or sandbox vehicle may already clip a wall. Let it move
	# out without making the penetration deeper or entering another solid.
	if not recover: return true
	var previous:=overlap(d-car.p,axis(car.dir),half,rect.size*.5)
	return previous<=0. or depth>previous+.001

static func fits(w,car:Dictionary,p:Vector2,dir:Vector2,recover:=false)->bool:
	var f:=axis(dir)
	var half:=size(car.model)
	var r:=extent(f,half)
	var edge:=p.abs()+r
	if edge.x>Layout.LIMIT or edge.y>Layout.LIMIT:
		if not recover: return false
		var old:Vector2=car.p.abs()+extent(axis(car.dir),half)
		if edge.x>maxf(Layout.LIMIT,old.x) or edge.y>maxf(Layout.LIMIT,old.y): return false
	var aabb:=Rect2(p-r,r*2.)
	for b:Rect2 in w.blocks:
		if aabb.intersects(b) and hits(b,p,f,half,car,recover): return false
	# Query only street sectors touched by the body plus the largest post.
	var lo:=Vector2i(((aabb.position-Vector2.ONE*55.)/Layout.CELL_SIZE).floor())
	var hi:=Vector2i(((aabb.end+Vector2.ONE*55.)/Layout.CELL_SIZE).floor())
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			var posts=w.city.vehicle_posts.get(Vector2i(x,y))
			if posts==null: continue
			for b:Rect2 in posts:
				if aabb.intersects(b) and hits(b,p,f,half,car,recover): return false
	for b:Dictionary in w.s.buildings:
		if b.hp<=0. or b.has("source_house") or p.distance_squared_to(b.p)>260.*260.: continue
		var pad:=39. if b.kind in ["wall","barricade"] else 22.
		var rect=Rect2(b.p-Vector2.ONE*pad,Vector2.ONE*2.*pad)
		if aabb.intersects(rect) and hits(rect,p,f,half,car,recover): return false
	for z:Dictionary in w.s.field.stations:
		if z.state<0 or p.distance_squared_to(z.p)>250.*250.: continue
		var rect=Rect2(z.p-Vector2.ONE*23.,Vector2.ONE*46.)
		if aabb.intersects(rect) and hits(rect,p,f,half,car,recover): return false
	if aabb.end.x>Layout.WEST and aabb.position.x<Layout.EAST:
		for b:Rect2 in w.city.water:
			if aabb.intersects(b) and hits(b,p,f,half,car,recover): return false
	if aabb.end.y>3500.:
		for b:Rect2 in w.city.sea:
			if aabb.intersects(b) and hits(b,p,f,half,car,recover): return false
	for other:Dictionary in w.s.field.cars:
		if is_same(car,other) or other.hp<=0. or airborne(w,other): continue
		var delta:Vector2=p-other.p
		if delta.length_squared()>390.*390.: continue
		var second:=size(other.model)
		if delta.length_squared()>pow(half.length()+second.length(),2.): continue
		# Rotate into the parked car's frame, where it is axis aligned.
		var turn:float=-axis(other.dir).angle()
		var depth:=overlap(delta.rotated(turn),f.rotated(turn),half,second)
		if depth<=0.: continue
		if not recover: return false
		var prev:Vector2=car.p-other.p
		var old:=overlap(prev.rotated(turn),axis(car.dir).rotated(turn),half,second)
		if old<=0. or (depth>old+.001 and prev.length()>half.y+second.y): return false
	return true

# Geometry probes must never move an actor or spend durability. Only the
# on-foot player blocks a crew driver. All other actors yield on commit.
static func blocks_driver(w,car:Dictionary,p:Vector2,dir:Vector2)->bool:
	if w.s.field.riding>=0: return false
	var half:=size(car.model)
	var distance:=gap(w.s.player-p,dir,half)
	return distance<WALKER and distance<gap(w.s.player-car.p,axis(car.dir),half)-.0001

static func free_shoulder(w,car:Dictionary,start:Vector2,q:Vector2,r:float)->bool:
	if w.blocked(q,r): return false
	for other in w.s.field.cars:
		if is_same(other,car) or other.hp<=0. or airborne(w,other): continue
		if clearance(other,q)<r: return false
	if w.s.field.riding<0 and q.distance_squared_to(w.s.player)<pow(r+WALKER,2): return false
	for b in w.s.buildings:
		if b.hp>0. and not b.has("source_house") and b.p.distance_squared_to(q)<pow(r+39.,2): return false
	for z in w.s.field.stations:
		if z.state>=0 and z.p.distance_squared_to(q)<pow(23.+r,2): return false
	# Don't send an actor through a wall when a shoulder is pinched.
	var steps:=ceili(start.distance_to(q)/14.)
	for i in range(1,steps):
		if w.blocked(start.lerp(q,float(i)/steps),r-.5): return false
	return true

static func displace(w,car:Dictionary,e:Dictionary,f:Vector2,half:Vector2,r:float,step:float,friend:bool):
	var original:Vector2=e.p
	var a:=local(original-car.p,f)
	var side:float=1. if a.y>=0. else -1.
	var nose:float=1. if a.x>=0. else -1.
	var reach:=half+Vector2.ONE*(r+2.)
	# Move along the bumper until the body clears its corner. A turning
	# tail only needs to nudge the person out by the swept distance.
	var front:=absf(a.x)-half.x>absf(a.y)-half.y
	var slip:=minf(19.,4.+step*1.65)
	var end:=Vector2(nose*reach.x,side*minf(reach.y,absf(a.y)+slip))
	var edge:=Vector2(clampf(a.x,-reach.x,reach.x),side*reach.y)
	var options:=[end,edge] if front else [edge,end]
	if not friend:
		var q:Vector2=car.p+f*options[0].x+Vector2(-f.y,f.x)*options[0].y
		if free_shoulder(w,car,original,q,r):
			e.p=q
			return
	for j in range(1,9):
		for signum in [1.,-1.]:
			var x:=clampf(a.x+signum*j*23.,-reach.x,reach.x)
			var y:=clampf(a.y+signum*j*23.,-reach.y,reach.y)
			options.append(Vector2(x,side*reach.y))
			options.append(Vector2(nose*reach.x,y))
	var best:=Vector2.INF
	var cost:=INF
	for target:Vector2 in options:
		var delta:=target.distance_squared_to(a)
		if delta>=cost: continue
		var q:Vector2=car.p+f*target.x+Vector2(-f.y,f.x)*target.y
		if not free_shoulder(w,car,original,q,r): continue
		var crowded:=false
		if friend:
			for m in w.s.field.members:
				if not is_same(m,e) and m.hp>0. and m.job not in [8,9] and m.p.distance_squared_to(q)<34.*34.:
					crowded=true
					break
		var score:=delta+(42.*42. if crowded else 0.)
		if score<cost:
			best=q
			cost=score
			if not crowded and target==options[0]: break
	if not best.is_finite(): return
	e.p=best
	if friend:
		e.prev=best
		e.moving=false
		e.yield_until=w.s.time+.18
		if e.has("id"): w.civilians.paths.routes.erase(e.id)
		elif e.has("citizen"): w.civilians.paths.routes.erase(-1-e.citizen)

static func commit(w,car:Dictionary,p:Vector2,f:Vector2,speed:float):
	var half:=size(car.model)
	var step:float=car.p.distance_to(p)+half.length()*absf(axis(car.dir).angle_to(f))
	car.p=p
	car.dir=f
	if step<.00001: return
	var d=w.s.field
	if w.party:
		for slot in w.party.actors:
			var focused:bool=slot.id==w.active_player
			var kit:Dictionary=d if focused else slot.kit
			if kit.riding>=0 or kit.inside>=0:continue
			var at:Vector2=w.s.player if focused else slot.body.player
			if gap(at-p,f,half)>=20.:continue
			var partner:={"p":at}
			displace(w,car,partner,f,half,20.,step,true)
			if focused:w.s.player=partner.p
			slot.body.player=partner.p
	for m:Dictionary in d.members:
		if m.job in [8,9] or (m.hp<=0. and m.get("down_until",0.)<=w.s.time): continue
		if gap(m.p-p,f,half)<18.: displace(w,car,m,f,half,18.,step,true)
	for person in d.get("citizens",{}).values():
		if person.used or (person.hp<=0. and person.get("down_until",0.)<=w.s.time): continue
		if gap(person.p-p,f,half)<18.: displace(w,car,person,f,half,18.,step,true)
	var radius:float=w.crowd.body_radius
	var span:=extent(f,half)+Vector2.ONE*radius
	var targets=w.crowd.near_path(p-span,p+span)
	var boss=w.s.boss
	var touch_boss:bool=boss.hp>0. and gap(boss.p-p,f,half)<36.
	if touch_boss:
		targets=targets.duplicate()
		targets.append(boss)
	var wear:=false
	for u:Dictionary in targets:
		var is_boss:=is_same(u,boss)
		var r:=36. if is_boss else radius
		if u.hp<=0. or gap(u.p-p,f,half)>=r: continue
		if speed>=100. and w.s.time-u.get("ram_at",-1.)>=.5:
			u.ram_at=w.s.time
			var damage:=speed*(.48 if car.model>=12 else .23)
			if is_boss: w.field.deal(u,damage*.35)
			else: w.crowd.hit(u,damage,w)
			wear=true
		if u.hp>0.: displace(w,car,u,f,half,r,step,false)
	if wear and w.s.time-car.get("bump_at",-1.)>.28:
		car.bump_at=w.s.time
		w.field.damage_car(car,3. if car.model>=12 else 6.)

static func crash(w,car:Dictionary,p:Vector2,dir:Vector2,speed:float):
	# Only a moving impact costs durability, never holding a key against a
	# wall, or testing a turn which would rotate the tail through a solid.
	if speed<175. or axis(car.dir).dot(dir)<.999 or w.s.time-car.get("crash_at",-1.)<.5: return
	car.crash_at=w.s.time
	var amount:=roundf(22.*pow(speed/377.,2.))
	var half:=size(car.model)
	for other:Dictionary in w.s.field.cars:
		if is_same(car,other) or other.hp<=0. or p.distance_squared_to(other.p)>390.*390. or airborne(w,other): continue
		var f:=axis(other.dir)
		if overlap(local(p-other.p,f),local(dir,f),half,size(other.model))>0.:
			w.field.damage_car(other,amount)
			break
	var strike:=dir if dir.dot(p-car.p)>=0. else -dir
	w.impact.emit(car.p+strike*half.x,0,0,strike)
	w.fx.emit("vehicle_hit",car.p+strike*half.x,Vector2(speed,0.))
	w.field.damage_car(car,amount)

# Only steering input rotates the hull. Bound each corner's displacement
# so a long body cannot sweep through a post or a person between frames.
static func steer(w,car:Dictionary,angle:float):
	var f:=axis(car.dir)
	if car.fly:
		car.dir=f.rotated(angle).normalized()
		return
	var radius:=size(car.model).length()
	var count:=maxi(1,ceili(absf(angle)*radius/4.))
	var step:=angle/count
	for i in count:
		var target:=f.rotated(step).normalized()
		if not fits(w,car,car.p,target):
			# Pivot on the contacting corner. Never plan a new heading or
			# follow a route. A solid can push the hull only by its sweep.
			if not pivot(w,car,f,target,radius*absf(step)): break
		elif not blocks_driver(w,car,car.p,target): commit(w,car,car.p,target,0.)
		else: break
		f=target

static func pivot(w,car:Dictionary,old:Vector2,next:Vector2,reach:float)->bool:
	if not fits(w,car,car.p,old): return false
	var best:=Vector2.ZERO
	var limit:=reach*1.1+.001
	var least:=INF
	for n:Vector2 in HEADINGS:
		var shift:=minf(limit,least)
		var point:Vector2=car.p+n*shift
		if not fits(w,car,point,next) or not fits(w,car,point,old): continue
		if blocks_driver(w,car,point,next) or blocks_driver(w,car,point,old): continue
		var lo:=0.
		for i in 6:
			var mid:=(lo+shift)*.5
			point=car.p+n*mid
			if fits(w,car,point,next): shift=mid
			else: lo=mid
		if shift<least:
			best=n*shift
			least=shift
	if best.is_zero_approx(): return false
	var to:Vector2=car.p+best
	if blocks_driver(w,car,to,next) or blocks_driver(w,car,to,old): return false
	commit(w,car,to,next,0.)
	return true

# Substeps prevent a long update skipping a narrow bank. Only successful
# moves commit the heading, so a blocked turn can't rotate into the wall.
static func move(w,car:Dictionary,delta:Vector2,dir:Vector2,speed:=0.)->float:
	var start:Vector2=car.p
	var next_dir:Vector2=car.dir if dir.is_zero_approx() else dir
	if car.fly:
		car.dir=axis(next_dir)
		car.p=(start+delta).clampf(-Layout.LIMIT+WALKER,Layout.LIMIT-WALKER)
		return start.distance_to(car.p)
	next_dir=axis(next_dir)
	var n:=maxi(1,ceili(delta.length()/STEP))
	var step:=delta/float(n)
	for j in n:
		var q:Vector2=car.p+step
		if fits(w,car,q,next_dir,true):
			if blocks_driver(w,car,q,next_dir): break
			commit(w,car,q,next_dir,speed)
			if car.hp<=0.: break
		elif axis(next_dir)!=axis(car.dir) and not fits(w,car,car.p,car.dir) and fits(w,car,q,car.dir,true):
			# Straighten a badly placed old vehicle before trying to rotate.
			if blocks_driver(w,car,q,car.dir): break
			commit(w,car,q,car.dir,speed)
			if car.hp<=0.: break
		else:
			if speed>0. and step.length_squared()>.25 and axis(car.dir)==next_dir:
				# Resolve the last few pixels on this tick. Otherwise each
				# fresh acceleration can inch closer to the same obstacle.
				var lo:=0.
				var hi:=1.
				for k in 8:
					var t:float=(lo+hi)*.5
					var probe:Vector2=car.p+step*t
					if fits(w,car,probe,next_dir,true) and not blocks_driver(w,car,probe,next_dir): lo=t
					else: hi=t
				commit(w,car,car.p+step*lo,next_dir,speed)
				if car.hp<=0.: break
			crash(w,car,q,next_dir,speed)
			break
	return start.distance_to(car.p)

# A waypoint generally lies between two headings. Finish one leg before
# taking the other, so a crew driver never slides across the sprite's nose
# or flips between two neighboring frames while approaching the point.
static func drive_to(w,car:Dictionary,target:Vector2,budget:float)->float:
	if budget<=0.: return 0.
	if not car.fly:
		var pilot=MotorRoute.for_car(w,car)
		var step:Vector2=pilot.update(w,target,budget,size(car.model),airborne)
		if step.is_zero_approx(): return 0.
		var travelled:=move(w,car,step,HEADINGS[Fleet.frame(step)-1],300.)
		pilot.commit(travelled)
		return travelled
	var delta:Vector2=target-car.p
	if delta.length_squared()<.000001: return 0.
	var diagonal:=delta.sign()*minf(absf(delta.x),absf(delta.y))
	var straight:=delta-diagonal
	var legs:=[straight,diagonal]
	var facing:=axis(car.dir)
	if diagonal.normalized().dot(facing)>.999 or (straight.normalized().dot(facing)<.999 and diagonal.length_squared()>straight.length_squared()):
		legs.reverse()
	for leg:Vector2 in legs:
		if leg.length_squared()<.000001: continue
		var distance:=move(w,car,leg.limit_length(budget),HEADINGS[Fleet.frame(leg)-1])
		if distance>0.: return distance
	return 0.

static func closest(car:Dictionary,p:Vector2)->Vector2:
	var f:=axis(car.dir)
	var d:Vector2=p-car.p
	var half:=size(car.model)
	return car.p+f*clampf(d.dot(f),-half.x,half.x)+f.orthogonal()*clampf(d.dot(f.orthogonal()),-half.y,half.y)

static func accessible(w,car:Dictionary,p:Vector2)->bool:
	# A vehicle on the other side of a wall or quay must not be boardable.
	var point:=closest(car,p)
	if not w.clear_line(p,point,false): return false
	var distance:=p.distance_to(point)
	if distance>.02 and not first_hit(w,p,p.direction_to(point),distance-.02).is_empty(): return false
	for j in range(1,5):
		if w.city.water_blocked(p.lerp(point,j*.25),0.): return false
	return true

static func standable(w,car:Dictionary,p:Vector2)->bool:
	if w.blocked(p,WALKER): return false
	for other:Dictionary in w.s.field.cars:
		if other.hp<=0. or is_same(car,other) or p.distance_squared_to(other.p)>260.*260. or airborne(w,other): continue
		if p.distance_squared_to(closest(other,p))<WALKER*WALKER: return false
	for b in w.s.buildings:
		if b.hp<=0. or b.has("source_house"): continue
		var pad:=WALKER+(39. if b.kind in ["wall","barricade"] else 22.)
		if maxf(absf(p.x-b.p.x),absf(p.y-b.p.y))<pad: return false
	for z in w.s.field.stations:
		if z.state>=0 and maxf(absf(p.x-z.p.x),absf(p.y-z.p.y))<WALKER+23.: return false
	return accessible(w,car,p)

static func exit_point(w,car:Dictionary)->Variant:
	# A rotorcraft must be able to set its full body down on the ground.
	if car.fly and not clear_spawn(w,car,car.p): return null
	var half:=size(car.model)
	var f:=axis(car.dir)
	var side:=f.orthogonal()
	var fallback=null
	for offset in [0.,-.42,.42,-.79,.79]:
		for sign_f in [1.,-1.]:
			var p:Vector2=car.p+f*half.x*offset+side*sign_f*(half.y+EXIT_MARGIN)
			if not standable(w,car,p): continue
			if not w.city.water_blocked(p,WALKER+14.): return p
			if fallback==null: fallback=p
	for sign_f in [-1.,1.]:
		var p:Vector2=car.p+f*sign_f*(half.x+EXIT_MARGIN)
		if standable(w,car,p): return p
	return fallback

# Reserve an actual landing spot only if the pilot runs dry over unsafe
# terrain. The aircraft glides there over time, with the passenger aboard.
static func glide(w,car:Dictionary,dt:float):
	if not car.has("landing"):
		if exit_point(w,car)!=null:
			car.landing=car.p
			return
		for r in range(1,29):
			for i in 16:
				var spot:Vector2=car.p+Vector2.from_angle(i*TAU/16.)*(r*48.)
				if not fits(w,car,spot,car.dir): continue
				# Test passenger egress without treating its own airborne
				# body as a second parked vehicle at the destination.
				var home:Vector2=car.p
				car.p=spot
				var safe=exit_point(w,car)!=null
				car.p=home
				if safe: car.landing=spot;break
			if car.has("landing"): break
		if not car.has("landing"): return
		w.info("燃油耗尽 · 正在滑降至安全地带")
	if car.p!=car.landing:
		car.p=car.p.move_toward(car.landing,dt*218.)
		if car.p==car.landing and exit_point(w,car)==null: car.erase("landing")
