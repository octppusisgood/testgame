extends SceneTree
const Driver=preload("res://tests/field_driver.gd")
const Rack=preload("res://hero/armory.gd")
var checks:=0
var errors:=0
var app
var rig
func check(val:bool,label:String):
	checks+=1
	if not val:
		errors+=1
		if errors<9:push_error(label)
func settle():
	app.view.queue_redraw()
	await process_frame
	await process_frame
func _initialize():call_deferred("run")
func run():
	app=Driver.new()
	root.add_child(app)
	app.combat_demo()
	var w=app.sim
	var s=w.s
	var d=s.field
	rig=app.view.rig
	check(app.live_play() and app.view.use_rig and app.profile_root.begins_with("user://combat_demo_54/"),"separate training")
	w.crowd.units.clear()
	d.freeze=true
	w.blocks.clear()
	d.cars.clear()
	var pt:Vector2=s.player+w.ground(Vector2(161,13))
	w.crowd.spawn(pt,0,false)
	var u:Dictionary=w.crowd.units[0]
	u.hp=100000.
	await settle()
	var r=app.view.reticle
	check(r.count==1,"drawn frame")
	if r.count==0:quit(1);return
	var rect:Rect2=r.frames[0].dst
	var click:=Vector2.ZERO
	for y in 62:
		if click!=Vector2.ZERO:break
		for x in 62:
			var p:=rect.position+rect.size*Vector2(x,y)/62.
			if not r.pick(p).is_empty():click=p;break
	check(click!=Vector2.ZERO and r.pick(rect.position).is_empty(),"opaque edge")
	app.mouse(MOUSE_BUTTON_RIGHT,true,click)
	app.step(4)
	check(w.look.is_zero_approx() and not s.aiming,"no zoom")
	app.mouse(MOUSE_BUTTON_RIGHT,false,click)
	for id in Rack.keys():
		if id=="rpg":continue
		var i:int=w.cfg.index.weapons[id]
		# Ballistic assistance applies to shots. Verify the contact and
		# ground-based implements below at the appropriate range.
		if w.field.is_tool(i):continue
		w.field.equip(i)
		s.ammo=w.mag()
		s.cd=0.
		d.rounds.clear()
		var before:float=u.hp
		app.mouse(MOUSE_BUTTON_LEFT,true,click)
		app.step()
		app.mouse(MOUSE_BUTTON_LEFT,false,click)
		var assisted=0
		for q in d.rounds:
			if q.get("assist_id")==u.uid:assisted+=1
		check(assisted==1 and rig.weapon.key==id and w.look.is_zero_approx(),"corrected "+id)
		if id=="ink_moth":check(w.field.bonus(i,"spread")<0.,"precise trigger")
		app.step(19)
		check(u.hp<before,"impact "+id)
		check(app.view.kick.is_zero_approx(),"steady camera")
		if id=="ink_moth":check(w.field.bonus(i,"spread")<0.,"focus after shot")
	for id in Rack.keys():
		var i:int=w.cfg.index.weapons[id]
		if not w.field.is_tool(i):continue
		w.field.equip(i)
		s.cd=0.
		d.rounds.clear()
		u.p=s.player+w.ground(Vector2(100,0))
		app.step(2)
		await settle()
		var center:Vector2=r.frames[0].dst.get_center()
		var before:float=u.hp
		app.mouse(MOUSE_BUTTON_LEFT,true,center)
		app.step()
		app.mouse(MOUSE_BUTTON_LEFT,false,center)
		app.step(35)
		check(w.actor().get("agent_id","")==w.cfg.guns[i].owner and rig.operator_id==w.cfg.guns[i].owner,"all weapons sandbox owner "+id)
		check(d.rounds.is_empty() and rig.weapon.key==id and w.look.is_zero_approx(),"tool pose "+id)
		check(u.hp<before and app.view.kick.is_zero_approx(),"tool impact "+id)
	print("VIEWPORT ",rect," edge ",click)
	d.freeze=false
	w.crowd.units.clear()
	w.field.equip(1)
	d.rounds.clear()
	s.ammo=10
	app.pressed_keys=[KEY_R,KEY_D]
	app.step(13)
	app.pressed_keys.clear()
	check(rig.actions.gun=="reload" and s.vel.length()>0.,"reload in motion")
	app.step(100)
	check(w.field.dodge(Vector2.RIGHT),"roll accepted")
	var inverted=false
	for j in 26:
		app.step()
		if rig.poses[rig.ids.head].origin.y<rig.poses[rig.ids.hip].origin.y:inverted=true
		for pose in rig.poses.values():check(pose.is_finite() and absf(pose.basis.determinant()-1.)<.002,"bone transform")
	check(inverted and d.dash<=0.,"roll and recover")
	d.safe=false
	s.hp=80.
	s.hurt=0.
	w.hurt(7.)
	app.step(6)
	check(rig.actions.hit>.5,"hurt")
	app.step(24)
	w.item(3)
	app.step(21)
	check(rig.actions.props.kit.visible,"medkit")
	s.hunger=40.
	w.item(2)
	app.step(19)
	check(rig.actions.props.meal.visible,"food")
	app.step(40)
	w.add_box(s.player,"cache",w.Catalog.goods(w.cfg,[4,0,0,0]))
	w.interact()
	app.step(14)
	check(rig.actions.pickup>.5,"pickup")
	w.field.add_car(0,s.player+Vector2.RIGHT*68)
	check(w.field.board(0),"enter")
	app.step(7)
	check(rig.actions.seat_visible and rig.actions.entering and d.riding>=0,"enter pose")
	app.step(26)
	check(not rig.actions.seat_visible,"driver disappears")
	w.field.vehicle(0)
	app.step(9)
	check(d.riding<0 and rig.actions.seat_visible and not rig.actions.entering,"exit pose")
	app.step(22)
	for idx in [6,8]:
		w.field.equip(idx)
		app.step()
		check(not rig.pieces.weapon.get_parent().visible,"no fallback SMG")
	app.press_key(KEY_F6)
	check(not app.view.use_rig,"2D fallback")
	app.press_key(KEY_F6)
	check(app.view.use_rig,"3D restored")
	s.hp=0
	app.step(2)
	check(app.page=="fallen" and app.db.data.pending.outcome=="dead" and app.db.data.active.is_empty(),"sealed")
	var tick:int=s.tick
	app.step(71)
	check(s.tick==tick and rig.poses[rig.ids.head].origin.y<.35,"fall without extra turns")
	app.step(19)
	check(app.page=="result" and not app.view.visible,"finish")
	print("LIVE54 checks=",checks," errors=",errors)
	quit(1 if errors else 0)

