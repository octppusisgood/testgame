extends "res://tests/audit_base.gd"
## No user profile, files, graphics window, or global RNG. Exercise the city
## service independently and, when mounted, the normal E interaction path.
const World=preload("res://world.gd")
const Civilians=preload("res://city/civilians.gd")
const DT:=1./60.
var failed:=0
var count:=0

func expect(ok:bool,label:String):
	count+=1
	if not ok:
		failed+=1
		printerr("FAILED ",label)

func scene():
	var w=World.new()
	w.start(51,[],[0,0,0,0])
	w.crowd.units.clear()
	w.s.nests.clear()
	return w

func advance_npc(w,c,n:int):
	for k in n:
		w.s.tick+=1
		w.s.time=w.s.tick*DT
		c.tick(w,DT)

func patrol(i:int):
	var w=scene()
	var c=Civilians.new()
	var point:Vector2=Civilians.ENCOUNTER[i]
	var path:Array=Civilians.ROUTES[i]
	w.s.player=w.walkable(point+Vector2(300,-207 if i==2 else 270))
	var rng_before=w.rng.state
	advance_npc(w,c,1)
	var e:Dictionary=w.s.field.citizens[i]
	var nodes={}
	var valid:=true
	var prev:Vector2=point
	for frame in 2400:
		advance_npc(w,c,1)
		nodes[e.to]=true
		if w.blocked(e.p,18.) or e.p.distance_to(prev)>4.: valid=false
		prev=e.p
	expect(valid,"no clipping on route "+str(i))
	expect(nodes.size()==path.size(),"completed footpath "+str(i)+" visited "+str(nodes.keys()))
	expect(rng_before==w.rng.state,"patrol does not perturb loot "+str(i))
	w.s.player=Vector2(2780,-2770)
	var old=e.duplicate(true)
	advance_npc(w,c,132)
	expect(old==e and not c.visible_people(w).has(e),"offscreen standby "+str(i))
	w.s.player=e.p+Vector2(23,31)
	advance_npc(w,c,60)
	expect(prev==e.p and not e.moving,"pause for conversation "+str(i))
	expect(is_same(c.nearest(w),e),"correct nearby encounter "+str(i))
	w.s.field.riding=0
	expect(c.nearest(w).is_empty(),"cannot grab from car "+str(i))
	w.s.field.riding=-1
	w.s.field.inside=0
	expect(c.nearest(w).is_empty(),"cannot grab from building "+str(i))
	w.s.field.inside=-1
	expect(c.rescue(w,e),"recruit "+str(i))
	expect(w.s.workers+w.s.guards==1 and w.s.rescued==1 and w.s.field.members.size()==1,"worker counters "+str(i))
	var m=w.s.field.members.back()
	expect(m.name==Civilians.NAMES[i] and m.citizen==i and m.job==(1 if i>=4 else 2),"joined with identity "+str(i))
	expect(c.nearest(w).is_empty() and not c.visible_people(w).has(e),"no duplicate body "+str(i))
	expect(not c.rescue(w,e) and w.s.workers+w.s.guards==1 and w.s.rescued==1,"cannot rescue twice "+str(i))
	var saved=w.snapshot()
	var restored=World.new()
	restored.restore(saved)
	advance_npc(restored,c,12)
	expect(restored.s.field.citizens[i].used and restored.s.field.members[0].name==m.name,"save/restore "+str(i))
	expect(not c.rescue(restored,e) and restored.s.field.members.size()==1,"stale reference "+str(i))
	restored.s.field.members[0].hp=0
	advance_npc(restored,c,30)
	expect(c.nearest(restored).is_empty(),"lost member does not respawn "+str(i))

