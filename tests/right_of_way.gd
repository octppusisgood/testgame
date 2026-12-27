extends SceneTree
const W=preload("res://world.gd")
const D=preload("res://city/driving.gd")
var w
var d
var car
var fails=0
var checks=0

func check(ok:bool,msg:String):
	checks+=1
	if not ok:
		if fails<10: printerr(msg)
		fails+=1

func reset(model:int):
	d=w.s.field
	d.cars.clear()
	d.members.clear()
	d.citizens={}
	w.s.buildings.clear()
	w.crowd.units.clear()
	w.blocks.clear()
	w.s.player=Vector2(-1500.,300.)
	w.s.vel=Vector2.ZERO
	w.field.add_car(model,w.s.player)
	car=d.cars[0]
	car.dir=Vector2.RIGHT
	d.riding=0

func _initialize():
	w=W.new()
	w.start(42,[0],[])
	w.city.vehicle_posts.clear()
	w.s.field.stations.clear()
	for model in [0,3,9,12,13,18]:
		for heading in D.HEADINGS:
			reset(model)
			car.dir=heading
			var half=D.size(model)
			var side=Vector2(-heading.y,heading.x)
			var hp=[]
			for i in [-1,1]:
				for j in [-1,1]:
					w.field.recruit(car.p+heading*i*(half.x-1.)+side*j*(half.y+18.25))
					hp.append(d.members.back().hp)
			w.crowd.spawn(car.p+heading*(half.x+19.01),0,false)
			var monster=w.crowd.units[0]
			for turn in [-1,1]:
				for k in 72:
					var delta=turn*PI/72.
					var old:Vector2=car.dir
					D.steer(w,car,delta)
					check(absf(old.angle_to(car.dir)-delta)<.00002,"steering")
					for j in hp.size():
						check(d.members[j].hp==hp[j] and D.clearance(car,d.members[j].p)>=17.999,"friend turning")
					check(monster.hp==42. and D.clearance(car,monster.p)>=18.999,"turn only")
		for direction in [-1.,1.]:
			reset(model)
			var start:Vector2=car.p
			var half=D.size(model)
			w.field.recruit(start+Vector2((half.x+30.)*direction,-16.))
			var m=d.members[0]
			var hp=m.hp
			var civ={"p":start+Vector2((half.x+120.)*direction,12.),"used":false,"hp":100.}
			d.citizens[0]=civ
			w.s.boss.p=start+Vector2((half.x+270.)*direction,0.)
			w.s.boss.hp=300.
			w.rift.spawn(w,start+Vector2((half.x+178.)*direction,10.),0,false)
			w.rift.spawn(w,start+Vector2((half.x+210.)*direction,-22.),9,false)
			var weak=w.crowd.units[0]
			var tough=w.crowd.units[1]
			for j in 126:
				w.s.tick+=1
				w.s.time=w.s.tick/60.
				w.field.drive(1./60.,Vector2(0,-direction))
				check(D.clearance(car,m.p)>=17.999 and D.clearance(car,civ.p)>=17.999,"friendly separation")
			check(m.hp==hp and civ.hp==100. and m.p.y<start.y and civ.p.y>start.y,"safe side")
			check(car.p.distance_to(start)>360. and weak.hp<=0. and tough.hp<tough.max_hp and w.s.boss.hp<300.,"run over")
			check(D.clearance(car,tough.p)>=18.999 and D.clearance(car,w.s.boss.p)>=35.999,"survivors")
	reset(0)
	var y=D.size(0).y
	w.blocks=[Rect2(car.p+Vector2(-300.,y+40.),Vector2(600.,180.))]
	w.field.recruit(car.p+Vector2(74.,y+18.1))
	for j in 12:
		D.steer(w,car,.004)
		var p=d.members[0].p
		check(not w.blocked(p,18.) and D.clearance(car,p)>=17.99,"tight wall")
	reset(0)
	var origin=car.p
	d.riding=-1
	w.s.player=origin+Vector2(140.,0.)
	D.move(w,car,Vector2(180.,0.),Vector2.RIGHT,260.)
	check(D.clearance(car,w.s.player)>=D.WALKER-.01,"on-foot player protected")
	reset(0)
	w.field.recruit(car.p+Vector2(130.,0.))
	var m=d.members[0]
	var original=m.p
	w.blocks=[Rect2(car.p+Vector2(D.size(0).x+.001,-100.),Vector2(160.,200.))]
	D.move(w,car,Vector2.RIGHT*12.,Vector2.RIGHT,260.)
	check(m.p==original,"blocked move is inert")
	print("RIGHT OF WAY ",checks," checks failures=",fails)
	quit(int(fails>0))
