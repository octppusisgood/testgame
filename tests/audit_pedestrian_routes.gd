extends "res://tests/audit_base.gd"
## Run in a clean headless world. Does not write any campaign profile.
const World=preload("res://world.gd")
const Paths=preload("res://city/foot_routes.gd")
const City=preload("res://city/layout.gd")
const DT:=1./60.
var total:=0
var failed:=0

func check(ok:bool,label:String):
	total+=1
	if not ok:
		failed+=1
		printerr("FAILED ",label)

func tick(w,n:int):
	for i in n: w.advance(DT,{})

func scene(real:=false):
	var w=World.new()
	w.start(640,[],[0,0,0,0])
	w.crowd.units.clear()
	w.s.nests.clear()
	w.s.field.safe=true
	w.s.field.pause_spawn=true
	w.s.field.members.clear()
	if not real:
		w.blocks.clear()
		w.s.buildings.clear()
		w.s.field.cars.clear()
	return w

func order(w,at:Vector2,goal:Vector2):
	w.field.recruit(at)
	var m:Dictionary=w.s.field.members.back()
	w.field.order([m.id-1],6,goal)
	return m

func walk(w,m:Dictionary,label:String,max_frames:=1600)->PackedVector2Array:
	var trace:=PackedVector2Array([m.p])
	var valid:=true
	var stops:=0
	var after:int=w.civilians.paths.searches
	for i in max_frames:
		w.s.tick+=1
		w.s.time+=DT
		var at:Vector2=m.p
		w.field.crew(DT,12)
		if w.pedestrian_blocked(m.p,18.) or m.p.distance_to(at)>148.*DT+.001: valid=false
		if m.p==at: stops+=1
		trace.append(m.p)
		if m.p.is_equal_approx(m.dest): break
	check(valid,label+" legal steps")
	check(m.p.distance_to(m.dest)<.1,label+" arrived %s -> %s"%[m.p,m.dest])
	check(stops<3,label+" continuous gait "+str(stops))
	check(w.civilians.paths.searches-after<6,label+" route reuse")
	return trace

func detours():
	var w=scene()
	var a:=Vector2(-460,0)
	var b:=Vector2(460,0)
	w.blocks.append(Rect2(-140,-240,280,480))
	var m:Dictionary=order(w,a,b)
	var points:=walk(w,m,"house facade")
	var offset:=0.
	for p:Vector2 in points: offset=maxf(offset,absf(p.y))
	check(offset>258.,"walk around the far corner")
	w.blocks.clear()
	w.cover_version+=1
	m.p=a
	w.s.buildings=[{"kind":"wall","hp":200.,"p":Vector2(0,-80)},{"kind":"barricade","hp":100.,"p":Vector2.ZERO},{"kind":"wall","hp":100.,"p":Vector2(0,80)}]
	var clearance:=INF
	for p:Vector2 in walk(w,m,"barricade"):
		for wall:Dictionary in w.s.buildings:
			var delta:Vector2=(p-wall.p).abs()
			clearance=minf(clearance,maxf(delta.x,delta.y))
	check(clearance>=Paths.WALL,"respects rectangular built barriers")
	w.s.buildings.clear()
	for heading:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.ONE,Vector2(-1,1)]:
		w.s.field.cars.clear()
		w.field.add_car(1,Vector2.ZERO)
		w.s.field.cars[0].dir=heading.normalized()
		m.p=a
		w.civilians.paths.routes.clear()
		walk(w,m,"parked "+str(heading))
	w.s.field.cars.clear()
	m.p=a
	w.civilians.paths.routes.clear()
	for i in 63: w.field.crew(DT,12)
	w.field.add_car(1,Vector2.ZERO)
	walk(w,m,"car placed mid-route")
	w.s.field.cars.clear()
	m.p=a
	w.blocks=[Rect2(-100,-4300,200,8600)]
	w.cover_version+=1
	var before:int=w.civilians.paths.searches
	for i in 120: w.field.crew(DT,12)
	check(m.p==a and not m.moving and w.civilians.paths.searches-before<=3,"unreachable orders wait instead of oscillating or rebuilding each frame")
	check(w.civilians.paths.waiting(m),"blocked indicator")
	w.blocks.clear()
	w.cover_version+=1
	walk(w,m,"destroyed building clears route")
	check(not w.civilians.paths.waiting(m),"blocked indicator clears")

