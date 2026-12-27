extends RefCounted
## Non-visual checks exercise the real check.gd event handlers and the 60 Hz simulation.
const Driver=preload("res://tests/field_driver.gd")
const WORLD=Vector2(774,320)
const CARD=Vector2(318,616)
var app
var ui
var audit
func ok(pass_test:bool,label:String):
	audit.check(pass_test,"HUD "+label)
func run(host):
	audit=host
	var before=host.total
	var failures=host.failed
	app=Driver.new()
	audit.root.add_child(app)
	ui=app.field_ui
	app.load_sample("base")
	overlays()
	builder()
	controls()
	transitions()
	transactions()
	app.queue_free()
	print("R3 UI checks ",host.total-before," failures ",host.failed-failures)

func overlays():
	var w=app.sim
	var panels={KEY_N:"build",KEY_X:"camp",KEY_K:"arms",KEY_B:"pack",KEY_C:"industry",KEY_J:"crew",KEY_I:"house",KEY_U:"skill",KEY_L:"garage",KEY_TAB:"map",KEY_F7:"mut",KEY_F8:"city",KEY_T:"pad"}
	app.go("play")
	app.point(WORLD)
	for code in panels:
		var title=panels[code]
		app.press_key(code)
		ok(app.page==title and app.live_play(),title+" toggle")
		var t=w.s.tick
		var start=w.s.player
		app.pressed_keys=[KEY_D]
		app.step(7)
		ok(w.s.tick==t+7 and w.s.player.distance_to(start)>2.,title+" simulation and movement")
		app.pressed_keys=[]
		var widget=Vector2(972,212) if title not in ["camp","build"] else CARD
		ok(ui.over(widget) and not ui.over(WORLD),title+" world and UI independent")
		app.mouse(MOUSE_BUTTON_LEFT,true,widget)
		ok(not app.controls().fire,title+" capture pointer")
		app.point(WORLD)
		ok(not app.controls().fire,title+" no stray shot while dragging")
		app.mouse(MOUSE_BUTTON_LEFT,false,WORLD)
		app.mouse(MOUSE_BUTTON_LEFT,true,WORLD)
		ok(app.controls().fire,title+" allow firing")
		app.mouse(MOUSE_BUTTON_LEFT,false,WORLD)
		app.press_key(code)
		ok(app.page=="play",title+" close")
	app.step()
	app.mouse(MOUSE_BUTTON_LEFT,true,WORLD)
	app.press_key(KEY_SPACE)
	app.press_key(KEY_B)
	var carried=app.controls()
	ok(carried.fire and carried.jump,"hotkey preserves held fire and pending jump")
	app.press_key(KEY_B)
	ok(app.controls().fire,"held fire survives returning to field")
	app.mouse(MOUSE_BUTTON_LEFT,false,WORLD)
	app.action("compact")
	ok(ui.collapsed and not ui.over(Vector2(613,677)) and ui.over(Vector2(1227,686)),"compact releases former button area")
	app.press_key(KEY_F10)
	ok(not ui.collapsed and ui.over(Vector2(613,677)),"restore full bar")
	app.binds={str(KEY_T):KEY_P,str(KEY_P):KEY_T}
	app.press_key(KEY_P)
	ok(app.page=="pad" and ui.key(KEY_T)=="P","remapped extraction")
	app.press_key(KEY_T)
	ok(app.page=="pause" and ui.key(KEY_P)=="T","remapped pause")
	app.press_key(KEY_T)
	ok(app.page=="pad","pause restores drawer")
	app.press_key(KEY_ESCAPE)
	app.binds={}

