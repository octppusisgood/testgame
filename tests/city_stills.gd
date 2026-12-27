extends SceneTree
var app
var sim
var args=OS.get_cmdline_user_args()
func _initialize(): call_deferred("run")

func snap(id:String,p:Vector2,page:="play",night:=false):
	if not args.is_empty() and not args.has(id): return
	sim.s.time=(sim.cfg.day*.72 if night else 8.)+.06
	sim.s.tick=roundi(sim.s.time*60.)
	app.Cases.place(sim,p)
	app.sim.look=Vector2.ZERO
	app.go(page)
	app.sim.note_time=0.
	app.field_ui.pointer_override=Vector2(975,354) if page!="map" else Vector2(1094,178)
	app.step(1)
	app.view.queue_redraw()
	app.queue_redraw()
	for j in 3: await RenderingServer.frame_post_draw
	var frame=root.get_texture().get_image()
	assert(frame.save_png("user://city_"+id+".png")==OK)
	print("CITY_FRAME ",id," p=",p," blocked=",sim.blocked(p))

func run():
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.set_physics_process(false)
	app.set_process(false)
	app.view.muted=true
	await RenderingServer.frame_post_draw
	app.load_sample("loop")
	sim=app.sim
	sim.crowd.units.clear()
	sim.s.field.pause_spawn=true
	sim.s.field.safe=true
	app.field_ui.collapsed=false
	await snap("beach",Vector2(-978,3670))
	await snap("pier",Vector2(1640,3930))
	await snap("mountain",Vector2(-3730,-679))
	await snap("lodge",Vector2(-3580,948))
	await snap("lighthouse",Vector2(44,3535))
	await snap("lightnight",Vector2(44,3535),"play",true)
	await snap("harbor",Vector2(1830,3600))
	await snap("ridge",Vector2(-3910,-65))
	await snap("summit",Vector2(-3600,-2420))
	await snap("beachfront",Vector2(-1920,3820))
	await snap("start",Vector2(0,300))
	await snap("map",Vector2(0,300),"map")
	await snap("bridge",Vector2(730,302))
	await snap("north",Vector2(630,-2028))
	await snap("south",Vector2(787,2180))
	await snap("freight",Vector2(781,1310))
	await snap("hospital",Vector2(339,177))
	await snap("police",Vector2(-209,968))
	await snap("night",Vector2(268,365),"play",true)
	await snap("market",Vector2(-263,45))
	await snap("relay",Vector2(-705,1187))
	await snap("park",Vector2(361,797))
	await snap("station",Vector2(-2210,2876))
	await snap("fire",Vector2(-2210,1018))
	await snap("apartments",Vector2(-1242,-31))
	await snap("airport",Vector2(1977,-2210))
	await snap("port",Vector2(1982,1112))
	await snap("tech",Vector2(-393,-2194))
	await snap("hotel",Vector2(1811,2062))
	await snap("radio",Vector2(-330,601),"city")
	app.queue_free()
	await process_frame
	quit()
