extends SceneTree
## Visual regression for real weapon sockets, action bars and shared skill ink.
const Game=preload("res://coop/game.gd")
const R=preload("res://hero/roster.gd")
const B=preload("res://ballistics.gd")
const World=preload("res://world.gd")
var app
var base:=""
var done:=0
var cells:Image
func _initialize():
	Engine.max_fps=72
	base=OS.get_cmdline_user_args()[0].get_basename()
	call_deferred("run")
func snap(name:String,idx:=-1):
	for _frame in 4:
		app.queue_redraw()
		app.view.queue_redraw()
		await RenderingServer.frame_post_draw
	var img:Image=root.get_texture().get_image()
	img.save_png(base+"_"+name+".png")
	if idx>=0:
		var cell:=img.get_region(Rect2i(304,179,672,386))
		cell.convert(Image.FORMAT_RGBA8)
		cell.resize(504,290,Image.INTERPOLATE_LANCZOS)
		cells.blit_rect(cell,Rect2i(0,0,504,290),Vector2i((idx%3)*504,(idx/3)*290))
	done+=1
func run():
	app=Game.new()
	app.profile_root="user://ink_test_"+str(Time.get_ticks_usec())+"/profiles"
	root.add_child(app)
	app.pause_on_focus_loss=false
	app.view.muted=true
	app.go("home")
	app.action("enter")
	app.action("new")
	app.set_physics_process(false)
	cells=Image.create(1512,580,false,Image.FORMAT_RGBA8)
	var w=app.sim
	for i in 6:
		w.start(221,[0,1,2],[96,17,4,1])
		var s:Dictionary=w.s
		w.crowd.units.clear()
		w.testing=false
		w.s.player=Vector2(0,300)
		s.field.cars=s.field.cars.filter(func(x):return x.p.distance_squared_to(s.player)>345.*345.)
		for crate in s.boxes:
			if crate.p.distance_squared_to(s.player)<285.*285.:crate.used=true
		app.view.ink.reset()
		app.view.fragments.clear()
		app.view.marks.clear()
		app.view.hit_timer=0.
		app.view.rig.last_time=-1.
		s.time=8.
		s.tick=480
		s.face=-PI*.25
		var id:String=R.IDS[i]
		R.issue(w,R.chosen(id,true))
		var target:Dictionary={}
		for j in 5:
			var pos:Vector2=s.player+Vector2.from_angle(s.face-.62+j*.31)*((106.+j%2*19.) if i==3 else (187.+j%2*42.))
			w.rift.spawn(w,pos,(j+1)%5,false)
			var u=w.crowd.units.back()
			u.hp=565.
			u.max_hp=u.hp
			u.dir=pos.direction_to(s.player)
			if j==2:target=u
		if i==2:
			w.field.recruit(s.player+Vector2(-122,72))
			s.field.members[0].hp=35.
			s.hp=58.
		if i==3:
			s.field.clip[0]=1
			w.field.add_car(1,s.player+Vector2(-105,94))
			s.field.cars.back().hp=35.
		app.view.animate(.01)
		await snap(id+"_ready")
		var found:=false
		for button in app.buttons:
			if button[1]=="agent_cast":
				app.action("agent_cast")
				found=true
				break
		if not found or w.actor().duty.cast<0:push_error("missing HUD cast "+id)
		s.time+=[.91,.19,.37,.34,.48,.44][i]
		s.tick=roundi(s.time*60.)
		if i==0:s.player-=Vector2(109,-102)
		if i==4:w.field.special()
		app.view.animate(.016)
		await snap(id,i)
		w.field.shot(w.iso(target.p-s.player),false)
		for q in s.field.rounds:
			q.p=q.start+q.dir*159.
			q.length=159.
			q.age=.034
		s.time+=[.034,.034,.133,.171,.21,.184][i]
		app.view.animate(.016)
		if i==4:
			await snap(id+"_command")
			s.time+=.487
			w.field.Instruments.step(w)
			s.time+=.139
			app.view.animate(.016)
		await snap(id+"_fire")
		if i>=2:
			s.time+=.66
			if i!=4 and not w.field.special():push_error("Z action failed "+id)
			if i==4:
				s.field.special=0.
				w.field.special()
			s.time+=.158
			app.view.animate(.016)
			await snap(id+"_alt")
	cells.save_png(base+"_contact.png")
	print("ACTION GALLERY ",done," frames")
	quit()

