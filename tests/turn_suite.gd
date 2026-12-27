extends RefCounted
## Use the actual game inputs in the northern parking lot. Run as part of
## --script res://tests/vehicle_play.gd, with the headless display driver.
const Driver=preload("res://tests/field_driver.gd")
const D=preload("res://city/driving.gd")
const NORTH:=Vector2(-695.65,-1767.87)

func run(qa):
	var app=Driver.new()
	qa.root.add_child(app)
	app.set_process(false)
	app.tour.start(app,true,false,false,true)
	var keys=[[KEY_W],[KEY_S],[KEY_A],[KEY_D],[KEY_W,KEY_A],[KEY_W,KEY_D],[KEY_S,KEY_A],[KEY_S,KEY_D]]
	for index in keys.size():
		if index>0: app.press_key(KEY_F12)
		app.step(3)
		var scene=app.sim
		var data=scene.s.field
		var tank=data.cars[15]
		var parked=data.cars[14]
		var guard=data.citizens[5]
		var initial:Vector2=guard.p
		var safe:bool=app.page=="play" and app.profile_root.contains("parking_demo/") and data.riding==15 and tank.p==NORTH
		app.pressed_keys=keys[index]
		var side:=1. if KEY_D in keys[index] else -1.
		var gear:=-1. if KEY_S in keys[index] else 1.
		for frame in 52:
			app.step()
			if not D.fits(scene,tank,tank.p,tank.dir) or D.clearance(tank,guard.p)<17.999: safe=false
			if frame==4 and index>=2:
				qa.expect(Vector2.DOWN.angle_to(tank.dir)*side*gear>.05,"initial steering %d"%index)
		if index<2:
			qa.expect(tank.dir==Vector2.DOWN and (tank.p-NORTH).y*gear>100.,"drive out of northern bay %d"%index)
		if index in [2,3]:
			qa.expect(scene.s.vel==Vector2.ZERO and absf(Vector2.DOWN.angle_to(tank.dir))>.8,"parking turn %d"%index)
		qa.expect(safe and parked.hp==258. and guard.p==initial and guard.hp==100. and not tank.has("bypass"),"no penetration or assisted route %d"%index)
		app.pressed_keys=[]
		app.step(65)
		qa.expect(scene.s.vel==Vector2.ZERO,"full stop %d"%index)
	app.press_key(KEY_F12)
	app.pressed_keys=[KEY_S]
	app.step(25)
	var saved=app.sim.snapshot()
	var prior=saved.state.field.cars[15]
	var pose:Vector2=prior.dir
	app.sim.restore(saved)
	var car:Dictionary=app.sim.s.field.cars[15]
	var at:Vector2=car.p
	app.step(1)
	qa.expect((car.p-at).dot(pose)<0. and car.dir==pose,"reverse gear restored")
	prior.bypass={"want":Vector2.LEFT,"steer":Vector2.RIGHT,"pose":Vector2.RIGHT,"remaining":90.}
	app.sim.restore(saved)
	car=app.sim.s.field.cars[15]
	at=car.p
	app.pressed_keys=[]
	app.step(1)
	qa.expect(car.p==at and not car.has("bypass") and app.sim.s.vel==Vector2.ZERO,"discard old assist")
	app.pressed_keys=[KEY_W,KEY_S,KEY_A,KEY_D]
	app.step(20)
	qa.expect(car.p==at and car.dir==pose and app.sim.s.vel==Vector2.ZERO,"opposed keys cancel")
	app.queue_free()
	await qa.root.get_tree().process_frame
	print("NORTH vehicle-relative steering, reverse, parking and save tests complete")

