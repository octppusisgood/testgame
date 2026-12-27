extends "res://tests/audit_base.gd"
## Headless integration on the unmodified city, through the same crew
## command and physics handler as a live assignment.
const World=preload("res://world.gd")
const D=preload("res://city/driving.gd")
const DT:=1./60.
var fails:=0
var checks:=0
var w
var car:Dictionary
var slot:int
var peak:=0
var routes:=0
var verbose:=OS.get_cmdline_user_args().has("--verbose")

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		fails+=1
		print("DRIVER FAIL ",what)

func scenario(model:int,p:Vector2,f:Vector2,goal:Vector2,retain:=true):
	w=World.new()
	w.start(3401,[],[0,0,0,0])
	w.s.field.pause_spawn=true
	w.s.field.safe=true
	w.crowd.units.clear()
	if not retain: w.s.field.cars.clear()
	w.field.add_car(model,p)
	slot=w.s.field.cars.size()-1
	car=w.s.field.cars[slot]
	car.dir=f
	check(D.fits(w,car,p,f),"initial clearance "+str(p))
	w.s.player=p
	w.field.recruit(p)
	check(w.field.order([0],9,goal) and w.s.field.members[0].seat==slot,"board "+str(p))
	w.s.player=Vector2(-100,2940)

func follow(name:String,ticks:int,expected:=Vector2.INF,allowed:=1.,bridge:=-1):
	var goal:Vector2=w.s.field.members[0].dest
	if not expected.is_finite(): expected=goal
	var turns:=0
	var length:=0.
	var initial_fuel:float=car.fuel
	var last:Vector2=car.dir
	var safe:=true
	var valid:=true
	var aligned:=true
	var seen:=-1
	var fuel:=true
	var steps:=0
	var tmax:=0
	var previous:=PackedVector2Array()
	for j in ticks:
		w.s.tick+=1
		w.s.time+=DT
		var old:Vector2=car.p
		var start:=Time.get_ticks_usec()
		w.field.crew(DT,12)
		var cost:=Time.get_ticks_usec()-start
		peak=maxi(peak,cost)
		tmax=maxi(tmax,cost)
		if verbose:
			var nav=D.MotorRoute.for_car(w,car)
			if nav.path!=previous:
				print(name," plan=",nav.path," nodes=",nav.inspected)
				previous=nav.path
			if j==229: print("230 position ",car.p)
		steps+=1
		var step:Vector2=car.p-old
		length+=step.length()
		if not step.is_zero_approx():
			if absf(step.cross(car.dir))>.001 or step.dot(car.dir)<0. or step.length()>5.002: aligned=false
			if last!=car.dir: turns+=1
			last=car.dir
			if not car.fly and not D.fits(w,car,car.p,car.dir): safe=false
			if car.p.x>w.city.WEST and car.p.x<w.city.EAST:
				seen=w.city.bridge_at(car.p.y)
				if seen<0 and not car.fly: valid=false
		if w.s.field.members[0].p!=car.p: valid=false
		if car.p.distance_to(expected)<=allowed: break
	check(car.p.distance_to(expected)<=allowed,name+" stopped "+str(car.p," target ",expected))
	check(safe and valid and aligned,name+" footprint, passenger or orientation")
	if bridge>=0: check(seen==bridge,name+" wrong bridge "+str(seen))
	fuel=absf((initial_fuel-car.fuel)-length*.004)<.008
	check(fuel,name+" fuel")
	routes+=1
	print("DRIVER ",name," destination=",car.p," ticks=",steps," turns=",turns," bridge=",seen," peak_us=",tmax)

func _initialize():
	if OS.get_cmdline_user_args().has("--parking"):
		parked_fleet()
		print("PARK routes=",routes," checks=",checks," failures=",fails," peak_us=",peak)
		quit(1 if fails else 0)
		return
	scenario(0,Vector2(1160,-770),Vector2.RIGHT,Vector2(10,-770),false)
	follow("river",1100,Vector2.INF,1.,1)
	for i in 4:
		var y=w.city.BRIDGES[i][0]
		scenario(0,Vector2(0,y-380),Vector2.DOWN,Vector2(1200,y+360))
		follow("cross"+str(i),820,Vector2.INF,1.,i)
	scenario(5,Vector2(-1030,-220),Vector2.DOWN,Vector2(0,-220))
	follow("grocery",680)
	scenario(3,Vector2(-3000,300),Vector2.LEFT,Vector2(-3560,1300))
	follow("mountain",760,Vector2.INF,33.)
	scenario(9,Vector2(-2040,300),Vector2.UP,Vector2(2140,1310))
	follow("truck",1600)
	scenario(12,Vector2(0,-910),Vector2.DOWN,Vector2(2140,-910))
	follow("tank",1520)
	scenario(0,Vector2(0,300),Vector2.RIGHT,Vector2(1200,300))
	for y in range(90,520,64):
		w.s.buildings.append({"p":Vector2(720,y),"kind":"wall","hp":400.})
	follow("blocked",1500,Vector2.INF,1.,2)
	changed()
	migration()
	live_trip()
	bookings()
	print("CREW_DRIVE routes=",routes," checks=",checks," failures=",fails," peak_us=",peak)
	quit(1 if fails else 0)

