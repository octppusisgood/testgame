extends RefCounted
## Additional regression coverage shipped with the interactive QA build.
const Art=preload("res://armament.gd")
const World=preload("res://world.gd")
const Painter=preload("res://painter.gd")
const DT=1./60.
var audit
func ok(cond:bool,name:String):
	audit.check(cond,"R2 "+name)
func blank():
	var w=audit.scene("guns")
	w.crowd.units.clear()
	w.s.nests.clear()
	w.s.field.freeze=true
	return w
func fire(w,dist:float):
	w.advance(DT,{"aim":w.iso(Vector2(dist,0))-Vector2(0,54),"fire":true})
func run(host):
	audit=host
	var before=host.total
	var failed=host.failed
	check_gear()
	check_ballistics()
	check_movement()
	check_occupation()
	check_lab()
	print("R2 checks ",host.total-before," failures ",host.failed-failed)
	audit=null
func check_gear():
	var w=blank()
	var f=w.field
	var d=f.d
	ok(f.assign_slot(0,4) and f.assign_slot(1,2) and d.slots.slice(0,2)==[4,2] and d.slots.slice(2).all(func(v):return v==-1),"independent slots")
	ok(not f.assign_slot(1,4) and d.slots.slice(0,2)==[4,2] and d.slots.slice(2).all(func(v):return v==-1) and d.weapon==2,"duplicate rejected")
	w.s.ammo=2
	f.special()
	ok(f.switch_weapon() and f.loaded(2)==2 and d.special==0. and d.buff==0.,"no shared clip or skill")
	f.special()
	var remaining=d.special
	f.swap_ammo()
	var spare=f.reserve()
	audit.tick(w,35)
	ok(w.s["reload"]>0. and d.special<remaining,"reload and timer")
	f.select_slot(1)
	ok(w.s.ammo==2 and w.s["reload"]==0 and f.reserve_for(4)==spare and d.special<12.,"interrupt reload")
	var clone=World.new()
	clone.restore(w.snapshot())
	ok(clone.field.d.slots==d.slots and clone.field.d.times==d.times and clone.field.d.types==d.types,"loadout snapshot")
	var qual=audit.scene("mod")
	ok(qual.actor().credits>=3 and qual.Skills.roll(qual.actor(),0,qual.cfg) and qual.actor().options.size()==3,"usable upgrades")
	for i in 9:
		ok(Art.WIDTH[i]*Art.held_scale(i)<Art.STATURE*.63 and Art.held_scale(i)>0.,"scale "+str(i))
		f.equip(i)
		ok(d.weapon==i and f.ammo_label(i)!="" and Art.SKILL[i]!="","loadout "+str(i))
		if i<6:
			ok(Art.recoil(i,0.)==0. and Art.recoil(i,Art.DELAY[i])>.99 and Art.recoil(i,Art.RETURN[i])==0.,"recoil "+str(i))
			ok(Art.cycle(i,1.)==Vector2.ZERO,"return to neutral "+str(i))