func danger(i:int):
	var c=Civilians.new()
	var w=scene()
	var point:Vector2=Civilians.ENCOUNTER[i]
	var next:Vector2=Civilians.ROUTES[i][1]
	w.s.player=w.walkable(point+Vector2(300,-207 if i==2 else 270))
	var monster=point.move_toward(next,53.)
	w.crowd.spawn(monster,0,false)
	advance_npc(w,c,16)
	var e:Dictionary=w.s.field.citizens[i]
	expect(e.alarm>0 and e.moving,"fleeing "+str(i))
	expect(e.p.distance_to(monster)>point.distance_to(monster)+14.,"moved away from threat "+str(i))
	w.crowd.units.clear()
	advance_npc(w,c,115)
	expect(e.alarm==0. and not w.blocked(e.p,18.),"resumed patrol "+str(i))

func legacy_and_inputs():
	var w=scene()
	var c=Civilians.new()
	var legacy=w.snapshot()
	legacy.state.field.erase("citizens")
	w.restore(legacy)
	w.testing=true
	w.s.player=Civilians.ENCOUNTER[0]+Vector2(25,33)
	advance_npc(w,c,7)
	expect(c.nearest(w).is_empty() and c.visible_people(w).is_empty(),"range isolation")
	w.s.field.city_demo=true
	advance_npc(w,c,8)
	expect(not c.nearest(w).is_empty(),"city tour opt-in")
	var point:Vector2=w.s.player
	w.add_box(point,"crate",[1,0,0,0])
	expect(w.nearest().kind=="crate","priority to existing loot")
	w.interact()
	expect(w.nearest().get("citizen",-1)==0,"normal E action selects encounter")
	w.interact()
	w.interact()
	expect(w.s.rescued==1 and w.s.field.members.size()==1,"normal E action rescues once")
	legacy=w.snapshot()
	legacy.state.field.erase("citizens")
	w.restore(legacy)
	for k in 8: w.advance(DT,{})
	expect(w.s.field.citizens[0].used and w.nearest().is_empty(),"active hook, restored legacy identity")

func injury(i:int):
	var w=scene()
	var c=w.civilians
	w.s.player=Civilians.ENCOUNTER[i]+Vector2(27,30)
	w.s.boxes.clear()
	advance_npc(w,c,1)
	var e=w.s.field.citizens[i]
	expect(c.hit(w,e,42.,e.p+Vector2(18,3)) and c.stage(w,e)==1,"hit reaction "+str(i))
	advance_npc(w,c,30)
	expect(c.stage(w,e)==2 and e.hp==58.,"wounded "+str(i))
	c.hit(w,e,72.,e.p+Vector2(18,3))
	expect(c.stage(w,e)==3 and e.hp==0. and c.nearest(w)==e,"fallen "+str(i))
	var fallen=w.snapshot()
	w.actor().bag[3]=0
	w.interact()
	expect(e.hp==0 and not e.used and w.s.field.members.is_empty(),"no free aid "+str(i))
	w.actor().bag[3]=1
	w.interact()
	expect(e.used and w.actor().bag[3]==0 and w.s.rescued==1,"assisted recruitment "+str(i))
	var m=w.s.field.members.back()
	expect(m.hp==40. and not c.hit(w,m,150.),"aid grace period "+str(i))
	advance_npc(w,c,122)
	m.gun=3
	m.vest=80
	c.hit(w,m,170.)
	expect(c.stage(w,m)==3 and w.s.workers+w.s.guards==0 and m.gun==3,"fallen crew keep gear "+str(i))
	w.actor().bag[3]=1
	w.interact()
	expect(w.actor().bag[3]==0 and w.s.workers+w.s.guards==1 and w.s.rescued==1 and m.hp==40.,"revival without duplicate worker "+str(i))
	advance_npc(w,c,122)
	c.hit(w,m,120.)
	advance_npc(w,c,575)
	w.restore(w.snapshot())
	w.s.player=Vector2(3220,2240)
	m=w.s.field.members[0]
	advance_npc(w,c,330)
	expect(c.stage(w,m)==4 and m.dead and m.hp==0. and w.s.drops.size()==1,"offscreen death "+str(i))
	w.restore(w.snapshot())
	w.s.player=w.s.field.members[0].p
	advance_npc(w,c,75)
	expect(w.s.drops.size()==1 and w.s.drops[0].handoff==3 and w.s.drops[0].armor==80,"one-time drop after reload "+str(i))
	w.restore(fallen)
	e=w.s.field.citizens[i]
	advance_npc(w,c,913)
	w.actor().bag[3]=1
	w.interact()
	expect(e.dead and c.nearest(w).is_empty() and w.s.field.members.size()==0 and w.actor().bag[3]==1,"dead civilians no longer recruitable "+str(i))

