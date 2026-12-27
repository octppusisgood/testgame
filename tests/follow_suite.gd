extends RefCounted
## Measure physical travel and the actual pose flag, including ticks between job decisions.
const World=preload("res://world.gd")
const DT=1./60.
const START=Vector2(-290,300)

func run(a):
	var w=World.new()
	w.start(448,[],[0,0,0,0])
	w.blocks.clear()
	w.crowd.units.clear()
	w.s.buildings.clear()
	var d=w.s.field
	d.safe=true
	d.pause_spawn=true
	d.cars.clear()
	d.members.clear()
	w.s.player=START
	w.field.recruit(START)
	var m=d.members[0]
	for job in [5,1,2]:
		w.field.order([0],job,START)
		w.s.player=START
		m.p=START+Vector2.from_angle(1. if job==5 else 2.4)*(78. if job==5 else 90.)
		for velocity in [Vector2(208,0),Vector2(-335,-50),Vector2(90,70)]:
			var steps=0
			var poses=0
			var peak=0.
			for frame in 90:
				var at:Vector2=m.p
				var cycle=m.get("walk",0.)
				w.s.player+=velocity*DT
				w.advance(DT,{})
				var travel=at.distance_to(m.p)
				peak=maxf(peak,travel)
				if frame>=30:
					if travel>.01: steps+=1
					if m.moving and cycle!=m.walk: poses+=1
			a.check(steps==60 and poses==60 and peak<=6.501,"continuous travel / gait %d %s"%[job,velocity])
			a.check(m.p.distance_to(w.s.player)<125.,"formation lag %d"%job)
		a.tick(w,60)
		var rest:Vector2=m.p
		a.tick(w,30)
		a.check(not m.moving and rest==m.p,"stationary %d"%job)
	w.field.order([0],5,START)
	for obstacle in ["wall","parked car"]:
		w.blocks.clear()
		if obstacle=="wall": w.blocks.append(Rect2(-98,260,196,80))
		else: w.field.add_car(0,Vector2(0,300))
		# A follower's nominal slot passes through the obstacle on this route.
		w.s.player=Vector2(-230,222)
		m.p=w.field.follow_slot(m)
		var safe=true
		var pauses=0
		for i in 150:
			var at:Vector2=m.p
			w.s.player.x+=3.
			w.advance(DT,{})
			if not m.moving: pauses+=1
			if w.pedestrian_blocked(m.p,18.) or at.distance_to(m.p)>6.501: safe=false
		a.tick(w,60)
		print("FOLLOW ",obstacle," stopped ticks=",pauses," final offset error=",m.p.distance_to(w.field.follow_slot(m)))
		a.check(safe and pauses==0,"uninterrupted obstacle slide "+obstacle)
		a.check(m.p.distance_to(w.field.follow_slot(m))<.1 and not m.moving,"formation recovery "+obstacle)
	w.field.order([0],0,START)
	var halt:Vector2=m.p
	w.s.player=START
	a.tick(w,16)
	a.check(halt==m.p and not m.moving,"stand down")
	w.field.order([0],5,START)
	m.hp=0
	a.tick(w,16)
	a.check(halt==m.p,"downed member does not follow")
	d.members.clear()
	d.cars.clear()
	w.s.player=START
	for i in 3:
		w.field.recruit(START)
	w.field.order([0,1,2],5,START)
	a.tick(w,60)
	var xs=[]
	for member in d.members:
		var x=w.screen(member.p).x
		for existing in xs: a.check(absf(existing-x)>36.,"visible three-person formation")
		xs.append(x)
	# A real sustained sprint with speed upgrades must not outrun the squad.
	w.actor().stats.speed=3
	for i in 90: w.advance(DT,{"move":Vector2.RIGHT,"sprint":true})
	for member in d.members:
		a.check(member.moving and member.p.distance_to(w.field.follow_slot(member))<46.,"upgraded sprint")