func check_ballistics():
	var speeds=[]
	for i in 6:
		var w=blank()
		w.field.equip(i)
		fire(w,260.)
		var d=w.s.field
		ok(d.rounds.size()==(8 if i==2 else 1) and d.fired_id==i and w.s.ammo==w.mag()-1,"launch "+str(i))
		var ray=d.rounds[0]
		ok(ray.p.distance_to(ray.start)>0 and ray.length<155 and ray.type==0,"in flight "+str(i))
		ok(ray.speed not in speeds,"speed signature "+str(i))
		speeds.append(ray.speed)
		audit.tick(w,46)
		ok(d.rounds.is_empty(),"expire "+str(i))
	for t in 3:
		var w=blank()
		w.field.equip(3)
		w.s.field.types[3]=t
		w.crowd.spawn(w.s.player+Vector2(214.,0),1,false)
		var u=w.crowd.units[0]
		var hp=u.hp
		fire(w,214.)
		ok(u.hp==hp and w.s.field.rounds[0].type==t,"no immediate hit "+str(t))
		var copy=World.new()
		copy.restore(w.snapshot())
		audit.tick(w,8)
		audit.tick(copy,8)
		ok(u.hp<hp and u.has("burn")==(t==2) and u.hp==copy.crowd.units[0].hp,"round damage and restore "+str(t))
	var sniper=blank()
	sniper.field.equip(4)
	for d in [43,91,139,205,255]:
		sniper.crowd.spawn(sniper.s.player+Vector2(d,0),0,false)
		sniper.crowd.units.back().hp=1000.
	fire(sniper,255.)
	audit.tick(sniper,10)
	var expected=1000.-sniper.field.gun().damage-3*sniper.actor().stats.damage
	ok(sniper.crowd.units.filter(func(u):return u.hp==expected).size()==4 and sniper.crowd.units.back().hp==1000.,"swept collision and pierce limit")
	var wall=blank()
	wall.blocks.append(Rect2(wall.s.player+Vector2(55,-40),Vector2(7,80)))
	wall.crowd.spawn(wall.s.player+Vector2(79,0),0,false)
	wall.field.equip(4)
	fire(wall,79.)
	audit.tick(wall,7)
	ok(wall.crowd.units[0].hp==42 and wall.s.field.rounds.is_empty(),"wall stops sniper")
	var spread=blank()
	spread.field.equip(2)
	spread.crowd.spawn(spread.s.player+Vector2(319,0),0,false)
	spread.crowd.units[0].hp=1000.
	fire(spread,319.)
	var rays=spread.s.field.rounds
	ok(rays[0].dir.y<-.14 and rays.back().dir.y>.14,"real pellet fan")
	audit.tick(spread,17)
	ok(spread.crowd.units[0].hp>959. and spread.crowd.units[0].hp<1000.,"pellets can miss")
	var g=blank()
	ok(g.field.grenade(g.s.player+Vector2(200,0)) and g.s.field.blasts[0].style=="grenade","thrown body")
	audit.tick(g,50)
	ok(g.s.field.blasts.size()==1 and g.s.field.blasts[0].left<.02,"grenade delay")
	audit.tick(g,2)
	ok(g.s.field.blasts.is_empty(),"detonation")
	var r=blank()
	r.field.equip(7)
	fire(r,220.)
	ok(r.s.field.blasts[0].style=="rocket" and r.s.field.blasts[0].born==r.s.tick,"launcher socket timing")
func check_movement():
	for i in 8:
		var w=blank()
		var dir=Vector2.from_angle(i*PI/4)
		w.advance(DT,{"aim":dir*310.-Vector2(0,54),"move":-dir})
		ok(w.iso(Vector2.from_angle(w.s.face)).normalized().dot(dir)>.999,"cursor facing "+str(i))
		var start=w.s.player
		ok(w.field.dodge(w.ground(dir)) and w.s.player==start and not w.field.dodge(w.ground(dir)),"dash start "+str(i))
		for j in 12: w.advance(DT,{"fire":true,"jump":true})
		ok(absf(start.distance_to(w.s.player)-76.5)<.25 and w.s.air==0 and w.s.ammo==30,"dash midpoint "+str(i))
		var copy=World.new()
		copy.restore(w.snapshot())
		audit.tick(copy,14)
		audit.tick(w,14)
		ok(w.s.player.is_equal_approx(copy.s.player) and absf(start.distance_to(w.s.player)-153.)<.5 and w.s.field.dash==0.,"dash save "+str(i))
	var w=blank()
	var at=w.s.player
	w.blocks.append(Rect2(at+Vector2(83,-42),Vector2(2,84)))
	w.field.dodge(Vector2.RIGHT)
	audit.tick(w,26)
	ok(w.s.player.x>at.x+36 and w.s.player.x<=at.x+63 and not w.blocked(w.s.player),"dash blocked by wall")
	w=blank()
	w.s.kills=10
	var p=w.s.player+Vector2(120.,0.)
	w.enemy_dead(p,0)
	w.enemy_dead(p,0)
	ok(w.s.drops.size()==2 and w.s.drops[0].xp==6 and w.s.drops[1].has("gun"),"individual drops preserve weapon")
	audit.tick(w,12)
	ok(w.s.drops[0].p==p and w.actor().xp==0,"xp visible before pull")
	audit.tick(w,8)
	ok(w.s.drops.size()==2 and w.s.drops[0].p!=p,"xp in flight")
	var copy=World.new()
	copy.restore(w.snapshot())
	audit.tick(copy,22)
	audit.tick(w,22)
	ok(w.s.drops.is_empty() and w.actor().xp==12 and copy.actor().xp==12 and w.actor().bag==copy.actor().bag,"xp collected once")
