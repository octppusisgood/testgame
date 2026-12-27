extends SceneTree
## Godot --headless --path . --script res://tests/feedback54.gd
const World=preload("res://world.gd")
const Ballistics=preload("res://ballistics.gd")
class Stage extends Node2D:
	var ink=preload("res://combat_ink.gd").new()
	var game
	var kick:=Vector2.ZERO
	var barrel:=Vector2(697,349)
	var eject:=Vector2(662,359)
	var gun_axis:=Vector2.RIGHT
	var paints:=0
	func bind(w):
		game=w
		w.impact.connect(contact)
		w.fx.connect(fx)
	func contact(p,i,t,d):ink.hit(game,p,i,t,d)
	func fx(key,_at,_delta):
		if key=="hurt":ink.wound(game)
		if key=="shot":ink.bang(game,false)
	func _draw():
		ink.draw_floor(self)
		ink.draw_ink(self)
		paints+=1
	func txt(_p,_m,_n,_c):pass
var w=World.new()
var v=Stage.new()
var count:=0
var failures:=0
func _initialize():call_deferred("run")
func expect(good:bool,info:String):
	count+=1
	if not good:
		failures+=1
		if failures<10:push_error(info)
func paint(age:float):
	w.s.time+=age
	v.queue_redraw()
	await process_frame
	await process_frame
func shoot(ammo:int):
	w.s.tick+=1
	w.s.field.types[w.s.field.weapon]=ammo
	w.field.shot(Vector2.RIGHT*220.-w.aim_offset,false)
	for j in 10:Ballistics.advance(w,1./60.)
	w.s.field.rounds.clear()

func run():
	w.start(919,[0,1,2],[100,0,0,0])
	w.s.player=Vector2.ZERO
	w.s.face=w.ground(Vector2.RIGHT).angle()
	w.art_scale=.575
	w.field.arm()
	w.field.equip(1)
	w.s.field.safe=false
	w.blocks.clear()
	w.crowd.units.clear()
	var car:Dictionary=w.s.field.cars[0].duplicate(true)
	w.s.field.cars=[]
	v.bind(w)
	root.add_child(v)
	var ink=v.ink
	var f=ink.feedback
	var dest:Vector2=w.ground(Vector2(175,0))
	w.crowd.spawn(dest,0,false)
	w.crowd.units[0].hp=100000.
	for ammo in w.cfg.ammo.size():
		shoot(ammo)
		expect(ink.hits.back().kind=="flesh","body material")
		expect(ink.hits.back().ammo==w.cfg.ammo[ammo].id,"ammo")
		await paint(.027)
		await paint(.08)
	expect(f.stains.size()>0 and f.scars.is_empty(),"blood no craters")
	expect(f.cases.size()==w.cfg.ammo.size(),"one casing per shot")
	var first:Dictionary=f.cases[0]
	for fraction in [0.,.25,.5,1.,1.2,1.41,1.52,1.64,2.]:
		var q:Vector3=f.case_pose(first,first.born+first.flight*fraction)
		expect(q.is_finite() and q.z>=0.,"finite bounce")
		if fraction in [1.,1.41,1.64,2.]:expect(q.z<.001,"contact")
		else:expect(q.z>.1,"air")
	var last:Vector3=f.case_pose(first,first.rest)
	expect(last.distance_to(f.case_pose(first,first.rest+1.))<.01,"settled")
	w.look=Vector2(17.,-64.)
	await paint(.17)
	expect(last.distance_to(f.case_pose(first,first.rest))<.01,"world anchored")
	w.crowd.units.clear()
	w.rift.spawn(w,dest,2,false)
	w.crowd.units[0].hp=10000.
	var pools:int=f.stains.size()
	shoot(0)
	await paint(.03)
	expect(ink.hits.back().kind=="metal" and f.stains.size()==pools,"mechanical unit")
	for j in 27:
		w.crowd.units.clear()
		w.rift.spawn(w,dest,j,false)
		w.impact_object=w.crowd.units[0]
		ink.hit(w,dest,1,j%7,Vector2.RIGHT)
		w.impact_object={}
		var clan:String=w.rift.book[j].clan
		expect(ink.hits.back().kind=={"机械":"metal","虫群":"insect","深渊":"void","神鬼":"rift","异变":"flesh"}[clan],"clan "+str(j))
	await paint(.025)
	w.crowd.units.clear()
	car.p=dest
	car.dir=Vector2.RIGHT
	car.hp=2000.
	car.fly=false
	w.s.field.cars=[car]
	shoot(1)
	expect(car.hp<2000 and ink.hits.back().kind=="vehicle" and is_same(f.scars.back().car,car),"moving vehicle")
	car.p+=Vector2(75,30)
	car.dir=Vector2.UP
	await paint(.06)
	w.s.field.cars=[]
	w.blocks.append(Rect2(dest-Vector2.ONE*30,Vector2.ONE*60))
	shoot(4)
	await paint(.05)
	expect(ink.hits.back().kind=="wall" and f.scars.back().kind=="wall","wall crater")
	expect(f.scars.back().intact,"decal on standing wall")
	w.blocks.clear()
	w.cover_version+=1
	await paint(.01)
	expect(not f.scars.back().intact,"no decal after wall removal")
	w.hurt(9.)
	expect(f.hurt_at==w.s.time,"player feedback")
	await paint(.082)
	w.presentation_time=.14
	await paint(0.)
	w.presentation_time=0.
	ink.practice=true
	w.impact_object={"hp":9999.}
	ink.hit(w,dest,1,0,Vector2.RIGHT)
	expect(ink.hits.back().kind=="paper" and f.scars.back().kind=="paper","practice plate")
	await paint(.03)
	ink.practice=false
	ink.reset()
	w.impact_object={}
	for gun in 6:
		w.field.equip(gun)
		shoot(0)
		await paint(.025)
		await paint(.52)
	expect(f.cases.size()==6,"six weapon ejection cycles")
	var state:int=w.rng.state
	for j in 120:
		var p:=Vector2(float(j)*38.,0.)
		w.impact_object={"hp":25.}
		ink.hit(w,p,1,0,Vector2.RIGHT)
		w.impact_object={}
		ink.hit(w,p,1,1,Vector2.RIGHT)
		f.expel(w,ink.shots.values()[0],0.)
	expect(f.scars.size()<=52 and f.stains.size()<=32 and f.cases.size()<=56 and f.bursts.size()<=48 and ink.hits.size()<=56,"bounded effects")
	expect(w.rng.state==state,"simulation RNG isolated")
	await paint(13.)
	expect(f.stains.is_empty() and f.scars.is_empty() and f.cases.is_empty() and f.bursts.is_empty() and ink.shots.is_empty(),"expire")
	expect(v.paints>12,"draw passes")
	ink.wound(w)
	ink.reset()
	expect(f.stains.is_empty() and f.hurt_at<0,"reset")
	print("FEEDBACK54 checks=",count," errors=",failures)
	quit(1 if failures else 0)

