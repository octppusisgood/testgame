extends RefCounted
## Run with --headless --path . --script tests/vehicle_play.gd
## Covers gameplay inputs and actor contacts in addition to driving.gd's SAT tests.
const World=preload("res://world.gd")
const Body=preload("res://city/driving.gd")
const Fleet=preload("res://city/fleet.gd")
const Shots=preload("res://ballistics.gd")
const Cases=preload("res://cases.gd")
const Driver=preload("res://tests/field_driver.gd")
const DT=1./60.
const START=Vector2(0,300)
const KEYS=[Vector2(1,0),Vector2(1,1),Vector2(0,1),Vector2(-1,1),
	Vector2(-1,0),Vector2(-1,-1),Vector2(0,-1),Vector2(1,-1)]
var checks:=0
var fails:=0
var w
var root:Window

func expect(ok:bool,label:String):
	checks+=1
	if not ok:
		if fails<24: push_error("VEHICLE "+label)
		fails+=1

func run(window:Window):
	root=window
	w=World.new()
	w.start(441,[],[0,0,0,0])
	w.s.field.pause_spawn=true
	w.crowd.units.clear()
	# A level isolated pad for all 176 body orientations. The field-driver
	# section below uses unmodified roads and the normal game key bindings.
	w.blocks.clear()
	w.city.vehicle_posts.clear()
	w.s.field.stations.clear()
	headings()
	foot_traffic()
	ordnance()
	actors()
	assigned_driver()
	collisions()
	lamp_trials()
	damage_trials()
	scenes()
	await on_road()
	await preload("res://tests/turn_suite.gd").new().run(self)
	print("VEHICLE_PLAY checks=",checks," failures=",fails)

func spawn(model:=0,at:=START,ride:=false)->Dictionary:
	var d=w.s.field
	d.riding=-1
	d.cars.clear()
	w.field.add_car(model,at)
	var car:Dictionary=d.cars.back()
	w.s.vel=Vector2.ZERO
	w.s.player=at-Vector2(240,0)
	d.dash=0.
	d.roll=0.
	d.rounds.clear()
	w.s.air=0.
	w.s.height=0.
	w.crowd.units.clear()
	if ride: w.field.board(0)
	return car

func key_step(keys:Vector2):
	w.s.tick+=1
	w.s.time=w.s.tick*DT
	w._move(DT,{"move":keys})

func headings():
	# Any initial bearing must work. W and S keep the same body orientation.
	var worst:=0.
	for model in 22:
		for k in 8:
			var nose:Vector2=Body.HEADINGS[k]
			for sign_v in [-1.,1.]:
				var car=spawn(model,START,true)
				car.dir=nose
				var top:=548. if car.fly else (260. if model in [12,18,19] else 377.)
				for i in 75: key_step(Vector2.UP*sign_v)
				var step:Vector2=car.p-START
				worst=maxf(worst,absf(step.cross(nose)))
				expect(car.dir==nose and step.dot(nose)*sign_v>150. and absf(step.cross(nose))<.004,"track %d/%d/%s"%[model,k,sign_v])
				expect(absf(w.s.vel.dot(nose)-sign_v*top)<.01,"engine %d/%d"%[model,k])
				var at:Vector2=car.p
				for i in 82: key_step(Vector2.ZERO)
				expect(w.s.vel==Vector2.ZERO and (car.p-at).dot(nose)*sign_v>50. and car.dir==nose,"coast %d/%d"%[model,k])
	print("CLASSIC 22 models x 8 noses x forward/reverse, max lateral error ",worst)
	for sign_v in [-1.,1.]:
		for sign_turn in [-1.,1.]:
			var car=spawn(0,START,true)
			var expected:=0.
			var speed:=0.
			var valid:=true
			for i in 100:
				var was:Vector2=car.p
				key_step(Vector2(sign_turn,-sign_v))
				speed=move_toward(speed,30.*sign_v,24.*DT)
				expected+=sign_turn*4.8*clampf(absf(speed)/30.,.25,1.)*sign_v*DT
				if absf(car.dir.angle_to(Vector2.from_angle(expected)))>.0002 or absf((car.p-was).cross(car.dir))>.001: valid=false
				if absf(w.s.vel.dot(car.dir)-377.*speed/30.)>.02: valid=false
			expect(valid,"classic turn and throttle %s/%s"%[sign_v,sign_turn])
	var car=spawn(0,START,true)
	for i in 30: key_step(Vector2.LEFT)
	expect(car.p==START and car.fuel==80. and absf(car.dir.angle()+.6)<.0001,"A steers at rest")
	for i in 30: key_step(Vector2.RIGHT)
	expect(car.p==START and absf(car.dir.angle())<.0001,"D returns to initial heading")
	for i in 36: key_step(Vector2.UP)
	var speed:float=w.s.vel.length()
	key_step(Vector2.DOWN)
	expect(w.s.vel.dot(car.dir)>0. and w.s.vel.length()<speed,"engage reverse through braking")
	for i in 60: key_step(Vector2.DOWN)
	expect(w.s.vel.dot(car.dir)<0. and car.dir.x>.999,"reverse without flipping")