func check_occupation():
	var w=audit.scene("search")
	var h=w.field.d.houses[0]
	var f=w.field
	var before=w.actor().bag[1]
	f.damage_house(h,155.)
	ok(f.house_action(0,4) and w.core().p==h.p and h.hp==845 and w.core().hp==845 and w.blocked(h.p),"occupy in place")
	ok(w.actor().bag[1]==before-4 and not f.house_action(0,4) and w.actor().bag[1]==before-4,"one base cost")
	w.manage("repair")
	ok(w.core().hp==h.hp and h.hp>845,"shared repairs")
	w.s.field.warehouse[1]=24
	ok(f.fortify(0) and w.core().max==1080. and h.max==w.core().max and h.hp==w.core().hp,"shared upgrade")
	ok(not w.blocked(f.base_entry(w.core())) and w.near_base(),"accessible door")
	var copy=World.new()
	copy.restore(w.snapshot())
	w=copy
	f=w.field
	h=f.d.houses[0]
	var health=h.hp
	ok(w.core().p==h.p and h.claimed and w.core().hp==health,"occupied save")
	w.s.player=Vector2(1035.,515.)
	for dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		w.crowd.spawn(h.p+dir*407.,0,true)
	audit.tick(w,255)
	ok(h.hp<health and h.hp==w.core().hp and w.s.alarm>0.,"offscreen wall attacks")
	ok(w.crowd.units.all(func(u):return not w.blocked(u.p,18.)),"attackers stay outside walls")
	w.s.player=f.base_entry(w.core())
	f.dismantle(0)
	ok(w.core().is_empty() and h.hp>0 and not h.claimed and w.blocked(h.p),"abandon returns original building")
	ok(f.house_action(0,4) and w.core().p==h.p,"reclaim")
	var level=w.s.camp_level
	f.house_action(0,1)
	w.damage_building(w.core(),2000.)
	ok(h.hp==0 and f.d.inside<0 and not h.claimed and w.core().is_empty() and not w.blocked(h.p) and w.s.camp_level==level,"shared destruction")
	ok(Painter.prop_width("core")>3.*Art.STATURE*w.City.FIGURE and Painter.prop_width("storage")>3.*Art.STATURE*w.City.FIGURE,"building size relative to city figure")
func check_lab():
	var app=audit.app
	app.group_id=1
	app.pick=0
	app.start_case()
	app.action("arm_slot",1)
	app.action("assign",4)
	app.action("arm_slot",0)
	app.action("assign",2)
	var d=app.sim.s.field
	ok(app.page=="arms" and d.slots.slice(0,2)==[2,4] and d.slots.slice(2).all(func(v):return v==-1) and d.weapon==2,"two cards")
	var was=app.sim.snapshot()
	app.open_lab()
	app.shooting.muted=true
	for layout in [0,1,2,3,0]:
		app.action("bench_layout",layout)
		for j in 85: app.shooting.tick()
		if layout==3:
			app.action("bench_turn",-1)
			app.action("bench_gait",6)
			ok(app.shooting.comparison.visible and app.shooting.gait==6 and app.shooting.facing==0,"turntable")
		else:
			for j in (3 if layout==2 else 6):
				var v=app.shooting.lanes[j]
				ok(v.fire_count>0 and v.hit_count>0 and (layout==2 or v.feet.x==249),"lab %d lane %d"%[layout,j])
	app.action("bench_pause")
	var tick=app.shooting.clock
	app.shooting.advance()
	app.action("bench_frame")
	ok(app.shooting.clock==tick+1 and app.shooting.stopped,"frame step")
	app.close_lab()
	ok(app.page=="arms" and app.sim.snapshot()==was,"simulation isolation")
	app.binds={str(KEY_T):KEY_P,str(KEY_P):KEY_T}
	ok(app.hints("T 撤离   P 暂停   F9 试射")=="P 撤离   T 暂停   F9 试射","binding prompts")
	app.binds={}
	app.results={"guns":{"mark":"问题"},"dodge":{"mark":"问题"}}
	app.go("desk")
	app.action("next_issue")
	ok(app.note_id()=="dodge","retest navigator")
