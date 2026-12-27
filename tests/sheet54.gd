extends SceneTree
const Driver=preload("res://tests/field_driver.gd")
func _initialize():call_deferred("run")
func run():
	var path:String=OS.get_cmdline_user_args()[0].trim_suffix(".png")
	var app=Driver.new()
	root.add_child(app)
	app.combat_demo()
	var w=app.sim
	var d=w.s.field
	w.s.face=w.ground(Vector2(1,.34)).angle()
	w.s.time=2.
	w.s.tick=120
	d.swap_at=-10.
	w.note_time=0.
	for id in ["suppressor","drum","laser","grip"]:
		var j=w.cfg.ids.mods.find(id)
		if j>=0:w.field.modify(j+1)
	w.field.fit_scope(3)
	for id in ["mask","heavy_vest","pack","pads","gloves","helmet","belt","snowboots"]:w.field.wear(w.cfg.index.items[id])
	app.point(Vector2(713,407))
	for pg in ["arms","pack","play"]:
		app.go(pg)
		if pg=="arms":app.tab=1
		app.update_inspection()
		app.view.animate(.016)
		app.queue_redraw()
		for f in 6:await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path+pg+".png")
	var rig=app.view.rig
	var result=Image.create_empty(1440,816,false,Image.FORMAT_RGBA8)
	var j:=0
	for label in ["rest","reload","heal","pickup","roll1","roll2","hurt","dead"]:
		w.s["reload"]=w.field.reload_time()*.56 if label=="reload" else 0.
		d.dash=.25 if label=="roll1" else .16 if label=="roll2" else 0.
		d.dash_dir=w.ground(Vector2.RIGHT).normalized()
		w.s.hurt=.4 if label=="hurt" else 0.
		w.s.outcome="dead" if label=="dead" else ""
		w.presentation_time=1.25 if label=="dead" else 0.
		w.gesture("treat" if label=="heal" else label,.6)
		w.s.time+=.31
		rig.update_character(w)
		for frame in 5:await RenderingServer.frame_post_draw
		var img=rig.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(530,530,Image.INTERPOLATE_LANCZOS)
		var cell=Vector2i(j%4*360,int(j/4)*408)
		result.fill_rect(Rect2i(cell,Vector2i(360,408)),Color("3b536a" if j%2 else "506984"))
		result.blend_rect(img,Rect2i(85,56,360,408),cell)
		j+=1
	result.save_png(path+".png")
	print("PREVIEW OK")
	quit()