func changed():
	scenario(0,Vector2(-2040,300),Vector2.RIGHT,Vector2(1200,300))
	w.field.crew(DT,12)
	w.field.add_car(5,Vector2(-1450,300))
	w.s.field.cars.back().dir=Vector2.DOWN
	follow("new-car",1300)
	scenario(3,Vector2(-2040,300),Vector2.RIGHT,Vector2(1200,300))
	for j in 45: w.field.crew(DT,12)
	w.s.player=Vector2(-1120,300)
	follow("pedestrian",1220)
	scenario(9,Vector2(-2040,300),Vector2.RIGHT,Vector2(1200,300))
	for j in 120: w.field.crew(DT,12)
	w.s.field.members[0].dest=Vector2(-2040,-910)
	follow("retarget",820)
	scenario(0,Vector2(-2040,300),Vector2.RIGHT,Vector2(1200,1310))
	for j in 220: w.field.crew(DT,12)
	var snapshot=w.snapshot()
	var pos:Vector2=car.p
	w.restore(snapshot)
	car=w.s.field.cars[slot]
	check(car.p==pos and w.s.field.members[0].seat==slot,"saved driver")
	follow("restore",1250)

func parked_fleet():
	for i in World.City.PARKED.size():
		w=World.new()
		w.start(i+7,[],[0,0,0,0])
		w.s.field.pause_spawn=true
		w.s.field.safe=true
		w.crowd.units.clear()
		car=w.s.field.cars[i]
		slot=i
		var out=D.exit_point(w,car)
		check(out!=null,"door "+str(i))
		if out==null: continue
		w.s.player=out
		w.field.recruit(out)
		var goal=Vector2(0.,300.) if car.p.x>0. else Vector2(1200.,1310.)
		check(w.field.order([0],9,goal) and w.s.field.members[0].seat==i,"parking assign "+str(i))
		follow("lot%d model%d"%[i,car.model],2350)

func migration():
	w=World.new()
	w.start(9027,[],[0,0,0,0])
	w.crowd.units.clear()
	var old=w.snapshot()
	var state:Dictionary=old.state.field
	state.erase("parking_revision")
	state.cars[8].p=Vector2(143,-171)
	state.cars[31].p=Vector2(2840,980)
	state.cars[8].cargo=7
	state.cars[31].fuel=47.
	w.restore(old)
	var current:Dictionary=w.s.field
	check(current.get("parking_revision",0)==1,"parking revision marker")
	check(current.cars[8].p==Vector2(115,-171) and current.cars[31].p==Vector2(2935,980),"legacy parking moved")
	check(current.cars[8].cargo==7 and current.cars[31].fuel==47.,"car state survives move")
	var later=w.snapshot()
	later.state.field.cars[8].p=state.cars[8].p
	w.restore(later)
	check(w.s.field.cars[8].p==state.cars[8].p,"one-time parking migration")
	state.cars[8].p.x-=10.
	state.cars[31].hp=0.
	w.restore(old)
	check(w.s.field.cars[8].p==state.cars[8].p and w.s.field.cars[31].p==state.cars[31].p,"moved and wrecked cars stay")
	state.cars[8].p=Vector2(143,-171)
	state.cars[31].hp=100.
	state.riding=8
	old.state.player=state.cars[8].p
	w.restore(old)
	check(w.s.field.cars[8].p==state.cars[8].p,"occupied parking preserved")

func booking_world():
	w=World.new()
	w.start(53,[],[0,0,0,0])
	w.s.field.pause_spawn=true
	w.crowd.units.clear()
	w.field.add_car(0,Vector2(-2040,300))
	slot=w.s.field.cars.size()-1
	car=w.s.field.cars[slot]
	w.s.player=D.exit_point(w,car)
	w.field.recruit(Vector2(-1530,300))
	w.field.recruit(w.s.player)
	w.field.order([0,1],5,w.s.player)

