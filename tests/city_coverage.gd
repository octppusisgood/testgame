extends SceneTree
## Headless map regression. Uses isolated worlds only, never a player save.
## godot --headless --path . --script tests/city_coverage.gd
const World=preload("res://world.gd")
const City=preload("res://city/layout.gd")
const Fleet=preload("res://city/fleet.gd")
const Tour=preload("res://city/tour.gd")
const STEP:=20.
const MARGIN:=20.
var passed:=0
var errors:=0
var warnings:=0
var nav:=AStarGrid2D.new()
var origin:Vector2i

func _initialize():
	call_deferred("run")

func verify(ok:bool,what:String):
	if ok:
		passed+=1
		return
	errors+=1
	print("MAP_FAIL ",what)

func advisory(what:String):
	warnings+=1
	print("MAP_NOTE ",what)

func fresh(expedition:=false):
	var w=World.new()
	w.configure(expedition)
	w.start(741,[0,1,2],[120,60,8,5])
	return w

func run():
	var w=fresh()
	set_navigation(w)
	if OS.get_cmdline_user_args().has("--survey"):
		survey(fresh(true))
	restock(fresh(true))
	sites(w)
	landscape(w)
	crossings(fresh())
	projection(w)
	fixed_sources(fresh())
	relay_interaction(fresh())
	links(fresh())
	print("CITY_COVERAGE passed=%d failed=%d notices=%d"%[passed,errors,warnings])
	quit(0 if errors==0 else 1)

# Use the same static solids and conservative water strips as crowd routing.
# No diagonal corner cutting. A blocked sample is never marked reachable merely
# because its nearest nav cell is open.
func set_navigation(w):
	var edge=floori((City.LIMIT-MARGIN)/STEP)
	nav.region=Rect2i(-edge,-edge,2*edge+1,2*edge+1)
	nav.cell_size=Vector2.ONE*STEP
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
	nav.default_estimate_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
	nav.update()
	for r:Rect2 in w.blocks+w.city.navigation_water:
		var box=r.grow(MARGIN)
		var a=Vector2i((box.position/STEP).ceil())
		var b=Vector2i((box.end/STEP).ceil())
		var area=Rect2i(a,b-a).intersection(nav.region)
		if area.has_area(): nav.fill_solid_region(area,true)
	origin=Vector2i((w.s.player/STEP).round())
	verify(not nav.is_point_solid(origin),"starting cell")

func reachable(w,p:Vector2,what:String):
	verify(not w.blocked(p,MARGIN),"%s obstructed at %s"%[what,p])
	var q=Vector2i((p/STEP).round())
	for d in [Vector2i.ZERO,Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]:
		var target=q+d
		if not nav.is_in_boundsv(target) or nav.is_point_solid(target): continue
		if w.blocked(p.lerp(Vector2(target)*STEP,.5),MARGIN): continue
		if not nav.get_id_path(origin,target).is_empty():
			verify(true,what)
			return
	verify(false,"no walking path from spawn to %s at %s"%[what,p])

func car_bounds(car:Dictionary)->Rect2:
	# Stock parking is axis-aligned. Test complete bodies with model-specific
	# metres-to-pixels conversion, not just their center or boarding radius.
	var m:int=car.model
	var half_length=Fleet.BODY[m]*Fleet.PPM[m]*.5
	var half_width=Fleet.radius(m)
	var axis:Vector2=car.dir.abs()
	var extent=axis*half_length+Vector2(axis.y,axis.x)*half_width
	return Rect2(car.p-extent,extent*2.)

