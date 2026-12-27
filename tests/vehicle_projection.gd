extends SceneTree
## Check actual camera and mesh transforms, independent of the HUD vector.
## No pixel readback, no display and no player profile.
const Pose=preload("res://city/vehicle_pose.gd")
const Fleet=preload("res://city/fleet.gd")
const World=preload("res://world.gd")
var failures:=0
var worst:=0.
var old_worst:=0.
var samples:=0
var scene=World.new()

func _initialize(): call_deferred("run")

func expect(ok:bool,message:String):
	if not ok:
		if failures<6: push_error(message)
		failures+=1

func run():
	scene.start(739,[],[0,0,0,0])
	scene.s.field.pause_spawn=true
	scene.crowd.units.clear()
	var layer:=Pose.new()
	root.add_child(layer)
	var camera:Camera3D=layer.cameras[0]
	for id in 22:
		var car:={"model":id,"dir":Vector2.RIGHT,"p":Vector2(0,300)}
		for stage in 4:
			for deg in [0.,13.,22.49,22.51,37.,45.,68.,90.,124.,157.,203.,267.,305.,359.]:
				car.dir=Vector2.from_angle(deg_to_rad(deg))
				for x in [0.,-3600.]:
					car.p.x=x
					var grade:=Fleet.slope(car)
					layer.update_pose(car,stage,grade)
					var mesh:MeshInstance3D=layer.models[0]
					expect(mesh.mesh!=null and mesh.basis==layer.models[1].basis,"mesh / normal mismatch")
					var center:=camera.unproject_position(mesh.to_global(Vector3.ZERO))
					var nose:=camera.unproject_position(mesh.to_global(Vector3.RIGHT))
					var expected:Vector2=scene.screen(car.p+car.dir*100.)-scene.screen(car.p)
					var body:Vector2=(nose-center)*Fleet.scale_for(id)/Pose.SS
					var arrow:=Fleet.axis_on_map(car.dir,grade)
					var lamp:=Fleet.project(id,car.dir,Vector3.RIGHT,grade)
					var err:=absf(rad_to_deg(body.angle_to(expected)))
					worst=maxf(worst,err)
					if grade==0.:
						var cel:=Vector2.from_angle(Fleet.frame(car.dir)*PI*.25)*Vector2(1.,.5)
						old_worst=maxf(old_worst,absf(rad_to_deg(cel.angle_to(expected))))
					expect(err<.005 and absf(arrow.angle_to(expected))<.0001 and body.distance_to(lamp)<.003,"yaw %d/%d/%s %s body=%s expected=%s"%[id,stage,deg,grade,body,expected])
					expect(center.distance_to((Fleet.FOOT+Vector2(Pose.PAD))*Pose.SS)<.01,"ground pivot "+str(center))
					samples+=1
	test_streets()
	var painter=preload("res://painter.gd").new()
	painter.visible=false
	root.add_child(painter)
	painter.game=scene
	var car:Dictionary=scene.s.field.cars[0]
	for muted in [true,false]:
		painter.muted=muted
		car.dir=car.dir.rotated(.314)
		painter.prepare_vehicle()
		expect(painter.driver_pose.matches(car,0,Fleet.slope(car)),"steering with sound "+str(not muted))
	painter.queue_free()
	layer.queue_free()
	await process_frame
	print("PROJECTION models=22 poses=",samples," old_cel_error_deg=",old_worst," max_error_deg=",worst," failures=",failures)
	quit(1 if failures else 0)


func test_streets():
	var d:Dictionary=scene.s.field
	scene.blocks.clear()
	scene.city.vehicle_posts.clear()
	d.stations.clear()
	d.cars.clear()
	scene.field.add_car(5,Vector2(0,300))
	scene.field.board(0)
	var car:Dictionary=d.cars[0]
	var trials:=0
	var drift:=0.
	for axis:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]:
		for gear in [-1.,1.]:
			for side in [-1.,1.]:
				for length in [1,19,20]:
					car.p=Vector2(0,300)
					car.dir=axis
					car.fuel=80.
					scene.s.vel=axis*377.*gear
					for j in length: scene.field.drive(1./60.,Vector2(side,-gear))
					var released:Vector2=car.dir
					var start:Vector2=car.p
					for j in 35: scene.field.drive(1./60.,Vector2(0,-gear))
					var wanted:Vector2=axis.rotated(side*gear*PI*.5) if length==20 else released
					var path:Vector2=car.p-start
					drift=maxf(drift,absf(path.cross(wanted)))
					expect(car.dir.is_equal_approx(wanted) and path.dot(wanted)*gear>200. and absf(path.cross(wanted))<.003,"street angle / gear "+str([axis,gear,side,length,path,wanted]))
					trials+=1
	# No invisible road or steering correction on an open lot.
	car.p=Vector2(-524.,-326.)
	car.dir=Vector2.RIGHT.rotated(-.065)
	scene.s.vel=car.dir*377.
	scene.field.drive(1./60.,Vector2(1,-1))
	var angle:Vector2=car.dir
	scene.field.drive(1./60.,Vector2.UP)
	expect(angle==car.dir and absf(car.dir.y)>.01,"off-road bearing changed")
	print("STREETS trials=",trials," max_drift=",drift)