func foot_traffic():
	for model in 22:
		var car=spawn(model)
		var half=Body.size(model)
		for frame in 8:
			car.dir=Body.HEADINGS[frame]
			for edge in 4:
				var axis=Body.HEADINGS[(frame+2*edge)%8]
				var reach=half[edge%2]
				w.s.player=car.p+axis*(reach+31.)
				w.s.vel=Vector2.ZERO
				for i in 13: key_step(w.iso(-axis))
				var dist=Body.clearance(car,w.s.player)
				expect(dist>=Body.WALKER-.001 and dist<26.,"walk %d/%d/%d"%[model,frame,edge])
				expect(w.field.nearest_car()==0,"boarding distance %d/%d/%d"%[model,frame,edge])
				var start=car.p+axis*(reach+37.)
				var hit=Body.ray_distance(car,start,-axis,110.)
				expect(absf(hit-37.)<.001,"ray %d/%d/%d"%[model,frame,edge])
	var car=spawn()
	w.s.player=START-Vector2(185,0)
	w.s.stamina=100.
	w.field.dodge(Vector2.RIGHT)
	for i in 26:
		key_step(Vector2.ZERO)
		w.field.field_step(DT)
	expect(Body.clearance(car,w.s.player)>=19.99 and w.s.player.x<0.,"dash")
	w.s.air=.4
	w.s.height=80.
	for i in 13: key_step(Vector2(1,.5))
	expect(w.s.player.x<0. and Body.clearance(car,w.s.player)>=19.99,"jump")
	w.s.player=car.p
	var old=World.new()
	old.restore(w.snapshot())
	expect(not old.pedestrian_blocked(old.s.player) and old.s.player.distance_to(car.p)<200.,"restore overlap")
	w.s.player=START+Vector2(-160,0)
	w.s.field.free=true
	expect(not w.build(0,car.p),"prevent building inside car")
	w.s.field.free=false
	w.field.board(0)
	expect(w.s.air==0. and w.s.height==0. and w.s.field.dash==0.,"enter resets mobility")

func ordnance():
	var car=spawn()
	var origin:Vector2=w.s.player
	w.crowd.spawn(car.p+Vector2(157,0),0,false)
	var behind=w.crowd.units[0]
	var hp=behind.hp
	expect(not w.clear_line(origin,behind.p),"car is cover")
	Shots.launch(w,0,w.iso(car.p-origin)-w.aim_offset,Vector2.RIGHT,580.,51.,false)
	Shots.advance(w,.01)
	expect(car.hp==175.,"no advance damage")
	Shots.advance(w,.5)
	expect(car.hp==124. and behind.hp==hp,"bullet stops at car")
	Shots.advance(w,.5)
	expect(car.hp==124. and w.s.field.rounds.is_empty(),"single hit")
	var at=car.p+Vector2(Body.size(0).x+12.,0.)
	w.field.blast(at,33.,25.,0.)
	w.field.field_step(DT)
	expect(car.hp<124. and car.hp>98.,"blast falls off from bumper")
	var before=car.hp
	w.field.board(0)
	Shots.launch(w,0,Vector2.RIGHT*400,Vector2.RIGHT,580.,10.,false)
	expect(w.field.vehicle(0),"exit with bullet in flight")
	Shots.advance(w,.5)
	expect(car.hp==before and behind.hp<hp,"own round ignores source after exit")
	w.actor().bag[1]=100
	w.s.field.parts=10
	expect(w.field.vehicle(2) and car.hp==175. and w.s.field.parts==7,"repair cap")
	expect(not w.field.vehicle(2) and w.s.field.parts==7,"no payment at full health")
	w.s.player=origin
	car.p+=Vector2(0,140)
	Shots.launch(w,0,Vector2.RIGHT*400,Vector2.RIGHT,580.,50.,false)
	Shots.advance(w,.01)
	car.p=START
	Shots.advance(w,.5)
	expect(car.hp==125.,"vehicle crossed line of fire")
	w.field.board(0)
	key_step(Vector2.UP)
	var copy=World.new()
	copy.restore(w.snapshot())
	expect(copy.s.field.riding==0 and copy.s.field.cars[0].hp==125. and copy.s.player==car.p,"save vehicle")
	w.field.damage_car(car,800.)
	expect(car.hp==0. and w.s.field.riding==-1 and w.s.vel==Vector2.ZERO,"safe dismount")
	expect(not Body.obstructs(w,car.p,20.) and w.clear_line(origin,behind.p),"no ghost body")