func equipment():
	var w=scene()
	var station:Dictionary=w.s.field.stations[0]
	var a:Vector2=station.p-Vector2(237,0)
	var b:Vector2=station.p+Vector2(237,0)
	var m:Dictionary=order(w,a,b)
	var safe:=true
	for p:Vector2 in walk(w,m,"signal tower"):
		if Rect2(station.p,Vector2.ZERO).grow(Paths.STATION).has_point(p): safe=false
	check(safe,"does not walk through mast")
	station.state=-1
	m.p=a
	var offset:=0.
	for p:Vector2 in walk(w,m,"removed tower"): offset=maxf(offset,absf(p.y-a.y))
	check(offset<.01,"direct travel restored after dismantling")
	m.p=Vector2.ZERO
	m.dest=Vector2(390,0)
	w.field.add_car(1,m.p)
	var car:Dictionary=w.s.field.cars[0]
	var distance:=Paths.Driving.clearance(car,m.p)
	safe=true
	for i in 440:
		w.field.crew(DT,12)
		var next:=Paths.Driving.clearance(car,m.p)
		if next<18. and next<distance-.01: safe=false
		distance=next
		if m.p==m.dest: break
	check(safe and m.p==m.dest,"escape an overlapping parked vehicle without deeper penetration")

func workers():
	for job in [3,4]:
		var w=scene()
		w.s.player=Vector2(462,-680)
		var target:=Vector2(1090,-675)
		var m:Dictionary=order(w,w.s.player,target)
		w.field.order([0],job,target)
		w.s.boxes.clear()
		w.s.drops.clear()
		if job==3:
			w.add_box(target,"crate",[3,0,0,0])
		else: w.s.drops.append({"p":target,"xp":5,"ammo":3})
		var start:int=w.s.field.warehouse[0] if job==3 else w.actor().bag[0]
		var safe:=true
		var picked:=false
		for k in 2400:
			w.s.tick+=1
			w.s.time+=DT
			w.field.crew(DT,12)
			if w.pedestrian_blocked(m.p,18.): safe=false
			if m.load>0: picked=true
			if picked and m.load==0: break
		var finish:int=w.s.field.warehouse[0] if job==3 else w.actor().bag[0]
		check(safe and picked and finish-start==3,"worker %d bridge round trip and single delivery (%s)"%[job,m.p])
		check(w.civilians.paths.searches<6,"worker route reused "+str(job))

func fixtures():
	var w=scene()
	var paths=w.civilians.paths
	var kinds:={}
	for item:Dictionary in w.city.furniture:
		if kinds.has(item.prop_id): continue
		for dir:Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
			var a:Vector2=item.p-dir*178.
			var b:Vector2=item.p+dir*178.
			if not Paths.step_clear(w,a,a) or not Paths.step_clear(w,b,b): continue
			kinds[item.prop_id]=true
			var route:PackedVector2Array=paths.plan(w,a,b)
			var legal:=route.size()>=2 and route[-1].distance_to(b)<.1
			var p:=a
			for q:Vector2 in route:
				if not Paths._connect(w,p,q,false): legal=false
				p=q
			check(legal,"avoid street furnishing "+str(item.prop_id))
			break
	check(kinds.size()==City.POST_HALF.size(),"tested every kind of furnishing "+str(kinds.keys()))
	var c=w.civilians
	c._populate(w)
	var officer:Dictionary=w.s.field.citizens[1]
	w.s.player=officer.p+Vector2(0,-315)
	var seen:={}
	var safe:=true
	for frame in 700:
		w.s.tick+=3
		w.s.time+=.05
		c._update(w,officer,.05)
		if Paths._hits_fixture(w,officer.p,officer.p,true): safe=false
		seen[officer.to]=true
	check(safe and seen.size()==c.ROUTES[1].size(),"police patrol completes all legs without clipping street equipment")