func builder():
	app.load_sample("base")
	var w=app.sim
	w.s.field.free=false
	app.press_key(KEY_N)
	ok(ui.section().size()==24 and ui.max_scroll()==15,"all facilities")
	var ids=ui.section().duplicate()
	ids.sort()
	ok(ids==range(w.cfg.builds.size()),"catalog covers every facility exactly once")
	app.click_at(CARD,MOUSE_BUTTON_WHEEL_DOWN)
	ok(ui.offset==2 and app.view.placing==-1,"wheel over strip only scrolls")
	app.action("scroll_by",1)
	ok(ui.offset==5,"page arrow")
	app.mouse(MOUSE_BUTTON_LEFT,true,ui.thumb().get_center())
	app.point(Vector2(1300,233))
	ok(ui.offset==15 and ui.scrolling and ui.over(WORLD) and not app.controls().fire,"drag captured beyond strip")
	app.mouse(MOUSE_BUTTON_LEFT,false,WORLD)
	ok(not ui.scrolling and not ui.over(WORLD),"release outside strip")
	app.click_at(Vector2(270,692))
	ok(ui.offset==0,"click track")
	app.click_at(WORLD,MOUSE_BUTTON_WHEEL_DOWN)
	ok(app.view.placing==0,"cycle selection in world")
	app.click_at(WORLD,MOUSE_BUTTON_WHEEL_UP)
	ok(app.view.placing==21 and ui.offset==15,"wheel wraps and reveals offscreen choice")
	app.click_at(WORLD,MOUSE_BUTTON_RIGHT)
	ok(app.view.placing<0 and app.page=="build","cancel without closing ribbon")
	app.action("build_tab",3)
	ok(ui.section().has(9) and ui.max_scroll()==0,"defense filter")
	app.action("build_tab",0)
	ok(ui.offset==15,"tab remembers scroll position")
	ui.set_offset(0)
	app.action("plan",0)
	var before=w.actor().bag[1]
	var at=Vector2(778,353)
	var loc=w.placement(0,w.s.player+w.ground(at-Vector2(640,390)))
	ok(loc.why=="" and w.core().is_empty() and w.actor().bag[1]==before,"pure preview")
	app.click_at(Vector2(642,391))
	ok(w.core().is_empty() and w.actor().bag[1]==before and app.view.placing==0,"invalid placement has no cost")
	app.click_at(CARD)
	ok(w.core().is_empty(),"blank region consumed")
	app.click_at(at)
	ok(not w.core().is_empty() and w.core().p.is_equal_approx(loc.at) and w.actor().bag[1]==before-4,"same preview and commit")
	ok(app.view.placing==-1 and app.page=="build","single placement leaves catalog open")
	app.action("plan",0)
	app.click_at(at)
	ok(w.s.buildings.size()==1 and w.actor().bag[1]==before-4,"no second core")
	app.press_key(KEY_ESCAPE)
	ok(app.view.placing==-1 and app.page=="build","escape clears blueprint first")
	app.press_key(KEY_ESCAPE)
	ok(app.page=="play","escape closes tray second")
	app.load_sample("snap")
	w=app.sim
	app.press_key(KEY_N)
	app.action("plan",9)
	var anchor=w.s.buildings[1].p
	var point=anchor+Vector2(96,0)
	loc=w.placement(9,point)
	ok(loc.why=="" and loc.snapped and loc.at==anchor+Vector2(87,0),"wall projection")
	app.click_at(w.screen(point))
	ok(w.s.buildings.back().p.is_equal_approx(loc.at) and app.view.placing==9,"wall stays selected after snapping")
	app.click_at(WORLD,MOUSE_BUTTON_RIGHT)
	app.action("plan",1)
	app.pressed_keys=[KEY_SHIFT]
	var count=w.s.buildings.size()
	for i in 30:
		var candidate=w.s.player+Vector2.from_angle(i*TAU/30)*206.
		if w.placement(1,candidate).why=="": app.click_at(w.screen(candidate));break
	ok(w.s.buildings.size()==count+1 and app.view.placing==1,"shift repeat placement")
	app.pressed_keys=[]
	app.action("build_tab",2)
	var b=w.s.buildings[1]
	app.action("remove",1)
	ok(b.hp>0 and ui.confirm_id!="","first click never demolishes")
	ui.tick(3.)
	app.action("remove",1)
	ok(b.hp>0,"expired confirmation")
	app.action("remove",1)
	ok(b.hp==0,"second click commits same facility")

