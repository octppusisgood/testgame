extends SceneTree
## Headless test of the production swarm in isolation. Timings are wall-clock
## costs for a 20 Hz movement update, separate from rendering or game UI.
const World=preload("res://world.gd")
const Cases=preload("res://cases.gd")
const DT=.05
var failures:=0

func fresh():
	var w=World.new()
	w.start(3021,[],[0,0,0,0])
	w.s.field.safe=true
	w.s.field.pause_spawn=true
	w.s.nests.clear()
	w.crowd.units.clear()
	return w

func check(value:bool,key:String):
	if not value:
		failures+=1
		print("FAIL ",key)

func _initialize():
	if "--siege" in OS.get_cmdline_user_args():
		all_sieges()
		bank_crowd()
		quit(1 if failures else 0)
		return
	if "--stress" in OS.get_cmdline_user_args():
		stress()
		quit(1 if failures else 0)
		return
	if not "--routes" in OS.get_cmdline_user_args():
		for count in [500,1000]:
			bench(count,0)
			bench(count,1)
		bench(1000,2)
		bench(1000,3)
	if not "--bench" in OS.get_cmdline_user_args():
		routes()
	collapse()
	siege()
	contacts()
	quit(1 if failures else 0)

func bench(count:int,mode:int):
	var w=fresh()
	var c=w.crowd
	var center=Vector2(0,300)
	if mode==2: center=Vector2(-1800,750)
	w.s.player=center
	Cases.group(w,count)
	for u in c.units:
		if mode==2:
			u.raid=false
			u.alert=0.
		if mode==3: u.raid=true;u.alert=0.
	if mode==3:
		w.s.field.free=true
		w.field.claim_house(2)
	w.s.player=Vector2(1500.,2040.) if mode>=2 else center
	var elapsed=0.
	var total=0.
	var times=[]
	var first=0
	for j in 120:
		if mode==1: w.s.player=center+Vector2(141*cos(j*.135),130*sin(j*.135))
		if mode>=2: w.s.player=Vector2(2540+130*cos(j*.135),1380+100*sin(j*.135))
		var start=Time.get_ticks_usec()
		c.tick(DT,w)
		elapsed=(Time.get_ticks_usec()-start)*.001
		if j==0: first=elapsed
		if j>=12:
			times.append(elapsed)
			total+=elapsed
	times.sort()
	print("CROWD n=%d %s first=%.3f mean=%.3f p95=%.3f p99=%.3f max=%.3f ms"%[count,["stationary","chase","idle","siege"][mode],first,total/times.size(),times[int(times.size()*.95)],times[int(times.size()*.99)],times.back()])

func routes():
	for points in [[Vector2(0.,183.),Vector2(1490.,256.)],[Vector2(46.,-1890.),Vector2(1613.,-2140.)],[Vector2(35.,1130.),Vector2(1533.,1430.)],[Vector2(2.,2010.),Vector2(1753.,2230.)],[Vector2(-1874.,4050.),Vector2(-2345.,3090.)],[Vector2(-3410.,-1460.),Vector2(-4050.,399.)],[Vector2(98.,2990.),Vector2(1420.,3300.)],[Vector2(955,-1140),Vector2(321,-1140)],[Vector2(375.,1.),Vector2(375.,-435.)],[Vector2(1380,3685),Vector2(1830,3685)]]:
		trace(points[0],points[1])

func trace(start:Vector2,goal:Vector2):
	var w=fresh()
	var c=w.crowd
	w.s.player=goal
	check(not w.blocked(start,c.body_radius) and not w.blocked(goal,c.body_radius),"fixture "+str(start,goal))
	c.spawn(start,0,false)
	var u=c.units[0]
	u.alert=99999.
	var crossed=false
	var valid=true
	var steps=0
	for j in 1100:
		steps+=1
		c.tick(DT,w)
		if w.blocked(u.p,c.body_radius): valid=false;break
		if u.p.x>w.city.WEST and u.p.x<w.city.EAST: crossed=w.city.bridge_at(u.p.y)>=0
		if u.p.distance_to(goal)<=c.player_reach: break
	check(valid and u.p.distance_to(goal)<=c.player_reach and (start.x>=w.city.WEST or goal.x<=w.city.EAST or crossed),"trace "+str(start," to ",goal," stopped at ",u.p))
	print("TRACE ",start," -> ",goal," stop=",u.p," steps=",steps," valid=",valid)

func stress():
	var w=fresh()
	var rng=RandomNumberGenerator.new()
	rng.seed=677126
	var args=OS.get_cmdline_user_args()
	if args.size()>1: rng.seed=int(args[1])
	var targets=[]
	for house in w.s.field.houses:
		var shift:float=w.field.terrain[house.id].size.x*.5+30.
		targets.append(w.walkable(house.p+Vector2(0,shift)))
		targets.append(w.walkable(house.p-Vector2(shift,0)))
	for site in w.s.field.stations: targets.append(site.p)
	for pier in w.city.PIERS: targets.append(pier.end-Vector2(pier.size.x*.5,42.))
	for j in 19:
		var x=rng.randf_range(-4112,4112)
		targets.append(w.walkable(Vector2(x,w.city.coast_y(x)-25.)))
	for p in [Vector2(0,-4175),Vector2(4000,3272),Vector2(-4175,-3000),Vector2(-3700,3350)]: targets.append(p)
	var c=w.crowd
	for goal in targets:
		var start=w.walkable(Vector2(rng.randf_range(-4175,4175),rng.randf_range(-3900,3550)))
		w.s.player=goal
		c.units.clear()
		c.spawn(start,0,true)
		var u=c.units[0]
		var valid=true
		var prev:Vector2=start
		var steps=0
		for tick in 3300:
			steps+=1
			c.tick(DT,w)
			if tick%40==39:
				if u.p.distance_squared_to(prev)<25.: break
				prev=u.p
			if w.blocked(u.p,c.body_radius): valid=false;break
			if u.p.distance_to(goal)<=c.player_reach: break
		check(valid and u.p.distance_to(goal)<=c.player_reach,"path %s -> %s stopped %s valid=%s steps=%d"%[start,goal,u.p,valid,steps])
	print("STRESS ",targets.size()," destinations, failures ",failures)

