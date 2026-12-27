extends "res://tests/audit_base.gd"
## Use on a disposable copy of the shipping game with the optional Wave bundle.
## --audit-wave [--shots] verifies that external PNGs reach the real renderer.
const Driver=preload("res://tests/field_driver.gd")
var app
var errors=0
var count=0
func verify(ok,label):
	count+=1
	if not ok:
		errors+=1
		push_error("WAVE "+label)
func snap(label:String):
	if not "--shots" in OS.get_cmdline_user_args(): return
	app.view.queue_redraw()
	app.queue_redraw()
	await RenderingServer.frame_post_draw
	var file="user://wave_"+label+".png"
	verify(root.get_texture().get_image().save_png(file)==OK,"capture "+label)
func _initialize():
	app=Driver.new()
	root.add_child(app)
	app.test_root="user://wave_qa/"+str(OS.get_process_id())+"/"
	app.load_sample("guns")
	var w=app.sim
	var c=w.cfg
	var f=w.field
	if not w.Catalog.valid or not c.index.weapons.has("lab_coast") or not c.index.items.has("lab_cell"):
		push_error("导入试验波纹带图示例后才能运行")
		quit(1)
		return
	var id=c.index.weapons.lab_coast
	var cell=c.index.items.lab_cell
	verify(c.art_cache.size()==4,"four files read")
	var layers=f.skin(id)
	verify(layers is Array and layers.size()==3,"layers available")
	if not layers is Array:
		quit(1)
		return
	for image in layers:
		verify(image is Texture2D and image.get_size()==Vector2(1440,528),"decoded layer")
	verify(c.goods[cell].art_icon.get_size()==Vector2(192,192),"cell icon")
	w.crowd.units.clear()
	app.Cases.camp(w)
	app.Cases.place(w,Vector2(0,335))
	f.arm()
	w.s.field.endless=false
	verify(f.equip(id) and f.mag()==24,"equipped standalone weapon")
	app.go("arms")
	app.action("sector",int(id/9))
	await snap("arms")
	app.go("pack")
	app.stock_only=false
	app.action("sector",int(cell/4))
	await snap("battery")
	app.go("play")
	var d=w.s.field
	# Include the chosen starting ability (+3 damage per rank) in this field scenario.
	var raw=12.+3.*w.actor().stats.damage
	var powers=[]
	for j in 3:
		w.s.tick+=9
		w.s.time+=.15
		w.s.cd=0.
		d.rounds.clear()
		w._move(1./60.,{"fire":true,"aim":Vector2(312,-40)})
		verify(d.rounds.size()==1,"fired "+str(j))
		if not d.rounds.is_empty():
			powers.append(d.rounds.back().power)
			verify(is_equal_approx(d.rounds.back().power,raw*(1.4 if j==2 else 1.)),"pulse "+str(j))
		verify(w.s.ammo==23-j,"magazine "+str(j))
	print("WAVE_PULSE ",powers)
	await snap("pulse")
	var saved=w.snapshot()
	var fresh=preload("res://world.gd").new()
	fresh.restore(saved)
	verify(fresh.s.field.weapon==id and fresh.s.ammo==21 and fresh.field.skin(id) is Array,"persistent selection")
	var reserve=fresh.field.reserve()
	fresh.s["reload"]=.01
	fresh._move(1./60.,{})
	verify(fresh.s.ammo==24 and fresh.field.reserve()==reserve-3,"cell ammo after reload")
	fresh.s.time+=.2
	fresh.s.tick+=12
	fresh.s.cd=0.
	fresh.s.field.rounds.clear()
	fresh._move(1./60.,{"fire":true,"aim":Vector2(312,-40)})
	verify(fresh.s.field.rounds.size()==1 and is_equal_approx(fresh.s.field.rounds.back().power,raw),"fourth round after save returns to base damage")
	app.open_lab()
	var shot=0
	for j in id:
		if f.is_firearm(j): shot+=1
	app.shooting.layout=0
	app.shooting.sheet=int(shot/6)
	app.shooting.restart()
	for j in 9: app.shooting.tick()
	await snap("range")
	print("WAVE_TEST ",count-errors,"/",count," external_png=4")
	quit(1 if errors else 0)

