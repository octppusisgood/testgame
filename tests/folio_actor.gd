extends SceneTree
## In-engine loadout portraits using actual rig, skins, gear nodes, and mounted weapon parts.
var root_path:=""
var w=preload("res://world.gd").new()
var rig=preload("res://hero/rig.gd").new()
var n:=0
func _initialize():call_deferred("run")
func run():
	root_path=OS.get_cmdline_user_args()[0].get_basename()+"/"
	DirAccess.make_dir_recursive_absolute(root_path)
	w.start(11,[0],[0,0,0,0])
	var d=w.s.field
	var f=w.field
	var s=w.s
	f.arm()
	d.free=true
	d.armor=0
	f.equip(1)
	d.swap_at=-5.
	root.add_child(rig)
	rig.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	rig.camera.position=Vector3(0,2.28,7.4)
	rig.camera.look_at(Vector3(0,.88,0))
	rig.camera.size=2.15
	for set_id in 4:
		d.worn.clear()
		f.arm()
		d.armor=0 if set_id<2 else 70
		var lineup=[[],["boots","vest","gloves","belt","watch"],["snowboots","helmet","heavy_vest","pack","mask","pads","belt","pendant"],["gloves","helmet","mask","vest","watch","pack","pads"]][set_id]
		for id in lineup:f.wear(w.cfg.index.items[id])
		f.equip([1,0,3,5][set_id])
		d.swap_at=-10.
		for j in 8:
			s.face=PI*.25-(.46+TAU*j/8.)
			s.time=3.1
			await portrait("hero-%d-%d"%[set_id,j])
	f.equip(1)
	d.swap_at=-10.
	d.armor=0
	d.worn.clear()
	for row in w.cfg.goods:
		if row.get("effect","")!="gear":continue
		d.worn={row.slot:row.id}
		s.face=PI*.25-(2.62 if row.id=="pack" else .49)
		s.time+=.1
		await portrait("wear-"+row.id)
	d.worn.clear()
	for label in ["rest","reload","heal","pickup","roll","hurt","dead","run","quiet","fists","jump"]:
		s["reload"]=f.reload_time()*.56 if label=="reload" else 0.
		d.dash=.17 if label=="roll" else 0.
		d.dash_dir=w.ground(Vector2.RIGHT).normalized()
		s.hurt=.4 if label=="hurt" else 0.
		s.outcome="dead" if label=="dead" else ""
		w.presentation_time=1.25 if label=="dead" else 0.
		s.face=PI*.25-.94
		s.vel=Vector2.from_angle(s.face)*([263.,78.][int(label=="quiet")] if label in ["run","quiet"] else 0.)
		s.motion="run" if label=="run" else ("sneak" if label=="quiet" else "idle")
		s.phase=.79
		s.duck=1. if label=="quiet" else 0.
		s.height=50 if label=="jump" else 0.
		d.unarmed=label=="fists"
		w.gesture("treat" if label=="heal" else label,.6)
		s.time+=.31
		rig.camera.size=2.5 if label in ["roll","dead","jump"] else 2.15
		rig.camera.position.y=1.66 if label=="dead" else 2.28
		await portrait("pose-"+label)
	var panel=preload("res://hero/display.gd").new()
	root.add_child(panel)
	panel.size=Vector2i(880,400)
	panel.yaw=1.25
	panel.tilt=.285
	f.equip(3)
	for series in ["mods","scopes"]:
		for id in w.cfg[series].size():
			d.mods[3].fill(false)
			d.scopes[3]=0
			f.invalidate_mods(3)
			if series=="mods":f.modify(id+1)
			else:f.fit_scope(id)
			panel.show_weapon(w,3,0)
			await write_image(series+"-"+str(id),panel)
	print("FOLIO actor + fittings ",n)
	quit()
func portrait(key:String):
	rig.update_character(w)
	await write_image(key,rig)
func write_image(key:String,viewport):
	for i in 3:await RenderingServer.frame_post_draw
	var img:Image=viewport.get_texture().get_image()
	var used:=img.get_used_rect()
	if not used.has_area() or used.position.y<=0 or used.end.y>=img.get_height()-1 or used.position.x<=0 or used.end.x>=img.get_width()-1:print("margins ",key," ",used)
	if img.save_webp(root_path+key+".webp",true,.957)!=OK:push_error(key)
	n+=1