func collapse():
	var w=fresh()
	var house=w.s.field.houses[2]
	var c=w.crowd
	# Exercise the same center crossing north to south. The old west
	# destination was inside the ambulance now parked at the hospital.
	w.s.player=house.p+Vector2(0,268)
	check(not w.pedestrian_blocked(w.s.player),"clear goal beyond hospital")
	c.spawn(house.p-Vector2(0,190),0,true)
	var u=c.units[0]
	c.tick(DT,w)
	var cell=c._cell(house.p)
	check(c._blocked[cell]>0 and w.blocked(house.p),"intact cover")
	w.field.damage_house(house,house.hp*.98)
	c.tick(DT,w)
	check(c._blocked[cell]>0 and w.blocked(house.p),"damaged cover")
	w.field.damage_house(house,1000.)
	c.tick(DT,w)
	check(c._blocked[cell]==0 and not w.blocked(house.p),"ruin opens")
	var seen=false
	for j in 130:
		c.tick(DT,w)
		if u.p.distance_to(house.p)<40: seen=true
	check(seen and u.p.distance_to(w.s.player)<=c.player_reach,"route through ruins")
	var save=w.snapshot()
	w.restore(save)
	w.crowd.tick(DT,w)
	check(w.crowd._blocked[cell]==0,"saved ruin")

func siege():
	var w=fresh()
	w.s.field.free=true
	w.field.claim_house(2)
	var c=w.crowd
	var house=w.s.field.houses[2]
	w.s.player=Vector2(-3530,-3930)
	c.spawn(Vector2(1330,-260),0,true)
	var u=c.units[0]
	var stayed_outside=true
	for j in 450:
		c.tick(DT,w)
		if w.blocked(u.p,c.body_radius): stayed_outside=false
		if house.hp<1000.: break
	check(house.hp<1000. and stayed_outside,"raid occupied building across river")
	check(w.core().hp==house.hp,"raid hp sync")
	w.field.damage_house(house,house.hp)
	c.tick(DT,w)
	check(w.core().is_empty() and c._blocked[c._cell(house.p)]==0,"raid opens cover")

func contacts():
	var w=fresh()
	var c=w.crowd
	for i in 120: c.spawn(Vector2(320+2*i,480),0,true)
	c.tick(DT,w)
	var trace=c.near_path(Vector2(240,480),Vector2(403,480))
	for u in c.units:
		if u.p.x<400.: check(u in trace,"projectile grid candidates")
	var dead=c.units[10]
	dead.hp=0.
	c.tick(DT,w)
	check(dead not in c.units and c.units.size()==119,"cleanup")

func all_sieges():
	var w=fresh()
	var c=w.crowd
	var rng=RandomNumberGenerator.new()
	rng.seed=1518
	w.s.field.free=true
	w.noise=0.
	for site in w.s.field.houses:
		var start=w.walkable(Vector2(rng.randf_range(-4100,4100),rng.randf_range(-3400,3440)))
		var initial_hp:float=site.hp
		w.s.player=Vector2(0,300)
		w.s.buildings.clear()
		w.field.claim_house(site.id)
		c.units.clear()
		c.spawn(start,0,true)
		var u=c.units[0]
		var valid=true
		for j in 3200:
			c.tick(DT,w)
			if w.blocked(u.p,c.body_radius): valid=false;break
			if site.hp<initial_hp: break
		check(valid and site.hp<initial_hp,"siege site=%d from=%s to=%s stop=%s valid=%s"%[site.id,start,site.p,u.p,valid])
		site.claimed=false
	print("SIEGE buildings=",w.s.field.houses.size()," failures=",failures)

func bank_crowd():
	var w=fresh()
	var c=w.crowd
	for scenario in [[Vector2(1500,160),Vector2(210,332)],[Vector2(-1300,3500),Vector2(-1920,4050)],[Vector2(-3520,700),Vector2(-3800,-400)]]:
		c.units.clear()
		w.s.player=scenario[0]
		Cases.group(w,500)
		w.s.player=scenario[1]
		var overlaps:Dictionary={}
		var closest:=INF
		for j in 380:
			c.tick(DT,w)
			for u in c.units:
				closest=minf(closest,u.p.distance_to(w.s.player))
				if j%4==0 and w.blocked(u.p,c.body_radius): overlaps[u.uid]=u.p
		check(overlaps.is_empty(),"crowd inside obstacle "+str(overlaps.size()," first=",overlaps.values().slice(0,4)))
		check(closest<=c.player_reach,"crowd stalled at "+str(closest))
		print("CROWD BANK ",scenario," clip=",overlaps.size()," closest=",closest)