func controls():
	app.load_sample("base")
	var w=app.sim
	app.point(WORLD)
	app.step(2)
	var old=w.s.field.aim
	app.press_key(KEY_B)
	app.mouse(MOUSE_BUTTON_RIGHT,true,Vector2(1110,444))
	app.step(5)
	ok(w.s.field.aim==old and not w.s.aiming and w.look==Vector2.ZERO,"no spin or scope on a widget")
	app.mouse(MOUSE_BUTTON_RIGHT,false,Vector2(1110,444))
	var ammo=w.s.ammo
	app.mouse(MOUSE_BUTTON_LEFT,true,Vector2(1110,444))
	app.step(6)
	app.point(WORLD)
	app.step(6)
	ok(w.s.ammo==ammo,"actual ammo retained on UI drag")
	app.mouse(MOUSE_BUTTON_LEFT,false,WORLD)
	app.mouse(MOUSE_BUTTON_LEFT,true,WORLD)
	app.step(3)
	app.mouse(MOUSE_BUTTON_LEFT,false,WORLD)
	ok(app.page=="pack" and w.s.ammo<ammo,"live-fire under backpack")
	app.pressed_keys=[KEY_R]
	app.step(12)
	ok(w.s["reload"]>0 or w.s.ammo==w.field.mag(),"reload while browsing")
	app.pressed_keys=[]
	app.press_key(KEY_SPACE)
	app.step(4)
	ok(w.s.height>0,"jump with backpack open")
	app.step(60)
	app.press_key(KEY_ALT)
	app.step(2)
	ok(w.s.field.dash>0 and app.page=="pack","dodge with backpack open")
	app.press_key(KEY_TAB)
	var q=Vector2(461,-1240)
	app.click_at(ui.MAP_CENTER+w.iso(q)*ui.MAP_SCALE)
	ok(w.s.field.mark!=null and w.s.field.mark.is_equal_approx(q) and app.page=="map","world marker under compact map")
	var old_pin=w.s.field.mark
	app.click_at(Vector2(895,84))
	ok(w.s.field.mark==old_pin,"no mark outside diamond")
	app.action("clear_pin")
	ok(w.s.field.mark==null,"clear pin")
	app.step(33)
	w.s.field.scopes[w.s.field.weapon]=4
	app.mouse(MOUSE_BUTTON_RIGHT,true,Vector2(10,344))
	app.step(45)
	ok(not w.s.aiming and w.look.is_zero_approx(),"right button leaves the camera fixed")
	app.mouse(MOUSE_BUTTON_RIGHT,false,WORLD)
	app.press_key(KEY_N)
	app.action("plan",0)
	ammo=w.s.ammo
	var desired=Vector2(538,390)
	var projected=w.placement(0,w.s.player+w.ground_at(desired-Vector2(640,390)+w.look))
	app.mouse(MOUSE_BUTTON_LEFT,true,desired)
	app.step(5)
	app.mouse(MOUSE_BUTTON_LEFT,false,WORLD)
	ok(w.s.ammo==ammo,"build prevents firing")
	ok(not w.core().is_empty() and w.core().p.is_equal_approx(projected.at),"fixed camera commits the preview point away from the player")
	app.action("plan",9)
	ok(app.view.placing==9,"active blueprint before right-click")
	app.mouse(MOUSE_BUTTON_RIGHT,true,WORLD)
	app.step(4)
	ok(not w.s.aiming and app.view.placing<0,"cancel does not engage scope")
	app.mouse(MOUSE_BUTTON_RIGHT,false,WORLD)
	app.mouse(MOUSE_BUTTON_RIGHT,true,WORLD)
	app.step(2)
	ok(not w.s.aiming and w.look.is_zero_approx(),"right click remains neutral after release")
	app.mouse(MOUSE_BUTTON_RIGHT,false,WORLD)