func sites(w):
	var world_long=fresh(true)
	var s=world_long.s
	var d=s.field
	verify(s.nests.size()==world_long.cfg.expedition.sources.size(),"expedition nest count")
	verify(w.s.nests.size()==w.cfg.sources.size(),"short run nest count")
	verify(s.boxes.size()==w.cfg.crates.size()+w.cfg.rescue.size()+w.cfg.expedition.rescue.size(),"expedition supplies and rescues")
	verify(w.s.boxes.size()==w.cfg.crates.size()+w.cfg.rescue.size(),"short run supplies and rescues")
	verify(d.cars.size()==City.PARKED.size(),"parked fleet count")
	verify(d.houses.size()==City.HOUSES.size(),"housing count")
	var spots=[]
	var doors=[]
	var models={}
	for h in world_long.scenery:
		var axis=Vector2.RIGHT if h.flip else Vector2.DOWN
		var p=h.p+axis*(h.bounds.size.x*.5+55.)
		reachable(world_long,p,h.title+" door")
		s.player=p
		verify(world_long.field.nearby_house()==h.house.id,h.title+" door interaction")
		doors.append([p,h.title])
	for t in d.stations:
		reachable(world_long,t.p,t.name)
		spots.append([t.p,35.,t.name])
	for b in s.boxes:
		var label="%s #%d"%[b.kind,b.id-1]
		reachable(world_long,b.p,label)
		s.player=b.p
		verify(is_same(world_long.nearest(),b),label+" interaction")
		spots.append([b.p,24. if b.kind=="crate" else 18.,label])
	for n in s.nests:
		reachable(world_long,n.p,"expedition nest %d"%n.id)
		spots.append([n.p,46.,"nest %d"%n.id])
	for n in w.s.nests: reachable(w,n.p,"short nest %d"%n.id)
	for b in w.s.boxes: reachable(w,b.p,"short %s #%d"%[b.kind,b.id-1])
	for stop in Tour.STOPS:
		var p=Vector2(stop[1],stop[2])
		reachable(w,p,stop[0]+" city tour stop")
		var nearest=INF
		for b in s.boxes: nearest=minf(nearest,b.p.distance_to(p))
		verify(nearest>=55.,stop[0]+" tour stop stands on a supply or rescue")
	for a in w.cfg.facilities:
		var p=Vector2(a[1],a[2])
		reachable(w,p,a[0]+" restock")
		spots.append([p,24.,a[0]+" restock"])
	reachable(w,s.portal.p,"portal")
	reachable(w,s.boss.p,"initial boss")
	for u in world_long.crowd.units:
		verify(not world_long.blocked(u.p,19.),"enemy spawn inside obstacle %s"%u.p)
	for i in spots.size():
		var spot=spots[i]
		for j in i:
			var other=spots[j]
			verify(spot[0].distance_to(other[0])>=spot[1]+other[1],"%s %s overlaps %s %s"%[spot[2],spot[0],other[2],other[0]])
		for prop in w.city.furniture:
			if prop.p.distance_to(spot[0])<spot[1]+14.:
				advisory("%s %s near fixture %d %s"%[spot[2],spot[0],prop.prop_id,prop.p])
	var bodies=[]
	for i in d.cars.size():
		var car=d.cars[i]
		var desc="car %d model %d at %s"%[i,car.model,car.p]
		models[car.model]=true
		reachable(world_long,car.p,desc)
		s.player=car.p
		verify(world_long.field.nearest_car()==i,desc+" boarding")
		var row=City.PARKED[i]
		verify(car.model==row[0] and car.p==Vector2(row[1],row[2]) and car.dir.is_equal_approx(Vector2.from_angle(row[3]*PI*.25)),desc+" parking data")
		var body=car_bounds(car)
		verify(not w.city.water_blocked(car.p,Fleet.radius(car.model)),desc+" water")
		for r in w.blocks:
			verify(not body.intersects(r),desc+" building/rock %s"%r)
		for r in w.city.navigation_water:
			if body.intersects(r): verify(false,desc+" extends into water at %s"%r)
		for j in bodies.size():
			verify(not body.intersects(bodies[j]),desc+" collides with car %d"%j)
		for spot in spots:
			var q:Vector2=spot[0]
			var near=q.clamp(body.position,body.end)
			verify(near.distance_to(q)>=spot[1],desc+" overlaps %s %s"%[spot[2],q])
		for door in doors:
			if body.grow(MARGIN).has_point(door[0]):
				advisory(desc+" occupies apron "+door[1])
		bodies.append(body)
	verify(models.size()==w.cfg.cars.size(),"one instance per vehicle model")
	print("MAP_SITES %d houses %d fixed transmitters %d parked %d models %d short/%d expedition boxes %d short/%d expedition nests"%[d.houses.size(),d.stations.size(),d.cars.size(),models.size(),w.s.boxes.size(),s.boxes.size(),w.s.nests.size(),s.nests.size()])

