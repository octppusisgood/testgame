extends SceneTree
## Real fixed-tick game capture. Input through the normal field controls; a
## chapter caption replaces the HUD during this guided QA walk-through.
class Film extends "res://tests/field_driver.gd":
	var title=""
	var sub=""
	var elapsed=0
	func hud():
		field_ui.prepare()
		var x=28
		var y=609
		rect(x,y,424,83,Color("081925eb"))
		rect(x,y,4,83,MINT)
		txt(x+21,y+35,title,23,Color("fff4da"),true)
		txt(x+21,y+64,sub,15,Color("a7dad9"))
		rect(x+4,y+80,420*clampf(elapsed/1920.,0.,1.),3,MINT)
		if mouse_held(MOUSE_BUTTON_LEFT):
			draw_arc(cursor_pos,8,0,TAU,22,Color("ffffe8cf"),1.6,true)
			draw_circle(cursor_pos,2,GOLD)
var app
var w
var t=-1
var stills=false
func _initialize():
	call_deferred("start")
func start():
	app=Film.new()
	root.add_child(app)
	app.set_process(false)
	app.action("city_demo")
	stills=OS.get_cmdline_user_args().has("--stills")
	app.view.muted=stills
	app.field_ui.collapsed=true
	w=app.sim
	w.s.field.endless=true
	w.field.equip(5)
	app.point(Vector2(847,347))
	w.s.field.weather=0
func scene(stop:int,title:String,sub:String):
	app.pressed_keys=[]
	app.pressed_mouse=[]
	app.tour.visit(app,stop)
	app.title=title
	app.sub=sub
	app.point(Vector2(848,330))
	app.view.shake=0.
	w.s.cd=0.
	w.s.field.rounds.clear()
	w.look=Vector2(0,-107.) if app.tour.closest(w)>=0 else Vector2.ZERO
func press(index:int):
	app.tour.change_state(app,index)
func wave(p:Vector2,number:int):
	for j in number:
		var spawn=w.walkable(p+Vector2((j%3-1)*59,(j/3)*56))
		w.crowd.spawn(spawn,j%2,false)
		w.crowd.units.back().alert=50.
func photo(n):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://film_%d.png"%n)
func _process(_delta):
	if not app or not w: return false
	t+=1
	app.elapsed=t
	app.pressed_keys=[]
	if t==0:
		scene(1,"01    市立医院","实体掩体    /    医护人员    /    河畔街区")
		app.Cases.place(w,Vector2(473,156))
		w.field.equip(5)
	if t==86:
		app.title="02    掩体破坏"
		app.mouse(MOUSE_BUTTON_LEFT,true,w.screen(w.scenery[2].p)-w.aim_offset)
	if t>=86 and t<320:
		var hp=w.scenery[2].house.hp
		app.point(w.screen(w.scenery[2].p)-w.aim_offset)
		app.sub="重机枪    /    "+app.tour.Damage.describe(w.scenery[2].house)+"    /    耐久  %d"%hp
		if hp<=0 and app.mouse_held(MOUSE_BUTTON_LEFT):
			app.mouse(MOUSE_BUTTON_LEFT,false,Vector2(880,330))
			print("STRUCTURE_DOWN ",t)
	if t==320: app.mouse(MOUSE_BUTTON_LEFT,false,Vector2(880,330))
	if t>=335 and t<407:
		app.sub="废墟可通行    /    原有掩体失效"
		app.pressed_keys=[KEY_D,KEY_W]
	if t==408:
		scene(2,"03    中央警察局","I   占领据点    /    归属与受损分别显示")
		press(5)
	if t==488: w.field.damage_house(w.scenery[5].house,564.)
	if t==570:
		scene(3,"04    中央大桥","跨河驾驶    /    双岸步道与应急通道")
		app.Cases.place(w,Vector2(460,288))
		app.action("give_car",5)
		w.look=Vector2.ZERO
	if t>=585 and t<729: app.pressed_keys=[KEY_D,KEY_S]
	if t==747:
		scene(5,"05    空港警戒","驻军支援    /    近距离交火")
		w.field.equip(1)
		w.s.supply=300
		wave(Vector2(1860,-2330),6)
	if t>=796 and t<930:
		var dist=99999.
		var goal=Vector2(852,342)
		for u in w.crowd.units:
			if u.hp>0 and w.s.player.distance_to(u.p)<dist:
				dist=w.s.player.distance_to(u.p)
				goal=w.screen(u.p)-w.aim_offset
		app.point(goal)
		if not app.mouse_held(MOUSE_BUTTON_LEFT) and dist<99999: app.mouse(MOUSE_BUTTON_LEFT,true,goal)
		if dist>=99999: app.mouse(MOUSE_BUTTON_LEFT,false,goal)
	if t==930:
		app.mouse(MOUSE_BUTTON_LEFT,false,Vector2(840,350))
		w.crowd.units.clear()
		scene(7,"06    松岭山庄","沿山路离开市区    /    林区救援")
	if t>=955 and t<1032: app.pressed_keys=[KEY_A]
	if t==1060: scene(8,"07    松岭观景道","林间高差    /    山顶中继站")
	if t>=1084 and t<1168: app.pressed_keys=[KEY_W,KEY_D]
	if t==1180: scene(9,"08    月牙湾","海滨救生站    /    浅滩和防波堤")
	if t>=1200 and t<1275: app.pressed_keys=[KEY_D,KEY_S]
	if t==1310: scene(13,"09    渔港栈道","从岸边走向栈桥尽头    /    水陆分界")
	if t>=1320 and t<1394: app.pressed_keys=[KEY_A,KEY_S]
	if t==1440:
		scene(11,"10    白礁灯塔","入海口    /    昼夜交替")
	if t==1531: app.press_key(KEY_END)
	if t==1610:
		app.press_key(KEY_END)
		scene(0,"11    城市救援","六种职业    /    受击、倒地和还击")
		app.Cases.place(w,Vector2(0,300))
		w.interact()
		w.look=Vector2.ZERO
		app.view.scale=Vector2(2.5,2.5)
		app.view.position=Vector2(790,432)-Vector2(755,405)*2.5
		app.point(Vector2(380,238))
	if t>=1610 and (t-1610)%50==0:
		var role=mini(5,int((t-1610)/50))
		var step=[2,5,3,1,5,5][role]
		w.civilians.preview(w,step,role)
		if role==5: w.civilians.showcase.heading=Vector2(1.,.24).normalized()
		app.sub=app.tour.ROLES[role]+"    /    "+w.civilians.STAGES[step]
	app.step()
	if t%60==0: print("CITYFILM ",t," ",w.s.player," ",w.s.field.riding," ",w.s.outcome)
	if stills and t in [50,189,265,380,454,533,673,817,964,1100,1234,1378,1450,1560,1620,1680,1720,1820,1870]: photo(t)
	if t==1919: print("CITY_FINAL ",w.s.tick," ",w.s.kills)
	return t>=1919