func contact(i:int):
	var w=scene()
	var c=w.civilians
	var point:Vector2=Civilians.ENCOUNTER[i]
	w.s.player=w.walkable(point+Vector2(240,-35))
	w.crowd.spawn(point+Vector2(18,10),0,false)
	advance_npc(w,c,1)
	var e=w.s.field.citizens[i]
	expect(e.hp<100. and c.stage(w,e)==1,"actual enemy contact "+str(i))
	w.crowd.units.clear()
	advance_npc(w,c,60)
	w.crowd.spawn(e.p+Vector2(115,28),0,false)
	advance_npc(w,c,16)
	expect((w.crowd.units[0].hp<42.)==(i in [1,4,5]),"only armed NPCs return fire "+str(i))

func original_members():
	var w=scene()
	w.s.boxes.clear()
	w.field.recruit(Vector2(29,302))
	var m=w.s.field.members[0]
	m.gun=1
	w.crowd.spawn(m.p+Vector2(20,0),0,false)
	w.crowd.units[0].damage=107.
	for i in 20: w.advance(DT,{})
	expect(m.hp==0. and w.civilians.stage(w,m)==3,"legacy worker contact")
	w.actor().bag[3]=1
	w.interact()
	expect(m.hp==40. and w.s.rescued==1 and w.s.workers==1,"legacy member revived")
	w.civilians.shoot(w,m,m.p+Vector2(50,0))
	expect(w.civilians.stage(w,m)==5 and m.shot_origin==m.p,"crew aim event")
	var saved=w.snapshot()
	w.s.field.qa=true
	for i in Civilians.ROUTES.size():
		for stage in Civilians.STAGES.size():
			w.civilians.preview(w,stage,i)
			expect(w.civilians.stage(w,w.civilians.showcase)==stage and w.civilians.showcase.citizen==i,"preview role %d state %d"%[i,stage])
	w.civilians.preview(w,-1)
	w.s.field.qa=saved.state.field.qa
	expect(w.civilians.showcase.is_empty() and saved==w.snapshot(),"preview must not change save state")

func same_name_rescue():
	var w=scene()
	w.s.boxes.clear()
	w.s.buildings.append({"p":w.s.player+Vector2(37,0),"hp":150.,"kind":"core"})
	w.field.recruit(w.s.player+Vector2(83,0))
	w.field.recruit(w.s.player+Vector2(49,0))
	var a=w.s.field.members[0]
	var b=w.s.field.members[1]
	a.name="林苒"
	b.name="林苒"
	a.citizen=0
	b.citizen=0
	w.field.order([0,1],2,w.s.player)
	w.civilians.hit(w,a,a.hp+10.)
	w.civilians.hit(w,b,b.hp+10.)
	w.actor().bag[3]=3
	expect(is_same(w.nearest(),b),"nearest same-name ally takes precedence over camp controls")
	w.interact()
	expect(a.hp==0 and b.hp==40. and w.s.workers==1,"aid only the closest identical ally")
	w.interact()
	w.interact()
	expect(a.hp==40. and b.hp==40. and w.actor().bag[3]==1 and w.s.rescued==2,"two aids, exactly two kits, no duplicate recruitment")