func actors():
	for model in [0,11,12,19]:
		for k in 8:
			var car=spawn(model,START,true)
			car.dir=Body.HEADINGS[k]
			var health=car.hp
			var player_health=w.s.hp
			w.crowd.spawn(car.p+car.dir*(Body.size(model).x+86.),0,false)
			var enemy=w.crowd.units[0]
			enemy.alert=60.
			var nearest=INF
			for i in 24:
				w.crowd.tick(.05,w)
				nearest=minf(nearest,Body.clearance(car,enemy.p))
			expect(car.hp<health and w.s.hp==player_health,"bumper attack %d/%d"%[model,k])
			expect(nearest>=w.crowd.body_radius-.01,"swarm exclusion %d/%d"%[model,k])
	var car=spawn(0,START,true)
	w.crowd.spawn(START+Vector2(275,0),0,false)
	var u=w.crowd.units[0]
	for i in 84: key_step(Vector2.UP)
	expect(u.hp<=0. and car.hp<175. and car.p.x>170.,"ram and wear")
	car=spawn(0,START,true)
	w.s.field.citizens={0:{"used":false,"hp":100.,"p":START+Vector2(221,0)}}
	for i in 75: key_step(Vector2.UP)
	expect(Body.clearance(car,w.s.field.citizens[0].p)>=18. and car.hp==175. and car.p.x>221. and w.s.field.citizens[0].hp==100.,"civilians yield safely")
	w.s.field.erase("citizens")
	car=spawn(0,START,false)
	w.s.player=START-Vector2(245,0)
	w.crowd.spawn(START+Vector2(285,0),0,false)
	u=w.crowd.units.back()
	u.alert=60.
	var valid=true
	for tick in 190:
		w.crowd.tick(.05,w)
		if Body.clearance(car,u.p)<18.99: valid=false
	expect(valid and u.p.distance_to(w.s.player)<50. and car.hp==175.,"walk around parked car")
	car=spawn(20,START,true)
	expect(not Body.obstructs(w,START,20.),"airborne clearance")
	w.field.mob_attack({"damage":84.})
	expect(car.hp==360. and w.field.vehicle(0) and Body.obstructs(w,START,20.),"ground the helicopter")

func assigned_driver():
	w.field.recruit(START)
	for i in 8:
		var car=spawn(0)
		var target:=START+Vector2(184.,69.).rotated(i*PI*.25)
		w.s.player=START-Vector2(133.,0.)
		expect(w.field.order([0],9,target),"assign crew %d"%i)
		w.s.player=START-Vector2(340.,0.)
		var turns:=0
		var last:=Vector2.ZERO
		var aligned:=true
		for tick in 60:
			w.s.tick+=1
			var old:Vector2=car.p
			w.field.crew(DT,12)
			var step:Vector2=car.p-old
			if step.is_zero_approx(): continue
			if last!=car.dir: turns+=1
			last=car.dir
			if absf(step.cross(last))>.0001 or step.length()>5.001 or step.dot(last)<=0.: aligned=false
		expect(aligned and turns<=2,"crew heading %d"%i)
		expect(car.p.distance_to(target)<.002 and w.s.field.members[0].p==car.p,"crew destination %d"%i)
	w.s.field.members.clear()

