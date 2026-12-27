extends SceneTree
const Breakage=preload("res://city/breakage56.gd")
const Damage=preload("res://city/damage.gd")
var errors:=0
var checks:=0
var app
func check(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		push_error(label)
func _initialize():call_deferred("run")
func paint():
	app.view.queue_redraw()
	await process_frame
	await process_frame
func run():
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.tour.start(app)
	var w=app.sim
	var d=w.s.field
	var kinds={}
	var seen={}
	check(not ResourceLoader.exists("res://sprites/city/rooms55.svg"),"room atlas removed")
	for e in w.scenery:
		var id:int=e.house.id
		check(id==Breakage.address(e),"stable address")
		kinds[e.art]=true
		var row=Breakage.Parts.PARTS[id]
		for level in [1,2]:
			var tex=Breakage.layer(id,level)
			check(tex!=null and tex.get_width()>45 and tex.get_height()>45,"texture")
			check(not seen.has(tex.resource_path),"unique")
			seen[tex.resource_path]=true
			if level==2:
				check(Rect2(row[1],tex.get_size()*.5).has_point(row[2]),"fire within panel")
				check(row[3]>0,"flame scale")
		w.s.player=e.p+Vector2(229,0)
		var h=e.house
		var orig:float=h.hp
		var flip:bool=e.flip
		for state in 5:
			h.hp=[1.,.8,.5,.2,0.][state]*h.get("max",1000.)
			check(Damage.state(h)==state,"stage")
			for side in [false,true]:
				e.flip=side
				await paint()
		e.flip=flip
		h.hp=orig
	check(seen.size()==62 and kinds.size()==24,"scope")
	for j in 2:
		app.press_key(KEY_HOME)
		await process_frame
	check(w.field.nearby_house()==4,"western station")
	app.press_key(KEY_I)
	app.step(2)
	await paint()
	check(app.view.field_page=="house","interaction")
	app.go("play")
	check(w.field.house_action(4,1) and d.inside==4,"hide")
	await paint()
	check(w.field.house_action(4,1) and d.inside<0,"exit")
	check(w.field.house_action(4,0) and d.task.id==4,"search")
	await paint()
	w.field.finish_task()
	check(d.houses[4].looted and d.task.is_empty(),"search finish")
	for n in 6:
		app.press_key(KEY_F5)
		await paint()
		var h=w.scenery[4].house
		var state:int=5 if h.claimed else Damage.state(h)
		check(state==(n+1)%6,"tour cycle")
	print("DAMAGE56 houses=",w.scenery.size()," types=",kinds.size()," assets=",seen.size()," checks=",checks," errors=",errors)
	quit(int(errors>0))
