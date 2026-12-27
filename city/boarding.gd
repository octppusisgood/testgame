extends RefCounted
## Drivers reserve one car. They remain visible walkers, subject to damage,
## until they reach an accessible door. Reservations travel with the save.
const Driving=preload("res://city/driving.gd")
const REACH=48.
const STUCK_SECONDS=8.

static func in_reach(w,m:Dictionary,car:Dictionary)->bool:
	return m.p.distance_squared_to(Driving.closest(car,m.p))<=REACH*REACH and Driving.accessible(w,car,m.p)

static func clear_booking(m:Dictionary):
	m.erase("pending_car")
	m.erase("drive_goal")
	m.erase("boarding_wait")

static func stop(w,m:Dictionary,at:Vector2):
	clear_booking(m)
	m.job=0
	m.seat=-1
	m.p=at
	m.dest=at
	m.prev=at
	m.moving=false
	w.civilians.paths.routes.erase(m.id)

static func enter(w,m:Dictionary,slot:int,goal:Vector2):
	var car:Dictionary=w.s.field.cars[slot]
	clear_booking(m)
	m.job=9
	m.seat=slot
	m.dest=goal
	m.moving=false
	m.prev=car.p
	m.p=car.p
	w.civilians.paths.routes.erase(m.id)

static func assign(w,ids:Array,goal:Vector2)->bool:
	var d:Dictionary=w.s.field
	if ids.size()!=1: return w.fail("一辆车只需一名驾驶员，请单选成员")
	var id:int=ids[0]
	if id<0 or id>=d.members.size() or d.members[id].hp<=0: return w.fail("请选择可行动的成员")
	var m:Dictionary=d.members[id]
	var slot:int=w.field.nearest_car()
	if w.party and w.party.busy(slot):return w.fail("队友正在驾驶这辆车")
	if d.riding>=0 or slot<0: return w.fail("请在停放的载具旁委派")
	var car:Dictionary=d.cars[slot]
	if car.fuel<=0.: return w.fail("请先给载具补充燃料")
	if m.job==9 and m.seat!=slot: return w.fail("请先让原驾驶员下车")
	for other:Dictionary in d.members:
		if is_same(m,other) or other.hp<=0: continue
		if (other.job==9 and other.seat==slot) or other.get("pending_car",-1)==slot:
			return w.fail("已有驾驶员 · "+other.name)
	# J with no map pin asks the driver to board and wait, never to turn
	# toward the player standing beside the door.
	if goal.is_equal_approx(w.s.player): goal=d.mark if d.get("mark") is Vector2 else car.p
	var close:bool=m.job==9 or in_reach(w,m,car)
	var route:=PackedVector2Array()
	if not close:
		var door=Driving.exit_point(w,car)
		if door==null: return w.fail("附近没有可用的上车位置")
		route=w.civilians.paths.plan(w,m.p,door)
		if route.is_empty() or not in_reach(w,{"p":route[-1]},car):
			return w.fail("成员无法抵达车门，原任务已保留")
	# Commit only after all checks, so an invalid order loses no progress.
	m.erase("work_goal")
	m.erase("work_offset")
	m.shelter=-1
	clear_booking(m)
	if close:
		enter(w,m,slot,goal)
		w.info(m.name+"已上车 · 可在地图更改目的地")
	else:
		m.job=6
		m.seat=-1
		m.pending_car=slot
		m.drive_goal=goal
		m.dest=route[-1]
		m.boarding_wait=0.
		w.civilians.paths.remember(w,m.id,6,m.dest,route)
		w.info(m.name+"正步行前往载具")
	w.field.jobs()
	return true

static func approach(w,m:Dictionary,dt:float):
	var d:Dictionary=w.s.field
	var slot:int=m.pending_car
	if slot<0 or slot>=d.cars.size() or slot==d.riding or (w.party and w.party.busy(slot)) or d.cars[slot].hp<=0 or d.cars[slot].fuel<=0:
		stop(w,m,m.p)
		w.info(m.name+"停止登车 · 载具不可用")
		return
	var car:Dictionary=d.cars[slot]
	var start:Vector2=m.p
	w.civilians.walk_member(w,m,m.dest,dt)
	if in_reach(w,m,car):
		enter(w,m,slot,m.drive_goal)
		w.info(m.name+"已上车")
		return
	m.boarding_wait=m.get("boarding_wait",0.)+dt if m.p.is_equal_approx(start) else 0.
	if m.boarding_wait>=STUCK_SECONDS:
		stop(w,m,m.p)
		w.info(m.name+"无法抵达车门 · 已停止登车")

static func leave(w,m:Dictionary)->bool:
	if m.job!=9: return true
	var d:Dictionary=w.s.field
	if m.seat<0 or m.seat>=d.cars.size() or d.cars[m.seat].hp<=0:
		stop(w,m,w.walkable(m.p))
		return true
	var door=Driving.exit_point(w,d.cars[m.seat])
	if door==null: return w.fail("没有安全的下车位置，请先让车辆移至空地")
	stop(w,m,door)
	return true

static func takeover(w,slot:int)->bool:
	var d:Dictionary=w.s.field
	for m:Dictionary in d.members:
		if m.hp>0 and m.job==9 and m.seat==slot:
			if not leave(w,m): return false
			w.info(m.name+"已下车 · 你已接管载具")
	for m:Dictionary in d.members:
		if m.get("pending_car",-1)==slot: stop(w,m,m.p)
	return true