func landscape(w):
	for bridge in City.BRIDGES:
		var y:float=bridge[0]
		var radius:float=bridge[1]
		for x in range(int(City.WEST)-80,int(City.EAST)+81,10):
			for lane in [-64.,0.,64.]:
				verify(not w.blocked(Vector2(x,y+lane),46.),"%s passage at %s"%[bridge[2],Vector2(x,y+lane)])
		for side in [-1.,1.]:
			verify(w.blocked(Vector2(City.MID,y+side*(radius+1.))),bridge[2]+" water beyond railing")
			reachable(w,Vector2(City.MID+side*240.,y),bridge[2]+" approach")
	for x in range(-4140,4150,30):
		if x>=City.WEST-MARGIN and x<=City.EAST+MARGIN: continue
		var y=City.coast_y(x)
		verify(not w.city.water_blocked(Vector2(x,y-23),MARGIN),"shore land at %d"%x)
		var wet=Vector2(x,y+50.)
		var dock=false
		for pier in City.PIERS:
			if pier.grow(-MARGIN).has_point(wet): dock=true
		verify(w.city.water_blocked(wet,MARGIN)!=dock,"water or bridge at %s"%wet)
	for pier in City.PIERS:
		var mid=pier.get_center().x
		var end=Vector2(mid,pier.end.y-30.)
		reachable(w,end,"pier end")
		for y in range(int(pier.position.y),int(end.y),10):
			verify(not w.blocked(Vector2(mid,y)),"pier deck at %s"%Vector2(mid,y))
		verify(w.blocked(end+Vector2(0,50.)),"water beyond pier")
		for side in [-1.,1.]:
			verify(w.blocked(end+Vector2(side*(pier.size.x*.5+12.),0.)),"water beside pier")
	for route in City.TRAILS:
		for i in range(1,route.size()):
			var a=route[i-1]
			var b=route[i]
			var n=ceili(a.distance_to(b)/18.)
			for j in n+1:
				var p=a.lerp(b,float(j)/n)
				verify(not w.blocked(p),"trail obstruction %s"%p)
	print("MAP_WALK %d crossings %d piers %d trails"%[City.BRIDGES.size(),City.PIERS.size(),City.TRAILS.size()])

func projection(w):
	var peak=0.
	for viewer in [Vector2(-3990,184),Vector2(-3500,420),Vector2(-3200,478),Vector2(-3010,-360),Vector2(0,300)]:
		w.s.player=viewer
		for offset in [Vector2.ZERO,Vector2(150,-73),Vector2(-158,90)]:
			w.look=offset
			for x in [-4140.,-3700.,-3200.5,-3200.,-3199.5,-3060.,50.]:
				for y in [-370.,324.,862.]:
					var target=Vector2(x,y)
					var mouse=w.screen(target)
					var projected=w.s.player+w.ground_at(mouse-Vector2(640,390)+w.look)
					var err=target.distance_to(projected)
					peak=maxf(peak,err)
					verify(err<.003,"invert slope at %s -> %s"%[target,projected])
	print("MAP_PROJECTION worst error %.6f"%peak)

func chase(w,at:Vector2,goal:Vector2,name_what:String):
	w.s.player=goal
	w.crowd.units.clear()
	w.crowd.spawn(at,0,true)
	var unit=w.crowd.units.back()
	var wet=false
	for i in 720:
		w.crowd.tick(1./20.,w)
		wet=wet or w.city.water_blocked(unit.p,0.)
		if unit.p.distance_to(goal)<=55.: break
	verify(not wet,name_what+" enemy crossed open water")
	verify(unit.p.distance_to(goal)<=55.,name_what+" enemy stuck at "+str(unit.p))