func collisions():
	var car=spawn(5,START,true)
	w.field.add_car(9,START+Vector2(420,0))
	var other=w.s.field.cars.back()
	for tick in 100: key_step(Vector2.UP)
	var after=car.hp
	var at=car.p
	var fuel=car.fuel
	expect(car.hp<175. and other.hp<175. and car.p.x>120.,"two-car crash")
	expect(Body.fits(w,car,car.p,car.dir),"car does not tunnel")
	for tick in 130: key_step(Vector2.UP)
	expect(car.p==at and w.s.vel==Vector2.ZERO and car.hp==after and car.fuel==fuel,"no stationary damage or creep")
	for tick in 60: key_step(Vector2.DOWN)
	expect(car.p.x<at.x-100.,"can reverse away")
	car=spawn(5,START,true)
	w.blocks=[Rect2(305,10,7,550)]
	car.hp=12.
	for i in 100:
		key_step(Vector2.UP)
		if w.s.field.riding<0: break
	expect(car.hp==0. and w.s.field.riding<0 and w.s.player!=car.p and not w.pedestrian_blocked(w.s.player),"fatal crash keeps safe exit")
	w.blocks.clear()
	car=spawn(0,START,true)
	w.s.field.fuel=0.
	car.fuel=0.
	for tick in 35: key_step(Vector2.UP)
	expect(w.s.player==START and car.p==START and w.s.vel==Vector2.ZERO,"out of fuel")

func lamp(center:Vector2,half:=Vector2(9.,9.)):
	w.city.vehicle_posts={Vector2i((center/w.city.CELL_SIZE).floor()):[Rect2(center-half,half*2.)]}

func lamp_trials():
	for model in 20:
		for k in 8:
			var dir:Vector2=Body.HEADINGS[k]
			var car=spawn(model,START,true)
			car.dir=dir
			lamp(START+dir*256.)
			var legal=true
			for tick in 110:
				key_step(Vector2.UP)
				if not Body.fits(w,car,car.p,car.dir): legal=false
			var at:Vector2=car.p
			var hp:float=car.hp
			for tick in 20: key_step(Vector2.UP)
			expect(legal and car.dir==dir and car.p.distance_to(at)<.01 and car.hp==hp and not car.has("bypass"),"no auto-steering at post %d/%d"%[model,k])
			# Steering against a lamp must not trap the vehicle or hit it twice.
			for tick in 54:
				key_step(Vector2.LEFT)
				if not Body.fits(w,car,car.p,car.dir): legal=false
			for tick in 70:
				key_step(Vector2.UP)
				if not Body.fits(w,car,car.p,car.dir): legal=false
			expect(legal and car.hp==hp and car.p.distance_to(at)>100.,"manual lamp turn %d/%d"%[model,k])
	w.city.vehicle_posts.clear()

func damage_trials():
	var wear=Fleet.Wear.new()
	for model in 22:
		var car=spawn(model,START,true)
		var hp=Fleet.max_hp(model)
		for stage in range(1,5):
			var path=Fleet.Wear.PATH%[model,stage]
			expect(ResourceLoader.exists(path) and wear.atlas.get(path,[]).size()==8,"atlas "+path)
		expect(Fleet.Wear.level(car.hp/hp)==0,"normal")
		w.field.damage_car(car,1.)
		expect(Fleet.Wear.level(car.hp/hp)==1,"light")
		w.field.damage_car(car,car.hp-hp*.65)
		expect(Fleet.Wear.level(car.hp/hp)==2,"medium")
		w.field.damage_car(car,car.hp-hp*.30)
		expect(Fleet.Wear.level(car.hp/hp)==3,"severe")
		w.s.field.parts=9
		expect(w.field.vehicle(2) and Fleet.Wear.level(car.hp/hp)<3,"repair fire")
		w.field.damage_car(car,1000.)
		expect(Fleet.Wear.level(car.hp/hp)==4 and car.wreck_at==w.s.time,"wreck at zero")
		var time=car.wreck_at
		w.s.time+=18.
		w.field.damage_car(car,100.)
		expect(car.wreck_at==time and w.field.nearest_car()==-1,"wreck inert")
		var restored=World.new()
		restored.restore(w.snapshot())
		var saved=restored.s.field.cars[0]
		expect(saved.hp==0. and saved.p==car.p and saved.model==model and saved.dir==car.dir and saved.wreck_at==time,"persist wreck")

