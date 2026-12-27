extends RefCounted
## Offline field-guide samples. Reuse the actual actor, visibility, noise
## and investigation code. Never ship a second set of browser rules.
const Field=preload("res://senses/field.gd")
const SKIES=["白昼 · 晴","白昼 · 阴","白昼 · 雨","夜间 · 晴","夜间 · 阴","夜间 · 雨"]
const ASPECTS=["正面","背后","隔墙"]
const RANGES=[90,160,240,340,480,640,840]
const ACTIONS=["站立","静步","行走","快跑","手电直射","手枪","消音手枪","异化消音枪","跳跃落地","吸取能量","投石落点","驾车"]
const CHANNELS=["无反应","视线","听觉","震动","能量"]

static func stimulus(test,sky:int,aspect:int,act:int):
	test.scene(sky>=3)
	var s:Dictionary=test.s
	var d:Dictionary=test.d
	var w=test.w
	var f=test.f
	var origin:Vector2=test.AT
	s.pull_tick=-99999
	s.motion="idle"
	w.stride_velocity=Vector2.ZERO
	d.weather=sky%3
	d.dash=0.
	d.weapon=0
	d.fired_id=0
	d.fired_phase=0
	d.mods[0][2]=0
	if aspect==2:w.blocks.append(test.WALL)
	f.cover.sync(w)
	match act:
		1,2,3:
			var speed:float=[0.,55.,118.,223.][act]
			s.vel=Vector2.RIGHT*speed
			w.stride_velocity=s.vel
			s.motion="run" if act==3 else "walk"
			f.motion(w,act==1,act==3)
		4:f.toggle(w)
		5,6,7:
			d.mods[0][2]=int(act>=6)
			d.fired_phase=4 if act==7 else 0
			w.fx.emit("shot",origin,Vector2.RIGHT)
		8:w.fx.emit("land",origin,Vector2.ZERO)
		9:
			s.pull_tick=s.tick
			f.motion(w,false,false)
		10:
			# The reference point is the impact, not the thrower.
			s.player=origin-Vector2(313.,0.)
			test.ok(f.lure(w,origin),"valid throw")
			s.player=origin-Vector2(1600.,0.)
			s.time+=.5
			s.tick+=30
		11:
			w.field.add_car(1,origin)
			d.riding=0
			d.cars[0].dir=Vector2.RIGHT
			d.cars[0].headlights=false
			d.cars[0].fuel=95.
			s.vel=Vector2.RIGHT*300.
			f.motion(w,false,false)
	f.frame(w)

static func export_samples(test,path:String):
	# A fresh world ensures no previous test modifies the actor's equipment.
	var w=test.World.new()
	w.start(72,[0,1,2],[80,10,0,2])
	test.w=w
	test.s=w.s
	test.d=w.s.field
	test.f=w.senses
	test.id="初次警觉图鉴"
	var ids:=[]
	for species:Dictionary in w.rift.book:ids.append(int(species.id))
	var out:={"sky":SKIES,"aspect":ASPECTS,"range":RANGES,"act":ACTIONS,"channels":CHANNELS,"ids":ids,"rows":[]}
	out.inputs={}
	for rel in ["data/perception.json","data/content.json","senses/field.gd","senses/lights.gd","senses/cover.gd","tests/alert_atlas.gd"]:
		out.inputs[rel]=FileAccess.get_sha256("res://"+rel)
	var totals:=[0,0,0,0,0]
	for i in SKIES.size():
		for j in ASPECTS.size():
			for k in ACTIONS.size():
				stimulus(test,i,j,k)
				var line:=""
				for r:int in RANGES:
					for slot in ids.size():
						var u:Dictionary=test.mob(slot,Vector2(r,0),Vector2.RIGHT if j==1 else Vector2.LEFT)
						test.f.decide(w,u,.05,false)
						var channel:int=u.evidence
						test.ok(channel in [0,1,2,3,4] and (u.mind==Field.OFF)==(channel==0),"reaction vs state")
						# Close vehicles can be noticed from behind within 128.
						# A solid wall still blocks this collision safety radius.
						if j==1 and k==11 and r<128:test.ok(channel==1,"close vehicle in blind spot")
						elif j>0:test.ok(channel!=1,"no sight in rear or through wall")
						if k in [0,4]:test.ok(channel in [0,1],"only visual")
						if k==10:test.ok(channel!=1,"impact can't reveal thrower")
						totals[channel]+=1
						line+=str(channel)
				out.rows.append(line)
	test.ok(totals.min()>0,"all four perception channels represented")
	var file:=FileAccess.open(path,FileAccess.WRITE)
	test.ok(file!=null,"write atlas")
	if file:
		file.store_string(JSON.stringify(out))
		file.close()
	print("ATLAS samples=",totals.reduce(func(a,b):return a+b)," channels=",totals," clips=",2*ids.size())

