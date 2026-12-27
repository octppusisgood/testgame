extends RefCounted
# Saturated synthetic encounter, bypassing placement costs and keeping the team alive.
static func prepare(w):
	var s=w.s
	var d=s.field
	s.buildings.clear()
	d.members.clear()
	s.camp_level=5
	d.radius=700.
	d.fuel=200.
	d.energy=500.
	for i in 50:
		var idx=0 if i==0 else 1+(i-1)%(w.cfg.builds.size()-1)
		var spec=w.cfg.builds[idx]
		var p=s.player if i==0 else s.player+Vector2.from_angle(i*2.399963)*sqrt(i)*68.
		s.buildings.append({"kind":spec[0],"cost":int(spec[2]),"p":p,"hp":float(spec[3]),"max":float(spec[3]),"cd":0.,"id":s.next_id})
		s.next_id+=1
	w.field.power_grid(0.)
	for i in 50:
		var point=w.walkable(s.player+Vector2.from_angle(i*2.39996)*sqrt(i+1)*40.)
		w.field.recruit(point)
		var member=d.members.back()
		member.job=5 if i<20 else 6
		member.cd=(i%3)*.2
		member.hp=100000.
	w.field.jobs()

static func replenish(w,target:int,tick:int):
	var units=w.crowd.units
	for i in range(units.size()-1,-1,-1):
		if units[i].hp>0:continue
		units[i]=units.back()
		units.pop_back()
	while units.size()<target:w.rift.spawn(w,Vector2(150,330),tick%6,true)

static func rolling(timings:Array):
	var worst:=0.
	var elapsed:=0.
	for i in timings.size():
		elapsed+=timings[i]
		if i>=60:elapsed-=timings[i-60]
		if i>=59:worst=maxf(worst,elapsed)
	if worst>0:print("CAMP slowest_60_frames_ms=",snappedf(worst,.01)," min_60frame_fps=",snappedf(60000./worst,.1))

static func report(w):
	var units=w.s.field.members.filter(func(m):return m.hp>0 and m.shelter<0)
	var buildings=w.s.buildings.filter(func(b):return b.hp>0)
	print("CAMP structures=",buildings.size()," team=",units.size()," alive_monsters=",w.crowd.units.filter(func(m):return m.hp>0).size()," types=",w.cfg.builds.size()," shots=",w.defense_shots.size())