func transitions():
	app.load_sample("base")
	app.go("build")
	app.action("build_tab",4)
	app.action("plan",17)
	app.press_key(KEY_P)
	var tick=app.sim.s.tick
	app.step(35)
	ok(app.page=="pause" and app.sim.s.tick==tick,"explicit pause")
	app.press_key(KEY_P)
	ok(app.page=="build" and app.tab==4 and app.view.placing==17,"resume blueprint")
	app.press_key(KEY_F1)
	app.step(9)
	ok(app.page=="desk" and app.sim.s.tick==tick,"desk is paused")
	app.press_key(KEY_F1)
	ok(app.page=="build" and app.tab==4 and app.view.placing==17,"desk preserves state")
	app.press_key(KEY_F2)
	app.step(9)
	ok(app.page=="tools" and app.sim.s.tick==tick,"tools are paused")
	app.press_key(KEY_F2)
	app.pause_on_focus_loss=true
	app.go("pack")
	app._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	app.step(7)
	ok(app.page=="pause" and app.sim.s.tick==tick,"focus loss pauses drawer")
	app.pause_on_focus_loss=false
	app.action("play")
	ok(app.page=="pack","focus pause resumes in place")
	app.sim.s.hp=0.
	app.step(3)
	ok(app.page=="fallen" and app.db.data.pending.outcome=="dead","close drawer and seal on death")
	app.step(90)
	ok(app.page=="result" and app.db.data.pending.outcome=="dead" and not app.view.visible,"death while drawer open")
	app.load_sample("base")
	app.go("build")
	app.sim.s.portal.hp=0.
	app.step(2)
	ok(app.page=="result" and app.db.data.pending.outcome=="gate","portal victory from ribbon")
	app.load_sample("cancel")
	app.go("pack")
	app.sim.s.pad.left=.001
	app.step(2)
	ok(app.page=="result" and app.db.data.pending.outcome=="extract","extraction completes during overlay")

func transactions():
	app.load_sample("craft")
	var w=app.sim
	app.action("order_make",2)
	var first=w.s.field.orders[0]
	app.step(30)
	ok(first.elapsed>0. and app.page=="industry","crafting progresses while viewed")
	ui.tickets[0]=first
	app.action("order_make",0)
	w.s.field.orders.remove_at(0)
	app.action("skip_order",0)
	ok(w.s.field.orders.size()==1,"replacement order is protected")
	ui.tickets[0]=w.s.field.orders[0]
	app.action("skip_order",0)
	ok(w.s.field.orders.is_empty(),"cancel displayed order")
	app.load_sample("extract")
	w=app.sim
	app.action("extract")
	app.action("plus",1)
	var materials=w.actor().bag[1]
	w.s.field.forced_signal=0.
	app.action("launch")
	ok(w.s.pad.is_empty() and w.actor().bag[1]==materials,"reject expired capacity")
	w.s.field.forced_signal=1.
	app.action("launch")
	ok(not w.s.pad.is_empty() and w.s.pad.goods[1]==1 and app.page=="play","revalidate then launch")
	app.load_sample("base")
	app.go("city")
	app.action("select_site",0)
	app.action("operate",2)
	ok(app.sim.s.field.stations[0].state==1,"first station demolition click")
	app.action("operate",2)
	ok(app.sim.s.field.stations[0].state==-1,"second station demolition click")
	app.load_sample("search")
	app.go("house")
	ui.current_house=app.sim.field.nearby_house()
	app.action("house_act",3)
	ok(app.sim.s.field.task.is_empty(),"house first click safe")
	app.action("house_act",3)
	ok(not app.sim.s.field.task.is_empty() and app.page=="play","house second click")