func crossings(w):
	w.s.field.safe=true
	w.crowd.units.clear()
	for bridge in City.BRIDGES:
		var west=Vector2(City.WEST-130.,bridge[0])
		var east=Vector2(City.EAST+130.,bridge[0])
		w.s.player=west
		w.s.vel=Vector2.ZERO
		for j in 290:
			w._move(1./60.,{"move":w.iso(Vector2.RIGHT).normalized()})
			if w.s.player.x>=east.x: break
		verify(w.s.player.x>=east.x,bridge[2]+" walking west to east")
		w.field.add_car(0,east)
		w.s.player=east
		w.s.field.riding=w.s.field.cars.size()-1
		w.s.vel=Vector2.ZERO
		for j in 160:
			w._move(1./60.,{"move":w.iso(Vector2.LEFT).normalized()})
			if w.s.player.x<=west.x: break
		verify(w.s.player.x<=west.x,bridge[2]+" driving east to west")
		w.s.field.riding=-1
		w.s.field.cars.pop_back()
		chase(w,west,east,bridge[2])
	chase(w,Vector2(400.,-910.),Vector2(1120.,-910.),"inland bridge detour")
	for pier in City.PIERS:
		var at=Vector2(pier.get_center().x,pier.position.y+60)
		var goal=Vector2(at.x,pier.end.y-54)
		chase(w,at,goal,"pier "+str(pier.position))
		w.s.player=goal
		w.s.vel=Vector2.ZERO
		for j in 80: w._move(1./60.,{"move":w.iso(Vector2.DOWN).normalized()})
		verify(w.s.player.y>goal.y and w.s.player.y<=pier.end.y-MARGIN,"walking stops at edge of pier "+str(at.x))
	print("MAP_CROSSINGS walking, driving, all four chases, river detour and three pier edges")

func disable(w):
	for site in w.s.field.stations:
		site.state=0
		site.repair=0.
	w.field.power_grid(0.)

func fixed_sources(w):
	var f=w.field
	var d=w.s.field
	verify(d.stations.size()==12 and d.stations.size()==City.STATIONS.size(),"twelve fixed transmitters")
	verify(f.grid.size()==2,"initial active source count")
	d.free=true
	disable(w)
	for i in d.stations.size():
		var t=d.stations[i]
		var meta=City.STATIONS[i]
		var old=t.p
		verify(old==Vector2(meta[1],meta[2]) and t.r==meta[3] and t.station_id==i,t.name+" physical definition")
		w.s.player=old
		verify(f.operate_station(i,0),t.name+" turn on")
		verify(f.active_tower(t) and is_equal_approx(f.signal_at(old),t.factor),t.name+" signal at center")
		for v in [Vector2.UP,Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT]:
			verify(f.signal_at(old+v*(t.r-1))>0,t.name+" inner radius")
			verify(f.signal_at(old+v*(t.r+1))==0,t.name+" outer radius")
		var next=Vector2(-1030.,-2030.) if old.x>0 else Vector2(2140.,2180.)
		t.p=next
		verify(f.signal_at(old)==0 and is_equal_approx(f.signal_at(next),t.factor),t.name+" follows live coordinates")
		verify(not f.operate_station(i,1),t.name+" disallow remote break")
		w.s.player=next
		verify(f.operate_station(i,1) and f.signal_at(next)==0 and not f.active_tower(t),t.name+" interrupt")
		verify(f.operate_station(i,0) and f.signal_at(next)>0,t.name+" repair")
		verify(f.operate_station(i,2) and f.signal_at(next)==0 and t.state<0,t.name+" dismantle")
		verify(not f.operate_station(i,0),t.name+" removal permanent")
	verify(f.grid.is_empty(),"no ghost coverage")
	d.forced_signal=1.
	verify(w.capacity()==0,"forced boost cannot invent a source")
	print("MAP_FIXED all %d sources moved, interrupted, repaired, removed"%d.stations.size())

