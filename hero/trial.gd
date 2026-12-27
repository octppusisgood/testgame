extends RefCounted
## A disposable live world owned by the solo operator picker. Its Profile
## deliberately has no save directory, even if an incidental autosave runs.
const Team=preload("res://hero/roster.gd")
const World=preload("res://world.gd")
const Profile=preload("res://progress.gd")
const Void=preload("res://void_weapon.gd")
const KEEP=["sim","db","mode","cargo","transfer_page","chosen","choose_long","writable","profile_root","stock_only","running","fast","fps_on","qa_help","tab","sector_id","previous","just_saved","accelerated"]
const TASKS={
	"sparrow":"按 5 留下信标，跑出一段后再按 5 折返。",
	"flare":"面对敌群按 5 破阵，近距离射击点火。",
	"rue":"按 5 展开救护区，再按 Z 紧急救护。",
	"ratchet":"按 Z 修车，按 5 补弹，扳手击倒 3 只。",
	"polaris":"按 5 统筹，Z 集火，左键打击标记目标。",
	"echo":"按 5 测绘，Z 引爆回声，Tab 查看地图。"}
var saved:Dictionary={}
var choice:Dictionary
var id:String
var phase:=0
var passed:=false
var next_wave:=-1.
var checkpoint:=Vector2.ZERO

func begin(a,pick:Dictionary,level:int):
	for key in KEEP:saved[key]=a.get(key)
	choice=pick
	id=Team.tag(choice)
	phase=level
	a.dossier.dispose()
	a.db=Profile.new()
	a.db.data={"manual":{},"active":{},"pending":{},"stock":a.sim.Catalog.goods(a.sim.cfg),"points":0,"awards":0,"body":[0,0,0,0,0,0,0],"unlocked":[0,1,2,3],"mastery":0}
	a.profile_root="user://operator_trial/memory"
	a.mode="normal"
	a.writable=false
	a.fps_on=false
	a.running=""
	a.fast=1
	a.qa_help=0.
	a.just_saved=0.
	reset(a)

func reset(a):
	a.audio.silence()
	var w=World.new()
	w.start(221,[0,1,2],[600,40,6,3])
	w.crowd.units.clear()
	var s:Dictionary=w.s
	var d:Dictionary=s.field
	Team.issue(w,choice)
	# Only clear the training apron. Newly inserted training targets must not
	# overlap parked cars or present a loot prompt on top of the assignment.
	d.cars=d.cars.filter(func(x):return x.p.distance_squared_to(s.player)>345.*345.)
	for crate in s.boxes:
		if crate.p.distance_squared_to(s.player)<285.*285.:crate.used=true
	s.face=-PI*.25
	d.safe=true
	d.pause_spawn=true
	d.freeze=true
	d.free=true
	d.armor=0
	d.imprint[Team.PREFIX+id]=Void.rules.thresholds[phase]
	d.parts=45
	d.grenades=4
	if id=="rue":
		w.field.recruit(s.player+Vector2(-122,72))
		d.members[0].hp=35.
		s.hp=58.
	if id=="ratchet":
		d.clip[0]=1
		w.field.add_car(1,s.player+Vector2(-105,94))
		d.cars.back().hp=35.
	if id=="echo":
		w.add_box(w.walkable(s.player+Vector2(-392,93),22.),"rescue",[])
	passed=false
	d.operator_trial=true
	d.training_hit=false
	next_wave=-1.
	checkpoint=s.player
	spawn_group(w)
	a.buttons.clear()
	a.field_ui.zones.clear()
	a.field_ui.feedback_left=0.
	a.sim=w
	a.cargo=w.Catalog.goods(w.cfg)
	a.chosen=[0,1,2]
	a.open_city()
	w.info("试训场   ·   免伤   /   移动、攻击或发动专技后，目标开始行动")
	a.queue_redraw()

func spawn_group(w):
	for j in 6:
		var ang:float=-PI*.25-.58+.232*j
		var reach:float=100.+(j%2)*24. if id=="ratchet" else 186.+(j%2)*42.
		var at:Vector2=w.walkable(w.s.player+Vector2.from_angle(ang)*reach,20.)
		w.rift.spawn(w,at,j%3,false)
		var u:Dictionary=w.crowd.units.back()
		u.hp=380. if id in ["polaris","rue"] else (182. if id=="flare" else 45.)
		u.max_hp=u.hp
		u.dir=at.direction_to(w.s.player)
		u.alert=60.

func advance(a):
	var w=a.sim
	var s:Dictionary=w.s
	var k:Dictionary=w.actor().duty
	if s.field.freeze and (s.player.distance_squared_to(checkpoint)>12. or s.combat>0. or k.cast>=0.):
		s.field.freeze=false
	if w.crowd.units.is_empty():
		if next_wave<0.:next_wave=s.time+2.5
		elif s.time>=next_wave:
			spawn_group(w)
			next_wave=-1.
	if passed:return
	var used:bool=w.actor().get("instrument",{}).get("secondary",{}).get("id")==id
	match id:
		"sparrow":
			if k.return_at>=0. and k.return_from.distance_to(k.spot)>32.:passed=true
		"flare":passed=s.field.training_hit
		"polaris":passed=k.cast>=0. and used and s.field.training_hit
		"rue":
			passed=k.cast>=0. and used
		"ratchet":
			passed=k.cast>=0. and used and k.get("wrench_kills",0)>=3
		"echo":passed=k.cast>=0. and used and a.page=="map"
	if passed:w.info(Team.call_name(choice)+"   ·   试训完成，可以继续练习或返回名册")

func ui(panel):
	var y:=62
	var r:=Rect2(308,y,664,42)
	panel.zones.append(r)
	panel.bevel(r,panel.GLASS,6)
	var title:Dictionary=Team.read(id)
	var tint:=Color(title.color)
	panel.caption(320,y+26,"试训   /   "+title.call,15,tint,true,104)
	var line:String="已完成   ·   可继续练习或更换干员" if passed else panel.a.hints(TASKS[id].replace("按 5","按 "+panel.key(KEY_5)))
	panel.caption(427,y+26,line,14,panel.ICE if passed else panel.TEXT,passed,329)
	panel.press(761,y+4,98,34,"重置   F2","trial_reset",0,false,true,-1,tint,"恢复目标、技能和初始装备")
	panel.press(864,y+4,103,34,"换人   F1","trial_back",0,false,true,-1,tint,"回到名册，保留正式战局和出发配置")

func finish(a):
	if not a.exercise:return
	a.audio.silence()
	a.view.hide()
	a.buttons.clear()
	a.field_ui.zones.clear()
	a.field_ui.clear_motion()
	a.field_ui.hide_map()
	a.field_ui.feedback_left=0.
	a.target_cmd=""
	a.view.placing=-1
	a.play_frame_pending=false
	a.pause_state={}
	a.return_state={}
	a.hold_fire=true
	a.jump=false
	a.status=""
	for key in saved:a.set(key,saved[key])
	a.exercise=null
	a.change("operatives")
	a.dossier.refresh()
	a.queue_redraw()
