extends SceneTree
var failed:=0
var count:=0
var app
func verify(value:bool,name:String):
	count+=1
	if not value:
		failed+=1
		push_error(name)
func _initialize():call_deferred("run")
func paint():
	app.view.queue_redraw()
	app.queue_redraw()
	await process_frame
	await process_frame
func run():
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.combat_demo()
	var v=app.view
	var w=app.sim
	var s=w.s
	var d=s.field
	var player:Vector2=s.player
	var rig=v.rig
	var kit=preload("res://city/equipment55.gd")
	verify(rig.mounts.size()==6,"mounts")
	verify(rig.mounts.primary==rig.actions.props.blade.get_parent(),"blade")
	for time in [2.84,4.,6.13]:
		s.time=time
		rig.update_character(w)
		verify(is_equal_approx(rig.blink,0. if time==4. else 1.),"eyes")
	for i in w.scenery.size():
		var e=w.scenery[i]
		s.player=e.p+Vector2(202,30)
		d.inside=i
		e.house.hp=[1000.,870.,540.,170.][i%4]
		e.house.looted=i%2==1
		await paint()
		verify(e.art in range(24),"exterior")
	d.inside=-1
	s.player=player
	for i in 4:
		var goods=[0,0,0,0]
		goods[i]=1
		w.add_box(player+Vector2(120+i*60,100),"cache",goods)
	s.drops.append({"xp":0,"armor":9,"p":player+Vector2(-120,90)})
	s.drops.append({"xp":0,"handoff":1,"p":player+Vector2(-80,190)})
	app.go("pack")
	await paint()
	app.go("play")
	for i in w.cfg.builds.size():
		var b=app.Cases.structure(w,i,Vector2(200,100))
		verify(b.kind in kit.IDS,"device")
		w.field.power_grid(0.)
		w.defense_shots[b.id]=[s.time,Vector2.LEFT]
		if b.kind=="generator":
			d.fuel=0.
			verify(not kit.online(w,b),"idle")
			d.fuel=100.
			verify(kit.online(w,b),"powered")
		await paint()
		if b.kind!="core":b.hp=0.
	w.crowd.units.clear()
	for j in 102:
		w.rift.spawn(w,player+Vector2(j,0),j%6,false)
		var mob=w.crowd.units.back()
		mob.dir=Vector2.LEFT if j%2 else Vector2.RIGHT
		mob.flash=.1 if j%3==0 else 0.
		mob.attack=.15 if j%3==1 else 0.
	await paint()
	verify(v.reticle.count==102,"crowd registration")
	for j in v.reticle.count:
		var f=v.reticle.frames[j]
		var row=int(f.unit.species)
		var frame=v.Cast55.frame(f.unit,false,w.crowd._timer)
		verify(f.src==v.Cast55.cell(row,frame).grow_individual(-14,-12,-14,-12),"UV")
		verify(f.mirrored==(f.unit.dir.x<0),"flip")
	print("DISTRICT55 checks=",count," errors=",failed)
	quit(int(failed>0))