func links(w):
	var f=w.field
	var d=w.s.field
	disable(w)
	w.crowd.units.clear()
	d.pause_spawn=true
	d.freeze=true
	d.safe=true
	d.free=true
	var source=d.stations[0]
	source.p=Vector2(0.,300.)
	w.s.player=source.p
	verify(f.operate_station(0,0),"chain source")
	var nodes=[Vector2(-2350.,300.),Vector2(-1560.,300.),Vector2(-760.,300.)]
	for i in nodes.size():
		var p=nodes[i]
		w.s.player=p+Vector2(0.,110.)
		if not w.build(4,p):
			verify(false,"failed to build relay at %s (%s)"%[p,w.note])
			return
		verify((f.signal_at(nodes[0])>0)==(i==2),"only connected relays emit %d"%i)
	var tower=w.s.buildings[1]
	var front=w.s.buildings[0]
	var first=w.s.buildings[2]
	verify(f.grid.size()==4 and f.active_tower(front),"chain from real construction")
	front.p=nodes[0]+Vector2(250.,545.)
	verify(f.signal_at(nodes[0])==0 and f.signal_at(front.p)>0,"mobile range follows built transmitter")
	front.p=nodes[0]
	first.p.x=source.p.x-source.r-275.
	f.power_grid(0.)
	verify(f.active_tower(front),"link at exact maximum distance")
	first.p.x-=.5
	f.power_grid(0.)
	verify(f.grid.size()==1 and f.signal_at(nodes[0])==0,"half-unit beyond reach disconnects all relays")
	first.p=nodes[2]
	f.power_grid(0.)
	tower.p+=Vector2(0,900)
	f.power_grid(0.)
	verify(not f.active_tower(front) and f.signal_at(nodes[0])==0 and f.signal_at(nodes[1])==0,"broken relay link")
	tower.p=nodes[1]
	f.power_grid(0.)
	verify(f.active_tower(front) and is_equal_approx(f.signal_at(nodes[0]),.8),"relay reconnection")
	source.p=Vector2(1200.,300.)
	f.power_grid(0.)
	verify(f.grid.size()==1 and f.signal_at(nodes[0])==0,"moving source breaks the chain")
	source.p=Vector2(0.,300.)
	f.power_grid(0.)
	w.s.player=nodes[0]
	verify(w.capacity()==8,"relay capacity")
	if not w.project([1,0,0,0]):
		verify(false,"project cargo before outage")
		return
	var before=w.s.pad.left
	w.damage_building(tower,tower.hp)
	verify(f.signal_at(nodes[0])==0 and w.capacity()==0,"destroy relay invalidates downstream immediately")
	w._transfer(1./60.)
	verify(not w.s.pad.reason.is_empty() and w.s.pad.left==before,"cargo pauses without signal")
	w.s.player=nodes[1]+Vector2.DOWN*110.
	verify(w.build(4,nodes[1]),"rebuild lost relay")
	w.s.player=nodes[0]
	w._transfer(1./60.)
	verify(w.s.pad.reason.is_empty() and w.s.pad.left<before,"cargo resumes after restoration")
	w.cancel_pad()
	w.s.player=source.p
	verify(f.operate_station(0,1) and f.grid.is_empty(),"interrupt source disconnects all hops")
	var restored=World.new()
	restored.restore(w.snapshot())
	verify(restored.field.grid.is_empty() and restored.s.field.stations[0].repair>0,"offline chain survives snapshot")
	for i in 1199: restored.advance(1./60.,{})
	verify(restored.field.grid.is_empty(),"no premature repair")
	for i in 15: restored.advance(1./60.,{})
	verify(restored.field.grid.size()==4 and restored.field.signal_at(nodes[0])>0,"automatic repair restores saved links")
	restored.s.player=nodes[1]
	restored.field.dismantle(restored.s.buildings.size()-1)
	verify(restored.field.grid.size()==2 and restored.field.signal_at(nodes[0])==0 and restored.field.signal_at(nodes[2])>0,"dismantle middle relay")
	w.s.player=source.p
	verify(f.operate_station(0,0) and f.grid.size()==4,"manual repair restores all three hops")
	verify(f.operate_station(0,2) and f.grid.is_empty(),"dismantle source cuts every hop")
	print("MAP_DYNAMIC reverse-order chain, movement, cargo, save, repairs and demolition")