func bookings():
	booking_world()
	var d=w.s.field
	var f=w.field
	var first:Dictionary=d.members[0]
	var other:Dictionary=d.members[1]
	var start:Vector2=first.p
	var to:=Vector2(-1250,300)
	var here:Vector2=car.p
	check(not f.order([0,1],9,to) and first.job==5 and other.job==5,"no silent replacement on multi-select")
	car.fuel=0.
	check(not f.order([0],9,to) and first.job==5,"no order loss on empty tank")
	car.fuel=80.
	check(f.order([0],9,to) and first.p==start and first.job==6 and first.pending_car==slot,"start on foot")
	check(not f.order([1],9,to) and first.pending_car==slot and other.job==5,"booking excludes another driver")
	var door:Vector2=first.dest
	var after:=Vector2(1450,300)
	check(w.civilians.dispatch(w,[0],after) and first.dest==door and first.drive_goal==after,"map retarget en route preserves door")
	var linear:=true
	for j in 24:
		var prior:Vector2=first.p
		w.s.tick+=1
		f.crew(DT,12)
		var delta:=prior.distance_to(first.p)
		if delta<.01 or delta>2.5: linear=false
	check(linear and car.p==here and car.fuel==80. and first.seat==-1,"walk at foot speed while parked")
	var state=w.snapshot()
	w.restore(state)
	d=w.s.field
	f=w.field
	first=d.members[0]
	car=d.cars[slot]
	check(first.pending_car==slot and first.drive_goal==after and first.dest==door,"booking saved")
	var approach_ok:=true
	for j in 600:
		var last:Vector2=first.p
		w.s.tick+=1
		f.crew(DT,12)
		if first.job==9:
			if last.distance_to(D.closest(car,last))>51.: approach_ok=false
			break
		if first.p.distance_to(last)>2.5 or car.p!=here: approach_ok=false
	check(approach_ok and first.job==9 and first.seat==slot and first.p==car.p and first.dest==after and not first.has("pending_car"),"walk then board and keep pin")
	check(not f.order([1],9,to) and first.job==9 and d.members[1].job==5,"driver cannot be evicted by another member")
	check(f.vehicle(0) and d.riding==slot and first.seat==-1 and first.job==0,"player takes driver seat")
	check(first.p!=car.p and D.standable(w,car,first.p),"previous driver left beside car")
	check(f.vehicle(0) and d.riding<0,"player dismount")
	check(f.order([0],9,w.s.player) and first.job==9 and first.dest==car.p,"no pin means stay parked")
	check(f.order([0],5,w.s.player) and first.seat==-1 and D.standable(w,car,first.p),"new order dismounts safely")
	booking_world()
	f=w.field
	first=w.s.field.members[0]
	check(f.order([0],9,to) and f.vehicle(0) and first.job==0 and not first.has("pending_car") and first.p==start,"player takes reserved car during approach")
	f.vehicle(0)
	check(f.order([0],9,to) and f.order([0],5,start) and not first.has("pending_car") and first.job==5,"follow cancels reservation")
	f.order([0],9,to)
	f.damage_car(car,car.hp)
	check(first.p==start and first.job==0 and first.seat==-1 and not first.has("pending_car"),"wreck cancels booking without teleport")
	booking_world()
	f=w.field
	first=w.s.field.members[0]
	f.order([0],9,to)
	w.civilians.hit(w,first,first.hp)
	check(first.hp<=0 and not first.has("pending_car") and f.order([1],9,to),"fallen driver releases booking")
	f.damage_car(car,car.hp)
	check(w.s.field.members[1].seat==-1 and w.s.field.members[1].job==0,"driver leaves wreck")

func live_trip():
	# Full game clock including member AI, traffic, collision and all other
	# field systems. The player stays at the door of the ambulance.
	w=World.new()
	w.start(513,[],[0,0,0,0])
	w.s.field.safe=true
	car=w.s.field.cars[8]
	var door:Vector2=D.exit_point(w,car)
	w.s.player=door
	w.field.recruit(door)
	var goal:=Vector2(1200.,1310.)
	check(w.field.order([0],9,goal) and w.s.field.members[0].seat==8,"live ambulance order")
	var valid:=true
	var crossed:=false
	for tick in 1400:
		w.advance(DT,{})
		if not D.fits(w,car,car.p,car.dir): valid=false
		if car.p.x>w.city.WEST and car.p.x<w.city.EAST: crossed=true
		if car.p.distance_to(goal)<.002: break
	check(valid and crossed and car.p.distance_to(goal)<.002,"live ambulance trip "+str(car.p))
	check(car.fuel<80. and car.hp>0. and w.s.field.members[0].p==car.p,"live driver remains aboard")
	var fuel:float=car.fuel
	for j in 120: w.advance(DT,{})
	check(car.fuel==fuel,"parked vehicle remains stopped")
	routes+=1