func scenes():
	var n=0
	for group in Cases.LIST:
		for row in group:
			n+=1
			var world=World.new()
			world.configure(row[0] in ["survival","long"])
			world.start(545,[],[0,0,0,0])
			Cases.preset(world,row[0])
			expect(not Body.obstructs(world,world.s.player,20.),"preset foot "+row[0])
			for car in world.s.field.cars:
				expect(Body.fits(world,car,car.p,car.dir),"preset parking "+row[0]+" "+str(car.model))
			for u in world.crowd.units:
				expect(not Body.obstructs(world,u.p,19.),"preset swarm "+row[0])
	print("PRESETS ",n," checked for overlaps")

func on_road():
	var app=Driver.new()
	root.add_child(app)
	app.set_process(false)
	app.action("drive_demo")
	w=app.sim
	var d=w.s.field
	expect(d.riding>=0 and app.page=="play","demo starts in car")
	var car=d.cars[d.riding]
	var y=car.p.y
	var peak=0.
	var last_cam=w.screen(Vector2.ZERO)
	var last_delta=Vector2.ZERO
	var worst=0.
	var route=true
	app.pressed_keys=[KEY_W]
	for i in 160:
		var prev=w.look
		app.step()
		peak=maxf(peak,absf(w.look.y-prev.y))
		var screen=w.screen(Vector2.ZERO)
		var delta=screen-last_cam
		worst=maxf(worst,(delta-last_delta).length())
		last_cam=screen
		last_delta=delta
		if absf(car.p.y-y)>.001 or car.dir!=Vector2.RIGHT: route=false
	expect(route and car.p.x>w.city.EAST and car.hp==175.,"W drives along bridge")
	expect(peak<.55 and worst<.55,"no proximity camera shift")
	print("BRIDGE x=",car.p.x," y=",car.p.y," max offset step y=",peak," max camera acceleration=",worst)
	app.step(110)
	var stop=car.p
	expect(car.hp<175. and d.cars.back().hp<175.,"demo impact")
	app.step(60)
	expect(stop==car.p and w.look.length()<.01,"camera settled on stopped vehicle")
	app.pressed_keys=[]
	app.press_key(KEY_V)
	expect(d.riding==-1 and not w.pedestrian_blocked(w.s.player),"demo safe exit")
	app.press_key(KEY_V)
	expect(d.riding>=0,"re-enter demo car")
	app.press_key(KEY_F10)
	app.step()
	expect(app.view.compact_hud,"compact HUD")
	var before=d.cars.size()
	app.tool(44)
	expect(d.cars.size()==before+9,"spawn nine samples")
	for e in d.cars: expect(Body.fits(w,e,e.p,e.dir),"tool parking "+str(e.model))
	app.press_key(KEY_F12)
	w=app.sim
	d=w.s.field
	car=d.cars[d.riding]
	app.pressed_keys=[KEY_W]
	app.step(145)
	expect(car.p.x<1600. and car.hp<175. and Body.fits(w,car,car.p,car.dir),"real street lamp")
	# Turn right into the clear lane. The left side leads into a bin.
	var impact_hp=car.hp
	app.pressed_keys=[KEY_D]
	app.step(56)
	app.pressed_keys=[KEY_W]
	var old_pos:Vector2=car.p
	app.step(55)
	expect(car.p.distance_to(old_pos)>100. and car.hp==impact_hp and Body.fits(w,car,car.p,car.dir),"manual steer after lamp")
	app.pressed_keys=[]
	app.step(20)
	for stage in range(2,5):
		app.press_key(KEY_F11)
		expect(Fleet.Wear.level(car.hp/175.)==stage,"wear key %d"%stage)
	expect(d.riding<0 and app.view.ink.breaks.size()==1,"one explosion")
	w.field.damage_car(car,77.)
	expect(app.view.ink.breaks.size()==1,"no duplicate explosion")
	app.queue_free()
	await root.get_tree().process_frame