func relay_interaction(w):
	# The legacy E shortcut must refer to the same movable transmitter as F8.
	disable(w)
	var site=w.s.field.stations[City.RELAY]
	var old=site.p
	site.p=Vector2(-390.,300.)
	w.s.player=old
	verify(w.nearest().get("kind","")!="relay","no legacy interaction left at old location")
	w.s.player=site.p
	verify(w.nearest().get("kind","")=="relay","repair shortcut follows relocated station")
	w.interact()
	verify(w.s.field.relay and w.field.active_tower(site) and w.signal_power()>0,"legacy repair lights actual station")
	verify(w.field.operate_station(City.RELAY,2) and w.signal_power()==0,"removed legacy relay stops emitting")
	verify(w.nearest().get("kind","")!="relay","no interaction at removed station")
	w.s.field.free=true
	var center=Vector2(0.,1800.)
	w.s.player=center-Vector2(0,130)
	verify(w.build(0,center),"core built outside signal area")
	verify(w.build(7,center+Vector2(112,0)),"radar placed outside signal area")
	verify(w.s.field.power>=w.s.field.load and w.field.has("radar"),"powered radar available")
	verify(w.signal_power()==0 and w.field.grid.is_empty(),"a powered radar alone cannot emit a signal")
	verify(not w.project([1,0,0,0]) and w.project([0,0,0,0]),"only empty extraction available off grid")

func restock(w):
	# Advance through the 15 daily refresh boundaries without an extended
	# campaign simulation. Leave each delivery untouched to expose duplicates.
	var expected={}
	for a in w.cfg.facilities:
		expected[Vector2(a[1],a[2])]=[0,0,0,0]
	for day in range(2,int(w.cfg.days)+1):
		w.s.tick=roundi((day-1)*w.cfg.day*60.)
		w.s.time=w.s.tick/60.
		w.field.field_step(1./60.)
		var location=w.s.field.mark
		if not expected.has(location):
			verify(false,"missing day %d supply announcement"%day)
			return
		for z in w.cfg.facilities:
			if Vector2(z[1],z[2])==location:
				for j in 4: expected[location][j]+=z[3][j]
		var seen={}
		for b in w.s.boxes:
			if b.used or b.kind!="crate": continue
			if seen.has(b.p):
				verify(false,"duplicate restock day %d at %s"%[day,b.p])
				return
			seen[b.p]=b.goods
		verify(seen.get(location,[])==expected[location],"restock contents conserved on day %d"%day)
		verify(w.s.field.next_refresh==day+1,"restock day %d"%day)
	print("MAP_RESTOCK no duplicate deliveries across %d days"%w.cfg.days)

# Optional static placement audit. Report set-dressing clearance along ridgeline,
# foreshore, piers and paths without changing the live simulation.
func survey(w):
	var samples=[]
	for trail in City.TRAILS: samples.append_array(trail)
	for pier in City.PIERS: samples.append(Vector2(pier.get_center().x,pier.end.y-90.))
	for i in range(2,City.SHORE.size()-1):
		var p=City.SHORE[i-1].lerp(City.SHORE[i],.5)-Vector2(0.,172.)
		if p.x<City.WEST or p.x>City.EAST: samples.append(p)
	for p in samples:
		var best=-INF
		var q=Vector2.ZERO
		var nearest=INF
		for b in w.s.boxes:
			if b.kind=="crate": nearest=minf(nearest,p.distance_to(b.p))
		if nearest<950.: continue
		for x in range(-2,3):
			for y in range(-2,3):
				var at=p+Vector2(30*x,30*y)
				if w.blocked(at,43.): continue
				var room=210.
				for item in w.s.field.stations+w.s.field.cars+w.s.nests:
					room=minf(room,at.distance_to(item.p)-100.)
				for e in w.city.visible_props(at):
					room=minf(room,at.distance_to(e.p)-e.width*.45)
				var score=room-p.distance_to(at)*.49
				if score>best: best=score; q=at
		print("MAP_SURVEY ",q," clearance=",roundi(best)," nearest crate=",roundi(nearest))
