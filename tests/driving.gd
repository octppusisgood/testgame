extends SceneTree
## Headless exercise of vehicle body clearance, embarkation and the four
## real crossing decks. No render context or profile is used.
const World=preload("res://world.gd")
const Driving=preload("res://city/driving.gd")
var failures:=0
var checks:=0
var w

func expect(ok:bool,key:String):
	checks+=1
	if not ok:
		failures+=1
		print("VEHICLE FAIL ",key)

func _initialize():
	w=World.new()
	w.start(886,[],[0,0,0,0])
	w.s.field.safe=true
	w.s.field.pause_spawn=true
	w.crowd.units.clear()
	var cars=w.s.field.cars
	for i in cars.size():
		var car=cars[i]
		expect(Driving.fits(w,car,car.p,car.dir),"parked %d model=%d p=%s"%[i,car.model,car.p])
		var out=Driving.exit_point(w,car)
		expect(out!=null,"parked egress %d"%i)
		if out!=null:
			w.s.player=out
			expect(w.field.nearest_car()==i,"parked re-entry %d"%i)
	for id in 22:
		exits(id)
		if id<20: road(id)
		else: flight(id)
	collision()
	dynamic()
	passengers()
	print("DRIVING checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func spawn(id:int,at:Vector2,f:Vector2)->Dictionary:
	w.s.field.cars.clear()
	w.field.add_car(id,at)
	var car=w.s.field.cars.back()
	car.dir=f
	w.s.field.riding=0
	w.s.player=at
	w.s.vel=Vector2.ZERO
	return car

func exits(id:int):
	for j in 8:
		var f=Vector2.from_angle(j*PI*.25)
		var car=spawn(id,Vector2(0,300),f)
		expect(w.field.vehicle(0),"egress %d/%d"%[id,j])
		expect(not w.blocked(w.s.player),"exit on solid %d/%d"%[id,j])
		expect(Driving.closest(car,w.s.player).distance_to(w.s.player)>20.,"exit in vehicle %d/%d"%[id,j])
		expect(w.field.vehicle(0) and w.s.player==car.p and w.s.field.riding==0,"re-entry %d/%d"%[id,j])

func road(id:int):
	var half=Driving.size(id)
	for bridge in w.city.BRIDGES:
		var car=spawn(id,Vector2(285,bridge[0]),Vector2.RIGHT)
		var dist=Driving.move(w,car,Vector2.RIGHT*995,Vector2.RIGHT)
		expect(absf(dist-995)<.1,"bridge %d %s"%[id,bridge[2]])
		var start=Vector2(w.city.MID,bridge[0])
		car=spawn(id,start,Vector2.DOWN)
		Driving.move(w,car,Vector2.DOWN*500.,Vector2.DOWN)
		expect(car.p.y+half.x<=bridge[0]+bridge[1]+.01,"bridge side %d %s"%[id,bridge[2]])
	var car=spawn(id,Vector2(1160,-770),Vector2.LEFT)
	Driving.move(w,car,Vector2.LEFT*1360,Vector2.LEFT)
	expect(car.p.x-half.x>=w.city.EAST-.01,"river front %d"%id)
	var h=w.field.terrain[2]
	car=spawn(id,Vector2(366,300),Vector2.DOWN)
	Driving.move(w,car,Vector2.UP*1100,Vector2.DOWN)
	expect(car.p.y-half.x>=h.end.y-.01,"hospital rear %d"%id)
	car=spawn(id,Vector2(-630,3340),Vector2.DOWN)
	Driving.move(w,car,Vector2.DOWN*800,Vector2.DOWN)
	expect(not w.city.water_blocked(car.p+Vector2.DOWN*half.x,.1),"sea %d"%id)
	car=spawn(id,Vector2(-3790,1300),Vector2.DOWN)
	Driving.move(w,car,Vector2.DOWN*850,Vector2.DOWN)
	expect(car.p.y+half.x<=1810-217*.5,"cliff %d"%id)
	car=spawn(id,Vector2(520-half.y,-813),Vector2.DOWN)
	Driving.move(w,car,Vector2.RIGHT*460,Vector2.DOWN)
	expect(car.p.x+half.y<=w.city.WEST+.01,"beam %d"%id)
	w.s.player=car.p
	expect(w.field.vehicle(0) and not w.blocked(w.s.player) and w.s.player.x<car.p.x,"dry exit %d"%id)

func flight(id:int):
	var car=spawn(id,Vector2(w.city.MID,890),Vector2.RIGHT)
	expect(not w.field.vehicle(0) and w.s.field.riding==0,"air exit on water %d"%id)
	w.field.drive(.16,Vector2.UP)
	expect(w.s.player==car.p and w.s.player.x>w.city.MID,"flight %d"%id)
	car.p=w.s.field.houses[2].p
	w.s.player=car.p
	expect(not w.field.vehicle(0) and w.s.field.riding==0,"air exit on roof %d"%id)
	for obstacle in [Vector2(757,4080),Vector2(366,-176),Vector2(-4150,-4120)]:
		car=spawn(id,obstacle,Vector2.DOWN)
		w.s.field.fuel=0.
		car.fuel=0.
		w.field.drive(1./60.,Vector2.ZERO)
		expect(w.s.player.distance_to(obstacle)<4.,"no teleport %d"%id)
		for i in 430: w.field.drive(1./60.,Vector2.ZERO)
		expect(w.field.vehicle(0) and not w.blocked(w.s.player),"dry landing %d %s"%[id,obstacle])

func collision():
	var car=spawn(5,Vector2(0,300),Vector2.RIGHT)
	w.field.add_car(9,Vector2(388,300))
	Driving.move(w,car,Vector2.RIGHT*720,Vector2.RIGHT)
	expect(car.p.x>50 and car.p.x+Driving.size(5).x<389.-Driving.size(9).x,"parked vehicle")
	car=spawn(5,Vector2(502,936),Vector2.RIGHT)
	expect(not Driving.fits(w,car,car.p,car.dir),"legacy fixture overlap")
	Driving.move(w,car,Vector2.LEFT*315,Vector2.LEFT)
	expect(car.p.x<200. and Driving.fits(w,car,car.p,car.dir),"legacy escape")
	car=spawn(5,Vector2(522,770),Vector2.UP)
	var prev:Vector2=car.p
	Driving.move(w,car,Vector2.RIGHT*10,Vector2.RIGHT)
	expect(car.dir==Vector2.UP and car.p==prev,"turn into water")
	car=spawn(5,Vector2(0,300),Vector2.UP)
	for n in [-1,1]:
		w.field.add_car(0,Vector2(92*n,300))
		w.s.field.cars.back().dir=Vector2.UP
		w.field.add_car(0,Vector2(0,300+134*n))
	expect(not w.field.vehicle(0) and w.s.field.riding==0,"no door clear")

func dynamic():
	var car=spawn(2,Vector2(-535,300),Vector2.RIGHT)
	var wall={"p":Vector2(-202,300),"kind":"wall","hp":180.}
	w.s.buildings.append(wall)
	Driving.move(w,car,Vector2.RIGHT*620,Vector2.RIGHT)
	expect(car.p.x+Driving.size(2).x<=wall.p.x-39.,"constructed wall")
	wall.hp=0.
	Driving.move(w,car,Vector2.RIGHT*620,Vector2.RIGHT)
	expect(car.p.x>wall.p.x+100.,"destroyed wall")
	var tower=w.s.field.stations[0]
	car=spawn(2,tower.p-Vector2(362,0),Vector2.RIGHT)
	Driving.move(w,car,Vector2.RIGHT*560,Vector2.RIGHT)
	expect(car.p.x+Driving.size(2).x<=tower.p.x-23.,"station base")
	tower.state=-1
	Driving.move(w,car,Vector2.RIGHT*490,Vector2.RIGHT)
	expect(car.p.x>tower.p.x+100.,"station removed")
	car=spawn(2,Vector2(366,300),Vector2.UP)
	var h=w.s.field.houses[2]
	Driving.move(w,car,Vector2.UP*600,Vector2.UP)
	expect(car.p.y>h.p.y+150,"hospital standing")
	w.field.damage_house(h,2000.)
	Driving.move(w,car,Vector2.UP*540,Vector2.UP)
	expect(car.p.y<h.p.y-150,"hospital rubble")

func passengers():
	var car=spawn(0,Vector2(280,300),Vector2.RIGHT)
	w.s.field.riding=-1
	w.field.recruit(w.s.player)
	expect(w.field.order([0],9,Vector2(1240,300)),"crew can board")
	for i in 230: w.field.crew(1./60.)
	expect(car.p.distance_to(Vector2(1240,300))<.1,"assigned driver crosses bridge")
	expect(car.p==w.s.field.members[0].p and car.fuel<80.,"driver follows car")
	car.p=Vector2(1160,-770)
	w.s.field.members[0].dest=Vector2(10,-770)
	for i in 230: w.field.crew(1./60.)
	expect(car.p.x-Driving.size(0).x>=w.city.EAST-.01,"assigned driver stops at water")
	car=spawn(0,Vector2(507,800),Vector2.DOWN)
	w.field.mob_attack({"damage":1000.})
	expect(w.s.field.riding==-1 and w.s.player!=car.p and not w.blocked(w.s.player),"emergency exit")
