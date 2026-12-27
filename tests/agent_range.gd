extends SceneTree
const Game=preload("res://coop/game.gd")
const R=preload("res://hero/roster.gd")
var app
var output:=""
var checks:=0
var failed:=0
func _initialize():
	if not OS.get_cmdline_user_args().is_empty():output=OS.get_cmdline_user_args()[0].get_basename()
	call_deferred("run")
func check(ok:bool,why:String):
	checks+=1
	if not ok:
		push_error(why)
		failed+=1
func snap(key:=""):
	for j in 3:
		app.queue_redraw()
		await RenderingServer.frame_post_draw
	if key!="" and output!="":root.get_texture().get_image().save_png(output+"_"+key+".png")
func run():
	app=Game.new()
	app.profile_root="user://agent_range_test_"+str(Time.get_ticks_usec())+"/profiles"
	root.add_child(app)
	app.pause_on_focus_loss=false
	app.view.muted=true
	app.set_physics_process(false)
	app.go("home")
	app.open_lab()
	app.action("bench_team")
	var b=app.shooting
	check(b.active_count==6 and b.team_only and b.pages==1,"six simultaneous")
	for t in 49:b.tick()
	for j in 6:
		var lane=b.lanes[j]
		check(lane.game.field.gun().owner==R.IDS[j] and lane.rig.operator_id==R.IDS[j] and lane.rig.uniform,"correct operator")
		check(lane.hit_count>0 and lane.fire_count>0,"real attacks "+R.IDS[j])
	await snap("group")
	for t in 60:b.tick()
	for j in range(2,6):
		var w=b.lanes[j].game
		check(w.s.field.rounds.is_empty() and w.s.ammo==0,"no hidden ammunition "+R.IDS[j])
		check(w.actor().get("instrument",{}).get("secondary",{}).get("id","")==R.IDS[j],"secondary action "+R.IDS[j])
	await snap("secondary")
	for t in 90:b.tick()
	app.action("bench_outfit")
	for j in 6:
		check(not b.lanes[j].rig.uniform,"original")
	await snap("groupbase")
	app.action("bench_outfit")
	app.action("bench_layout",3)
	var c=b.comparison
	check(c.poses.size()==6,"six poses")
	for g in 7:
		app.action("bench_gait",g)
		for id in R.IDS:
			check(c.poses[id].film.key.ends_with("flat_"+id+"_ops.meshbin"),"correct costume")
			var active=c.poses[id].sheets.filter(func(x):return x!=null).size()
			check(active==(1 if g==0 else 2),"only necessary images")
		for j in 8:
			app.action("bench_turn",1)
			for a in 6:b.tick()
			await snap("gait"+str(g) if j==0 else "")
	app.action("bench_outfit")
	for id in R.IDS:
		check(c.poses[id].film.key.ends_with("flat_"+id+".meshbin"),"original costume")
	app.action("bench_gait",3)
	await snap("base")
	app.action("bench_team")
	check(c.poses.is_empty() and c.sheets==c.classic,"release")
	for k in b.pages:
		app.action("bench_page",1)
		if not c.poses.is_empty():await snap("mixed"+str(k))
	app.action("bench_team")
	# This rendering probe runs with --audio-driver Dummy. Stop a shot
	# exactly at the point of exit, before the clip could finish.
	if DisplayServer.get_name()!="headless":
		app.view.muted=false
		app.range_sound(4)
		check(app.audio._voices.sniper[0].playing,"range report started")
	app.close_lab()
	if app.audio._voices.has("sniper"):
		check(not app.audio._voices.sniper[0].playing,"stop report on exit")
		for j in 8:await process_frame
	check(c.poses.is_empty(),"release on close")
	print("OP_RANGE ",checks," checks ",failed," failures")
	quit(int(failed>0))