func crossing():
	var w=scene(true)
	var a:Vector2=w.walkable(Vector2(420,-840))
	var b:Vector2=w.walkable(Vector2(1240,-860))
	var m:Dictionary=order(w,a,b)
	var crossed:=false
	var bridge:=true
	for p:Vector2 in walk(w,m,"city river crossing",2600):
		if p.x>City.WEST and p.x<City.EAST:
			crossed=true
			if City.bridge_at(p.y)<0: bridge=false
	check(crossed and bridge,"cross river on a bridge")
	for pier:Rect2 in City.PIERS:
		m.p=w.walkable(pier.get_center()+Vector2(300,-350))
		m.dest=pier.get_center()+Vector2(0,pier.size.y*.39)
		walk(w,m,"pier "+str(pier.position.x))
	w=scene()
	m=order(w,Vector2(-460,0),Vector2(437,0))
	w.blocks.append(Rect2(-115,-200,230,400))
	for i in 40: w.field.crew(DT,12)
	var saved=w.snapshot()
	var restored=World.new()
	restored.restore(saved)
	restored.blocks.clear()
	restored.blocks.append(Rect2(-115,-200,230,400))
	check(restored.civilians.paths.routes.is_empty(),"path not persisted")
	walk(restored,restored.s.field.members[0],"restore mid-route")

func command():
	var w=scene()
	var c=w.civilians
	var d:Dictionary=w.s.field
	for i in 5: w.field.recruit(Vector2(-400,-90+i*50))
	var m:Dictionary=d.members[0]
	w.field.add_car(0,Vector2(-390,155))
	var driver:Dictionary=d.members[3]
	driver.job=9
	driver.seat=0
	var casualty:Dictionary=d.members[4]
	c.hit(w,casualty,999.)
	check(not c.dispatch(w,[],Vector2.ZERO) and not c.dispatch(w,[1],null),"reject missing selection or mark")
	check(c.mark_casualty(w,4) and d.mark==casualty.p,"pin downed member")
	check(not c.mark_casualty(w,0) and not c.mark_casualty(w,-1),"invalid casualty ignored")
	var dest:=Vector2(340,40)
	w.blocks.append(Rect2(-40,-220,80,440))
	check(c.dispatch(w,[0,1,2,3,4,4,1,-1,9],dest),"map order")
	check(m.dest==dest and m.job==6 and c.paths.remaining(m).size()>=4,"map shows turn points")
	check(driver.job==9 and driver.seat==0 and driver.dest==dest and casualty.hp==0,"preserve driver and casualty")
	var members:Array=d.members.slice(0,3)
	for a:Dictionary in members:
		for b:Dictionary in members:
			if a.id<b.id: check(a.dest.distance_to(b.dest)>=42.,"separate destination slots")
	w.s.time+=20.
	check(not c.mark_casualty(w,4),"expired rescue")
	check(c.dispatch(w,[0],Vector2.ZERO) and m.dest!=Vector2.ZERO and not w.blocked(m.dest,18.),"building pin resolves to legal perimeter")
	w.blocks=[Rect2(-100,-4300,200,8600)]
	var old:Vector2=m.dest
	check(not c.dispatch(w,[0],dest) and m.dest==old,"failed map order preserves job")
	w=scene()
	w.field.recruit(Vector2(0,300))
	var coast:bool=w.civilians.dispatch(w,[0],Vector2(125,4100))
	var beach:Vector2=w.s.field.members[0].dest
	check(coast and not w.city.water_blocked(beach,18.) and beach.y>=3500.,"sea pin resolves to beach "+str(beach))

func residents():
	var w=scene()
	var c=w.civilians
	c._populate(w)
	var e:Dictionary=w.s.field.citizens[1]
	var a:=Vector2(-940,1017)
	e.p=a
	e.pause=0.
	e.to=1
	w.s.player=a+Vector2(0,310)
	var b:Vector2=c.ROUTES[1][1]
	w.field.add_car(0,(a+b)*.5)
	var safe:=true
	for frame in 520:
		w.s.tick+=3
		w.s.time+=.05
		c._update(w,e,.05)
		if w.pedestrian_blocked(e.p,18.): safe=false
		if e.to!=1: break
	check(e.to==2 and e.sign==1 and safe,"resident detours and resumes original patrol")
	check(c.paths.routes.is_empty(),"resident detour released on arrival")

