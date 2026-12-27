extends SceneTree
## Capture actual simulation frames. Only the initial placement and cooldown
## are fixed. Trigger with --script res://tests/rift_effects.gd [-- --reel].
var app
var reel=false
var image_id=0
var failed=0
var count=0
var folder="user://attack_review/"
func _initialize(): call_deferred("run")

func prepare(i,skin):
	app.rift_skin=skin
	app.sim.s.player=Vector2(0,300)
	app.preview_enemy(i)
	var w=app.sim
	w.s.field.weather=0
	w.s.field.inside=-1
	w.s.field.riding=-1
	w.s.field.exposure=0.
	w.s.hunger=100.
	w.s.field.rift_lab=true
	w.crowd.units.resize(1)
	var u=w.crowd.units[0]
	var spacing=75. if i<6 else (209. if i in [9,10,13,14] else 258.)
	u.p=w.s.player+w.ground(Vector2(spacing,-12))
	u.dir=u.p.direction_to(w.s.player)
	if i>=6: u.ability=.32
	else: u.cd=.38
	app.point(Vector2(867,342))
	app.view.marks.clear()
	app.view.fragments.clear()

func run():
	reel="--reel" in OS.get_cmdline_user_args()
	if reel: folder="user://attack_reel/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.load_sample("tiers")
	await RenderingServer.frame_post_draw
	var list=range(29)
	if reel: list=[20,1,8,11,13,15,17,23,25,26,24]
	for slot in list:
		var i=20 if slot>=27 else slot
		var skin=slot-26 if slot>=27 else 0
		prepare(i,skin)
		var fx=app.view.invader_fx
		var impacts=0
		var last=-1
		var first=-1
		for step in 134:
			app.step(2)
			var track=fx.melee if i<6 else fx.impacts
			app.view.queue_redraw()
			app.queue_redraw()
			await RenderingServer.frame_post_draw
			if not track.is_empty() and track.back().age<=.034:
				if first==-1: first=step
				last=step
				impacts+=1
			if reel:
				root.get_texture().get_image().save_jpg(folder+"frame_%05d.jpg"%image_id,.96)
				image_id+=1
			elif last>=0 and step==last+2:
				root.get_texture().get_image().save_png(folder+"%02d_%d.png"%[slot,impacts])
			if first>=0 and step-first>({10:44,13:59,15:46,16:40,18:35,19:37,20:36,21:35,22:49,23:41,24:49,25:56,26:45}.get(i,22)): break
		if first==-1:
			failed+=1
			push_error("No effect for slot "+str(slot))
		print("ATTACK ",slot," impacts=",impacts," first=",first)
		count+=1
	var fx=app.view.invader_fx
	fx.reset()
	for k in 500: fx.emit(0,Vector2.ZERO,Vector2.RIGHT,0,{})
	if fx.melee.size()!=fx.MAX_MELEE: failed+=1
	fx.advance(.3,true,false)
	if fx.melee.is_empty(): failed+=1
	fx.advance(.3,false,false)
	if not fx.melee.is_empty(): failed+=1
	print("VFX checks=",count," failures=",failed," movie frames=",image_id)
	quit(1 if failed else 0)