class Poster extends "res://painter.gd":
	var angles:=false
	func tag(_at:Vector2,_msg:String,_tint:Color,_ratio:float=-1,_important:=false):
		pass
	func _draw():
		draw_rect(Rect2(0,0,1280,720),Color("101c2a"))
		if OS.get_cmdline_user_args().has("--close"):
			game.art_scale=2.4
			for i in 4:
				game.civilians.preview(game,5,i)
				var e=game.civilians.showcase
				for direction in 2:
					e.heading=Vector2.from_angle((direction-1)*PI*.25)
					game.civilians.draw(self,e,Vector2(136+i*314,332+direction*344))
			return
		var labels=["正常","受击","受伤","倒地","死亡","攻击"]
		if angles: labels=["东","东南","南","西南","西","西北","北","东北"]
		var cols:int=labels.size()
		var cell:=1144./cols
		txt(Vector2(24,31),"河湾城   /   NPC",17,Color("ffd78c"))
		for j in cols:
			var x:=128.+(j+.5)*cell
			txt(Vector2(x-19,31),labels[j],17,Color("c8f6f3"))
		for i in 6:
			var y:=48.+111.*i
			draw_rect(Rect2(13,y,1254,108),Color("2c4151") if i%2 else Color("365062"))
			txt(Vector2(28,y+50.),Civilians.ROLES[i],18,Color.WHITE)
			txt(Vector2(28,y+76.),Civilians.NAMES[i],15,Color("88d6cb"))
			for j in cols:
				game.civilians.preview(game,5 if angles else j,i)
				var e=game.civilians.showcase
				if angles: e.heading=Vector2.from_angle((j-1)*PI*.25)
				var x:=128.+(j+.5)*cell
				var py:=y+92. if j!=4 or angles else y+72.
				draw_rect(Rect2(x-cell*.5,y,1.,108),Color("86c4d526"))
				game.civilians.draw(self,e,Vector2(x,py))

func gallery():
	var v=Poster.new()
	var w=scene()
	w.s.field.qa=true
	w.s.time=.073
	w.art_scale=.725
	v.angles=OS.get_cmdline_user_args().has("--angles")
	v.game=w
	root.add_child(v)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var path="user://npc_angles.png" if v.angles else "user://npc_states.png"
	if OS.get_cmdline_user_args().has("--close"): path="user://npc_close.png"
	var err=img.save_png(path)
	print("NPC VISUAL ",ProjectSettings.globalize_path(path)," ",err)
	v.queue_free()
	await get_tree().process_frame
	quit(0 if err==OK else 1)

func keyboard_rescue():
	var app=preload("res://tests/field_driver.gd").new()
	root.add_child(app)
	app.set_physics_process(false)
	app.set_process(false)
	app.load_sample("loop")
	var w=app.sim
	w.s.boxes.clear()
	w.crowd.units.clear()
	w.s.field.city_demo=true
	w.s.player=Vector2(372,107)
	w.actor().bag[3]=1
	w.field.recruit(Vector2(378,129))
	var worker=w.s.field.members.back()
	w.civilians.hit(w,worker,120.)
	app.step(3)
	expect(w.civilians.stage(w,worker)==3,"keyboard setup")
	app.press_key(KEY_E)
	expect(worker.hp==40. and w.actor().bag[3]==0,"E treats the old member")
	expect(w.s.rescued==1 and w.s.workers==1 and app.page=="play","no duplicate, no unwanted house overlay")
	app.queue_free()
	await get_tree().process_frame
	print("CIVILIAN INPUT ",count-failed,"/",count)
	quit(1 if failed else 0)

func _initialize():
	if OS.get_cmdline_user_args().has("--keys"):
		call_deferred("keyboard_rescue")
		return
	if OS.get_cmdline_user_args().has("--gallery"):
		call_deferred("gallery")
		return
	for i in Civilians.ROUTES.size():
		patrol(i)
		danger(i)
		injury(i)
		contact(i)
	original_members()
	same_name_rescue()
	legacy_and_inputs()
	print("CIVILIANS ",count-failed,"/",count)
	quit(1 if failed else 0)