func convoy():
	var w=scene()
	var d:Dictionary=w.s.field
	w.blocks.append(Rect2(-145,-185,290,370))
	for i in 6: w.field.recruit(Vector2(-450,0))
	check(w.civilians.dispatch(w,range(6),Vector2(450,0)),"group detour accepted")
	var closest:=INF
	var samples:=0
	var arrived:=false
	for k in 1000:
		w.s.tick+=1
		w.field.crew(DT,12)
		arrived=true
		for m:Dictionary in d.members:
			if m.p!=m.dest: arrived=false
			if absf(m.p.x)>105.: continue
			for other:Dictionary in d.members:
				if other.id<=m.id or absf(other.p.x)>105.: continue
				closest=minf(closest,m.p.distance_to(other.p))
				samples+=1
		if arrived: break
	check(samples>15 and closest>=25.,"no stacking on a shared detour, gap "+str(closest))
	check(arrived,"shared detour has no deadlock")

func survey():
	var w=scene(true)
	var paths=w.civilians.paths
	var rng:=RandomNumberGenerator.new()
	rng.seed=6405249
	var millis:=[]
	var count:=0
	for k in 144:
		var a:Vector2=w.walkable(Vector2(rng.randf_range(-4140.,4140.),rng.randf_range(-4100.,3950.)),18.)
		var b:Vector2=w.walkable(Vector2(rng.randf_range(-4140.,4140.),rng.randf_range(-4100.,3950.)),18.)
		var time:=Time.get_ticks_usec()
		var path:PackedVector2Array=paths.plan(w,a,b)
		millis.append((Time.get_ticks_usec()-time)*.001)
		check(not path.is_empty(),"cross-city route %s -> %s"%[a,b])
		if path.is_empty(): continue
		if Paths.step_clear(w,b,b):
			check(path[-1].distance_to(b)<.1,"end %s not %s (start %s)"%[path[-1],b,a])
		else:
			check(path[-1].distance_to(b)<100. and Paths.step_clear(w,path[-1],path[-1]),"fixture destination resolved to nearest standable point")
		var at:=a
		for p:Vector2 in path:
			if not Paths._connect(w,at,p,false):
				check(false,"clipping leg %s -> %s (route %s -> %s)"%[at,p,a,b])
				break
			at=p
		count+=1
	millis.sort()
	check(paths.builds==1,"static street grid shared across routes")
	print("SURVEY ",count," routes. p50/p95/max plan ms ",millis[72]," / ",millis[136]," / ",millis[-1])
	for i in 12: w.field.recruit(w.walkable(Vector2(-3520.+i*13.,-3000.)))
	var batch:=[]
	var searches:=[]
	for goal:Vector2 in [Vector2(3480,3200),Vector2(1880,2370),Vector2(2950,-690)]:
		var initial:int=paths.searches
		var before:=Time.get_ticks_usec()
		w.civilians.dispatch(w,range(12),goal)
		batch.append((Time.get_ticks_usec()-before)*.001)
		searches.append(paths.searches-initial)
		for m:Dictionary in w.s.field.members:
			check(m.job==6 and m.dest.distance_to(goal)<500.,"group order accepted")
			var route:PackedVector2Array=paths.remaining(m)
			var clear:=route.size()>=2
			for j in range(1,route.size()):
				if not Paths._connect(w,route[j-1],route[j],false): clear=false
			check(clear,"group connector checked "+str(m.id))
	print("SURVEY 12 members cross-city batch ms ",batch," A* searches ",searches)
	check(searches.max()<=2,"clustered orders reuse verified middle legs")

func _initialize():
	if "--survey" in OS.get_cmdline_user_args(): survey()
	detours()
	equipment()
	workers()
	fixtures()
	crossing()
	command()
	convoy()
	residents()
	preload("res://tests/follow_suite.gd").new().run(self)
	print("PEDESTRIANS ",total-failed,"/",total)
	quit(1 if failed else 0)
